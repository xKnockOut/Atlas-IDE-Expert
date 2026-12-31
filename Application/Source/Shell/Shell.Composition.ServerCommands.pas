/// <summary>Befehle am Server selbst: Status, Prozesse, Einstellungen, Kompilieren, Index und Projektdateien.</summary>
/// <remarks>
/// Internals-Rolle Shell: Befehle am Server selbst. Status (#28) und Prozesse (#62), Prüfung und Katalog der
/// Einstellungen (#227), Formulare umwandeln, Kompilieren (#261), Index neu aufbauen (#49) oder löschen (#492),
/// übersprungene Datei erneut versuchen (#1355), alles neu prüfen (#1231), Build und Projekt wählen (#46). Die
/// Komposition reicht Arbeitsbereiche, Compiler, Projektwahl und Logger als Dienste herein.</remarks>
unit Shell.Composition.ServerCommands;

interface

uses
  Editing.Adapters.ObsoleteBranches,
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Lsp.Adapters.Processes,
  Lsp.Adapters.MentionNames,
  Lsp.Adapters.ConditionalOverview,
  Adapters.Lsp.Sbom,
  Core.Workspace,
  Shell.Composition.Contract;

type
  TShellServerStatusFunc = reference to function(AAnonymize: Boolean): TJSONObject;
  TShellServerTextFunc = reference to function: string;
  TShellServerFilesFunc = reference to function: TArray<string>;
  TShellServerCompileFunc = reference to function(const AFileName: string;
    out AChoice: TCompilerBackendChoice): Boolean;
  TShellServerWorkspacesFunc = reference to function(const AUri: string): TArray<TCoreWorkspace>;
  TShellServerSelectedFunc = reference to function(AWorkspace: TCoreWorkspace): Boolean;
  TShellServerSetProjectProc = reference to procedure(const AScope, AProject: string);
  TShellServerRetryFunc = reference to function(const AUri: string): Integer;
  TShellServerRecheckProc = reference to procedure;
  /// <summary>Meldet, dass die Cache-Dateien gleich gelöscht werden.</summary>
  TShellServerForgetProc = reference to procedure;
  TShellServerReadTextFunc = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Was die Befehle am Server von der Komposition brauchen.</summary>
  TShellServerCommandServices = record
    Logger: ILogger;
    /// <summary>Status als JSON, auf Wunsch ohne Pfade und Namen.</summary>
    Status: TShellServerStatusFunc;
    /// <summary>Globale Benutzerdatei der Einstellungen ('' ohne).</summary>
    GlobalSettingsFile: TShellServerTextFunc;
    /// <summary>Quelltexte aller Projekte, neben denen Formulare liegen.</summary>
    ProjectSourceFiles: TShellServerFilesFunc;
    /// <summary>Startet einen Compilerlauf von Hand für das Projekt der Datei ('' = aktives Projekt).</summary>
    Compile: TShellServerCompileFunc;
    /// <summary>Der Arbeitsbereich der Datei hinter der URI; mit '' alle. Unter der Sperre der
    /// Arbeitsbereiche.</summary>
    Workspaces: TShellServerWorkspacesFunc;
    /// <summary>Ruft den Besucher mit allen Arbeitsbereichen auf; die Sperre hält, bis er fertig ist. Für kurze Zugriffe
    /// aus nebenläufigen Befehlen: Hinter Workspaces kann ein Arbeitsbereich schon freigegeben sein.</summary>
    VisitWorkspaces: TShellVisitWorkspacesProc;
    IsSelectedProject: TShellServerSelectedFunc;
    /// <summary>Aktives Projekt der IDE.</summary>
    ActiveProject: TShellServerTextFunc;
    /// <summary>Merkt das gewählte Projekt je Herkunft über Neustarts ('' hebt die Wahl auf).</summary>
    SetProject: TShellServerSetProjectProc;
    RetryCrashCase: TShellServerRetryFunc;
    /// <summary>Neue Generation der Diagnosen: alle Ergebnis-Ids veralten.</summary>
    Recheck: TShellServerRecheckProc;
    /// <summary>„Index löschen“: Der Namensindex der Bibliothek (#4020) liest beim nächsten Aufbau alles neu.</summary>
    ForgetLibraryNames: TShellServerForgetProc;
    /// <summary>Quelltext einer Datei: offener Puffer des Servers, sonst die Platte.</summary>
    ReadText: TShellServerReadTextFunc;
  end;

  /// <summary>Befehle am Server selbst.</summary>
  TShellServerCommands = class
  private
    FServices: TShellServerCommandServices;
    /// <summary>Reine Lesebefehle zu Projekten, Einstellungen, Stückliste und Prozessen.</summary>
    FReadFeatures: TArray<IServerCommandFeature>;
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
    /// <summary>Erzeugt die Befehle zu den Projektdateien; sie lesen von der Platte, ein Projekt muss nicht geladen
    /// sein.</summary>
    function FileFeatures: TArray<IServerCommandFeature>;
    /// <summary>Erzeugt die Befehle zu den geladenen Projekten, den Einstellungen und den Prozessen.</summary>
    function WorkspaceFeatures: TArray<IServerCommandFeature>;
    /// <summary>Quellen der bedingten Symbole (#572) zum Stand der Anfrage.</summary>
    function ConditionalSources: TLspConditionalSources;
    /// <summary>Index und Arbeitsbereiche für Namen aus Issue-Texten (#2139); unter der Sperre gelesen.</summary>
    procedure ReadMentionSource(out AIndex: ISymbolIndex; out AWorkspaces: TArray<TLspMentionWorkspace>);
    /// <summary>Regelkatalog in ALanguage; experimentelle Regeln (#834) markiert die Einstellungsseite (#909) aus
    /// "profiles" (#145).</summary>
    function SettingsCatalog(const ALanguage: string): TJSONObject;
    /// <summary>Einstellungen des geladenen Projekts für die Stückliste (#3617).</summary>
    function SbomSettings: TLspSbomSettingsFunc;
    /// <summary>Befehl veraltete Versionszweige des Projekts (#574).</summary>
    function NewObsoleteBranches: IServerCommandFeature;
    /// <summary>Quellen dieses Befehls zum Zeitpunkt des Aufrufs.</summary>
    function ObsoleteBranchesSources: TObsoleteBranchesSources;
    /// <summary>Symbole von außen für das Projekt AProject; ohne geladenes Projekt keine.</summary>
    function ExternalConditionalsOf(const AProject: string): TArray<string>;
    /// <summary>Einstellungen des Arbeitsbereichs, der AProject geladen hat; sonst die Vorgaben.</summary>
    function SettingsOf(const AProject: string): TServerSettings;
    /// <summary>Unit-Suche und Index des Projekts AProject; False, wenn es nicht geladen ist.</summary>
    function UnitSourcesOf(const AProject: string; out ALookup: IUnitLookup; out AIndex: ISymbolIndex): Boolean;
    /// <summary>Arbeitsbereiche mit geladenem Projekt.</summary>
    function ProjectWorkspaces: TArray<TCoreWorkspace>;
    /// <summary>Arbeitsbereiche mit Index-Cache und den Prozessen daran (#62).</summary>
    function CollectProcesses: TArray<TLspProcessWorkspace>;
  public const
    cCompileCommand = 'atlas.server.compile';
    cSelectBuildCommand = 'atlas.server.selectBuild';
    cSelectProjectCommand = 'atlas.server.selectProject';
    cRebuildIndexCommand = 'atlas.server.rebuildIndex';
  public
    /// <summary>Befehle am Server mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellServerCommandServices);
    /// <summary>Wartet auf eine laufende Rechnung der Komponenten.</summary>
    destructor Destroy; override;
    /// <summary>Reine Lesebefehle, nebenläufig (#874): Status, Prozesse, Prüfung und Katalog der Einstellungen.
    /// </summary>
    procedure RegisterReadCommands(ACommands: TLspCommands);
    /// <summary>Befehle, die etwas anstoßen: Kompilieren, Index, Neuprüfen, Build und Projekt wählen.</summary>
    procedure RegisterActionCommands(ACommands: TLspCommands);
    /// <summary>Formulare in Text umwandeln (Logik in Core.Commands.Build).</summary>
    procedure RegisterConvertCommand(ACommands: TLspCommands);
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Cache,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.DcuCheck,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.JsonRpc.ServerStatus,
  Lsp.Adapters.SettingsCommands,
  Lsp.Adapters.ProjectChanges,
  Lsp.Adapters.GroupOrder,
  Lsp.Adapters.DcuCheck,
  Adapters.Lsp.DcuFiles,
  Lsp.Adapters.SbomDetails,
  Shell.Composition.Platform,
  Lsp.Adapters.ProjectOptionSearch,
  Lsp.Adapters.UnitSources,
  Lsp.Adapters.VersionCompare,
  Core.Linter.Files,
  Shell.Composition.Rules,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Adapters.ProjectOptions,
  Lsp.Adapters.Sbom,
  Lsp.Contract.Projects,
  Lsp.Contract,
  Framework.Server,
  Core.CrashCases,
  Core.Commands.Build,
  Core.Commands.Index,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Common.Projects.Conditionals.Settings;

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

