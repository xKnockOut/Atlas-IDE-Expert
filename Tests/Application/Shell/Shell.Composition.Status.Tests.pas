unit Shell.Composition.Status.Tests;

// Status und Fehlerbericht der Komposition ohne Arbeitsbereiche: Zustände kommen über die Dienste,
// der Fehlerbericht enthält die Version und meldet sich im Log.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Contract.Diagnostics,
  Core.Workspace,
  Shell.Composition.Contract,
  Shell.Composition.Status.Contract,
  Shell.Composition.Status;

type
  [TestFixture]
  TShellStatusReportsTests = class
  private
    FLog: TArray<string>;
    FCompilerAsked: Integer;
    FCheckAsked: Integer;
    FQueueAsked: Integer;
    function NewServices: TShellStatusServices;
    procedure Logged(const AText: string);
    procedure VisitNone(const AVisit: TShellWorkspacesProc);
    /// <summary>Arbeitsbereich über Dokumente und Index aus AServices; AServices.VisitWorkspaces zeigt nur ihn.
    /// </summary>
    function AddWorkspace(var AServices: TShellStatusServices): TCoreWorkspace;
    procedure CompilerStatus(var AStatus: TServerStatus);
    procedure CheckStatus(var AStatus: TServerStatus; out AQueue: TWorkspaceCheckQueue);
    function IndexQueue: TIndexSchedulerQueue;
    /// <summary>Antwort des Befehls atlas.server.indexCoverage von AReports als JSON-Text; ASection '' = ohne
    /// Argument.</summary>
    function AnswerOf(AReports: TShellStatusReports; const ASection: string): string;
    /// <summary>Markdown des Befehls atlas.server.indexCoverage von AReports.</summary>
    function ReportOf(AReports: TShellStatusReports): string;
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
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.RecentSink,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.JsonRpc.Statistics,
  Atlas.Common.JsonRpc.Providers.TracingTransport,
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

{ TShellStatusReportsTests }

function TShellStatusReportsTests.NewServices: TShellStatusServices;
begin
  Result := Default(TShellStatusServices);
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
    function: IRecentLogLines
    begin
      Result := nil;
    end;
  Result.Tracing :=
    function: TJsonRpcTracingTransport
    begin
      Result := nil;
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

procedure TShellStatusReportsTests.Logged(const AText: string);
begin
  FLog := FLog + [AText];
end;

procedure TShellStatusReportsTests.VisitNone(const AVisit: TShellWorkspacesProc);
begin
  AVisit(nil);
end;

procedure TShellStatusReportsTests.CompilerStatus(var AStatus: TServerStatus);
begin
  Inc(FCompilerAsked);
end;

procedure TShellStatusReportsTests.CheckStatus(var AStatus: TServerStatus; out AQueue: TWorkspaceCheckQueue);
begin
  Inc(FCheckAsked);
  AQueue := Default(TWorkspaceCheckQueue);
end;

function TShellStatusReportsTests.IndexQueue: TIndexSchedulerQueue;
begin
  Inc(FQueueAsked);
  Result := Default(TIndexSchedulerQueue);
end;

function TShellStatusReportsTests.AnswerOf(AReports: TShellStatusReports; const ASection: string): string;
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
    mAnswer := mCommands.Execute(TShellStatusReports.cIndexCoverageCommand, mArguments);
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

function TShellStatusReportsTests.ReportOf(AReports: TShellStatusReports): string;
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

procedure TShellStatusReportsTests.TearDown;
begin
  FLog := nil;
  FCompilerAsked := 0;
  FCheckAsked := 0;
  FQueueAsked := 0;
end;

procedure TShellStatusReportsTests.StatusAsksAllStates;
var
  mReports: TShellStatusReports;
  mStatus: TJSONObject;
begin
  mReports := TShellStatusReports.Create(NewServices);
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

procedure TShellStatusReportsTests.BugReportHasVersion;
var
  mReports: TShellStatusReports;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
  mText: string;
begin
  mReports := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mReports := TShellStatusReports.Create(NewServices);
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

procedure TShellStatusReportsTests.IndexCoverageCommandListsGaps;
var
  mServices: TShellStatusServices;
  mUnit: TUnitIndex;
  mReports: TShellStatusReports;
  mText: string;
begin
  mServices := NewServices;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Haupt';
  mUnit.FileName := 'C:\X\Haupt.pas';
  mUnit.InterfaceUses := TArray<string>.Create('Fehlt.Ganz');
  mServices.Index.AddUnit(mUnit);
  mReports := TShellStatusReports.Create(mServices);
  try
    mText := ReportOf(mReports);
  finally
    mReports.Free;
  end;
  Assert.IsTrue(Pos('`Fehlt.Ganz`', mText) > 0, mText);
end;

function TShellStatusReportsTests.AddWorkspace(var AServices: TShellStatusServices): TCoreWorkspace;
var
  mWorkspace: TCoreWorkspace;
begin
  mWorkspace := TCoreWorkspace.Create('', 'Ordner', TCoreWorkspaceServices.Create(AServices.Documents,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, AServices.Index,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories));
  AServices.VisitWorkspaces :=
    procedure(const AVisit: TShellWorkspacesProc)
    begin
      AVisit(TArray<TCoreWorkspace>.Create(mWorkspace));
    end;
  Result := mWorkspace;
end;

procedure TShellStatusReportsTests.IndexCoverageUsesWorkspaceNamespaces;
var
  mServices: TShellStatusServices;
  mWorkspace: TCoreWorkspace;
  mFiles: TCoreIndexedFiles;
  mUnit: TUnitIndex;
  mReports: TShellStatusReports;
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
    mReports := TShellStatusReports.Create(mServices);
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
function HasResolution(AReports: TShellStatusReports): Boolean;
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

procedure TShellStatusReportsTests.StatusCountsResolutionInTheBackground;
const
  cMaxWaitMs = 30000;
  cStepMs = 20;
var
  mServices: TShellStatusServices;
  mWorkspace: TCoreWorkspace;
  mReports: TShellStatusReports;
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
    mReports := TShellStatusReports.Create(mServices);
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

procedure TShellStatusReportsTests.IndexCoverageCommandReportsResolution;
const
  cMaxWaitMs = 30000;
  cStepMs = 20;
var
  mServices: TShellStatusServices;
  mReports: TShellStatusReports;
  mAnswer: string;
  mWaited: Integer;
begin
  mServices := NewServices;
  mServices.Index.AddUnit(SampleUnit);
  // Nur geöffnet, nicht auf der Platte.
  mServices.Documents.Open(TDocumentUris.FromPath(cSampleFile), 'pascal', 1, cSampleText);
  mReports := TShellStatusReports.Create(mServices);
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

initialization
  TDUnitX.RegisterTestFixture(TShellStatusReportsTests);

end.
