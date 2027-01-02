/// <summary>Ein Ordner des Arbeitsbereichs mit eigener atlas.json, eigenem Projekt und eigenem Indexaufbau.</summary>
/// <remarks>
/// Host-Rolle Core: ein Ordner des Arbeitsbereichs mit eigener
/// atlas.json, eigenem Projekt und eigenem Indexaufbau. Alle Ordner
/// schreiben in denselben Symbolindex, damit Navigation und Suche über
/// Ordnergrenzen funktionieren.
/// Projektgruppe (#648): Je Projekt der Gruppe ein Arbeitsbereich mit fest
/// vorgegebener Projektdatei (Setup.ProjectFile); mehrere können denselben Ordner
/// haben. Der gemeinsame Scheduler ordnet ihre Aufbauten.
/// Die Teile stehen in eigenen Units: Vorgaben und Ereignisse (Setup), Stand des
/// geladenen Projekts (State), Projektwahl (Build), Index-Cache (Cache), Laden
/// (Loader), Indexauftrag (Requests), Aufbau (Indexing), Aufträge (Jobs), Projekte für
/// die Regeln (RuleProjects), Packages, Listings, Encodings und IndexGaps.</remarks>
unit Core.Workspace;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Workspace,
  Atlas.Common.ServerStatus.Report,
  Atlas.Common.Index.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Core.Compiler,
  Core.Workspace.Setup,
  Core.Workspace.State,
  Core.Workspace.Build,
  Core.Workspace.Cache,
  Core.Workspace.Indexing,
  Core.Workspace.Jobs,
  Atlas.Common.Checks.Contract;

