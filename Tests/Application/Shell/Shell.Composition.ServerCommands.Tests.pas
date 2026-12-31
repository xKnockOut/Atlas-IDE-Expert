unit Shell.Composition.ServerCommands.Tests;

// Befehle am Server selbst: Anmelden, Kompilieren ohne Compiler, Projektwahl ohne Projekte, Neuprüfen und erneut
// versuchen mit der URI aus dem Argument.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Backend,
  Core.Workspace,
  Shell.Composition.Contract,
  Shell.Composition.ServerCommands;

type
  [TestFixture]
  TShellServerCommandsTests = class
  private
    FLog: TArray<string>;
    FCompiled: TArray<string>;
    FRetried: string;
    FRechecks: Integer;
    /// <summary>So oft fragte ein Befehl Workspaces, also Arbeitsbereiche ohne die Sperre.</summary>
    FListed: Integer;
    /// <summary>Arbeitsbereiche des Servers; leer in den meisten Tests.</summary>
    FWorkspaces: TArray<TCoreWorkspace>;
    function NewServices: TShellServerCommandServices;
    function Execute(const ACommand: string; AArguments: TJSONArray): TJSONValue;
    procedure Logged(const AText: string);
    function Compile(const AFileName: string; out AChoice: TCompilerBackendChoice): Boolean;
    /// <summary>FWorkspaces für jede Datei.</summary>
    function Workspaces(const AUri: string): TArray<TCoreWorkspace>;
    /// <summary>Reicht FWorkspaces an AVisit; danach gelten sie wie nach dem Lösen der Sperre als entfernt.</summary>
    procedure VisitWorkspaces(const AVisit: TShellWorkspacesProc);
    /// <summary>Antwort „complete“ von atlas.server.mentionNames für AWorkspaces.</summary>
    function NamesComplete(const AWorkspaces: TArray<TCoreWorkspace>): Boolean;
    function Retry(const AUri: string): Integer;
    procedure Recheck;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Lese-, Aktions- und Umwandlungsbefehle zusammen melden alle Befehle am Server an.</summary>
    [Test]
    procedure RegistersAllCommands;
    /// <summary>Ohne nutzbaren Compiler meldet Kompilieren einen Fehler, mit URI geht der Pfad an den Compiler.
    /// </summary>
    [Test]
    procedure CompileWithoutBackendFails;
    /// <summary>Ohne Arbeitsbereiche liefert die Projektwahl eine leere Liste, der Index baut für keinen Ordner
    /// neu auf, und Prozesse am Index-Cache gibt es keine.</summary>
    [Test]
    procedure WithoutWorkspacesNothingHappens;
    /// <summary>Erneut versuchen gibt die URI weiter, Neuprüfen stößt eine neue Generation an und schreibt ins Log.
    /// </summary>
    [Test]
    procedure RetryAndRecheck;
    /// <summary>atlas.server.mentionNames (#2139): vollständig erst, wenn kein Arbeitsbereich mehr lädt; auch einer
    /// ohne Projektdatei zählt.</summary>
    [Test]
    procedure MentionNamesWaitForEveryWorkspace;
    /// <summary>atlas.server.mentionNames mit Projekt: vollständig erst, wenn der Server dieses Projekt kennt und
    /// nicht zurückgestellt hat (index.projectGroup aus).</summary>
    [Test]
    procedure MentionNamesAnswerForTheAskedProject;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.Contract,
  Core.Workspace.Setup,
  Core.Workspace.State,
  Shell.Composition.Platform,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.Commands,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Adapters.Processes,
  Lsp.Adapters.SettingsCommands,
  Lsp.Adapters.ProjectOptions,
  Lsp.Adapters.VersionCompare,
  Lsp.Adapters.ProjectOptionSearch,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Adapters.MentionNames,
  Lsp.Contract,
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
  Result.Logger := TCollectingLogger.Create(Logged);
  Result.Compile := Compile;
  Result.Workspaces := Workspaces;
  Result.VisitWorkspaces := VisitWorkspaces;
  Result.RetryCrashCase := Retry;
  Result.Recheck := Recheck;
  Result.ActiveProject :=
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

