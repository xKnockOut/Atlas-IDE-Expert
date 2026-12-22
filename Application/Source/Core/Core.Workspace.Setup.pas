/// <summary>Vorgaben eines Arbeitsbereichs, die der Aufrufer vor Load setzt, und seine Ereignisse.</summary>
/// <remarks>
/// Host-Rolle Core: Vorgaben eines Arbeitsbereichs, die der Aufrufer vor Load setzt (Projektgruppe #648,
/// Index-Caches #1112, IDE-Projekte #396, Projektwahl #46, Prozessanmeldung #62), und seine Ereignisse.</remarks>
unit Core.Workspace.Setup;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Workspace,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.IdeProject,
  Atlas.Common.Checks.Contract.Refactorings,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Projects.Selection,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.Index.Processes,
  Atlas.Common.Checks.Contract;

type
  /// <summary>Installation zu AVersion mit ihren Bibliothekspfaden; löst EProjectError aus, wenn sie nicht lesbar
  /// ist.</summary>
  TCoreInstallationFactory = reference to function(const AVersion: string): ILibraryPathProvider;

  /// <summary>Die Projekte der Gruppe für projektweite Auswertungen über Index und Uses-Graph (#1102);
  /// AUsesGraph gehört dem Aufrufer.</summary>
  TCoreGroupFilesFactory = reference to function(const AProjects: TArray<TGroupProject>; const AIndex: ISymbolIndex;
    const AReadText: TProjectReadText; const AComplete: TProjectGroupComplete;
    AUsesGraph: TUsesGraphService): IProjectGroupFiles;

  /// <summary>Dienst für die unvollständigen Bibliotheken eines Projekts (#3614) zu den Einstellungen eines
  /// Arbeitsbereichs, mit dessen Protokoll.</summary>
  TCoreLibrariesFactory = reference to function(const ASettings: TServerSettings; const ALogger: ILogger):
    ICheckLibraries;

  /// <summary>Wie ein Arbeitsbereich Fehler in seiner atlas.json an den Client meldet (bei LSP
  /// publishDiagnostics über ATransport).</summary>
  TCoreConfigurationPublisherFactory = reference to function(const ATransport: IJsonRpcTransport):
    TConfigurationIssuesPublisher;

  /// <summary>Adapter, die ein Arbeitsbereich braucht, als Host-Core aber nicht selbst erzeugt (Konzept 8.1):
  /// Die Shell setzt sie zusammen (TShellPlatformAdapters.WorkspaceFactories). Ohne Erzeuger gibt es keine
  /// Installation und keine Unit-Suche, wie auf einem Rechner ohne Delphi.</summary>
  TCoreWorkspaceFactories = record
    /// <summary>Installierte Delphi-Versionen (BDS-Nummern).</summary>
    InstalledVersions: TFunc<TArray<string>>;
    Installation: TCoreInstallationFactory;
    /// <summary>Dateizugriff des Indexaufbaus; Pflicht.</summary>
    IndexFileSystem: TFunc<IIndexFileSystem>;
    UnitLookup: TUnitLookupFactory;
    /// <summary>Projekte der Gruppe für projektweite Regeln; nil = unbekannt, die Regeln schweigen.</summary>
    GroupFiles: TCoreGroupFilesFactory;
    /// <summary>Meldung der Fehler in atlas.json; nil = ungemeldet.</summary>
    ConfigurationPublisher: TCoreConfigurationPublisherFactory;
    /// <summary>Unvollständige Bibliotheken für sbom-component-incomplete (#3614); nil = unbekannt, die Regel
    /// schweigt.</summary>
    Libraries: TCoreLibrariesFactory;
    /// <summary>Installierte Versionen; leer ohne Erzeuger.</summary>
    function Versions: TArray<string>;
    /// <summary>Installation zu AVersion; nil ohne Version oder Erzeuger. Löst EProjectError aus wie der
    /// Erzeuger.</summary>
    function InstallationOf(const AVersion: string): ILibraryPathProvider;
    /// <summary>Installation, mit der AProjectFile gebaut wird, wie beim Index: AConfigured (delphiVersion), sonst die
    /// Version des Projekts, sonst die neueste; AVersion nennt sie. nil, wenn sie nicht installiert oder nicht lesbar
    /// ist.</summary>
    function InstallationFor(const AConfigured, AProjectFile: string; out AVersion: string): ILibraryPathProvider;
    /// <summary>Melder über ATransport; nil ohne Erzeuger.</summary>
    function PublisherFor(const ATransport: IJsonRpcTransport): TConfigurationIssuesPublisher;
  end;

  /// <summary>Dienste, die ein Arbeitsbereich vom Server bekommt: Dokumente, Transport zum Client, Protokoll,
  /// der gemeinsame Symbolindex und das Fortschrittszeichen des Indexaufbaus.</summary>
  TCoreWorkspaceServices = record
    Store: IDocumentStore;
    Transport: IJsonRpcTransport;
    Logger: ILogger;
    Index: ISymbolIndex;
    ProgressToken: string;
    Factories: TCoreWorkspaceFactories;
    /// <summary>Dienste aus Dokumentspeicher, Transport, Protokoll, Index, Fortschrittskennung und Fabriken.</summary>
    class function Create(const AStore: IDocumentStore; const ATransport: IJsonRpcTransport; const ALogger: ILogger;
      const AIndex: ISymbolIndex; const AProgressToken: string; const AFactories: TCoreWorkspaceFactories):
      TCoreWorkspaceServices; static;
  end;

  /// <summary>Vor Load zu setzen; danach nur noch lesen.</summary>
  TCoreWorkspaceSetup = class
  private
    FProjectFile: string;
    FCacheRoot: string;
    FPriority: Integer;
    FScheduler: TIndexScheduler;
    FDeferred: Boolean;
    FActivated: Boolean;
    FLoopThreadId: TThreadID;
    FIdeProjects: TIdeProjects;
    FIdeTypes: ICheckIdeTypes;
    FRefactorings: TCheckRefactorings;
    FOrigin: string;
    FDerived: Boolean;
    FOnPackageFolders: TFunc<TArray<string>>;
    FOnGroupProjects: TFunc<TArray<string>>;
    FSelection: TProjectSelection;
    FProcessIdentity: TIndexProcessInfo;
    FFactories: TCoreWorkspaceFactories;
  public
    /// <summary>Vorgaben mit dem Standardordner der Index-Caches.</summary>
    constructor Create;
    /// <summary>Ordner aus OnPackageFolders; nil ohne Rückruf.</summary>
    function PackageFolders: TArray<string>;
    /// <summary>Was die IDE für AProjectFile meldet (#396); False ohne IDE-Projekte oder Eintrag.</summary>
    function IdeContext(const AProjectFile: string; out AContext: TIdeProjectContext): Boolean;
    /// <summary>Fest vorgegebene Projektdatei (Projektgruppe, #648); '' = im Ordner suchen.</summary>
    property ProjectFile: string read FProjectFile write FProjectFile;
    /// <summary>Ordner der Index-Caches (#1112, --index-cache); Vorgabe TIndexCacheDirectory.DefaultRoot.
    /// </summary>
    property CacheRoot: string read FCacheRoot write FCacheRoot;
    /// <summary>Reihenfolge im gemeinsamen Scheduler; auch die Nummer im Diagnoselog.</summary>
    property Priority: Integer read FPriority write FPriority;
    /// <summary>Planer des Indexaufbaus.</summary>
    property Scheduler: TIndexScheduler read FScheduler write FScheduler;
    /// <summary>Aus der Projektgruppe: Mit index.projectGroup = false erst indizieren, wenn eine Datei des
    /// Projekts geöffnet wird (TCoreWorkspace.Activate).</summary>
    property Deferred: Boolean read FDeferred write FDeferred;
    /// <summary>Eine Datei des zurückgestellten Projekts war offen.</summary>
    property Activated: Boolean read FActivated write FActivated;
    /// <summary>Thread der Nachrichtenschleife: Reload aus einem anderen Thread löst EInvalidOpException aus
    ///. 0 = keine Prüfung, z. B. MCP, Linter, Tests.</summary>
    property LoopThreadId: TThreadID read FLoopThreadId write FLoopThreadId;
    /// <summary>Projektkontexte aus der IDE (#396): Was die IDE meldet, hat Vorrang vor der .dproj. nil ohne
    /// Plugin; gehört der Komposition.</summary>
    property IdeProjects: TIdeProjects read FIdeProjects write FIdeProjects;
    /// <summary>Typen der laufenden IDE ohne Quelltext (atlas/ideTypes) für die Prüfregeln; nil ohne Plugin.
    /// </summary>
    property IdeTypes: ICheckIdeTypes read FIdeTypes write FIdeTypes;
    /// <summary>Refactorings für die Korrekturen der Prüfregeln; je Eintrag nil = keine.</summary>
    property Refactorings: TCheckRefactorings read FRefactorings write FRefactorings;
    /// <summary>Eintrag des Clients, aus dem der Arbeitsbereich stammt (TWorkspaceFolder.Key); zum Entfernen.</summary>
    property Origin: string read FOrigin write FOrigin;
    /// <summary>Aus einer geöffneten Datei außerhalb der Projekte der IDE abgeleitet (#175), etwa eine Datei aus
    /// einem zweiten Checkout; gehört nicht zu den Projekten, die die IDE gerade bearbeitet.</summary>
    property Derived: Boolean read FDerived write FDerived;
    /// <summary>Ordner, in denen requires-Packages als .dpk gesucht werden (#46), z. B. die Projekte der Gruppe.
    /// Danach folgen Projektordner, Such- und Bibliothekspfade.</summary>
    property OnPackageFolders: TFunc<TArray<string>> read FOnPackageFolders write FOnPackageFolders;
    /// <summary>Projektdateien (.dproj) der Gruppe: Was sie in einen Suchpfad übersetzen, gilt für
    /// uses-unit-not-found als vorhanden. nil = nur dieses Projekt.</summary>
    property OnGroupProjects: TFunc<TArray<string>> read FOnGroupProjects write FOnGroupProjects;
    /// <summary>Gemerkte Wahl über Neustarts (#46): selectBuild merkt sie dort, der erste Indexaufbau übernimmt
    /// sie. Gehört der Komposition, nil = nichts merken.</summary>
    property Selection: TProjectSelection read FSelection write FSelection;
    /// <summary>Prozessnummer, Art (LSP/MCP) und Client für die Anmeldung am Cache (#62).</summary>
    property ProcessIdentity: TIndexProcessInfo read FProcessIdentity write FProcessIdentity;
    /// <summary>Erzeuger der Adapter (aus TCoreWorkspaceServices.Factories).</summary>
    property Factories: TCoreWorkspaceFactories read FFactories write FFactories;
  end;

  /// <summary>Ereignisse eines Arbeitsbereichs; jedes darf fehlen.</summary>
  TCoreWorkspaceEvents = class
  private
    FOnProjectLoaded: TProc;
    FOnIndexFinished: TProc;
    FOnProjectReady: TProc;
    FOnIndexEvent: TProc<string>;
    FOnNames: TProc<TArray<string>>;
    FOnSettingsChanged: TProc<TServerSettings>;
  public
    /// <summary>Löst OnProjectLoaded aus, wenn gesetzt.</summary>
    procedure ProjectLoaded;
    /// <summary>Löst OnIndexFinished aus, wenn gesetzt.</summary>
    procedure IndexFinished;
    /// <summary>Löst OnProjectReady aus, wenn gesetzt.</summary>
    procedure ProjectReady;
    /// <summary>Löst OnIndexEvent mit AText aus, wenn gesetzt.</summary>
    procedure IndexEvent(const AText: string);
    /// <summary>Löst OnNames mit ANames aus, wenn gesetzt.</summary>
    procedure Names(const ANames: TArray<string>);
    /// <summary>Löst OnSettingsChanged mit ASettings aus, wenn gesetzt.</summary>
    procedure SettingsChanged(const ASettings: TServerSettings);
    /// <summary>Nach dem Laden eines Projekts (Defines und Namespaces neu).</summary>
    property OnProjectLoaded: TProc read FOnProjectLoaded write FOnProjectLoaded;
    /// <summary>Nach einem vollständigen (nicht abgebrochenen) Indexaufbau; im Index-Thread.</summary>
    property OnIndexFinished: TProc read FOnIndexFinished write FOnIndexFinished;
    /// <summary>Projektstufe des Aufbaus fertig (Projektdateien und über uses erreichbare Units); im
    /// Index-Thread.</summary>
    property OnProjectReady: TProc read FOnProjectReady write FOnProjectReady;
    /// <summary>Zeile fürs Diagnoselog (#647), nur Zahlen und feste Wörter; im Index- oder
    /// Nachrichten-Thread.</summary>
    property OnIndexEvent: TProc<string> read FOnIndexEvent write FOnIndexEvent;
    /// <summary>Projekt- und Unit-Namen nach dem Lesen der .dproj, damit das Server-Log sie verbirgt (#647).</summary>
    property OnNames: TProc<TArray<string>> read FOnNames write FOnNames;
    /// <summary>Nach dem Lesen der Einstellungen, für serverweite Werte wie das Zeitlimit (#283).</summary>
    property OnSettingsChanged: TProc<TServerSettings> read FOnSettingsChanged write FOnSettingsChanged;
  end;

