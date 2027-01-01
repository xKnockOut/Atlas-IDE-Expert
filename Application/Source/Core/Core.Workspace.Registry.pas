/// <summary>Register der Arbeitsbereiche des Servers: Liste, Sperre, Nutzer, Projekte der Gruppen und Wahl je
/// Datei.</summary>
/// <remarks>
/// Host-Rolle Core: Register der Arbeitsbereiche des Servers. Hält die Liste, ihre Sperre, die Nutzer
/// außerhalb der Sperre (EnsureUnit), die Projekte der Projektgruppen, die gewählten Projekte je Datei und den
/// Vorrat der Projekte für projektweite Prüfregeln (#1102). Anlegen, Laden und Verdrahten der Arbeitsbereiche
/// bleibt in der Komposition.</remarks>
unit Core.Workspace.Registry;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.Group,
  Core.Workspace,
  Core.Workspace.Visits,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Gemerktes Projekt zu einem Ursprung (Ordner oder Projektgruppe), leer ohne Wahl.</summary>
  TCoreRegistrySelectedFunc = reference to function(const AOrigin: string): string;
  /// <summary>In der IDE aktives Projekt, leer ohne.</summary>
  TCoreRegistryActiveFunc = reference to function: string;

  /// <summary>Was das Register von der Komposition braucht.</summary>
  TCoreWorkspaceRegistryServices = record
    Logger: ILogger;
    SelectedProject: TCoreRegistrySelectedFunc;
    ActiveProject: TCoreRegistryActiveFunc;
    /// <summary>Geöffnete Dokumente vor der Platte, für Hauptquelltexte und Formulare der Prüfprojekte.</summary>
    ReadText: TProjectReadText;
    /// <summary>Vorgabe-Kodierungen je Ordner, in die die Arbeitsbereiche ihre eintragen; nil = UTF-8.</summary>
    Encodings: IFolderEncodings;
  end;

  /// <summary>Arbeitsbereiche des Servers. Ändern nur im Thread der Nachrichtenschleife unter Lock, weil
  /// Anfrage-Threads lesen; Items, WorkspaceOf, Pick, IsLibrarySource, Hold und Touch nur unter Lock.</summary>
  TCoreWorkspaceRegistry = class
  private
    FServices: TCoreWorkspaceRegistryServices;
    FItems: TObjectList<TCoreWorkspace>;
    FLock: TObject;
    /// <summary>Je Arbeitsbereich die Anfragen, die ihn außerhalb der Sperre nutzen; ein entfernter wird erst
    /// freigegeben, wenn er hier fehlt.</summary>
    FUsers: TDictionary<TCoreWorkspace, Integer>;
    /// <summary>Zuletzt gewähltes Projekt je Datei, die zu mehreren Projekten gehört (#46), fürs Log.</summary>
    FChoices: TDictionary<string, string>;
    /// <summary>Projekte aller gemeldeten Projektgruppen, schon bevor ihre Arbeitsbereiche geladen sind.</summary>
    FGroupProjectFiles: TArray<string>;
    /// <summary>Gültig, solange FRuleProjectsStamp = FStamp; FStamp steigt mit jedem geladenen Projekt und
    /// jedem hinzugefügten oder entfernten Arbeitsbereich.</summary>
    FRuleProjects: TArray<TGroupProject>;
    FRuleProjectsStamp: Integer;
    FStamp: Integer;
    /// <summary>Arbeitsbereich des Ordners, unter dem AFileName liegt; nil ohne.</summary>
    function FolderWorkspace(const AFileName: string): TCoreWorkspace;
    /// <summary>Arbeitsbereich für AFileName unter ACandidates; Wechsel kommen ins Log.</summary>
    function ChooseProject(const AFileName: string; const ACandidates: TArray<TCoreWorkspace>): TCoreWorkspace;
    /// <summary>Bevorzugtes Projekt unter ACandidates mit Grund in AReason.</summary>
    function PreferredProject(const ACandidates: TArray<TCoreWorkspace>; out AReason: string): TCoreWorkspace;
    /// <summary>Schreibt einen Wechsel der Wahl für AFileName ins Log.</summary>
    procedure LogChoice(const AFileName: string; ACount: Integer; AChosen: TCoreWorkspace; const AReason: string);
    /// <summary>Projekte aller Arbeitsbereiche für die Prüfregeln mit Stand AStamp und Hauptquelltexten.</summary>
    function CollectRuleProjects(out AStamp: Integer; out AMainSources: TArray<string>): TArray<TGroupProject>;
    /// <summary>Gemerkte Projekte für die Prüfregeln; False, wenn sie veraltet sind.</summary>
    function CachedRuleProjects(out AProjects: TArray<TGroupProject>): Boolean;
    /// <summary>Merkt AProjects zum Stand AStamp, wenn inzwischen kein anderes Projekt geladen wurde.</summary>
    procedure StoreRuleProjects(const AProjects: TArray<TGroupProject>; AStamp: Integer);
  public
    /// <summary>Register mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreWorkspaceRegistryServices);
    destructor Destroy; override;
    /// <summary>Gibt die Arbeitsbereiche frei; Sperre und Nutzer bleiben bis Destroy, weil deren Index-Threads
    /// beim Beenden noch melden.</summary>
    procedure FreeWorkspaces;
    /// <summary>Neuer Stand: Projekte für projektweite Prüfregeln neu bestimmen. Nur unter Lock.</summary>
    procedure Touch;
    /// <summary>Nimmt einen Arbeitsbereich auf (unter der Sperre).</summary>
    procedure Add(AWorkspace: TCoreWorkspace);
    /// <summary>Merkt die Projekte einer Gruppe; True, wenn schon Arbeitsbereiche bestehen.</summary>
    function AddGroupProjects(const AProjects: TArray<string>): Boolean;
    /// <summary>True, wenn es einen Arbeitsbereich für AProjectFile gibt.</summary>
    function HasProject(const AProjectFile: string): Boolean;
    /// <summary>Kennzeichnet die Arbeitsbereiche des Eintrags AOrigin als abgeleitet (TCoreWorkspaceSetup.Derived).
    /// </summary>
    procedure MarkDerived(const AOrigin: string);
    /// <summary>Projekte der Gruppen und aller Arbeitsbereiche (uses-unit-not-found).</summary>
    function GroupProjectFiles: TArray<string>;
    /// <summary>Ordner aller Projekte, für requires-Packages als Quelle (#46).</summary>
    function PackageFolders: TArray<string>;
    /// <summary>Nimmt alle Arbeitsbereiche des Ursprungs heraus, ohne sie freizugeben.</summary>
    function Extract(const AOrigin: string; out ARemaining: TArray<TCoreWorkspace>): TArray<TCoreWorkspace>;
    /// <summary>Gibt einen herausgenommenen Arbeitsbereich frei, sobald keine Anfrage ihn mehr nutzt.</summary>
    procedure FreeWhenUnused(AWorkspace: TCoreWorkspace);
    /// <summary>Arbeitsbereich, zu dem die Datei gehört, oder nil.</summary>
    function WorkspaceOf(const AFileName: string): TCoreWorkspace;
    /// <summary>Arbeitsbereich zur Datei, ohne passenden der einzige.</summary>
    function Pick(const AFileName: string): TCoreWorkspace;
    /// <summary>Arbeitsbereich, der ohne Datei gilt: das ausgewählte Projekt, sonst das in der IDE aktive, sonst das
    /// erste; nil ohne. Nur unter Lock.</summary>
    function Preferred: TCoreWorkspace;
    /// <summary>True, wenn AWorkspace das gewählte Projekt seiner Herkunft ist.</summary>
    function IsSelected(AWorkspace: TCoreWorkspace): Boolean;
    /// <summary>Datei liegt in keinem Projekt, aber in der Bibliothek (diagnostics.librarySources).</summary>
    function IsLibrarySource(const AFileName: string): Boolean;
    /// <summary>Meldet Nutzer außerhalb der Sperre an; Release meldet sie (unter der Sperre) ab.</summary>
    procedure Hold(const AWorkspaces: TArray<TCoreWorkspace>);
    /// <summary>Gibt die Nutzung der Arbeitsbereiche AWorkspaces außerhalb der Sperre frei.</summary>
    procedure Release(const AWorkspaces: TArray<TCoreWorkspace>);
    /// <summary>Höchster Ladefortschritt aller Indexe, -1 ohne Aufbau.</summary>
    function IndexLoading: Integer;
    /// <summary>Ein Projekt wird noch indiziert.</summary>
    function ProjectIndexPending: Boolean;
    /// <summary>Ein Projekt wird noch indiziert, auch während Suchpfade und Bibliothek: So lange prüfen die Regeln ohne
    /// Index (RuleProjectsComplete). False nach einem fehlgeschlagenen Aufbau, damit niemand endlos wartet.</summary>
    function IndexPending: Boolean;
    /// <summary>Projekte aller Arbeitsbereiche für projektweite Prüfregeln (#1102).</summary>
    function RuleProjects: TArray<TGroupProject>;
    /// <summary>True, wenn alle Projekte für die Prüfregeln geladen sind; sonst Grund in AReason.</summary>
    function RuleProjectsComplete(out AReason: string): Boolean;
    /// <summary>Ruft AVisit mit allen Arbeitsbereichen unter der Sperre auf.</summary>
    procedure Visit(const AVisit: TCoreWorkspacesProc);
    /// <summary>Wie Visit für längere Arbeit: AVisit läuft außerhalb der Sperre, und bis es fertig ist, gibt
    /// FreeWhenUnused keinen der Arbeitsbereiche frei. AVisit darf nicht auf die Nachrichtenschleife warten.</summary>
    procedure VisitHeld(const AVisit: TCoreWorkspacesProc);
    /// <summary>Kopie des Projekts, zu dem AFileName gehört (WorkspaceOf); False ohne. Aus jedem Thread.</summary>
    function ProjectOf(const AFileName: string; out AProject: TProjectInfo): Boolean;
    /// <summary>Wie ProjectOf, ohne passenden Arbeitsbereich aus dem einzigen (Pick). Aus jedem Thread.</summary>
    function PickProject(const AFileName: string; out AProject: TProjectInfo): Boolean;
    /// <summary>Kopie der Einstellungen des Arbeitsbereichs, zu dem AFileName gehört; False ohne. Aus jedem Thread.
    /// </summary>
    function SettingsOf(const AFileName: string; out ASettings: TServerSettings): Boolean;
    /// <summary>Kurztext zu den Einstellungen (Benutzer, Editor, atlas.json) aller Arbeitsbereiche; ändert sich mit
    /// jeder Einstellung und jedem Arbeitsbereich.</summary>
    function SettingsKey: string;
    /// <summary>Sperre der Liste.</summary>
    property Lock: TObject read FLock;
    /// <summary>Arbeitsbereiche (gehören dem Register).</summary>
    property Items: TObjectList<TCoreWorkspace> read FItems;
    /// <summary>Vorgabe-Kodierungen für Dateien der Arbeitsbereiche; nil = UTF-8.</summary>
    property Encodings: IFolderEncodings read FServices.Encodings;
  end;