type
  TCoreWorkspace = class
  private
    FRoot: string;
    FName: string;
    FLogger: ILogger;
    FConfiguration: TWorkspaceConfiguration;
    FSetup: TCoreWorkspaceSetup;
    FEvents: TCoreWorkspaceEvents;
    FState: TCoreProjectState;
    FBuild: TCoreBuildChoice;
    FCache: TCoreWorkspaceCache;
    FIndexing: TCoreWorkspaceIndexing;
    FBaseline: TCoreBaselineFile;
    /// <summary>Übernimmt geänderte Einstellungen und schreibt sie ins Protokoll.</summary>
    procedure SettingsChanged(const ASettings: TServerSettings);
    /// <summary>Lädt das Projekt mit den Einstellungen ASettings und startet den Indexaufbau.</summary>
    procedure StartIndex(const ASettings: TServerSettings);
    /// <summary>Token und laufender Aufbau für den Status (#2142).</summary>
    procedure AddIndexing(var AStatus: TWorkspaceStatus);
  public
    /// <summary>Arbeitsbereich unter ARoot mit Namen AName und den Diensten AServices.</summary>
    constructor Create(const ARoot, AName: string; const AServices: TCoreWorkspaceServices);
    destructor Destroy; override;
    /// <summary>Liest atlas.json des Ordners und startet den Indexaufbau.</summary>
    procedure Load; overload;
    /// <summary>Wie Load, mit der globalen settings.json AGlobalSettings; der Index startet nur einmal.</summary>
    procedure Load(const AGlobalSettings: string); overload;
    /// <summary>Lädt das Projekt neu, auch wenn sich die Einstellungen nicht geändert haben.</summary>
    procedure Reload;
    /// <summary>Baut den Index ohne Cache neu auf (Befehl „Index neu aufbauen“, #49).</summary>
    procedure Rebuild;
    /// <summary>Hält den Indexaufbau an.</summary>
    procedure Stop;
    /// <summary>Hält den Aufbau an und gibt die Sperre des eigenen Caches frei, damit „Index löschen“ (#492)
    /// ihn entfernen kann; Rebuild sperrt ihn wieder.</summary>
    procedure ReleaseCache;
    /// <summary>Lädt die Unit AUnitName in den Index, wenn sie fehlt; True, wenn sie danach da ist.</summary>
    function EnsureUnit(const AUnitName: string): Boolean;
    /// <summary>Übernimmt Dateiänderungen in den Index; Zahl der übernommenen. Nur Units dieses Projekts und solche,
    /// die keinem gehören: Änderungen deshalb an alle Arbeitsbereiche der Gruppe geben.</summary>
    function ApplyChanges(const AChanges: TArray<TFileChange>): Integer;
    /// <summary>Übernimmt den Text AText von AFileName in den Index; True bei Änderung. Zuständig ist wie bei
    /// ApplyChanges das Projekt der Unit.</summary>
    function ApplyText(const AFileName, AText: string): Boolean;
    /// <summary>atlas-baseline.json des Ordners (#97), neu gelesen, sobald sich die Datei ändert; nil ohne oder
    /// bei ungültiger Datei. Threadsicher.</summary>
    function Baseline: IRuleBaseline;
    /// <summary>Compilerlauf für das Projekt (#40, #261): Aufruf von dcc32/dcc64, Projekt, Plattform,
    /// Installation und compiler-Einstellungen. Ob dcc da und nutzbar ist, prüft der Aufrufer
    /// (TCoreCompilerEditions). False mit Grund in AError ohne Projekt, Installation oder unterstützte
    /// Plattform. Threadsicher.</summary>
    function CompileJob(out AJob: TCoreCompileJob; out AError: string): Boolean;
    /// <summary>Wechselt Konfiguration und/oder Plattform ('' = unverändert) und lädt das Projekt neu (#46);
    /// mit AHasDefines ersetzen ADefines die Symbole (DCC_Define) der .dproj, etwa ungespeicherte Projektoptionen
    /// der IDE (#615). False mit Grund in AError ohne Projekt oder bei unbekannten Werten. Threadsicher.</summary>
    function SelectBuild(const AConfig, APlatform: string; const ADefines: TArray<string>; AHasDefines: Boolean;
      out AError: string): Boolean;
    /// <summary>Fortschritt des laufenden Indexaufbaus in Prozent; -1, wenn keiner läuft (#647).</summary>
    function IndexLoading: Integer;
    /// <summary>Symbolindex, in dem auch dieser Arbeitsbereich steht (der gemeinsame der Gruppe, #2624).</summary>
    function Index: ISymbolIndex;
    /// <summary>Letzter Indexlauf für den Status-Befehl (#28). Threadsicher.</summary>
    function IndexStatus: TWorkspaceStatus;
    /// <summary>Projekt aus der Gruppe, das mit index.projectGroup = false noch wartet: jetzt indizieren.</summary>
    procedure Activate;
    /// <summary>Dienste des Projekts für die Prüfregeln (#1112), siehe TCoreRuleProjects.ServicesOf. Threadsicher.
    /// </summary>
    function CheckServices: TCheckServices;
    /// <summary>Projekt geladen und Index fertig (#1102, #1112)? Sonst der Grund in AReason. Ein Arbeitsbereich,
    /// dessen Projekt noch lädt, kann Verwendungen enthalten, die keiner kennt. Ein Arbeitsbereich ohne Projekt ist
    /// bereit, sobald der Aufbau das festgestellt hat (#1220). Threadsicher.</summary>
    function RuleReady(out AReason: string): Boolean;
    /// <summary>Ordner des Arbeitsbereichs.</summary>
    property Root: string read FRoot;
    /// <summary>Name für Protokoll und Meldungen.</summary>
    property Name: string read FName;
    /// <summary>Konfiguration aus atlas.json.</summary>
    property Configuration: TWorkspaceConfiguration read FConfiguration;
    /// <summary>Vorgaben, vor Load zu setzen (Projektgruppe, Cache-Ordner, IDE-Projekte, Projektwahl …).</summary>
    property Setup: TCoreWorkspaceSetup read FSetup;
    /// <summary>Ereignisse des Arbeitsbereichs.</summary>
    property Events: TCoreWorkspaceEvents read FEvents;
    /// <summary>Stand des geladenen Projekts: Projekt, Symbole, Namespaces, Dateien, Unit-Suche. Threadsicher.
    /// </summary>
    property State: TCoreProjectState read FState;
    /// <summary>Eigener Index-Cache und die daran angemeldeten Prozesse (#62).</summary>
    property Cache: TCoreWorkspaceCache read FCache;
  end;

  TCoreWorkspaces = class
  public
    /// <summary>Arbeitsbereich zu einer Datei: AFound, sonst bei genau einem Arbeitsbereich dieser,
    /// sonst nil. Eine Regel für alle Einstellungs- und Pfadabfragen des Servers.</summary>
    class function Choose(AFound: TCoreWorkspace; const AAll: TList<TCoreWorkspace>): TCoreWorkspace; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Index.Scheduler,
  Core.Bootstrap,
  Core.Workspace.Loader,
  Core.Workspace.RuleProjects,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Compiler.Settings,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TWorkspaceText = (NotLoadedFor, Loading, Indexing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TWorkspaceText] of TAtlasText = (
    (De: 'Für %s ist kein Projekt geladen.'; En: 'No project is loaded for %s.'),
    (De: 'Projekte werden geladen'; En: 'Projects are being loaded'),
    (De: 'Index wird aufgebaut'; En: 'Index is being built'));