implementation

uses
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Projects.DelphiVersions;

{ TCoreWorkspaceServices }

class function TCoreWorkspaceServices.Create(const AStore: IDocumentStore; const ATransport: IJsonRpcTransport;
  const ALogger: ILogger; const AIndex: ISymbolIndex; const AProgressToken: string;
  const AFactories: TCoreWorkspaceFactories): TCoreWorkspaceServices;
begin
  Result.Store := AStore;
  Result.Transport := ATransport;
  Result.Logger := ALogger;
  Result.Index := AIndex;
  Result.ProgressToken := AProgressToken;
  Result.Factories := AFactories;
end;

{ TCoreWorkspaceFactories }

function TCoreWorkspaceFactories.Versions: TArray<string>;
begin
  Result := nil;
  if Assigned(InstalledVersions) then
  begin
    Result := InstalledVersions();
  end;
end;

function TCoreWorkspaceFactories.InstallationOf(const AVersion: string): ILibraryPathProvider;
begin
  Result := nil;
  if (AVersion <> '') and Assigned(Installation) then
  begin
    Result := Installation(AVersion);
  end;
end;

function TCoreWorkspaceFactories.InstallationFor(const AConfigured, AProjectFile: string;
  out AVersion: string): ILibraryPathProvider;
var
  mInstalled: TArray<string>;
  mMissing: Boolean;
  mProjectVersion: string;