implementation

uses
  Atlas.Common.Projects.GroupProjects,
  System.SysUtils,
  System.Math,
  Framework.WorkspaceFolders,
  Core.LibrarySources,
  Atlas.Text.LogMarks,
  Atlas.Text.PathKeys,
  Core.Bootstrap;

const
  cWaitForever = Cardinal($FFFFFFFF);

{ TCoreWorkspaceRegistry }

constructor TCoreWorkspaceRegistry.Create(const AServices: TCoreWorkspaceRegistryServices);
begin
  inherited Create;
  FServices := AServices;
  FItems := TObjectList<TCoreWorkspace>.Create(True);
  FLock := TObject.Create;
  FUsers := TDictionary<TCoreWorkspace, Integer>.Create;
  FChoices := TDictionary<string, string>.Create;
  FRuleProjectsStamp := -1;
end;

destructor TCoreWorkspaceRegistry.Destroy;
begin
  FreeWorkspaces;
  FChoices.Free;
  FUsers.Free;
  FLock.Free;
  inherited Destroy;
end;

function TCoreWorkspaceRegistry.FolderWorkspace(const AFileName: string): TCoreWorkspace;
var
  mFolders: TArray<TWorkspaceFolder>;
  mWorkspace: TCoreWorkspace;
  mIndex: Integer;