/// <summary>Teile für den Indexaufbau eines Arbeitsbereichs.</summary>
function IndexingParts(const ARoot, AName: string; const AServices: TCoreWorkspaceServices;
  ASetup: TCoreWorkspaceSetup; AEvents: TCoreWorkspaceEvents; AState: TCoreProjectState): TCoreIndexingParts;
begin
  Result.Name := AName;
  Result.Root := ARoot;
  Result.Logger := AServices.Logger;
  Result.Transport := AServices.Transport;
  Result.Index := AServices.Index;
  Result.ProgressToken := AServices.ProgressToken;
  Result.Setup := ASetup;
  Result.Events := AEvents;
  Result.State := AState;
  Result.Cache := nil;
end;

{ TCoreWorkspace }

constructor TCoreWorkspace.Create(const ARoot, AName: string; const AServices: TCoreWorkspaceServices);
var
  mParts: TCoreIndexingParts;
  mEncodings: IFileEncodings;
begin
  inherited Create;
  FRoot := ARoot;
  FName := AName;
  FLogger := AServices.Logger;
  FSetup := TCoreWorkspaceSetup.Create;
  FSetup.Factories := AServices.Factories;
  FEvents := TCoreWorkspaceEvents.Create;
  FState := TCoreProjectState.Create(FSetup);
  FBuild := TCoreBuildChoice.Create(AName, AServices.Logger, FSetup);
  FCache := TCoreWorkspaceCache.Create(AName, AServices.Logger, FSetup, FEvents);
  FBaseline := TCoreBaselineFile.Create(ARoot, AName, AServices.Logger);
  mParts := IndexingParts(ARoot, AName, AServices, FSetup, FEvents, FState);
  mParts.Cache := FCache;
  FIndexing := TCoreWorkspaceIndexing.Create(mParts);
  mEncodings := AServices.Factories.Encodings;
  FConfiguration := TWorkspaceConfiguration.Create(AServices.Store, AServices.Factories.PublisherFor(AServices.Transport),
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, mEncodings, AText);
    end);
  FConfiguration.OnChanged :=
    procedure(const ASettings: TServerSettings)
    begin
      SettingsChanged(ASettings);
    end;
end;

