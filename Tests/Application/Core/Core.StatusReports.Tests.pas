unit Core.StatusReports.Tests;

// Status und Fehlerbericht der Komposition ohne Arbeitsbereiche: Zustände kommen über die Dienste,
// der Fehlerbericht enthält die Version und meldet sich im Log.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.Workspace,
  Core.Workspace.Visits,
  Core.StatusReports.Services,
  Core.StatusReports;

type
  [TestFixture]
  TCoreStatusReportsTests = class
  private
    FLog: TArray<string>;
    FCompilerAsked: Integer;
    FCheckAsked: Integer;
    FQueueAsked: Integer;
    function NewServices: TCoreStatusServices;
    procedure Logged(const AText: string);
    procedure VisitNone(const AVisit: TCoreWorkspacesProc);
    /// <summary>Arbeitsbereich über Dokumente und Index aus AServices; AServices.VisitWorkspaces zeigt nur ihn.
    /// </summary>
    function AddWorkspace(var AServices: TCoreStatusServices): TCoreWorkspace;
    procedure CompilerStatus(var AStatus: TServerStatus);
    procedure CheckStatus(var AStatus: TServerStatus);
    function IndexQueue: TIndexSchedulerQueue;
    /// <summary>Antwort des Befehls atlas.server.indexCoverage von AReports als JSON-Text; ASection '' = ohne
    /// Argument.</summary>
    function AnswerOf(AReports: TCoreStatusReports; const ASection: string): string;
    /// <summary>Markdown des Befehls atlas.server.indexCoverage von AReports.</summary>
    function ReportOf(AReports: TCoreStatusReports): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Der anonyme Status fragt Compiler, Prüflauf und Index-Warteschlange und schreibt ins Log.</summary>
    [Test]
    procedure StatusAsksAllStates;
    /// <summary>Der Fehlerbericht liefert Text mit der Serverversion und meldet sich im Log.</summary>
    [Test]
    procedure BugReportHasVersion;
    /// <summary>„Ganze Liste“ der Einrichtung: atlas.server.indexCoverage liefert den Bericht mit den Lücken, auch
    /// ohne index.coverage.</summary>
    [Test]
    procedure IndexCoverageCommandListsGaps;
    /// <summary>atlas.server.indexCoverage löst Unit-Namen über die Namespaces der Arbeitsbereiche auf: Ganz ist mit
    /// dem Namespace Fehlt keine Lücke.</summary>
    [Test]
    procedure IndexCoverageUsesWorkspaceNamespaces;
    /// <summary>Mit index.coverage (Vorgabe) zählt der Status die Auflösungsgüte im Hintergrund (#3958): erst ohne
    /// "indexResolution", nach der Zählung mit.</summary>
    [Test]
    procedure StatusCountsResolutionInTheBackground;
    /// <summary>atlas.server.indexCoverage mit section=resolution (#3958): erst "pending", nach der Zählung die Units
    /// mit unaufgelösten Verwendungen; auch ohne index.coverage und mit dem Text eines geöffneten Dokuments.</summary>
    [Test]
    procedure IndexCoverageCommandReportsResolution;
    /// <summary>Der Fehlerbericht liest die Arbeitsbereiche nur unter der Sperre: Danach kann die Nachrichtenschleife
    /// sie freigeben (#4514).</summary>
    [Test]
    procedure BugReportReadsWorkspacesUnderTheLock;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.JsonRpc.Statistics,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Diagnostics.BugReport,
  Atlas.Common.Product.Version,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Lsp.Adapters.Commands,
  Core.Workspace.Setup,
  Core.Workspace.State,
  Shell.Composition.Platform;

type
  TLogLineProc = reference to procedure(const AText: string);

  /// <summary>Sammelt Logzeilen über eine Methodenreferenz.</summary>
  TCollectingLogger = class(TInterfacedObject, ILogger)
  private
    FSink: TLogLineProc;
  public
    constructor Create(const ASink: TLogLineProc);
    procedure Log(ALevel: TLogLevel; const AText: string);
    procedure Debug(const AText: string);
    procedure Info(const AText: string);
    procedure Warning(const AText: string);
    procedure Error(const AText: string);
  end;

