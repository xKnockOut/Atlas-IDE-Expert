unit Shell.Composition.ServerCommands.Tests;

// Befehle am Server selbst: Anmelden, Prozesse ohne Arbeitsbereich und Namen aus Issue-Texten.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Core.Workspace,
  Core.Workspace.Visits,
  Shell.Composition.ServerCommands;

type
  [TestFixture]
  TShellServerCommandsTests = class
  private
    FLog: TArray<string>;
    /// <summary>So oft fragte ein Befehl Workspaces, also Arbeitsbereiche ohne die Sperre.</summary>
    FListed: Integer;
    /// <summary>Arbeitsbereiche des Servers; leer in den meisten Tests.</summary>
    FWorkspaces: TArray<TCoreWorkspace>;
    function NewServices: TShellServerCommandServices;
    function Execute(const ACommand: string; AArguments: TJSONArray): TJSONValue;
    procedure Logged(const AText: string);
    /// <summary>FWorkspaces für jede Datei.</summary>
    function Workspaces(const AUri: string): TArray<TCoreWorkspace>;
    /// <summary>Reicht FWorkspaces an AVisit; danach gelten sie wie nach dem Lösen der Sperre als entfernt.</summary>
    procedure VisitWorkspaces(const AVisit: TCoreWorkspacesProc);
    /// <summary>Antwort „complete“ von atlas.server.mentionNames für AWorkspaces.</summary>
    function NamesComplete(const AWorkspaces: TArray<TCoreWorkspace>): Boolean;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Lese-, Aktions- und Umwandlungsbefehle zusammen melden alle Befehle am Server an.</summary>
    [Test]
    procedure RegistersAllCommands;
    /// <summary>Ohne Arbeitsbereiche gibt es keine Prozesse am Index-Cache.</summary>
    [Test]
    procedure WithoutWorkspacesNothingHappens;
    /// <summary>atlas.server.mentionNames (#2139): vollständig erst, wenn kein Arbeitsbereich mehr lädt; auch einer
    /// ohne Projektdatei zählt.</summary>
    [Test]
    procedure MentionNamesWaitForEveryWorkspace;
    /// <summary>atlas.server.mentionNames mit Projekt: vollständig erst, wenn der Server dieses Projekt kennt und
    /// nicht zurückgestellt hat (index.projectGroup aus).</summary>
    [Test]
    procedure MentionNamesAnswerForTheAskedProject;
    /// <summary>Prozesse, Suchpfade und Versionszweige laufen nebenläufig: Sie holen die Arbeitsbereiche nie über
    /// Workspaces, dahinter kann einer schon freigegeben sein (#4514).</summary>
    [Test]
    procedure ReadCommandsVisitWorkspaces;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.Contract,
  Core.Workspace.Setup,
  Core.Workspace.State,
  Shell.Composition.Platform,
  Atlas.Common.Logging.Contract,
  Lsp.Adapters.Commands,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Adapters.Processes,
  Lsp.Adapters.SettingsCommands,
  Lsp.Adapters.ProjectOptions,
  Lsp.Adapters.VersionCompare,
  Lsp.Adapters.ProjectOptionSearch,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Adapters.MentionNames,
  Lsp.Adapters.UnitSources,
  Editing.Adapters.ObsoleteBranches,
  Lsp.Contract,
  Core.Commands.Server,
  Core.CrashCases;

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

{ TShellServerCommandsTests }

function TShellServerCommandsTests.NewServices: TShellServerCommandServices;
begin
  Result := Default(TShellServerCommandServices);
  Result.Core.Logger := TCollectingLogger.Create(Logged);
  Result.Core.Workspaces := Workspaces;
  Result.VisitWorkspaces := VisitWorkspaces;
  Result.VisitHeldWorkspaces := VisitWorkspaces;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end;
  Result.Core.ActiveProject :=
    function: string
    begin
      Result := '';
    end;
end;

function TShellServerCommandsTests.Execute(const ACommand: string; AArguments: TJSONArray): TJSONValue;
var
  mServerCommands: TShellServerCommands;
  mCommands: TLspCommands;
begin
  // Gibt AArguments in jedem Fall frei.
  mServerCommands := nil;
  mCommands := nil;
  try
    mServerCommands := TShellServerCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mServerCommands.RegisterReadCommands(mCommands);
    mServerCommands.RegisterActionCommands(mCommands);
    Result := mCommands.Execute(ACommand, AArguments);
  finally
    AArguments.Free;
    mCommands.Free;
    mServerCommands.Free;
  end;
end;

procedure TShellServerCommandsTests.Logged(const AText: string);
begin
  FLog := FLog + [AText];
end;

function TShellServerCommandsTests.Workspaces(const AUri: string): TArray<TCoreWorkspace>;
begin
  Inc(FListed);
  Result := FWorkspaces;
end;

procedure TShellServerCommandsTests.VisitWorkspaces(const AVisit: TCoreWorkspacesProc);
begin
  AVisit(FWorkspaces);
  FWorkspaces := nil;
end;

function TShellServerCommandsTests.NamesComplete(const AWorkspaces: TArray<TCoreWorkspace>): Boolean;
var
  mAnswer: TJSONValue;
begin
  FWorkspaces := AWorkspaces;
  mAnswer := Execute(TLspMentionNames.cCommand, TJSONArray.Create);
  try
    Result := TJsonRead.Flag(mAnswer as TJSONObject, 'complete');
  finally
    mAnswer.Free;
    FWorkspaces := nil;
  end;
end;