function TShellServerCommandsTests.Compile(const AFileName: string; out AChoice: TCompilerBackendChoice): Boolean;
begin
  FCompiled := FCompiled + [AFileName];
  AChoice := TCompilerBackendChoice.Unavailable('Kein Compiler', 'Delphi installieren');
  Result := False;
end;

function TShellServerCommandsTests.Workspaces(const AUri: string): TArray<TCoreWorkspace>;
begin
  Inc(FListed);
  Result := FWorkspaces;
end;

procedure TShellServerCommandsTests.VisitWorkspaces(const AVisit: TShellWorkspacesProc);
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
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories));
  Result.State.WithoutProject := AReady;
end;

function TShellServerCommandsTests.Retry(const AUri: string): Integer;
begin
  FRetried := AUri;
  Result := 1;
end;

procedure TShellServerCommandsTests.Recheck;
begin
  Inc(FRechecks);
end;

procedure TShellServerCommandsTests.TearDown;
begin
  FLog := nil;
  FCompiled := nil;
  FWorkspaces := nil;
  FRetried := '';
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
      TLspSettingsCommands.cCatalogCommand, TShellServerCommands.cCompileCommand,
      TShellServerCommands.cRebuildIndexCommand, cClearIndexCommand, TCoreCrashCases.cRetryCommand,
      TLspPullDiagnostics.cRecheckCommand, TShellServerCommands.cSelectBuildCommand,
      TShellServerCommands.cSelectProjectCommand, TLspFormCommand.cConvertBinary, TLspProjectOptions.cCommand,
      TLspProjectOptionSearch.cCommand, TLspVersionCompare.cFormsCommand, TLspVersionCompare.cUnitsCommand) do
    begin
      Assert.IsTrue(Pos('"' + mName + '"', mText) > 0, mName);
    end;
  finally
    mCommands.Free;
    mServerCommands.Free;
  end;
end;

procedure TShellServerCommandsTests.CompileWithoutBackendFails;
var
  mArguments: TJSONArray;
begin
  Assert.WillRaise(
    procedure
    begin
      Execute(TShellServerCommands.cCompileCommand, TJSONArray.Create).Free;
    end, EJsonRpcError);
  mArguments := TJSONArray.Create;
  mArguments.Add('file:///tmp/Projekt.dpr');
  Assert.WillRaise(
    procedure
    begin
      Execute(TShellServerCommands.cCompileCommand, mArguments).Free;
    end, EJsonRpcError);
  Assert.AreEqual(2, Integer(Length(FCompiled)));
  Assert.AreEqual('', FCompiled[0]);
  Assert.AreEqual(TDocumentUris.ToPath('file:///tmp/Projekt.dpr'), FCompiled[1]);
end;

procedure TShellServerCommandsTests.WithoutWorkspacesNothingHappens;
var
  mAnswer: TJSONValue;
begin
  mAnswer := Execute(TShellServerCommands.cSelectProjectCommand, TJSONArray.Create);
  try
    Assert.IsTrue(mAnswer is TJSONObject);
  finally
    mAnswer.Free;
  end;
  Execute(TShellServerCommands.cRebuildIndexCommand, TJSONArray.Create).Free;
  Assert.AreEqual(1, Integer(Length(FLog)));
  Assert.AreEqual('Index wird für 0 Ordner neu aufgebaut', FLog[0]);
  mAnswer := Execute(cProcessesCommand, TJSONArray.Create);
  try
    Assert.IsNotNull(mAnswer);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual(2, Integer(Length(FLog)));
end;

procedure TShellServerCommandsTests.RetryAndRecheck;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  mArguments.Add('file:///tmp/A.pas');
  mAnswer := Execute(TCoreCrashCases.cRetryCommand, mArguments);
  try
    Assert.AreEqual('1', mAnswer.Value);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('file:///tmp/A.pas', FRetried);
  Execute(TLspPullDiagnostics.cRecheckCommand, TJSONArray.Create).Free;
  Assert.AreEqual(1, FRechecks);
  Assert.AreEqual('Alle Dateien werden neu geprüft', FLog[0]);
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

initialization
  TDUnitX.RegisterTestFixture(TShellServerCommandsTests);

end.