destructor TCoreWorkspace.Destroy;
begin
  if (FRoot <> '') and (FSetup.Factories.Encodings <> nil) then
  begin
    FSetup.Factories.Encodings.RemoveFolder(FRoot);
  end;
  // Zuerst der Aufbau: Seine Rückrufe erreichen Zustand, Cache und Ereignisse.
  FIndexing.Free;
  FCache.Free;
  FConfiguration.Free;
  FBaseline.Free;
  FBuild.Free;
  FState.Free;
  FEvents.Free;
  FSetup.Free;
  FLogger := nil;
  inherited;
end;

procedure TCoreWorkspace.SettingsChanged(const ASettings: TServerSettings);
begin
  FLogger.Info(Format('Einstellungen für %s: Delphi %s, Projekt %s, %d Regeleinstellungen, %d Ausschlüsse',
    [TLogMarks.Name(FName), ASettings.DelphiVersion, TLogMarks.Path(ASettings.Project), Length(ASettings.Rules),
      Length(ASettings.Exclude)]));
  // Vorgabe-Kodierung (#121) gilt für alle Lese- und Schreibpfade unter diesem Ordner.
  if (FRoot <> '') and (FSetup.Factories.Encodings <> nil) then
  begin
    FSetup.Factories.Encodings.SetFolder(FRoot, ASettings.DefaultEncoding);
  end;
  // Der Index ist gemeinsam; bei mehreren Ordnern gilt das zuletzt gelesene Budget.
  if FSetup.UnlimitedIndex then
  begin
    // Nicht 0: Ohne jede Grenze läse der Aufbau Bibliotheken neu, die kompakt im Cache liegen.
    FIndexing.Index.SetBudget(High(Int64));
  end
  else
  begin
    FIndexing.Index.SetBudget(Int64(ASettings.MemoryBudgetMb) * 1024 * 1024);
  end;
  FEvents.SettingsChanged(ASettings);
  StartIndex(ASettings);
end;

procedure TCoreWorkspace.StartIndex(const ASettings: TServerSettings);
var
  mLoader: TCoreProjectLoader;
  mProjectFile: string;
  mLoaded: TCoreLoadedProject;
  mLoadedOk: Boolean;
  mCurrent: TProjectInfo;
begin
  // Mit index.projectGroup = false nur das Projekt der geöffneten Datei (#648).
  if FSetup.Deferred and not FSetup.Activated and not ASettings.IndexProjectGroup then
  begin
    FLogger.Info(Format('%s: index.projectGroup ist aus; indiziert wird, sobald eine Datei des Projekts offen ist',
      [TLogMarks.Name(FName)]));
    FState.WithoutProject := True;
    Exit;
  end;
  mLoader := TCoreProjectLoader.Create(FName, FRoot, FConfiguration.ConfigRoot, FLogger, FSetup, FBuild);
  try
    mProjectFile := mLoader.FindProjectFile(ASettings);
    // Ohne Projekt indiziert dieser Arbeitsbereich nichts; Prüfungen sollen dann nicht auf ihn warten. Sonst liefen
    // die indexabhängigen Regeln in einem Ordner ohne Projekt nie (#1220).
    FState.WithoutProject := mProjectFile = '';
    mLoadedOk := not FState.WithoutProject and mLoader.Load(mProjectFile, ASettings, mLoaded);
  finally
    mLoader.Free;
  end;
  if not mLoadedOk then
  begin
    // Eine unlesbare Projektdatei hält die Regeln nicht auf; ein schon geladenes Projekt bleibt.
    FState.WithoutProject := not FState.Project(mCurrent);
    Exit;
  end;
  FEvents.Names(mLoaded.Names);
  // Zwischen SetProject und dem Beginn des Aufbaus liegt die Dateiliste; Anfragen in anderen Threads sähen sonst ein
  // geladenes Projekt mit leerem Index.
  FState.Starting := True;
  try
    FState.SetProject(mLoaded.Project, mLoaded.Install);
    if FIndexing.Start(mLoaded, ASettings) then
    begin
      FEvents.ProjectLoaded;
    end;
  finally
    FState.Starting := False;
  end;