/// <summary>Arbeitsbereich AName ohne Dateien; AReady: Der Server hat entschieden, nichts zu laden.</summary>
function NewWorkspace(const AName: string; AReady: Boolean): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create('', AName, TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
  Result.State.WithoutProject := AReady;
end;

procedure TShellServerCommandsTests.TearDown;
begin
  FLog := nil;
  FWorkspaces := nil;
end;

procedure TShellServerCommandsTests.RegistersAllCommands;
var
  mServerCommands: TShellServerCommands;
  mCommands: TLspCommands;
  mCapability: TJSONObject;
  mText: string;
  mName: string;
begin
  mServerCommands := nil;
  mCommands := nil;
  try
    mServerCommands := TShellServerCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mServerCommands.RegisterReadCommands(mCommands);
    mServerCommands.RegisterActionCommands(mCommands);
    mServerCommands.RegisterConvertCommand(mCommands);
    mCapability := mCommands.Capability;
    try
      mText := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
    for mName in TArray<string>.Create(cStatusCommand, cProcessesCommand, TLspSettingsCommands.cCheckCommand,
      TLspSettingsCommands.cCatalogCommand, TCoreServerCommands.cCompileCommand,
      TCoreServerCommands.cRebuildIndexCommand, cClearIndexCommand, TCoreCrashCases.cRetryCommand,
      TLspPullDiagnostics.cRecheckCommand, TCoreServerCommands.cSelectBuildCommand,
      TCoreServerCommands.cSelectProjectCommand, TLspFormCommand.cConvertBinary, TLspProjectOptions.cCommand,
      TLspProjectOptionSearch.cCommand, TLspVersionCompare.cFormsCommand, TLspVersionCompare.cUnitsCommand) do
    begin
      Assert.IsTrue(Pos('"' + mName + '"', mText) > 0, mName);
    end;
  finally
    mCommands.Free;
    mServerCommands.Free;
  end;
end;

procedure TShellServerCommandsTests.WithoutWorkspacesNothingHappens;
var
  mAnswer: TJSONValue;
begin
  mAnswer := Execute(cProcessesCommand, TJSONArray.Create);
  try
    Assert.IsNotNull(mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual(1, Integer(Length(FLog)));
end;

procedure TShellServerCommandsTests.MentionNamesWaitForEveryWorkspace;
var
  mReady, mLoading: TCoreWorkspace;
begin
  FListed := 0;
  mLoading := nil;
  mReady := NewWorkspace('Kasse', True);
  try
    mReady.Setup.ProjectFile := 'C:/P/Kasse.dproj';
    mLoading := NewWorkspace('Lager', False);
    Assert.IsFalse(NamesComplete(nil), 'ohne Projekt');
    Assert.IsTrue(NamesComplete([mReady]));
    Assert.IsFalse(NamesComplete([mReady, mLoading]), 'das zweite Projekt lädt noch');
    mReady.State.Starting := True;
    Assert.IsFalse(NamesComplete([mReady]), 'der Aufbau beginnt gerade');
    Assert.AreEqual(0, FListed, 'nur unter der Sperre: Außerhalb kann ein Arbeitsbereich schon frei sein');
  finally
    mLoading.Free;
    mReady.Free;
  end;
end;

procedure TShellServerCommandsTests.MentionNamesAnswerForTheAskedProject;
var
  mWorkspace: TCoreWorkspace;

  function CompleteFor(const AProject: string): Boolean;
  var
    mAnswer: TJSONValue;
  begin
    FWorkspaces := [mWorkspace];
    mAnswer := Execute(TLspMentionNames.cCommand,
      TJSONObject.ParseJSONValue('[{"project":"' + AProject + '","names":[]}]') as TJSONArray);
    try
      Result := TJsonRead.Flag(mAnswer as TJSONObject, 'complete');
    finally
      mAnswer.Free;
    end;
  end;

begin
  mWorkspace := NewWorkspace('Lager', True);
  try
    mWorkspace.Setup.ProjectFile := 'C:/P/Lager.dproj';
    mWorkspace.State.SetProject(Default(TProjectInfo), Default(TCoreInstallInfo));
    Assert.IsFalse(CompleteFor('C:/P/Lager.dproj'), 'zurückgestellt');
    mWorkspace.State.WithoutProject := False;
    Assert.IsTrue(CompleteFor('C:/P/Lager.dproj'));
    Assert.IsFalse(CompleteFor('C:/P/Kasse.dproj'), 'nicht geladen');
  finally
    FWorkspaces := nil;
    mWorkspace.Free;
  end;
end;

procedure TShellServerCommandsTests.ReadCommandsVisitWorkspaces;
var
  mWorkspace: TCoreWorkspace;
  mInfo: TProjectInfo;
  mCommand: string;
begin
  FListed := 0;
  mWorkspace := NewWorkspace('Lager', True);
  try
    mInfo := Default(TProjectInfo);
    mInfo.FileName := 'C:/P/Lager.dproj';
    mWorkspace.State.SetProject(mInfo, Default(TCoreInstallInfo));
    for mCommand in TArray<string>.Create(cProcessesCommand, TLspUnitSources.cCommand,
      TObsoleteBranchesProtocol.cCommand) do
    begin
      FWorkspaces := [mWorkspace];
      try
        Execute(mCommand, TJSONObject.ParseJSONValue('[{"project":"C:/P/Lager.dproj"}]') as TJSONArray).Free;
      except
        // Ohne Unit-Suche gilt das Projekt als nicht geladen; hier zählt nur der Zugriff auf die Arbeitsbereiche.
        on EJsonRpcError do;
      end;
      Assert.AreEqual(0, FListed, mCommand);
      Assert.AreEqual(0, Integer(Length(FWorkspaces)), mCommand + ' fragt keinen Arbeitsbereich');
    end;
  finally
    FWorkspaces := nil;
    mWorkspace.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellServerCommandsTests);

end.
