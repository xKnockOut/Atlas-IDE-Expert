/// <summary>Befehle am Server selbst: Status, Prozesse, Einstellungen, Kompilieren, Index und Projektdateien.</summary>
/// <remarks>
/// Internals-Rolle Shell: Befehle am Server selbst. Status (#28) und Prozesse (#62), Prüfung und Katalog der
/// Einstellungen (#227), Formulare umwandeln, Kompilieren (#261), Index neu aufbauen (#49) oder löschen (#492),
/// übersprungene Datei erneut versuchen (#1355), alles neu prüfen (#1231), Build und Projekt wählen (#46). Die
/// Komposition reicht Arbeitsbereiche, Compiler, Projektwahl und Logger als Dienste herein.</remarks>
unit Shell.Composition.ServerCommands;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Lsp.Commands,
  Lsp.Processes,
  Adapters.Lsp.Sbom,
  Lsp.ProjectOptions,
  Lsp.SbomComponents,
  Core.Sbom,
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
    /// <summary>Hintergrundrechnung der Stückliste für das Fenster „Atlas Components“ (#3618).</summary>
    FSbomJobs: TLspSbomJobs;
    /// <summary>Host der Stückliste, einer für alle Befehle.</summary>
    FSbomHost: TFunc<TCoreSbomHost>;
    /// <summary>Befehl Status, mit Argument anonymisiert.</summary>
    function RunStatus(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Prozesse der Arbeitsbereiche.</summary>
    function RunProcesses(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Einstellungen prüfen.</summary>
    function RunSettingsCheck(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Katalog der Einstellungen.</summary>
    function RunSettingsCatalog(const AArguments: TJSONArray): TJSONValue;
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
    /// <summary>Leser der Projektdateien von der Platte.</summary>
    function DiskReader: TLspProjectTextReader;
    /// <summary>Befehl Optionstabelle der Projektdateien.</summary>
    function RunProjectOptions(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Änderungen der Projektdatei in Klartext.</summary>
    function RunProjectChanges(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Kompilierreihenfolge einer Projektgruppe.</summary>
    function RunGroupOrder(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl veraltete, doppelte und fremde .dcu im Suchpfad.</summary>
    function RunDcuCheck(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Stückliste eines Projekts.</summary>
    function RunProjectSbom(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Komponenten für das Fenster „Atlas Components“, im Hintergrund.</summary>
    function RunSbomComponents(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl neuer Text der atlas.json mit den Angaben einer Komponente; die Datei schreibt das
    /// Plugin.</summary>
    function RunSbomDetails(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Einstellungen des geladenen Projekts für die Stückliste (#3617).</summary>
    function SbomSettings: TLspSbomSettingsFunc;
    /// <summary>Befehl Suche über alle Projektoptionen.</summary>
    function RunProjectOptionSearch(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl alle Fundorte der Units, die das Projekt verwendet.</summary>
    function RunUnitSources(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort von atlas.server.mentionNames über alle geladenen Projekte (#2139).</summary>
    function RunMentionNames(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl bedingte Symbole des Projekts.</summary>
    function RunConditionalSymbols(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl veraltete Versionszweige des Projekts.</summary>
    function RunObsoleteBranches(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl zwei Fassungen eines Formulars vergleichen.</summary>
    function RunCompareForms(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl zwei Fassungen einer Unit nach Klassen und Methoden vergleichen.</summary>
    function RunCompareUnits(const AArguments: TJSONArray): TJSONValue;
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
  Lsp.SettingsCommands,
  Lsp.ProjectChanges,
  Lsp.GroupOrder,
  Lsp.DcuCheck,
  Adapters.Lsp.DcuFiles,
  Lsp.ProjectSbom,
  Lsp.SbomDetails,
  Shell.Composition.Platform,
  Lsp.ProjectOptionSearch,
  Lsp.UnitSources,
  Lsp.MentionNames,
  Lsp.ConditionalOverview,
  Lsp.VersionCompare,
  Editing.ObsoleteBranches.Protocol,
  Core.Linter.Files,
  Rules.SettingsCatalog,
  Lsp.PullDiagnostics,
  Lsp.FormFiles,
  Platform.Server,
  Core.CrashCases,
  Core.Commands.Build,
  Core.Commands.Index,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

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

{ TShellServerCommands }

constructor TShellServerCommands.Create(const AServices: TShellServerCommandServices);
begin
  inherited Create;
  FServices := AServices;
  FSbomJobs := TLspSbomJobs.Create(nil);
  FSbomHost := TShellPlatformAdapters.SbomSession();
end;

destructor TShellServerCommands.Destroy;
begin
  FSbomJobs.Free;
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

function TShellServerCommands.RunProcesses(const AArguments: TJSONArray): TJSONValue;
var
  mWorkspaces: TArray<TLspProcessWorkspace>;
begin
  mWorkspaces := CollectProcesses;
  Result := TLspProcesses.ToJson(mWorkspaces, TServerPlatform.CurrentProcessId, Now);
  FServices.Logger.Info(TLspProcesses.MarkedMarkdown(mWorkspaces, TServerPlatform.CurrentProcessId, Now));
end;

function TShellServerCommands.RunSettingsCheck(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspSettingsCommands.Check(AArguments);
end;

function TShellServerCommands.RunSettingsCatalog(const AArguments: TJSONArray): TJSONValue;
var
  mCatalog: TJSONObject;
begin
  // Experimentelle Regeln (#834) markiert die Einstellungsseite (#909) aus "profiles" des Regelkatalogs (#145).
  mCatalog := TRuleSettingsCatalog.Json(TRuleSettingsCatalog.Entries(TJsonRead.FirstText(AArguments)),
    FServices.GlobalSettingsFile());
  // Erklärungen der Compilermeldungen (#54) für Hover und „Erklären“ des Plugins.
  TLspSettingsCommands.AddMessages(mCatalog, AArguments);
  Result := mCatalog;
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

function TShellServerCommands.DiskReader: TLspProjectTextReader;
begin
  // Die Befehle zu den Projektdateien (#525, #561, #792) lesen von der Platte; ein Projekt muss nicht geladen sein.
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
end;

function TShellServerCommands.RunProjectOptions(const AArguments: TJSONArray): TJSONValue;
begin
  // Optionstabelle der Projektdateien (#525).
  Result := TLspProjectOptions.Run(AArguments, DiskReader());
end;

function TShellServerCommands.RunProjectChanges(const AArguments: TJSONArray): TJSONValue;
begin
  // Änderungen der Projektdatei in Klartext (#561); der neue Stand kommt vom Plugin oder von der Platte.
  Result := TLspProjectChanges.Run(AArguments, DiskReader());
end;

function TShellServerCommands.RunProjectOptionSearch(const AArguments: TJSONArray): TJSONValue;
begin
  // Suche über alle Projektoptionen (#792).
  Result := TLspProjectOptionSearch.Run(AArguments, DiskReader());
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

/// <summary>Liest Quelltexte für die Befehle der Stückliste von der Platte (Fundstellen im Programm, Nutzer der
/// Komponenten).</summary>
function DiskReader: TLspProjectTextReader;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
end;

function TShellServerCommands.RunProjectSbom(const AArguments: TJSONArray): TJSONValue;
begin
  // Stückliste eines Projekts für den Release-Build (#3617); die Einstellungen kommen vom geladenen Projekt, das
  // Programm (.dpr) wird für die Fundstellen von der Platte gelesen. Mit "background": true (Fenster „Atlas
  // Components“) im Hintergrund, sonst sofort (Build-Pipeline).
  Result := FSbomJobs.Sbom(AArguments, TLspSbomAdapter.Runner(SbomSettings(), FSbomHost), DiskReader());
end;

function TShellServerCommands.RunSbomComponents(const AArguments: TJSONArray): TJSONValue;
begin
  // Komponenten für das Fenster „Atlas Components“ (#3618), ohne Datei zu schreiben; im Hintergrund, weil die
  // uses-Hülle großer Projektgruppen länger als das Zeitlimit einer Anfrage braucht ("pending", der Client fragt
  // wieder).
  Result := FSbomJobs.Components(AArguments, TLspSbomAdapter.Runner(SbomSettings(), FSbomHost), DiskReader());
end;

function TShellServerCommands.RunSbomDetails(const AArguments: TJSONArray): TJSONValue;
begin
  // Dialog „Complete details“ (#3618): neuer Text der atlas.json, die Datei schreibt das Plugin.
  Result := TLspSbomDetails.Run(AArguments);
end;

function TShellServerCommands.RunGroupOrder(const AArguments: TJSONArray): TJSONValue;
var
  mReader: TGroupReadText;
begin
  // Kompilierreihenfolge einer Projektgruppe (#557); gelesen wird von der Platte, geschrieben vom Plugin.
  mReader :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
  Result := TLspGroupOrder.Run(AArguments, mReader);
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
    if (mProject = '') or SameText(TProjectPaths.Normalize(mWorkspace.State.ProjectFileName),
      TProjectPaths.Normalize(mProject)) then
    begin
      ALookup := mWorkspace.State.UnitLookup;
      AIndex := mWorkspace.Index;
      Exit(ALookup <> nil);
    end;
  end;
end;

function TShellServerCommands.RunUnitSources(const AArguments: TJSONArray): TJSONValue;
var
  mFind: TLspUnitSourcesFind;
begin
  // Suchpfad-Doktor (#2624): alle Fundorte der Units, die das Projekt verwendet.
  mFind :=
    function(const AProject: string; out ALookup: IUnitLookup; out AIndex: ISymbolIndex): Boolean
    begin
      Result := UnitSourcesOf(AProject, ALookup, AIndex);
    end;
  Result := TLspUnitSources.Run(AArguments, mFind);
end;

function TShellServerCommands.RunMentionNames(const AArguments: TJSONArray): TJSONValue;
var
  mIndex: ISymbolIndex;
  mItems: TArray<TLspMentionWorkspace>;
begin
  mIndex := nil;
  mItems := nil;
  // Unter der Sperre: Der Befehl läuft nebenläufig, die Nachrichtenschleife kann derweil einen Arbeitsbereich entfernen.
  // Der Index lebt danach über seine Referenz weiter.
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mItem: TLspMentionWorkspace;
      mReason: string;
    begin
      for mWorkspace in AWorkspaces do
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
  Result := TLspMentionNames.Run(AArguments, mIndex, mItems);
end;

function TShellServerCommands.SettingsOf(const AProject: string): TServerSettings;
var
  mWorkspace: TCoreWorkspace;
begin
  // Die Einstellungen des Arbeitsbereichs, der das Projekt geladen hat; sonst die Vorgaben.
  Result := TServerSettings.Default;
  for mWorkspace in ProjectWorkspaces do
  begin
    if SameText(TProjectPaths.Normalize(mWorkspace.State.ProjectFileName), TProjectPaths.Normalize(AProject)) then
    begin
      Result := mWorkspace.Configuration.Settings;
      Exit;
    end;
  end;
end;

function TShellServerCommands.ExternalConditionalsOf(const AProject: string): TArray<string>;
begin
  // Ohne geladenes Projekt gibt es keine Symbole von außen.
  Result := SettingsOf(AProject).ConditionalsExternal;
end;

function TShellServerCommands.RunObsoleteBranches(const AArguments: TJSONArray): TJSONValue;
var
  mSources: TObsoleteBranchesSources;
begin
  // Veraltete Versionszweige des Projekts (#574): gelesen wird über die offenen Puffer, sonst von der Platte.
  mSources := Default(TObsoleteBranchesSources);
  mSources.DefaultProject := FServices.ActiveProject();
  mSources.Minimum :=
    function(const AProject: string): string
    begin
      Result := SettingsOf(AProject).SupportedMinimum;
    end;
  mSources.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  mSources.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FServices.ReadText(AFileName, AText);
    end;
  Result := TObsoleteBranchesProtocol.Run(AArguments, mSources);
end;

function TShellServerCommands.RunCompareForms(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspVersionCompare.Forms(AArguments);
end;

function TShellServerCommands.RunCompareUnits(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspVersionCompare.Units(AArguments);
end;

function TShellServerCommands.RunConditionalSymbols(const AArguments: TJSONArray): TJSONValue;
var
  mSources: TLspConditionalSources;
begin
  // Bedingte Symbole des Projekts (#572): gelesen wird von der Platte, ein Projekt muss nicht geladen sein.
  mSources := Default(TLspConditionalSources);
  mSources.DefaultProject := FServices.ActiveProject();
  mSources.External :=
    function(const AProject: string): TArray<string>
    begin
      Result := ExternalConditionalsOf(AProject);
    end;
  mSources.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
  mSources.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
  Result := TLspConditionalOverview.Run(AArguments, mSources);
end;

function TShellServerCommands.RunDcuCheck(const AArguments: TJSONArray): TJSONValue;
var
  mList: TDcuListFolder;
  mHeader: TDcuReadHeader;
begin
  // Veraltete, doppelte und fremde .dcu im Suchpfad (#552); gelesen wird von der Platte. Anonyme Methoden darum:
  // FPC stürzt ab, wenn eine Methode direkt an eine Methodenreferenz übergeben wird.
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
  Result := TLspDcuCheck.Run(AArguments, mList, mHeader);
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
begin
  // Sie warten so nicht hinter einem Neuladen, während das Plugin auf die Antwort wartet.
  // Status (#28); Argument optional {"anonymize": true} (#1356, Fenster „Atlas-Server“ und Diagnosepaket).
  ACommands.RegisterConcurrent(cStatusCommand, RunStatus);
  // Prozesse am selben Index-Cache (#62): Sperre, Stand, Prozesse und Ereignisse.
  ACommands.RegisterConcurrent(cProcessesCommand, RunProcesses);
  // Einstellungsdialog des Plugins (#227): Prüfung mit dem Parser des Servers und Regelkatalog.
  ACommands.RegisterConcurrent(TLspSettingsCommands.cCheckCommand, RunSettingsCheck);
  ACommands.RegisterConcurrent(TLspSettingsCommands.cCatalogCommand, RunSettingsCatalog);
  // Optionen der Projektdateien nebeneinander (#525).
  ACommands.RegisterConcurrent(TLspProjectOptions.cCommand, RunProjectOptions);
  // Änderungen einer Projektdatei zwischen zwei Ständen (#561).
  ACommands.RegisterConcurrent(TLspProjectChanges.cCommand, RunProjectChanges);
  // Kompilierreihenfolge der Projektgruppe prüfen und Abhängigkeiten eintragen (#557).
  ACommands.RegisterConcurrent(TLspGroupOrder.cCommand, RunGroupOrder);
  // Veraltete und fremde .dcu im Suchpfad eines Projekts finden (#552).
  ACommands.RegisterConcurrent(TLspDcuCheck.cCommand, RunDcuCheck);
  // Stückliste eines Projekts für den Release-Build, Befunde an den Bibliotheken (#3617).
  ACommands.RegisterConcurrent(TLspProjectSbom.cCommand, RunProjectSbom);
  // Fenster „Atlas Components“: Komponenten lesen und Angaben ergänzen (#3618).
  ACommands.RegisterConcurrent(TLspSbomComponents.cCommand, RunSbomComponents);
  ACommands.RegisterConcurrent(TLspSbomDetails.cCommand, RunSbomDetails);
  // Suche über alle Projektoptionen (#792).
  ACommands.RegisterConcurrent(TLspProjectOptionSearch.cCommand, RunProjectOptionSearch);
  // Suchpfad-Doktor (#2624).
  ACommands.RegisterConcurrent(TLspUnitSources.cCommand, RunUnitSources);
  // Namen aus Issue-Texten den Units des Projekts zuordnen (#2139).
  ACommands.RegisterConcurrent(TLspMentionNames.cCommand, RunMentionNames);
  // Bedingte Symbole des Projekts (#572).
  ACommands.RegisterConcurrent(TLspConditionalOverview.cCommand, RunConditionalSymbols);
  // Veraltete Versionszweige des Projekts (#574).
  ACommands.RegisterConcurrent(TObsoleteBranchesProtocol.cCommand, RunObsoleteBranches);
  // Fenster „Atlas-Formularvergleich“: zwei Fassungen eines Formulars nach Komponenten (#2583).
  ACommands.RegisterConcurrent(TLspVersionCompare.cFormsCommand, RunCompareForms);
  // Strukturvergleich: zwei Fassungen einer Unit nach Klassen und Methoden (#3954).
  ACommands.RegisterConcurrent(TLspVersionCompare.cUnitsCommand, RunCompareUnits);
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
  ACommands.Register(TLspFormFiles.cConvertCommand, RunConvertForms);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.ServerCommands', cTexts);

end.