end;

procedure TCoreWorkspace.AddIndexing(var AStatus: TWorkspaceStatus);
var
  mStage: TIndexStageState;
begin
  // Fortschritt je Projekt für „Atlas-Einrichtung“ (#2142).
  AStatus.ProgressToken := FIndexing.ProgressToken;
  AStatus.IndexPercent := FIndexing.Loading;
  AStatus.Indexing := AStatus.IndexPercent >= 0;
  if not AStatus.Indexing then
  begin
    Exit;
  end;
  mStage := FIndexing.Stage;
  if mStage.Running then
  begin
    AStatus.IndexStage := mStage.StageName;
    AStatus.IndexWaiting := mStage.Waiting;
  end;
end;

procedure TCoreWorkspace.Load;
begin
  FConfiguration.LoadWorkspace(FRoot);
end;

procedure TCoreWorkspace.Load(const AGlobalSettings: string);
begin
  FConfiguration.LoadWorkspace(FRoot, AGlobalSettings);
end;

procedure TCoreWorkspace.Reload;
begin
  // StartIndex ändert Zustand ohne Sperre: Andere Threads stellen Reload über TJsonRpcConnection.Queue
  // in die Schleife.
  if (FSetup.LoopThreadId <> 0) and (TThread.Current.ThreadID <> FSetup.LoopThreadId) then
  begin
    raise EInvalidOpException.Create('Reload nur im Thread der Nachrichtenschleife');
  end;
  FIndexing.Forget;
  StartIndex(FConfiguration.Settings);
end;

procedure TCoreWorkspace.Rebuild;
begin
  FIndexing.DiscardNext;
  Reload;
end;

procedure TCoreWorkspace.Stop;
begin
  FIndexing.Stop;
end;

procedure TCoreWorkspace.ReleaseCache;
begin
  FIndexing.Stop;
  FCache.Release;
end;

function TCoreWorkspace.EnsureUnit(const AUnitName: string): Boolean;
begin
  Result := FIndexing.EnsureUnit(AUnitName);
end;

function TCoreWorkspace.ApplyChanges(const AChanges: TArray<TFileChange>): Integer;
begin
  Result := FIndexing.ApplyChanges(AChanges);
end;

function TCoreWorkspace.ApplyText(const AFileName, AText: string): Boolean;
begin
  Result := FIndexing.ApplyText(AFileName, AText);
end;

function TCoreWorkspace.Baseline: IRuleBaseline;
begin
  Result := FBaseline.Current;
end;


function TCoreWorkspace.CompileJob(out AJob: TCoreCompileJob; out AError: string): Boolean;
var
  mProject: TProjectInfo;
begin
  Result := FState.Project(mProject);
  if not Result then
  begin
    AJob := Default(TCoreCompileJob);
    AJob.Settings := TCompilerSettings.From(FConfiguration.Settings);
    AError := TRequestTexts.NoProject;
    Exit;
  end;
  Result :=
    TCoreWorkspaceJobs.CompileJobOf(mProject, FState.Install, TCompilerSettings.From(FConfiguration.Settings), AJob,
    AError);
end;

function TCoreWorkspace.SelectBuild(const AConfig, APlatform: string; const ADefines: TArray<string>;
  AHasDefines: Boolean; out AError: string): Boolean;
var
  mProject: TProjectInfo;
begin
  Result := FState.Project(mProject);
  if not Result then
  begin
    AError := cTexts[TWorkspaceText.NotLoadedFor].Fmt([FName]);
    Exit;
  end;
  Result := FBuild.Select(mProject, AConfig, APlatform, ADefines, AHasDefines, AError);
  if not Result then
  begin
    Exit;
  end;
  FLogger.Info(Format('%s: Konfiguration %s, Plattform %s gewählt', [TLogMarks.Name(FName), TLogMarks.Name(AConfig),
    TLogMarks.Name(APlatform)]));
  // Über Neustarts merken (#46); die Symbole der IDE kommen nach dem Start neu.
  if (FSetup.Selection <> nil) and ((AConfig <> '') or (APlatform <> '')) then
  begin
    FSetup.Selection.SetBuild(FState.ProjectFileName, AConfig, APlatform);
  end;
  Reload;
