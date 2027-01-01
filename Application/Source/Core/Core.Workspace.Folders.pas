/// <summary>Arbeitsbereiche anlegen und entfernen: je gemeldetem Ordner, .dproj oder .groupproj.</summary>
/// <remarks>
/// Host-Rolle Core: Arbeitsbereiche anlegen und entfernen. Ein gemeldeter Ordner, eine .dproj oder eine
/// .groupproj wird zu einem Arbeitsbereich je Projekt (#648); Ordner ohne Meldung leitet es aus geöffneten Dateien ab
/// (#175). Beim Entfernen verlassen die Units der Projekte den Index, sofern kein anderes sie enthält. Units, die
/// eine Anfrage braucht, lädt es aus den Suchpfaden nach.
///
/// Projektgruppe: Das erste Projekt lädt sofort, die übrigen je eins über RunLater hinter den schon eingegangenen
/// Nachrichten des Clients. Jedes Laden (atlas.json, .dproj, Dateilisten, Cache) braucht rund eine halbe Sekunde in
/// der Nachrichtenschleife; alle am Stück hielten bei 23 Projekten 13 s lang jede Anfrage an, auch documentSymbol und
/// linkedEditingRange, die den Index gar nicht brauchen (Zeitüberschreitung im Diagnoselog).</remarks>
unit Core.Workspace.Folders;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Projects.Selection,
  Atlas.Common.Index.IdeProject,
  Framework.WorkspaceFolders,
  Core.Workspace,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Core.Workspace.Setup,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.Contract.Refactorings;