begin
  mFolders := nil;
  for mWorkspace in FItems do
  begin
    mFolders := mFolders + [TWorkspaceFolder.Create(mWorkspace.Root, mWorkspace.Name)];
  end;
  mIndex := TWorkspaceFolderPaths.FolderOf(mFolders, AFileName);
  Result := nil;
  if mIndex >= 0 then
  begin
    Result := FItems[mIndex];
  end;
end;

function TCoreWorkspaceRegistry.ChooseProject(const AFileName: string;
  const ACandidates: TArray<TCoreWorkspace>): TCoreWorkspace;
var
  mReason: string;
begin
  Result := PreferredProject(ACandidates, mReason);
  LogChoice(AFileName, Length(ACandidates), Result, mReason);
end;

function TCoreWorkspaceRegistry.PreferredProject(const ACandidates: TArray<TCoreWorkspace>;
  out AReason: string): TCoreWorkspace;
var
  mWorkspace: TCoreWorkspace;
  mActive: string;
begin
  for mWorkspace in ACandidates do
  begin
    if IsSelected(mWorkspace) then
    begin
      AReason := 'ausgewählt';
      Exit(mWorkspace);
    end;
  end;
  mActive := FServices.ActiveProject();
  if mActive <> '' then
  begin
    for mWorkspace in ACandidates do
    begin
      if TPathKeys.Same(mWorkspace.State.ProjectFileName, mActive) then
      begin
        AReason := 'aktiv in der IDE';
        Exit(mWorkspace);
      end;
    end;
  end;
  AReason := 'erstes der Gruppe';
  Result := ACandidates[0];