begin
  Result := nil;
  mProjectVersion := '';
  if FileExists(AProjectFile) then
  begin
    mProjectVersion := TDelphiVersions.ProjectVersionOf(TFileEncoding.LoadText(AProjectFile));
  end;
  mInstalled := Versions;
  AVersion := TDelphiVersions.Choose(AConfigured, mProjectVersion, mInstalled, mMissing);
  if TDelphiVersions.IsInstalled(AVersion, mInstalled) then
  begin
    try
      Result := InstallationOf(AVersion);
    except
      // Ohne lesbare Installation fehlen nur ihre Pfade; der Aufrufer arbeitet ohne sie weiter.
      on EProjectError do
        Result := nil;
    end;
  end;
end;

function TCoreWorkspaceFactories.PublisherFor(const ATransport: IJsonRpcTransport): TConfigurationIssuesPublisher;
begin
  Result := nil;
  if Assigned(ConfigurationPublisher) then
  begin
    Result := ConfigurationPublisher(ATransport);
  end;
end;

{ TCoreWorkspaceSetup }

constructor TCoreWorkspaceSetup.Create;
begin
  inherited Create;
  FCacheRoot := TIndexCacheDirectory.DefaultRoot;
end;

function TCoreWorkspaceSetup.PackageFolders: TArray<string>;
begin
  Result := nil;
  if Assigned(FOnPackageFolders) then
  begin
    Result := FOnPackageFolders();
  end;