type
  TCoreFoldersIndexFunc = reference to function: ISymbolIndex;
  TCoreFoldersIdeProjectFunc = reference to function: TIdeProjects;
  /// <summary>Typen der laufenden IDE (atlas/ideTypes); nil ohne Plugin.</summary>
  TCoreFoldersIdeTypesFunc = reference to function: ICheckIdeTypes;
  TCoreFoldersSelectionFunc = reference to function: TProjectSelection;
  TCoreFoldersAnonymizerFunc = reference to function: ILogAnonymizer;
  TCoreFoldersTextFunc = reference to function: string;
  TCoreFoldersReadText = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Stellt AWork hinter die eingegangenen Nachrichten in die Nachrichtenschleife; False ohne Schleife.
  /// </summary>
  TCoreFoldersRunLater = reference to function(const AWork: TProc): Boolean;

  TCoreFoldersReadBytes = reference to function(const AFileName: string; out AData: TBytes): Boolean;
  /// <summary>Korrekturen aus Refactorings für die Prüfregeln eines neuen Arbeitsbereichs.</summary>
  TCoreFoldersRefactoringsFunc = reference to function: TCheckRefactorings;
  /// <summary>True, wenn ASettings Eigenschaftsregeln (#309) enthält.</summary>
  TCoreFoldersHasRulesFunc = reference to function(const ASettings: TServerSettings): Boolean;
  /// <summary>Meldungen der Eigenschaftsregeln (#309) aus ASettings gegen den fertigen Index AIndex.</summary>
  TCoreFoldersRuleIssuesFunc = reference to function(const ASettings: TServerSettings; const AIndex: ISymbolIndex;
    const AReadBytes: TCoreFoldersReadBytes): TArray<TConfigurationIssue>;

  /// <summary>Ein Projekt einer Gruppe, das noch nicht geladen ist.</summary>
  TCorePendingProject = record
    Root: string;
    Name: string;
    ProjectFile: string;
    Origin: string;
    Deferred: Boolean;
    /// <summary>Der Eintrag ist aus einer geöffneten Datei abgeleitet (#175).</summary>
    Derived: Boolean;
  end;

  /// <summary>Noch zu ladende Projekte in Reihenfolge; nur im Thread der Nachrichtenschleife.</summary>
  TCorePendingProjects = class
  private
    FItems: TArray<TCorePendingProject>;
  public
    /// <summary>Merkt das Projekt AProject vor.</summary>
    procedure Add(const AProject: TCorePendingProject);
    /// <summary>Nimmt das nächste Projekt heraus; False, wenn keins wartet.</summary>
    function TakeNext(out AProject: TCorePendingProject): Boolean;
    /// <summary>Verwirft die Projekte des Eintrags AOrigin (Ordner entfernt, bevor sie geladen sind).</summary>
    procedure RemoveOrigin(const AOrigin: string);
    /// <summary>Markiert die Projekte des Eintrags AOrigin als abgeleitet.</summary>
    procedure MarkDerived(const AOrigin: string);
    /// <summary>Liegt AFileName im Ordner eines wartenden Projekts oder darunter? Dann bekommt die Datei ihren
    /// Arbeitsbereich mit dem Projekt, nicht einen abgeleiteten.</summary>
    function Covers(const AFileName: string): Boolean;
    /// <summary>Zahl der vorgemerkten Projekte.</summary>
    function Count: Integer;
    /// <summary>Leert die Liste.</summary>
    procedure Clear;
  end;

  /// <summary>Was das Anlegen und Entfernen der Arbeitsbereiche von der Komposition braucht. Die Funktionen fragen
  /// erst beim Anlegen; was sie liefern, entsteht nach den Ordnern.</summary>
  TCoreFoldersServices = record
    Logger: ILogger;
    Transport: IJsonRpcTransport;
    Documents: IDocumentStore;
    Workspaces: TCoreWorkspaceRegistry;
    Settings: TCoreWorkspaceSettings;
    Index: TCoreFoldersIndexFunc;
    /// <summary>Beobachtete Dateien nach einem neuen oder entfernten Arbeitsbereich nachziehen.</summary>
    UpdateWatchedFiles: TProc;
    /// <summary>Host-Adapter der Arbeitsbereiche.</summary>
    Factories: TCoreWorkspaceFactories;
    Refactorings: TCoreFoldersRefactoringsFunc;
    /// <summary>Vor RuleIssues gefragt: Ohne Regeln bleibt der Index unberührt.</summary>
    HasRules: TCoreFoldersHasRulesFunc;
    RuleIssues: TCoreFoldersRuleIssuesFunc;
    IdeProject: TCoreFoldersIdeProjectFunc;
    IdeTypes: TCoreFoldersIdeTypesFunc;
    Selection: TCoreFoldersSelectionFunc;
    /// <summary>Anonymisierer des Server-Logs (#647); nil ohne.</summary>
    Anonymizer: TCoreFoldersAnonymizerFunc;
    /// <summary>clientInfo.name für die Anmeldung am Index-Cache (#62).</summary>
    ClientName: TCoreFoldersTextFunc;
    ReadText: TCoreFoldersReadText;
    /// <summary>Ein Projekt ist geladen oder entfernt.</summary>
    ProjectLoaded: TProc;
    /// <summary>Projektstufe (True) bzw. ganzer Aufbau (False) eines Index fertig; im Index-Thread.</summary>
    IndexStageDone: TProc<Boolean>;
    /// <summary>Zeile fürs Diagnoselog (#647).</summary>
    IndexEvent: TProc<string>;
    /// <summary>Einstellungen eines Ordners gelesen, für serverweite Werte (#283).</summary>
    SettingsChanged: TProc<TServerSettings>;
    /// <summary>Weitere Projekte einer Gruppe hinter den Nachrichten des Clients laden; ohne (Tests) sofort.
    /// </summary>
    RunLater: TCoreFoldersRunLater;
  end;

  /// <summary>Legt Arbeitsbereiche an und entfernt sie.</summary>
  TCoreWorkspaceFolders = class
  private
    FServices: TCoreFoldersServices;
    FScheduler: TIndexScheduler;
    FCounter: Integer;
    FPriority: Integer;
    FPending: TCorePendingProjects;
    // Ein Schritt für FPending steht in der Nachrichtenschleife.
    FLoadScheduled: Boolean;
    /// <summary>Stellt den nächsten Ladeschritt ein, falls Projekte warten und keiner eingestellt ist.</summary>
    procedure ScheduleNext;
    /// <summary>Lädt das nächste wartende Projekt und stellt den folgenden Schritt ein.</summary>
    procedure LoadNext;
    /// <summary>Projekte zu einem Eintrag: die .dproj, die Projekte der .groupproj bzw. der einzigen im Ordner.
    /// </summary>
    function ProjectsOf(const AFolder: TWorkspaceFolder): TArray<string>;
    /// <summary>Legt den Arbeitsbereich für AProjectFile unter ARoot an, wenn es ihn noch nicht gibt; ADeferred lädt
    /// später.</summary>
    procedure AddProject(const ARoot, AName, AProjectFile, AOrigin: string; ADeferred: Boolean);
    /// <summary>Neuer Arbeitsbereich mit Namen AName, Projekt AProjectFile und Herkunft AOrigin.</summary>
    function NewWorkspace(const ARoot, AName, AProjectFile, AOrigin: string; ADeferred: Boolean): TCoreWorkspace;
    /// <summary>Verdrahtet die Ereignisse des Arbeitsbereichs AWorkspace.</summary>
    procedure WireEvents(AWorkspace: TCoreWorkspace);
    /// <summary>Verbirgt ANames im Log.</summary>
    procedure AddLogNames(const ANames: TArray<string>);
    /// <summary>Units der entfernten Projekte verlassen den Index, sofern kein verbleibendes sie enthält.</summary>
    procedure RemoveOwnedUnits(const ARemoved, ARemaining: TArray<TCoreWorkspace>);
    /// <summary>Meldungen in atlas.json: gespeicherte Abfragen (#1351) und, mit fertigem Index,
    /// Eigenschaftsregeln mit unbekannter Klasse oder Property (#309).</summary>
    function ConfigurationExtraIssues(const ASettings: TServerSettings): TArray<TConfigurationIssue>;
    /// <summary>Text von AFileName als UTF-8-Bytes.</summary>
    function ReadSourceBytes(const AFileName: string; out AData: TBytes): Boolean;
  public
    /// <summary>Ordner mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreFoldersServices);
    destructor Destroy; override;
    /// <summary>Arbeitsbereiche zu einem gemeldeten Eintrag; Projektgruppe (#648): das erste Projekt ist aktiv,
    /// die übrigen warten bei index.projectGroup = false, bis eine ihrer Dateien geöffnet wird.</summary>
    procedure Add(const AFolder: TWorkspaceFolder);
    /// <summary>Entfernt alle Arbeitsbereiche, die der Eintrag erzeugt hat.</summary>
    procedure Remove(const AFolder: TWorkspaceFolder);
    /// <summary>Datei ohne Arbeitsbereich: Ordner mit Projekt darüber anlegen (#175).</summary>
    procedure Derive(const AFileName: string);
    /// <summary>Lädt AUnitName über die Suchpfade eines Arbeitsbereichs; Anfrage-Threads.</summary>
    function EnsureUnit(const AUnitName: string): Boolean;
    /// <summary>EnsureUnit als Funktion.</summary>
    function EnsureUnitFunc: TEnsureUnitFunc;
    /// <summary>Reihenfolge der Indexaufbauten aller Projekte (#648).</summary>
    property Scheduler: TIndexScheduler read FScheduler;
    /// <summary>Projekte von Gruppen, die noch in der Nachrichtenschleife auf ihr Laden warten.</summary>
    property Pending: TCorePendingProjects read FPending;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Index.Processes,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Query.Language,
  Framework.Server,
  Core.Bootstrap,
  Atlas.Text.LogMarks,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Common.Query.SavedQueries.Settings;