end;

procedure TCoreWorkspaceRegistry.LogChoice(const AFileName: string; ACount: Integer; AChosen: TCoreWorkspace;
  const AReason: string);
var
  mKnown: string;
begin
  // Nur Wechsel ins Log, nicht jede Anfrage.
  if not FChoices.TryGetValue(TPathKeys.KeyOf(AFileName), mKnown) or not SameText(mKnown, AChosen.Name) then
  begin
    FChoices.AddOrSetValue(TPathKeys.KeyOf(AFileName), AChosen.Name);
    FServices.Logger.Info(Format('%s gehört zu %d Projekten; es gilt %s (%s)',
      [TLogMarks.Path(ExtractFileName(AFileName)), ACount,
      TLogMarks.Name(AChosen.Name), TLogMarks.Text(AReason)]));
  end;
end;

function TCoreWorkspaceRegistry.CollectRuleProjects(out AStamp: Integer;
  out AMainSources: TArray<string>): TArray<TGroupProject>;
var
  mWorkspace: TCoreWorkspace;
  mProject: TGroupProject;
  mMainSource: string;
begin
  Result := nil;
  AMainSources := nil;
  System.TMonitor.Enter(FLock);
  try
    AStamp := FStamp;
    for mWorkspace in FItems do
    begin
      if mWorkspace.State.RuleProject(mProject, mMainSource) then
      begin
        Result := Result + [mProject];
        AMainSources := AMainSources + [mMainSource];
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.CachedRuleProjects(out AProjects: TArray<TGroupProject>): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FRuleProjectsStamp = FStamp;
    AProjects := FRuleProjects;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreWorkspaceRegistry.StoreRuleProjects(const AProjects: TArray<TGroupProject>; AStamp: Integer);