/// <summary>Liest Projektdateien und Quelltexte von der Platte.</summary>
function DiskReader: TLspProjectTextReader;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
end;

function GroupReader: TGroupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
end;

function DcuFeature: IServerCommandFeature;
var
  mList: TDcuListFolder;
  mHeader: TDcuReadHeader;
begin
  // Anonyme Methoden: FPC stürzt ab, wenn eine Methode direkt an eine Methodenreferenz übergeben wird.
  mList :=
    function(const AFolder: string): TArray<TDcuListing>
    begin
      Result := TLspDcuFiles.ListFolder(AFolder);
    end;
  mHeader :=
    function(const AFileName: string; ACount: Integer): TBytes
    begin
      Result := TLspDcuFiles.ReadHeader(AFileName, ACount);
    end;
  Result := TLspDcuCheck.Create(mList, mHeader);
end;

{ TShellServerCommands }

constructor TShellServerCommands.Create(const AServices: TShellServerCommandServices);
begin
  inherited Create;
  FServices := AServices;
  FReadFeatures := FileFeatures + WorkspaceFeatures + [NewObsoleteBranches()];
end;

destructor TShellServerCommands.Destroy;
begin
  FReadFeatures := nil;
  inherited Destroy;
end;

function TShellServerCommands.RunStatus(const AArguments: TJSONArray): TJSONValue;
var
  mAnonymize: Boolean;