/// <summary>Gehört AFileName zu AWorkspace? Mit fester Projektdatei nur die Projekt- und Suchpfad-Units, sonst
/// alles unter dem Ordner.</summary>
function OwnsFile(AWorkspace: TCoreWorkspace; const AFileName: string): Boolean;
begin
  Result := AWorkspace.State.ContainsFile(AFileName);
  if not Result and (AWorkspace.Setup.ProjectFile = '') then
  begin
    Result := TWorkspaceFolderPaths.FolderOf([TWorkspaceFolder.Create(AWorkspace.Root, '')], AFileName) = 0;
  end;
end;

/// <summary>Gehört AFileName zu einem der Arbeitsbereiche AWorkspaces?</summary>
function OwnedByAny(const AWorkspaces: TArray<TCoreWorkspace>; const AFileName: string): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := False;
  for mWorkspace in AWorkspaces do
  begin
    if OwnsFile(mWorkspace, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Liegt in AFolder eine .dproj oder .groupproj?</summary>
function HasProjectFile(const AFolder: string): Boolean;
begin
  try
    Result := (Length(TDirectory.GetFiles(AFolder, '*.dproj')) > 0) or
      (Length(TDirectory.GetFiles(AFolder, '*.groupproj')) > 0);
  except
    // Ungültige oder nicht lesbare Ordner zählen als ohne Projekt.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

/// <summary>Die einzige .groupproj in AFolder, wenn dort nicht genau eine .dproj liegt; sonst ''.</summary>
function GroupFileIn(const AFolder: string): string;
var
  mGroups: TArray<string>;
begin
  Result := '';
  try
    // Genau eine .dproj im Ordner: wie bisher dieses Projekt (oder "project" aus atlas.json).
    if Length(TDirectory.GetFiles(AFolder, '*.dproj')) <> 1 then
    begin
      mGroups := TDirectory.GetFiles(AFolder, '*.groupproj');
      if Length(mGroups) = 1 then
      begin
        Result := mGroups[0];
      end;
    end;
  except
    // Nicht lesbare Ordner haben keine Gruppe.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

/// <summary>Ist AFolder gleich ADir oder ein Ordner darüber?</summary>
function FolderContains(const AFolder, ADir: string): Boolean;
begin
  Result := (AFolder <> '') and (TPathKeys.Same(AFolder, ADir) or TPathKeys.IsInside(ADir, AFolder));
end;

{ TCorePendingProjects }

procedure TCorePendingProjects.Add(const AProject: TCorePendingProject);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := AProject;
end;

function TCorePendingProjects.TakeNext(out AProject: TCorePendingProject): Boolean;
begin
  AProject := Default(TCorePendingProject);
  Result := Length(FItems) > 0;
  if Result then
  begin
    AProject := FItems[0];
    Delete(FItems, 0, 1);
  end;
end;

procedure TCorePendingProjects.RemoveOrigin(const AOrigin: string);
var
  mIndex: Integer;
begin
  for mIndex := High(FItems) downto 0 do
  begin
    if SameText(FItems[mIndex].Origin, AOrigin) then
    begin
      Delete(FItems, mIndex, 1);
    end;
  end;
end;

procedure TCorePendingProjects.MarkDerived(const AOrigin: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FItems) do
  begin
    if SameText(FItems[mIndex].Origin, AOrigin) then
    begin
      FItems[mIndex].Derived := True;
    end;
  end;
end;

function TCorePendingProjects.Covers(const AFileName: string): Boolean;
var
  mProject: TCorePendingProject;
  mDir: string;
begin
  Result := False;
  mDir := ExtractFileDir(AFileName.Replace('/', PathDelim));
  for mProject in FItems do
  begin
    if FolderContains(mProject.Root, mDir) then
    begin
      Exit(True);
    end;
  end;
end;

function TCorePendingProjects.Count: Integer;
begin
  Result := Length(FItems);
end;

procedure TCorePendingProjects.Clear;
begin
  FItems := nil;
end;

{ TCoreWorkspaceFolders }

constructor TCoreWorkspaceFolders.Create(const AServices: TCoreFoldersServices);
begin
  inherited Create;
  FServices := AServices;
  FScheduler := TIndexScheduler.Create;
  FPending := TCorePendingProjects.Create;
end;

destructor TCoreWorkspaceFolders.Destroy;
begin
  FreeAndNil(FPending);
  FreeAndNil(FScheduler);
  inherited Destroy;
end;

function TCoreWorkspaceFolders.ProjectsOf(const AFolder: TWorkspaceFolder): TArray<string>;
var
  mGroupFile: string;
begin
  Result := nil;
  if SameText(ExtractFileExt(AFolder.ProjectFile), '.dproj') then
  begin
    Result := TArray<string>.Create(AFolder.ProjectFile);
    Exit;
  end;
  if SameText(ExtractFileExt(AFolder.ProjectFile), '.groupproj') then
  begin
    mGroupFile := AFolder.ProjectFile;
  end
  else
  begin
    mGroupFile := GroupFileIn(AFolder.Path);
  end;
  if mGroupFile <> '' then
  begin
    Result := TCoreBootstrap.LoadGroup(mGroupFile, FServices.Factories.Encodings, FServices.Logger);
  end;
end;

procedure TCoreWorkspaceFolders.AddProject(const ARoot, AName, AProjectFile, AOrigin: string; ADeferred: Boolean);
var
  mWorkspace: TCoreWorkspace;
begin
  if (AProjectFile <> '') and FServices.Workspaces.HasProject(AProjectFile) then
  begin
    Exit;
  end;
  AddLogNames(TArray<string>.Create(AName, ExtractFileName(ExcludeTrailingPathDelimiter(ARoot)),
    ChangeFileExt(ExtractFileName(AProjectFile), '')));
  mWorkspace := NewWorkspace(ARoot, AName, AProjectFile, AOrigin, ADeferred);
  WireEvents(mWorkspace);
  mWorkspace.Configuration.SetGlobalSettings(FServices.Settings.GlobalSettings);
  mWorkspace.Configuration.SetEditorSettings(FServices.Settings.EditorSettings);
  FServices.Workspaces.Add(mWorkspace);
  FServices.UpdateWatchedFiles();
  if AProjectFile <> '' then
  begin
    FServices.Logger.Info('Arbeitsbereich für Projekt: ' + TLogMarks.Path(AProjectFile));
  end
  else
  begin
    FServices.Logger.Info('Arbeitsbereichsordner: ' + TLogMarks.Path(ARoot));
  end;
  mWorkspace.Load;
end;

function TCoreWorkspaceFolders.NewWorkspace(const ARoot, AName, AProjectFile, AOrigin: string;
  ADeferred: Boolean): TCoreWorkspace;
var
  mIdentity: TIndexProcessInfo;
begin
  Inc(FCounter);
  Result := TCoreWorkspace.Create(ARoot, AName, TCoreWorkspaceServices.Create(FServices.Documents,
    FServices.Transport, FServices.Logger, FServices.Index(), Format('atlas-index-%d', [FCounter]),
    FServices.Factories));
  Result.Setup.ProjectFile := AProjectFile;
  Result.Setup.Priority := FPriority;
  Inc(FPriority);
  Result.Setup.Scheduler := FScheduler;
  Result.Setup.Deferred := ADeferred;
  Result.Setup.IdeProjects := FServices.IdeProject();
  if Assigned(FServices.IdeTypes) then
  begin
    Result.Setup.IdeTypes := FServices.IdeTypes();
  end;
  Result.Setup.Refactorings := FServices.Refactorings();
  Result.Setup.Origin := AOrigin;
  Result.Setup.Selection := FServices.Selection();
  // Anmeldung am Index-Cache für „Prozesse am Projekt“ (#62).
  mIdentity := Default(TIndexProcessInfo);
  mIdentity.Pid := TServerPlatform.CurrentProcessId;
  mIdentity.Kind := TIndexProcessInfo.cKindLsp;
  mIdentity.Client := FServices.ClientName();
  Result.Setup.ProcessIdentity := mIdentity;
  // Ordner entstehen in der Nachrichtenschleife (initialized, didChangeWorkspaceFolders, didOpen):
  // Reload ist nur dort erlaubt.
  Result.Setup.LoopThreadId := TThread.Current.ThreadID;
end;

procedure TCoreWorkspaceFolders.WireEvents(AWorkspace: TCoreWorkspace);
begin
  // uses-unit-not-found: Was ein Projekt der Gruppe in einen Suchpfad übersetzt, gibt es beim Bau der Gruppe.
  AWorkspace.Setup.OnGroupProjects :=
    function: TArray<string>
    begin
      Result := FServices.Workspaces.GroupProjectFiles;
    end;
  // requires-Packages als Quelle zuerst bei den Projekten der Gruppe suchen (#46).
  AWorkspace.Setup.OnPackageFolders :=
    function: TArray<string>
    begin
      Result := FServices.Workspaces.PackageFolders;
    end;
  AWorkspace.Events.OnProjectLoaded := FServices.ProjectLoaded;
  AWorkspace.Events.OnIndexFinished :=
    procedure
    begin
      FServices.IndexStageDone(False);
    end;
  AWorkspace.Events.OnProjectReady :=
    procedure
    begin
      FServices.IndexStageDone(True);
    end;
  // Projekt- und Unit-Namen erscheinen im Server-Log nicht im Klartext (#647).
  AWorkspace.Events.OnNames :=
    procedure(ANames: TArray<string>)
    begin
      AddLogNames(ANames);
    end;
  AWorkspace.Events.OnIndexEvent := FServices.IndexEvent;
  // Das Zeitlimit gilt serverweit; bei mehreren Ordnern das zuletzt gelesene.
  AWorkspace.Events.OnSettingsChanged := FServices.SettingsChanged;
  // Eigenschaftsregeln mit unbekannter Klasse oder Property (#309): erst mit fertigem Index, sonst
  // fehlten die Klassen nur, weil sie noch nicht gelesen sind; der fertige Aufbau prüft dann neu.
  AWorkspace.Configuration.ExtraIssues := ConfigurationExtraIssues;
end;

procedure TCoreWorkspaceFolders.AddLogNames(const ANames: TArray<string>);
var
  mAnonymizer: ILogAnonymizer;
begin
  mAnonymizer := FServices.Anonymizer();
  if mAnonymizer <> nil then
  begin
    mAnonymizer.AddNames(ANames);
  end;
end;

procedure TCoreWorkspaceFolders.RemoveOwnedUnits(const ARemoved, ARemaining: TArray<TCoreWorkspace>);
var
  mIndex: ISymbolIndex;
  mUnit: TUnitIndex;
begin
  // Geteilte Bibliotheks-Units bleiben.
  mIndex := FServices.Index();
  for mUnit in mIndex.Units do
  begin
    if not mUnit.Library_ and OwnedByAny(ARemoved, mUnit.FileName) and not OwnedByAny(ARemaining, mUnit.FileName) then
    begin
      mIndex.RemoveFile(mUnit.FileName);
    end;
  end;
end;

function TCoreWorkspaceFolders.ConfigurationExtraIssues(const ASettings: TServerSettings): TArray<TConfigurationIssue>;
var
  mIndex: ISymbolIndex;
begin
  // Gespeicherte Abfragen mit Fehler (#1351) an der Stelle in atlas.json, unabhängig vom Index.
  Result := TQueryParser.ConfigurationIssues(TSavedQuerySettings.From(ASettings).Items);
  mIndex := FServices.Index();
  if not FServices.HasRules(ASettings) or FServices.Workspaces.ProjectIndexPending or (Length(mIndex.Units) = 0) then
  begin
    Exit;
  end;
  Result := Result + FServices.RuleIssues(ASettings, mIndex, ReadSourceBytes);
end;

function TCoreWorkspaceFolders.ReadSourceBytes(const AFileName: string; out AData: TBytes): Boolean;
var
  mText: string;
begin
  Result := FServices.ReadText(AFileName, mText);
  if Result then
  begin
    AData := TEncoding.UTF8.GetBytes(mText);
  end;
end;

procedure TCoreWorkspaceFolders.Add(const AFolder: TWorkspaceFolder);
var
  mProjects: TArray<string>;
  mIndex: Integer;
  mHasOthers: Boolean;
  mPending: TCorePendingProject;
begin
  mProjects := ProjectsOf(AFolder);
  if Length(mProjects) = 0 then
  begin
    AddProject(AFolder.Path, AFolder.Name, '', AFolder.Key, False);
    Exit;
  end;
  mHasOthers := FServices.Workspaces.AddGroupProjects(mProjects);
  for mIndex := 0 to High(mProjects) do
  begin
    mPending := Default(TCorePendingProject);
    mPending.Root := ExtractFileDir(mProjects[mIndex]);
    mPending.Name := ChangeFileExt(ExtractFileName(mProjects[mIndex]), '');
    mPending.ProjectFile := mProjects[mIndex];
    mPending.Origin := AFolder.Key;
    mPending.Deferred := mHasOthers or (mIndex > 0);
    // Das erste Projekt sofort, die übrigen je eins hinter den Anfragen des Clients.
    if (mIndex = 0) or not Assigned(FServices.RunLater) then
    begin
      AddProject(mPending.Root, mPending.Name, mPending.ProjectFile, mPending.Origin, mPending.Deferred);
    end
    else
    begin
      FPending.Add(mPending);
    end;
  end;
  ScheduleNext;
end;

procedure TCoreWorkspaceFolders.ScheduleNext;
begin
  if FLoadScheduled or (FPending.Count = 0) then
  begin
    Exit;
  end;
  FLoadScheduled := True;
  if not FServices.RunLater(LoadNext) then
  begin
    // Die Schleife ist zu Ende: Es lädt nichts mehr.
    FLoadScheduled := False;
    FServices.Logger.Warning(Format('%d Projekte der Gruppe nicht geladen, die Verbindung ist beendet', // german-ok: Diagnoseprotokoll
      [FPending.Count]));
    FPending.Clear;
  end;
end;

procedure TCoreWorkspaceFolders.LoadNext;
var
  mProject: TCorePendingProject;
begin
  FLoadScheduled := False;
  if FPending.TakeNext(mProject) then
  begin
    try
      AddProject(mProject.Root, mProject.Name, mProject.ProjectFile, mProject.Origin, mProject.Deferred);
      if mProject.Derived then
      begin
        FServices.Workspaces.MarkDerived(mProject.Origin);
      end;
    finally
      // Auch nach einem Fehler die übrigen Projekte laden.
      ScheduleNext;
    end;
  end;
end;

procedure TCoreWorkspaceFolders.Remove(const AFolder: TWorkspaceFolder);
var
  mRemoved: TArray<TCoreWorkspace>;
  mRemaining: TArray<TCoreWorkspace>;
  mWorkspace: TCoreWorkspace;
begin
  // Noch nicht geladene Projekte des Eintrags laden nicht mehr.
  FPending.RemoveOrigin(AFolder.Key);
  // Ein Eintrag (Ordner, .dproj oder .groupproj) kann mehrere Arbeitsbereiche erzeugt haben (#648).
  mRemoved := FServices.Workspaces.Extract(AFolder.Key, mRemaining);
  if Length(mRemoved) = 0 then
  begin
    Exit;
  end;
  FServices.Logger.Info(Format('Arbeitsbereich entfernt: %s (%d Projekte)', [TLogMarks.Path(AFolder.Path),
    Length(mRemoved)]));
  for mWorkspace in mRemoved do
  begin
    mWorkspace.Stop;
  end;
  RemoveOwnedUnits(mRemoved, mRemaining);
  for mWorkspace in mRemoved do
  begin
    FServices.Workspaces.FreeWhenUnused(mWorkspace);
  end;
  FServices.UpdateWatchedFiles();
  FServices.ProjectLoaded();
end;

procedure TCoreWorkspaceFolders.Derive(const AFileName: string);
var
  mKnown: Boolean;
  mFolder: string;
  mDerived: TWorkspaceFolder;
begin
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mKnown := FServices.Workspaces.WorkspaceOf(AFileName) <> nil;
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
  // Gehört die Datei zu einem Projekt, das noch lädt, kommt ihr Arbeitsbereich mit ihm.
  if mKnown or FPending.Covers(AFileName) then
  begin
    Exit;
  end;
  mFolder := TWorkspaceFolderPaths.ProjectFolderFor(AFileName, HasProjectFile);
  if mFolder <> '' then
  begin
    mDerived := TWorkspaceFolder.Create(mFolder, ExtractFileName(mFolder));
    Add(mDerived);
    FServices.Workspaces.MarkDerived(mDerived.Key);
    FPending.MarkDerived(mDerived.Key);
  end;
end;

function TCoreWorkspaceFolders.EnsureUnit(const AUnitName: string): Boolean;
var
  mWorkspace: TCoreWorkspace;
  mTargets: TArray<TCoreWorkspace>;
begin
  // Anfrage-Threads: jeder Ordner versucht es mit seinen Suchpfaden. Das Parsen läuft außerhalb der Sperre
  // (#647): Sonst warteten alle Anfragen, die nur kurz einen Arbeitsbereich suchen (Defines, Einstellungen,
  // Diagnoselog), auf das Parsen einer Unit, und Hover dauerte Minuten.
  System.TMonitor.Enter(FServices.Workspaces.Lock);
  try
    mTargets := FServices.Workspaces.Items.ToArray;
    FServices.Workspaces.Hold(mTargets);
  finally
    System.TMonitor.Exit(FServices.Workspaces.Lock);
  end;
  try
    Result := False;
    for mWorkspace in mTargets do
    begin
      // Abgebrochene Anfrage (Watchdog, $/cancelRequest): keine weitere Unit parsen.
      TJsonRpcCurrentRequest.ThrowIfCancellationRequested;
      if mWorkspace.EnsureUnit(AUnitName) then
      begin
        Exit(True);
      end;
    end;
  finally
    FServices.Workspaces.Release(mTargets);
  end;
end;

function TCoreWorkspaceFolders.EnsureUnitFunc: TEnsureUnitFunc;
begin
  Result := EnsureUnit;
end;

end.