begin
  System.TMonitor.Enter(FLock);
  try
    // Inzwischen ein anderes Projekt geladen: Das Ergebnis gilt für diese Prüfung, aber nicht als Vorrat.
    if AStamp = FStamp then
    begin
      FRuleProjects := AProjects;
      FRuleProjectsStamp := AStamp;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreWorkspaceRegistry.FreeWorkspaces;
begin
  // Nicht FreeAndNil: Index-Threads der Arbeitsbereiche melden beim Beenden und lesen dabei die Liste.
  FItems.Free;
  FItems := nil;
end;

procedure TCoreWorkspaceRegistry.Touch;
begin
  Inc(FStamp);
end;

/// <summary>Arbeitsbereich mit der Projektdatei AFileName oder nil.</summary>
function ProjectFileWorkspace(const AItems: TObjectList<TCoreWorkspace>; const AFileName: string): TCoreWorkspace;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := nil;
  for mWorkspace in AItems do
  begin
    if TPathKeys.Same(mWorkspace.State.ProjectFileName, AFileName) then
    begin
      Exit(mWorkspace);
    end;
  end;
end;

procedure TCoreWorkspaceRegistry.Add(AWorkspace: TCoreWorkspace);
begin
  System.TMonitor.Enter(FLock);
  try
    FItems.Add(AWorkspace);
    Touch;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.AddGroupProjects(const AProjects: TArray<string>): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FItems.Count > 0;
    FGroupProjectFiles := FGroupProjectFiles + AProjects;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.HasProject(const AProjectFile: string): Boolean;
var
  mExisting: TCoreWorkspace;
begin
  Result := False;
  System.TMonitor.Enter(FLock);
  try
    for mExisting in FItems do
    begin
      if TPathKeys.Same(mExisting.Setup.ProjectFile, AProjectFile) then
      begin
        Exit(True);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreWorkspaceRegistry.MarkDerived(const AOrigin: string);
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FLock);
  try
    for mWorkspace in FItems do
    begin
      if SameText(mWorkspace.Setup.Origin, AOrigin) then
      begin
        mWorkspace.Setup.Derived := True;
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.GroupProjectFiles: TArray<string>;
var
  mOther: TCoreWorkspace;
begin
  System.TMonitor.Enter(FLock);
  try
    // Auch Projekte, deren Arbeitsbereich erst nach diesem entsteht: Die Unit-Suche wird beim Laden gebaut.
    Result := FGroupProjectFiles;
    for mOther in FItems do
    begin
      if mOther.Setup.ProjectFile <> '' then
      begin
        Result := Result + [mOther.Setup.ProjectFile];
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.PackageFolders: TArray<string>;
begin
  // Auch die Projekte der Gruppe ohne eigenen Arbeitsbereich (index.projectGroup aus): Ein Modul findet die Quelle
  // seines Basis-Packages aus requires sonst nur als .dcp, und dessen Units fehlen im Index (#2309).
  Result := TCoreBootstrap.ProjectFolders(GroupProjectFiles);
end;

function TCoreWorkspaceRegistry.Extract(const AOrigin: string;
  out ARemaining: TArray<TCoreWorkspace>): TArray<TCoreWorkspace>;
var
  mIndex: Integer;
begin
  Result := nil;
  System.TMonitor.Enter(FLock);
  try
    for mIndex := FItems.Count - 1 downto 0 do
    begin
      if SameText(FItems[mIndex].Setup.Origin, AOrigin) then
      begin
        Result := Result + [FItems.Extract(FItems[mIndex])];
      end;
    end;
    ARemaining := FItems.ToArray;
    Touch;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreWorkspaceRegistry.FreeWhenUnused(AWorkspace: TCoreWorkspace);