end;

function TCoreWorkspaceSetup.IdeContext(const AProjectFile: string; out AContext: TIdeProjectContext): Boolean;
begin
  AContext := Default(TIdeProjectContext);
  Result := (FIdeProjects <> nil) and (AProjectFile <> '') and FIdeProjects.Find(AProjectFile, AContext);
end;

{ TCoreWorkspaceEvents }

procedure TCoreWorkspaceEvents.ProjectLoaded;
begin
  if Assigned(FOnProjectLoaded) then
  begin
    FOnProjectLoaded();
  end;
end;

procedure TCoreWorkspaceEvents.IndexFinished;
begin
  if Assigned(FOnIndexFinished) then
  begin
    FOnIndexFinished();
  end;
end;

procedure TCoreWorkspaceEvents.ProjectReady;
begin
  if Assigned(FOnProjectReady) then
  begin
    FOnProjectReady();
  end;
end;

procedure TCoreWorkspaceEvents.IndexEvent(const AText: string);
begin
  if Assigned(FOnIndexEvent) then
  begin
    FOnIndexEvent(AText);
  end;
end;

procedure TCoreWorkspaceEvents.Names(const ANames: TArray<string>);
begin
  if Assigned(FOnNames) then
  begin
    FOnNames(ANames);
  end;
end;

procedure TCoreWorkspaceEvents.SettingsChanged(const ASettings: TServerSettings);
begin
  if Assigned(FOnSettingsChanged) then
  begin
    FOnSettingsChanged(ASettings);
  end;
end;

end.
