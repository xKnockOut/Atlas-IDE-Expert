/// <summary>Abläufe der Befehle am Server selbst: Status, Formulare, Kompilieren, Index, Build und Projekt wählen.
/// </summary>
/// <remarks>
/// Host-Rolle Core: Status (#28), Formulare in Text umwandeln, Kompilieren (#261), Index neu aufbauen (#49) oder
/// löschen (#492), übersprungene Datei erneut versuchen (#1355), alles neu prüfen (#1231), Build und Projekt wählen
/// (#46). Rechnungen und Antworten dazu stehen in Core.Commands.Build und Core.Commands.Index.</remarks>
unit Core.Commands.Server;

interface

uses
  System.JSON,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Logging.Contract,
  Core.Workspace;

type
  TCoreServerStatusFunc = reference to function(AAnonymize: Boolean): TJSONObject;
  TCoreServerTextFunc = reference to function: string;
  TCoreServerFilesFunc = reference to function: TArray<string>;
  TCoreServerCompileFunc = reference to function(const AFileName: string;
    out AChoice: TCompilerBackendChoice): Boolean;
  TCoreServerWorkspacesFunc = reference to function(const AUri: string): TArray<TCoreWorkspace>;
  TCoreServerSelectedFunc = reference to function(AWorkspace: TCoreWorkspace): Boolean;
  TCoreServerSetProjectProc = reference to procedure(const AScope, AProject: string);
  TCoreServerRetryFunc = reference to function(const AUri: string): Integer;
  TCoreServerRecheckProc = reference to procedure;
  /// <summary>Meldet, dass die Cache-Dateien gleich gelöscht werden.</summary>
  TCoreServerForgetProc = reference to procedure;

  /// <summary>Was die Befehle am Server von der Komposition brauchen.</summary>
  TCoreServerCommandServices = record
    Logger: ILogger;
    /// <summary>Status als JSON, auf Wunsch ohne Pfade und Namen.</summary>
    Status: TCoreServerStatusFunc;
    /// <summary>Quelltexte aller Projekte, neben denen Formulare liegen.</summary>
    ProjectSourceFiles: TCoreServerFilesFunc;
    /// <summary>Startet einen Compilerlauf von Hand für das Projekt der Datei ('' = aktives Projekt).</summary>
    Compile: TCoreServerCompileFunc;
    /// <summary>Der Arbeitsbereich der Datei hinter der URI; mit '' alle. Unter der Sperre der
    /// Arbeitsbereiche.</summary>
    Workspaces: TCoreServerWorkspacesFunc;
    IsSelectedProject: TCoreServerSelectedFunc;
    /// <summary>Aktives Projekt der IDE.</summary>
    ActiveProject: TCoreServerTextFunc;
    /// <summary>Merkt das gewählte Projekt je Herkunft über Neustarts ('' hebt die Wahl auf).</summary>
    SetProject: TCoreServerSetProjectProc;
    RetryCrashCase: TCoreServerRetryFunc;
    /// <summary>Neue Generation der Diagnosen: alle Ergebnis-Ids veralten.</summary>
    Recheck: TCoreServerRecheckProc;
    /// <summary>„Index löschen“: Der Namensindex der Bibliothek (#4020) liest beim nächsten Aufbau alles neu.</summary>
    ForgetLibraryNames: TCoreServerForgetProc;
  end;

  /// <summary>Abläufe der Befehle am Server selbst.</summary>
  TCoreServerCommands = class
  private
    FServices: TCoreServerCommandServices;
    /// <summary>Befehl Status, mit Argument anonymisiert.</summary>
    function RunStatus(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Formulare in Text umwandeln.</summary>
    function RunConvertForms(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Kompilieren.</summary>
    function RunCompile(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Index neu aufbauen.</summary>
    function RunRebuildIndex(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Index löschen.</summary>
    function RunClearIndex(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Absturzfall erneut versuchen.</summary>
    function RunRetryCrashCase(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Projekt neu prüfen.</summary>
    function RunRecheck(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Konfiguration und Plattform wählen.</summary>
    function RunSelectBuild(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Projekt wählen.</summary>
    function RunSelectProject(const AArguments: TJSONArray): TJSONValue;
  public const
    cCompileCommand = 'atlas.server.compile';
    cSelectBuildCommand = 'atlas.server.selectBuild';
    cSelectProjectCommand = 'atlas.server.selectProject';
    cRebuildIndexCommand = 'atlas.server.rebuildIndex';
  public
    /// <summary>Befehle am Server mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreServerCommandServices);
    /// <summary>Meldet den Status an, nebenläufig (#874).</summary>
    procedure RegisterStatusCommand(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehle, die etwas anstoßen: Kompilieren, Index, Neuprüfen (ARecheckCommand), Build und Projekt wählen.
    /// </summary>
    procedure RegisterActionCommands(const ARegistrar: IServerCommandRegistrar; const ARecheckCommand: string);
    /// <summary>Formulare in Text umwandeln als AConvertCommand.</summary>
    procedure RegisterConvertCommand(const ARegistrar: IServerCommandRegistrar; const AConvertCommand: string);
    /// <summary>Arbeitsbereiche mit geladenem Projekt.</summary>
    function ProjectWorkspaces: TArray<TCoreWorkspace>;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Text.Json,
  Atlas.Text.LogMarks,
  Core.Commands.Build,
  Core.Commands.Index,
  Core.CrashCases;

type
{$SCOPEDENUMS ON}
  TServerCommandText = (NotLoaded);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TServerCommandText] of TAtlasText = (
    (De: 'Projekt %s ist nicht geladen.'; En: 'Project %s is not loaded.'));

function FormFileExists(AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

{ TCoreServerCommands }

constructor TCoreServerCommands.Create(const AServices: TCoreServerCommandServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TCoreServerCommands.RunStatus(const AArguments: TJSONArray): TJSONValue;
var
  mAnonymize: Boolean;
begin
  mAnonymize := (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONObject) and
    (TJSONObject(AArguments.Items[0]).GetValue('anonymize') is TJSONBool) and
    TJSONBool(TJSONObject(AArguments.Items[0]).GetValue('anonymize')).AsBoolean;
  Result := FServices.Status(mAnonymize);
end;

function TCoreServerCommands.RunConvertForms(const AArguments: TJSONArray): TJSONValue;
var
  mConverted, mBackups: Integer;
begin
  // Mit URI eine Datei, sonst alle Formulare neben den Projekt-Units (Logik in Core.Commands.Build).
  mConverted := TBuildCommands.ConvertForms(TBuildCommands.FormFiles(AArguments, FServices.ProjectSourceFiles(),
    FormFileExists), FServices.Logger, mBackups);
  FServices.Logger.Info(Format('%d binäre Formulare in Text umgewandelt, %d Sicherungskopien (.bak)',
    [mConverted, mBackups]));
  Result := TJSONString.Create(Format('%d Formulare umgewandelt', [mConverted]));
end;

function TCoreServerCommands.RunCompile(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mStarted: Boolean;
  mChoice: TCompilerBackendChoice;
  mAnswer: TJSONObject;
begin
  // Optional die URI einer Datei, deren Projekt kompiliert wird.
  mUri := TJsonRead.FirstText(AArguments);
  if mUri = '' then
  begin
    mStarted := FServices.Compile('', mChoice);
  end
  else
  begin
    mStarted := FServices.Compile(TDocumentUris.ToPath(mUri), mChoice);
  end;
  // Ohne nutzbaren Compiler antwortet der Befehl immer mit Grund und Ausweg (#261).
  if not mStarted then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, mChoice.MessageText);
  end;
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('started', TJSONBool.Create(True));
  mAnswer.AddPair('backend', TCompilerBackends.BackendText(mChoice.Backend));
  Result := mAnswer;
end;

function TCoreServerCommands.RunRebuildIndex(const AArguments: TJSONArray): TJSONValue;
var
  mWorkspace: TCoreWorkspace;
  mTargets: TArray<TCoreWorkspace>;
begin
  // Alle Ordner ohne Cache neu einlesen (#49), z. B. nach Änderungen außerhalb des Editors.
  mTargets := FServices.Workspaces('');
  for mWorkspace in mTargets do
  begin
    mWorkspace.Rebuild;
  end;
  FServices.Logger.Info(Format('Index wird für %d Ordner neu aufgebaut', [Length(mTargets)]));
  Result := TJSONNull.Create;
end;

function TCoreServerCommands.RunClearIndex(const AArguments: TJSONArray): TJSONValue;
var
  mWorkspace: TCoreWorkspace;
  mTargets: TArray<TCoreWorkspace>;
  mFreed: Int64;
  mRemoved: Integer;
begin
  // „Index löschen“ (#492, Logik in Core.Commands.Index): Caches freigeben, alle löschen, neu indizieren.
  mTargets := FServices.Workspaces('');
  for mWorkspace in mTargets do
  begin
    mWorkspace.ReleaseCache;
  end;
  // Vor dem Löschen: Ein Aufbau, der gerade schreibt, sieht es dann und lässt keine gültige alte Datei liegen.
  FServices.ForgetLibraryNames();
  mRemoved := TIndexCommands.ClearCaches(TIndexCacheDirectory.DefaultRoot, mFreed);
  FServices.Logger.Info(Format('Index gelöscht: %d Caches, %d KB; %d Ordner werden neu indiziert',
    [mRemoved, mFreed div 1024, Length(mTargets)]));
  for mWorkspace in mTargets do
  begin
    mWorkspace.Rebuild;
  end;
  Result := TIndexCommands.Answer(mRemoved, mFreed);
end;

function TCoreServerCommands.RunRetryCrashCase(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TJSONNumber.Create(FServices.RetryCrashCase(TJsonRead.FirstText(AArguments)));
end;

function TCoreServerCommands.RunRecheck(const AArguments: TJSONArray): TJSONValue;
begin
  // Neue Generation (#1231): Alle Ergebnis-Ids veralten, auch die übersprungener Dateien (#1094); geöffnete
  // Dateien holt der Client nach dem refresh, die übrigen liefert workspace/diagnostic nach.
  FServices.Recheck();
  FServices.Logger.Info('Alle Dateien werden neu geprüft');
  Result := TJSONNull.Create;
end;

function TCoreServerCommands.RunSelectBuild(const AArguments: TJSONArray): TJSONValue;
var
  mArgs: TSelectBuildArgs;
  mError: string;
  mWorkspace: TCoreWorkspace;
  mTargets: TArray<TCoreWorkspace>;
  mProject: TProjectInfo;
  mItems: TJSONArray;
begin
  // Argumente und Antwort in Core.Commands.Build; ohne Änderung nur die aktuelle Auswahl je Projekt (#46).
  mArgs := TSelectBuildArgs.Parse(AArguments);
  mTargets := FServices.Workspaces(mArgs.Uri);
  if mArgs.Changes then
  begin
    for mWorkspace in mTargets do
    begin
      if mWorkspace.State.Project(mProject) and
        not mWorkspace.SelectBuild(mArgs.Config, mArgs.Platform, mArgs.Defines, mArgs.HasDefines, mError) then
      begin
        raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
      end;
    end;
  end;
  mItems := TJSONArray.Create;
  for mWorkspace in mTargets do
  begin
    if mWorkspace.State.Project(mProject) then
    begin
      mItems.AddElement(TBuildCommands.ProjectItem(mWorkspace.Name, mProject, mArgs));
    end;
  end;
  Result := TJSONObject.Create(TJSONPair.Create('projects', mItems));
end;

function TCoreServerCommands.RunSelectProject(const AArguments: TJSONArray): TJSONValue;
var
  mArgs: TSelectProjectArgs;
  mTargets: TArray<TCoreWorkspace>;
  mItems: TArray<TProjectChoiceItem>;
  mIndex: Integer;
  mActive: string;
begin
  // Projekt für Dateien, die zu mehreren Projekten gehören (#46); gemerkt über Neustarts.
  mArgs := TSelectProjectArgs.Parse(AArguments);
  mTargets := ProjectWorkspaces;
  mActive := FServices.ActiveProject();
  SetLength(mItems, Length(mTargets));
  for mIndex := 0 to High(mTargets) do
  begin
    mItems[mIndex].Name := mTargets[mIndex].Name;
    mItems[mIndex].Project := mTargets[mIndex].State.ProjectFileName;
    mItems[mIndex].Active := SameText(mItems[mIndex].Project, mActive);
  end;
  if mArgs.HasProject and (mArgs.Project = '') then
  begin
    for mIndex := 0 to High(mTargets) do
    begin
      FServices.SetProject(mTargets[mIndex].Setup.Origin, '');
    end;
    FServices.Logger.Info('Projektwahl aufgehoben');
  end
  else if mArgs.HasProject then
  begin
    mIndex := TBuildCommands.FindProject(mItems, mArgs.Project);
    if mIndex < 0 then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
        cTexts[TServerCommandText.NotLoaded].Fmt([mArgs.Project]));
    end;
    FServices.SetProject(mTargets[mIndex].Setup.Origin, mItems[mIndex].Project);
    FServices.Logger.Info(Format('Projekt %s ausgewählt', [TLogMarks.Name(mItems[mIndex].Name)]));
  end;
  for mIndex := 0 to High(mTargets) do
  begin
    mItems[mIndex].Selected := FServices.IsSelectedProject(mTargets[mIndex]);
  end;
  Result := TBuildCommands.ProjectChoices(mItems);
end;

function TCoreServerCommands.ProjectWorkspaces: TArray<TCoreWorkspace>;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := nil;
  for mWorkspace in FServices.Workspaces('') do
  begin
    if mWorkspace.State.ProjectFileName <> '' then
    begin
      Result := Result + [mWorkspace];
    end;
  end;
end;

procedure TCoreServerCommands.RegisterStatusCommand(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cStatusCommand, RunStatus);
end;

procedure TCoreServerCommands.RegisterActionCommands(const ARegistrar: IServerCommandRegistrar;
  const ARecheckCommand: string);
begin
  ARegistrar.Register(cCompileCommand, RunCompile);
  ARegistrar.Register(cRebuildIndexCommand, RunRebuildIndex);
  ARegistrar.Register(cClearIndexCommand, RunClearIndex);
  // „Erneut versuchen“ nach dem Überspringen (#1355): Argument Uri der Datei, ohne alle.
  ARegistrar.Register(TCoreCrashCases.cRetryCommand, RunRetryCrashCase);
  ARegistrar.Register(ARecheckCommand, RunRecheck);
  ARegistrar.Register(cSelectBuildCommand, RunSelectBuild);
  ARegistrar.Register(cSelectProjectCommand, RunSelectProject);
end;

procedure TCoreServerCommands.RegisterConvertCommand(const ARegistrar: IServerCommandRegistrar;
  const AConvertCommand: string);
begin
  ARegistrar.Register(AConvertCommand, RunConvertForms);
end;

initialization
  TAtlasTextTables.Add('Core.Commands.Server', cTexts);

end.