begin
  // Erst freigeben, wenn keine Anfrage ihn mehr außerhalb der Sperre nutzt (EnsureUnit). Neue Anfragen
  // sehen ihn nicht mehr, das Warten endet also.
  System.TMonitor.Enter(FLock);
  try
    while FUsers.ContainsKey(AWorkspace) do
    begin
      System.TMonitor.Wait(FLock, cWaitForever);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  AWorkspace.Free;
end;

function TCoreWorkspaceRegistry.WorkspaceOf(const AFileName: string): TCoreWorkspace;
var
  mWorkspace: TCoreWorkspace;
  mCandidates: TArray<TCoreWorkspace>;
begin
  // Die .dproj gehört zu ihrem eigenen Projekt (#46), auch wenn mehrere im selben Ordner liegen.
  if SameText(ExtractFileExt(AFileName), '.dproj') then
  begin
    Result := ProjectFileWorkspace(FItems, AFileName);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
  // Zuerst das Projekt, das die Datei enthält (#648); mehrere Projekte können im selben Ordner liegen,
  // und eine Unit kann in mehreren Projekten der Gruppe stehen (#46).
  mCandidates := nil;
  for mWorkspace in FItems do
  begin
    if mWorkspace.State.ContainsFile(AFileName) then
    begin
      mCandidates := mCandidates + [mWorkspace];
    end;
  end;
  case Length(mCandidates) of
    0:
      Result := FolderWorkspace(AFileName);
    1:
      Result := mCandidates[0];
  else
    Result := ChooseProject(AFileName, mCandidates);
  end;
end;

function TCoreWorkspaceRegistry.Pick(const AFileName: string): TCoreWorkspace;
begin
  Result := TCoreWorkspaces.Choose(WorkspaceOf(AFileName), FItems);
end;

function TCoreWorkspaceRegistry.Preferred: TCoreWorkspace;
var
  mReason: string;
begin
  Result := nil;
  if FItems.Count > 0 then
  begin
    Result := PreferredProject(FItems.ToArray, mReason);
  end;
end;

function TCoreWorkspaceRegistry.IsSelected(AWorkspace: TCoreWorkspace): Boolean;
var
  mSelected: string;
begin
  mSelected := FServices.SelectedProject(AWorkspace.Setup.Origin);
  Result := (mSelected <> '') and TPathKeys.Same(mSelected, AWorkspace.State.ProjectFileName);
end;

function TCoreWorkspaceRegistry.IsLibrarySource(const AFileName: string): Boolean;
var
  mWorkspace: TCoreWorkspace;
  mRoots, mProjectRoots: TArray<string>;
begin
  mRoots := nil;
  mProjectRoots := nil;
  for mWorkspace in FItems do
  begin
    if mWorkspace.State.ContainsFile(AFileName) then
    begin
      Exit(False);
    end;
    mProjectRoots := mProjectRoots + [mWorkspace.Root];
    if mWorkspace.State.BdsRoot <> '' then
    begin
      mRoots := mRoots + [mWorkspace.State.BdsRoot];
    end;
    mRoots := mRoots + mWorkspace.State.Install.LibraryPaths;
  end;
  Result := TLibrarySources.Create(mRoots, mProjectRoots).IsLibraryFile(AFileName);
end;

procedure TCoreWorkspaceRegistry.Hold(const AWorkspaces: TArray<TCoreWorkspace>);
var
  mWorkspace: TCoreWorkspace;
  mUsers: Integer;
begin
  for mWorkspace in AWorkspaces do
  begin
    if FUsers.TryGetValue(mWorkspace, mUsers) then
    begin
      FUsers[mWorkspace] := mUsers + 1;
    end
    else
    begin
      FUsers.Add(mWorkspace, 1);
    end;
  end;
end;