end;

function TCoreWorkspace.IndexLoading: Integer;
begin
  Result := FIndexing.Loading;
end;

function TCoreWorkspace.Index: ISymbolIndex;
begin
  Result := FIndexing.Index;
end;

function TCoreWorkspace.IndexStatus: TWorkspaceStatus;
var
  mStats: TCoreIndexStats;
  mFiles: TCoreCacheFiles;
  mProject: TProjectInfo;
begin
  Result := Default(TWorkspaceStatus);
  mStats := FState.Stats;
  mFiles := FCache.Files;
  Result.Name := FName;
  Result.LastIndexMs := mStats.LastIndexMs;
  Result.Parsed := mStats.LastIndex.Parsed;
  Result.FromCache := mStats.LastIndex.FromCache;
  Result.Missing := mStats.LastIndex.Missing;
  Result.LastUpdate := mStats.LastUpdate;
  Result.CacheFile := mFiles.ProjectFile;
  Result.LibraryCacheFile := mFiles.LibraryFile;
  // Projektwahl (#46); aktiv und ausgewählt ergänzt die Komposition.
  Result.Project := FSetup.ProjectFile;
  if FState.Project(mProject) then
  begin
    Result.Project := mProject.FileName;
    Result.Config := mProject.Config;
    Result.Platform := mProject.Platform;
  end;
  Result.BuildChosen := FBuild.Chosen;
  Result.CacheBytes := TIndexCacheDirectory.SizeOf([Result.CacheFile]);
  Result.LibraryCacheBytes := TIndexCacheDirectory.SizeOf([Result.LibraryCacheFile]);
  AddIndexing(Result);
end;

procedure TCoreWorkspace.Activate;
begin
  if not FSetup.Deferred or FSetup.Activated then
  begin
    Exit;
  end;
  FSetup.Activated := True;
  // Mit index.projectGroup = true ist der Arbeitsbereich schon indiziert.
  if FConfiguration.Settings.IndexProjectGroup then
  begin
    Exit;
  end;
  FLogger.Info(Format('%s: Datei des Projekts geöffnet, Index wird aufgebaut', [TLogMarks.Name(FName)]));
  Reload;
end;

function TCoreWorkspace.CheckServices: TCheckServices;
begin
  Result := TCoreRuleProjects.ServicesOf(FState, FSetup, FIndexing.Index,
    function(const AUnitName: string): Boolean
    begin
      Result := EnsureUnit(AUnitName);
    end);
  if Assigned(FSetup.Factories.Libraries) then
  begin
    Result.Libraries := FSetup.Factories.Libraries(FConfiguration.Settings, FLogger);
  end;
end;

function TCoreWorkspace.RuleReady(out AReason: string): Boolean;
var
  mInfo: TProjectInfo;
begin
  AReason := '';
  if FState.Starting or FState.ProjectPending or not (FState.Project(mInfo) or FState.WithoutProject) then
  begin
    AReason := cTexts[TWorkspaceText.Loading].Text;
    Exit(False);
  end;
  if IndexLoading >= 0 then
  begin
    AReason := cTexts[TWorkspaceText.Indexing].Text;
    Exit(False);
  end;
  Result := True;
end;

{ TCoreWorkspaces }

class function TCoreWorkspaces.Choose(AFound: TCoreWorkspace; const AAll: TList<TCoreWorkspace>): TCoreWorkspace;
begin
  Result := AFound;
  if (Result = nil) and (AAll <> nil) and (AAll.Count = 1) then
  begin
    Result := AAll[0];
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Workspace', cTexts);

end.