begin
  mAnonymize := (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONObject) and
    (TJSONObject(AArguments.Items[0]).GetValue('anonymize') is TJSONBool) and
    TJSONBool(TJSONObject(AArguments.Items[0]).GetValue('anonymize')).AsBoolean;
  Result := FServices.Status(mAnonymize);
end;

function TShellServerCommands.RunConvertForms(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.RunCompile(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.RunRebuildIndex(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.RunClearIndex(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.RunRetryCrashCase(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TJSONNumber.Create(FServices.RetryCrashCase(TJsonRead.FirstText(AArguments)));
end;

function TShellServerCommands.RunRecheck(const AArguments: TJSONArray): TJSONValue;
begin
  // Neue Generation (#1231): Alle Ergebnis-Ids veralten, auch die übersprungener Dateien (#1094); geöffnete
  // Dateien holt der Client nach dem refresh, die übrigen liefert workspace/diagnostic nach.
  FServices.Recheck();
  FServices.Logger.Info('Alle Dateien werden neu geprüft');
  Result := TJSONNull.Create;
end;

function TShellServerCommands.RunSelectBuild(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.RunSelectProject(const AArguments: TJSONArray): TJSONValue;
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

function TShellServerCommands.FileFeatures: TArray<IServerCommandFeature>;
begin
  Result := TArray<IServerCommandFeature>.Create(
    // Optionen der Projektdateien nebeneinander (#525), Änderungen zwischen zwei Ständen (#561), Suche (#792).
    TLspProjectOptions.Create(DiskReader()),
    TLspProjectChanges.Create(DiskReader()),
    TLspProjectOptionSearch.Create(DiskReader()),
    // Kompilierreihenfolge der Projektgruppe (#557); geschrieben wird im Plugin.
    TLspGroupOrder.Create(GroupReader()),
    // Veraltete, doppelte und fremde .dcu im Suchpfad (#552).
    DcuFeature,
    // Stückliste (#3617) und Fenster „Atlas Components“ (#3618); die Einstellungen kommen vom geladenen Projekt.
    TLspSbom.Create(TLspSbomAdapter.Runner(SbomSettings(), TShellPlatformAdapters.SbomSession()), DiskReader()),
    TLspSbomDetails.Create,
    // Zwei Fassungen eines Formulars (#2583) und einer Unit (#3954).
    TLspVersionCompare.Create);
end;

function TShellServerCommands.WorkspaceFeatures: TArray<IServerCommandFeature>;
begin
  Result := TArray<IServerCommandFeature>.Create(
    // Prozesse am selben Index-Cache (#62): Sperre, Stand, Prozesse und Ereignisse.
    TLspProcesses.Create(CollectProcesses, TServerPlatform.CurrentProcessId, FServices.Logger),
    // Einstellungsdialog des Plugins (#227): Prüfung mit dem Parser des Servers und Regelkatalog.
    TLspSettingsCommands.Create(SettingsCatalog),
    // Suchpfad-Doktor (#2624), Namen aus Issue-Texten (#2139), bedingte Symbole (#572).
    TLspUnitSources.Create(UnitSourcesOf),
    TLspMentionNames.Create(ReadMentionSource),
    TLspConditionalOverview.Create(ConditionalSources));
end;

function TShellServerCommands.SettingsCatalog(const ALanguage: string): TJSONObject;
begin
  Result := TShellRules.Catalog.SettingsJson(ALanguage, FServices.GlobalSettingsFile());
end;

function TShellServerCommands.SbomSettings: TLspSbomSettingsFunc;
begin
  Result :=
    function(const AProject: string; out ASettings: TServerSettings): Boolean
    var
      mWorkspace: TCoreWorkspace;
    begin
      Result := False;
      for mWorkspace in FServices.Workspaces(TDocumentUris.FromPath(AProject)) do
      begin
        ASettings := mWorkspace.Configuration.Settings;
        Exit(True);
      end;
    end;
end;

function TShellServerCommands.UnitSourcesOf(const AProject: string; out ALookup: IUnitLookup;
  out AIndex: ISymbolIndex): Boolean;
var
  mProject: string;
  mWorkspace: TCoreWorkspace;
begin
  Result := False;
  ALookup := nil;
  AIndex := nil;
  mProject := AProject;
  if mProject = '' then
  begin
    mProject := FServices.ActiveProject();
  end;
  for mWorkspace in ProjectWorkspaces do
  begin
    if (mProject = '') or TProjectPaths.Same(mWorkspace.State.ProjectFileName, mProject) then
    begin
      ALookup := mWorkspace.State.UnitLookup;
      AIndex := mWorkspace.Index;
      Exit(ALookup <> nil);
    end;
  end;
end;

procedure TShellServerCommands.ReadMentionSource(out AIndex: ISymbolIndex;
  out AWorkspaces: TArray<TLspMentionWorkspace>);
var
  mIndex: ISymbolIndex;
  mItems: TArray<TLspMentionWorkspace>;
begin
  mIndex := nil;
  mItems := nil;
  // Unter der Sperre: Der Befehl läuft nebenläufig, die Nachrichtenschleife kann derweil einen Arbeitsbereich entfernen.
  // Der Index lebt danach über seine Referenz weiter.
  FServices.VisitWorkspaces(
    procedure(const AVisited: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mItem: TLspMentionWorkspace;
      mReason: string;
    begin
      for mWorkspace in AVisited do
      begin
        // Erst Indexed, dann Ready: Wird das Projekt dazwischen geladen, gilt die Antwort als unvollständig.
        mItem.Indexed := not mWorkspace.State.WithoutProject;
        mItem.Ready := mWorkspace.RuleReady(mReason);
        mItem.Project := mWorkspace.State.ProjectFileName;
        mItem.Files := mWorkspace.State.OwnFiles;
        mItems := mItems + [mItem];
        // Alle Arbeitsbereiche teilen sich einen Index.
        mIndex := mWorkspace.Index;
      end;
    end);
  AIndex := mIndex;
  AWorkspaces := mItems;
end;

function TShellServerCommands.SettingsOf(const AProject: string): TServerSettings;
var
  mWorkspace: TCoreWorkspace;
begin
  // Die Einstellungen des Arbeitsbereichs, der das Projekt geladen hat; sonst die Vorgaben.
  Result := TServerSettings.Default;
  for mWorkspace in ProjectWorkspaces do
  begin
    if TProjectPaths.Same(mWorkspace.State.ProjectFileName, AProject) then
    begin
      Result := mWorkspace.Configuration.Settings;
      Exit;
    end;
  end;
end;

function TShellServerCommands.ExternalConditionalsOf(const AProject: string): TArray<string>;
begin
  // Ohne geladenes Projekt gibt es keine Symbole von außen.
  Result := TConditionalSettings.From(SettingsOf(AProject)).External;
end;

function TShellServerCommands.NewObsoleteBranches: IServerCommandFeature;
begin
  Result := TObsoleteBranchesProtocol.Create(
    function: TObsoleteBranchesSources
    begin
      Result := ObsoleteBranchesSources();
    end);
end;

function TShellServerCommands.ObsoleteBranchesSources: TObsoleteBranchesSources;
begin
  // Veraltete Versionszweige des Projekts (#574): gelesen wird über die offenen Puffer, sonst von der Platte.
  Result := Default(TObsoleteBranchesSources);
  Result.DefaultProject := FServices.ActiveProject();
  Result.Minimum :=
    function(const AProject: string): string
    begin
      Result := SettingsOf(AProject).SupportedMinimum;
    end;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FServices.ReadText(AFileName, AText);
    end;
end;

function TShellServerCommands.ConditionalSources: TLspConditionalSources;
begin
  // Gelesen wird von der Platte, ein Projekt muss nicht geladen sein.
  Result := Default(TLspConditionalSources);
  Result.DefaultProject := FServices.ActiveProject();
  Result.External := ExternalConditionalsOf;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
end;

function TShellServerCommands.ProjectWorkspaces: TArray<TCoreWorkspace>;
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

function TShellServerCommands.CollectProcesses: TArray<TLspProcessWorkspace>;
var
  mWorkspace: TCoreWorkspace;
  mItem: TLspProcessWorkspace;
  mStatus: TWorkspaceStatus;
begin
  Result := nil;
  for mWorkspace in FServices.Workspaces('') do
  begin
    mItem := Default(TLspProcessWorkspace);
    if not mWorkspace.Cache.Processes(mItem.CacheFile, mItem.Processes) then
    begin
      Continue;
    end;
    mStatus := mWorkspace.IndexStatus;
    mItem.Name := mWorkspace.Name;
    mItem.Project := mStatus.Project;
    mItem.FormatVersion := TIndexCache.cFormatVersion;
    mItem.Units := mStatus.Parsed + mStatus.FromCache;
    if TFile.Exists(mItem.CacheFile) then
    begin
      mItem.Saved := TFile.GetLastWriteTime(mItem.CacheFile);
    end;
    Result := Result + [mItem];
  end;
end;

procedure TShellServerCommands.RegisterReadCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  // Sie warten so nicht hinter einem Neuladen, während das Plugin auf die Antwort wartet.
  // Status (#28); Argument optional {"anonymize": true} (#1356, Fenster „Atlas-Server“ und Diagnosepaket).
  ACommands.RegisterConcurrent(cStatusCommand, RunStatus);
  for mFeature in FReadFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

procedure TShellServerCommands.RegisterActionCommands(ACommands: TLspCommands);
begin
  ACommands.Register(cCompileCommand, RunCompile);
  ACommands.Register(cRebuildIndexCommand, RunRebuildIndex);
  ACommands.Register(cClearIndexCommand, RunClearIndex);
  // „Erneut versuchen“ nach dem Überspringen (#1355): Argument Uri der Datei, ohne alle.
  ACommands.Register(TCoreCrashCases.cRetryCommand, RunRetryCrashCase);
  ACommands.Register(TLspPullDiagnostics.cRecheckCommand, RunRecheck);
  ACommands.Register(cSelectBuildCommand, RunSelectBuild);
  ACommands.Register(cSelectProjectCommand, RunSelectProject);
end;

procedure TShellServerCommands.RegisterConvertCommand(ACommands: TLspCommands);
begin
  ACommands.Register(TLspFormCommand.cConvertBinary, RunConvertForms);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.ServerCommands', cTexts);

end.