procedure TCoreWorkspaceRegistry.Release(const AWorkspaces: TArray<TCoreWorkspace>);
var
  mWorkspace: TCoreWorkspace;
  mUsers: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    for mWorkspace in AWorkspaces do
    begin
      mUsers := FUsers[mWorkspace] - 1;
      if mUsers = 0 then
      begin
        FUsers.Remove(mWorkspace);
      end
      else
      begin
        FUsers[mWorkspace] := mUsers;
      end;
    end;
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.IndexLoading: Integer;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := -1;
  System.TMonitor.Enter(FLock);
  try
    for mWorkspace in FItems do
    begin
      Result := Max(Result, mWorkspace.IndexLoading);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.ProjectIndexPending: Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := False;
  System.TMonitor.Enter(FLock);
  try
    for mWorkspace in FItems do
    begin
      if mWorkspace.State.ProjectPending then
      begin
        Exit(True);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.IndexPending: Boolean;
begin
  Result := ProjectIndexPending or (IndexLoading >= 0);
end;

function TCoreWorkspaceRegistry.RuleProjects: TArray<TGroupProject>;
var
  mStamp, mIndex: Integer;
  mMainSources: TArray<string>;
begin
  if CachedRuleProjects(Result) then
  begin
    Exit;
  end;
  Result := CollectRuleProjects(mStamp, mMainSources);
  // Hauptquelltexte und Formulardateien außerhalb der Sperre lesen (dieselbe Regel wie find_unused_code, #64).
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := TGroupProjects.ProjectOf(Result[mIndex].FileName, mMainSources[mIndex],
      Result[mIndex].Sources, FServices.ReadText);
  end;
  StoreRuleProjects(Result, mStamp);
end;

function TCoreWorkspaceRegistry.RuleProjectsComplete(out AReason: string): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  AReason := '';
  System.TMonitor.Enter(FLock);
  try
    for mWorkspace in FItems do
    begin
      if not mWorkspace.RuleReady(AReason) then
      begin
        Exit(False);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  Result := True;
end;

procedure TCoreWorkspaceRegistry.Visit(const AVisit: TCoreWorkspacesProc);
begin
  System.TMonitor.Enter(FLock);
  try
    AVisit(FItems.ToArray);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreWorkspaceRegistry.VisitHeld(const AVisit: TCoreWorkspacesProc);
var
  mWorkspaces: TArray<TCoreWorkspace>;
begin
  System.TMonitor.Enter(FLock);
  try
    mWorkspaces := FItems.ToArray;
    Hold(mWorkspaces);
  finally
    System.TMonitor.Exit(FLock);
  end;
  try
    AVisit(mWorkspaces);
  finally
    Release(mWorkspaces);
  end;
end;

function TCoreWorkspaceRegistry.ProjectOf(const AFileName: string; out AProject: TProjectInfo): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  AProject := Default(TProjectInfo);
  System.TMonitor.Enter(FLock);
  try
    mWorkspace := WorkspaceOf(AFileName);
    Result := (mWorkspace <> nil) and mWorkspace.State.Project(AProject);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.PickProject(const AFileName: string; out AProject: TProjectInfo): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  AProject := Default(TProjectInfo);
  System.TMonitor.Enter(FLock);
  try
    mWorkspace := Pick(AFileName);
    Result := (mWorkspace <> nil) and mWorkspace.State.Project(AProject);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.SettingsOf(const AFileName: string; out ASettings: TServerSettings): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FLock);
  try
    mWorkspace := WorkspaceOf(AFileName);
    Result := mWorkspace <> nil;
    if Result then
    begin
      ASettings := mWorkspace.Configuration.Settings;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreWorkspaceRegistry.SettingsKey: string;
var
  mKeys: TArray<string>;
begin
  mKeys := nil;
  Visit(
    procedure(const AItems: TArray<TCoreWorkspace>)
    var
      mIndex: Integer;
    begin
      SetLength(mKeys, Length(AItems));
      for mIndex := 0 to High(AItems) do
      begin
        mKeys[mIndex] := AItems[mIndex].Root + '|' + AItems[mIndex].State.ProjectFileName + '|' +
          AItems[mIndex].Configuration.SettingsKey;
      end;
    end);
  Result := string.Join(#10, mKeys);
end;

end.