{ TCollectingLogger }

constructor TCollectingLogger.Create(const ASink: TLogLineProc);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TCollectingLogger.Log(ALevel: TLogLevel; const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Debug(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Info(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Warning(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Error(const AText: string);
begin
  FSink(AText);
end;

{ TCoreStatusReportsTests }

function TCoreStatusReportsTests.NewServices: TCoreStatusServices;
begin
  Result := Default(TCoreStatusServices);
  Result.Logger := TCollectingLogger.Create(Logged);
  Result.Index := TSymbolIndex.Create;
  Result.Documents := TDocumentStore.Create;
  Result.Statistics := TJsonRpcStatistics.Create;
  Result.VisitWorkspaces := VisitNone;
  Result.EditorSettings :=
    function: string
    begin
      Result := '';
    end;
  Result.RecentLog :=
    function: TArray<string>
    begin
      Result := nil;
    end;
  Result.TraceLines :=
    function(AMinutes: Integer; out ALines: TArray<string>): Boolean
    begin
      ALines := nil;
      Result := False;
    end;
  Result.Anonymizer :=
    function: ILogAnonymizer
    begin
      Result := nil;
    end;
  Result.CompilerStatus := CompilerStatus;
  Result.CheckStatus := CheckStatus;
  Result.IndexQueue := IndexQueue;
end;

procedure TCoreStatusReportsTests.Logged(const AText: string);
begin
  FLog := FLog + [AText];
end;

procedure TCoreStatusReportsTests.VisitNone(const AVisit: TCoreWorkspacesProc);
begin
  AVisit(nil);
end;

procedure TCoreStatusReportsTests.CompilerStatus(var AStatus: TServerStatus);
begin
  Inc(FCompilerAsked);
end;

procedure TCoreStatusReportsTests.CheckStatus(var AStatus: TServerStatus);
begin
  Inc(FCheckAsked);
  AStatus.Queue.CheckWaiting := 2;
  AStatus.Queue.OldestWaitMs := 40;
end;

function TCoreStatusReportsTests.IndexQueue: TIndexSchedulerQueue;
begin
  Inc(FQueueAsked);
  Result := Default(TIndexSchedulerQueue);
  Result.OldestWaitMs := 7;
end;

function TCoreStatusReportsTests.AnswerOf(AReports: TCoreStatusReports; const ASection: string): string;
var
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mCommands := nil;
  mArguments := nil;
  try
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    if ASection <> '' then
    begin
      mArguments.AddElement(TJSONObject.Create.AddPair('section', ASection));
    end;
    AReports.RegisterCommands(mCommands);
    mAnswer := mCommands.Execute(TCoreStatusReports.cIndexCoverageCommand, mArguments);
    try
      Assert.IsTrue(mAnswer is TJSONObject);
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
  end;
end;

function TCoreStatusReportsTests.ReportOf(AReports: TCoreStatusReports): string;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TJsonRead.ParseObjectOrEmpty(AnswerOf(AReports, ''));
  try
    Result := TJsonRead.Text(mAnswer, 'markdown');
  finally
    mAnswer.Free;
  end;
end;

procedure TCoreStatusReportsTests.TearDown;
begin
  FLog := nil;
  FCompilerAsked := 0;
  FCheckAsked := 0;
  FQueueAsked := 0;
end;

procedure TCoreStatusReportsTests.StatusAsksAllStates;
var
  mReports: TCoreStatusReports;
  mStatus: TJSONObject;
begin
  mReports := TCoreStatusReports.Create(NewServices);
  try
    // Anonym: schreibt keine Statusdatei in den Cache-Ordner des Benutzers.
    mStatus := mReports.StatusJson(True);
    try
      Assert.IsNotNull(mStatus);
    finally
      mStatus.Free;
    end;
  finally
    mReports.Free;
  end;
  Assert.AreEqual(1, FCompilerAsked);
  Assert.AreEqual(1, FCheckAsked);
  Assert.AreEqual(1, FQueueAsked);
  Assert.AreEqual(1, Integer(Length(FLog)));
  Assert.StartsWith('Status:', FLog[0]);
end;

procedure TCoreStatusReportsTests.BugReportHasVersion;
var
  mReports: TCoreStatusReports;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
  mText: string;
begin
  mReports := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mReports := TCoreStatusReports.Create(NewServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mReports.RegisterCommands(mCommands);
    mAnswer := mCommands.Execute(TBugReport.cCommand, mArguments);
    try
      Assert.IsTrue(mAnswer is TJSONObject);
      mText := TJSONObject(mAnswer).GetValue<string>('text', '');
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
    mReports.Free;
  end;
  Assert.IsTrue(Pos(TProductVersion.cVersion, mText) > 0);
  Assert.AreEqual('Fehlerbericht erstellt', FLog[High(FLog)]);
end;

procedure TCoreStatusReportsTests.IndexCoverageCommandListsGaps;
var
  mServices: TCoreStatusServices;
  mUnit: TUnitIndex;
  mReports: TCoreStatusReports;
  mText: string;
begin
  mServices := NewServices;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Haupt';
  mUnit.FileName := 'C:\X\Haupt.pas';
  mUnit.InterfaceUses := TArray<string>.Create('Fehlt.Ganz');
  mServices.Index.AddUnit(mUnit);
  mReports := TCoreStatusReports.Create(mServices);
  try
    mText := ReportOf(mReports);
  finally
    mReports.Free;
  end;
  Assert.IsTrue(Pos('`Fehlt.Ganz`', mText) > 0, mText);
end;

function TCoreStatusReportsTests.AddWorkspace(var AServices: TCoreStatusServices): TCoreWorkspace;
var
  mWorkspace: TCoreWorkspace;
begin
  mWorkspace := TCoreWorkspace.Create('', 'Ordner', TCoreWorkspaceServices.Create(AServices.Documents,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, AServices.Index,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
  AServices.VisitWorkspaces :=
    procedure(const AVisit: TCoreWorkspacesProc)
    begin
      AVisit(TArray<TCoreWorkspace>.Create(mWorkspace));
    end;
  Result := mWorkspace;
end;

procedure TCoreStatusReportsTests.IndexCoverageUsesWorkspaceNamespaces;
var
  mServices: TCoreStatusServices;
  mWorkspace: TCoreWorkspace;
  mFiles: TCoreIndexedFiles;
  mUnit: TUnitIndex;
  mReports: TCoreStatusReports;
  mText: string;
begin
  mServices := NewServices;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Haupt';
  mUnit.FileName := 'C:\X\Haupt.pas';
  mUnit.InterfaceUses := TArray<string>.Create('Ganz');
  mServices.Index.AddUnit(mUnit);
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Fehlt.Ganz';
  mUnit.FileName := 'C:\X\Fehlt.Ganz.pas';
  mServices.Index.AddUnit(mUnit);
  mWorkspace := AddWorkspace(mServices);
  mReports := nil;
  try
    mFiles := Default(TCoreIndexedFiles);
    mFiles.Namespaces := TArray<string>.Create('Fehlt');
    mWorkspace.State.SetIndexedFiles(mFiles);
    mReports := TCoreStatusReports.Create(mServices);
    mText := ReportOf(mReports);
  finally
    mReports.Free;
    mWorkspace.Free;
  end;
  Assert.IsFalse(Pos('`Ganz`', mText) > 0, mText);
end;

const
  cSampleFile = 'C:\X\Offen.pas';
  /// <summary>V, Lauf und Machwas; Machwas am Variant löst nicht auf.</summary>
  cSampleText = 'unit Offen;'#10'interface'#10'implementation'#10'procedure Lauf(V: Variant);'#10'begin'#10 +
    '  V.Machwas;'#10'  Lauf(V);'#10'end;'#10'end.';

/// <summary>Projekt-Unit Offen für den Index.</summary>
function SampleUnit: TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText(cSampleText, cSampleFile, nil);
end;

/// <summary>Hat der Status von AReports den Schlüssel "indexResolution"?</summary>
function HasResolution(AReports: TCoreStatusReports): Boolean;
var
  mStatus: TJSONObject;
begin
  mStatus := AReports.StatusJson(True);
  try
    Result := mStatus.GetValue('indexResolution') <> nil;
  finally
    mStatus.Free;
  end;
end;

procedure TCoreStatusReportsTests.StatusCountsResolutionInTheBackground;
const
  cMaxWaitMs = 30000;
  cStepMs = 20;
var
  mServices: TCoreStatusServices;
  mWorkspace: TCoreWorkspace;
  mReports: TCoreStatusReports;
  mWaited: Integer;
begin
  mServices := NewServices;
  mWorkspace := AddWorkspace(mServices);
  mServices.ActiveProject :=
    function: string
    begin
      Result := '';
    end;
  mServices.IsSelectedProject :=
    function(AWorkspace: TCoreWorkspace): Boolean
    begin
      Result := False;
    end;
  mServices.Index.AddUnit(SampleUnit);
  mReports := nil;
  try
    mReports := TCoreStatusReports.Create(mServices);
    Assert.IsFalse(HasResolution(mReports), 'erste Zählung läuft noch');
    mWaited := 0;
    while not HasResolution(mReports) and (mWaited < cMaxWaitMs) do
    begin
      Sleep(cStepMs);
      Inc(mWaited, cStepMs);
    end;
    Assert.IsTrue(HasResolution(mReports), 'nach der Zählung im Status');
  finally
    mReports.Free;
    mWorkspace.Free;
  end;
end;

procedure TCoreStatusReportsTests.IndexCoverageCommandReportsResolution;
const
  cMaxWaitMs = 30000;
  cStepMs = 20;
var
  mServices: TCoreStatusServices;
  mReports: TCoreStatusReports;
  mAnswer: string;
  mWaited: Integer;
begin
  mServices := NewServices;
  mServices.Index.AddUnit(SampleUnit);
  // Nur geöffnet, nicht auf der Platte.
  mServices.Documents.Open(TDocumentUris.FromPath(cSampleFile), 'pascal', 1, cSampleText);
  mReports := TCoreStatusReports.Create(mServices);
  try
    Assert.IsTrue(Pos('"state":"pending"', AnswerOf(mReports, 'resolution')) > 0);
    mWaited := 0;
    repeat
      Sleep(cStepMs);
      Inc(mWaited, cStepMs);
      mAnswer := AnswerOf(mReports, 'resolution');
    until (Pos('"state":"fresh"', mAnswer) > 0) or (mWaited >= cMaxWaitMs);
  finally
    mReports.Free;
  end;
  Assert.IsTrue(Pos('"state":"fresh"', mAnswer) > 0, mAnswer);
  Assert.IsTrue(Pos('`Offen`', mAnswer) > 0, mAnswer);
end;

procedure TCoreStatusReportsTests.BugReportReadsWorkspacesUnderTheLock;
var
  mServices: TCoreStatusServices;
  mWorkspace: TCoreWorkspace;
  mReports: TCoreStatusReports;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mLocked: Boolean;
  mInside, mOutside: Integer;
begin
  mInside := 0;
  mOutside := 0;
  mLocked := False;
  mServices := NewServices;
  mWorkspace := AddWorkspace(mServices);
  mServices.VisitWorkspaces :=
    procedure(const AVisit: TCoreWorkspacesProc)
    begin
      mLocked := True;
      AVisit(TArray<TCoreWorkspace>.Create(mWorkspace));
      mLocked := False;
    end;
  mServices.ActiveProject :=
    function: string
    begin
      Result := '';
    end;
  mServices.IsSelectedProject :=
    function(AWorkspace: TCoreWorkspace): Boolean
    begin
      Result := False;
      if mLocked then
      begin
        Inc(mInside);
      end
      else
      begin
        Inc(mOutside);
      end;
    end;
  mReports := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mReports := TCoreStatusReports.Create(mServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mReports.RegisterCommands(mCommands);
    mCommands.Execute(TBugReport.cCommand, mArguments).Free;
  finally
    mArguments.Free;
    mCommands.Free;
    mReports.StopCounting;
    mReports.Free;
    mWorkspace.Free;
  end;
  Assert.IsTrue(mInside > 0, 'Einstellungen des Ordners');
  Assert.AreEqual(0, mOutside, 'außerhalb der Sperre');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreStatusReportsTests);

end.
