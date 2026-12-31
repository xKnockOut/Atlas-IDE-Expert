/// <summary>Gemeinsamer Stand von „Meine Issues“: Projekt, Tracker je Projekt, Zustand und Hooks.</summary>
/// <remarks>
/// Gemeinsamer Stand von „Meine Issues“ (#765, aus Atlas.IDE.Tracker.Issues.IdeMyIssues
/// gelöst, #1455): Projekt des Bereichs, Tracker je Projekt (.atlas, sonst
/// persönliche Zuordnung #1261, 5 s zwischengespeichert), Abschnitt "issues"
/// der Projekt-Zusammenfassung, Hinweis, Filter der Sprint-Kachel und die Hooks
/// der Komposition. Die Teile (Dienste, Abfrage, Beginnen, Statusfeld, Befehle)
/// lesen und schreiben hier; was sie beim Besitzer auslösen, geht über
/// IAtlasIdeIssuesActions.</remarks>
unit Atlas.IDE.Tracker.Issues.IssuesContext;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.TimeTracking,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.WorkingCopies,
  Atlas.IDE.Tracker.Issues.QueryChoice,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  /// <summary>Tracker-Anbieter zum Namen ("github", "youtrack"); nil, wenn es ihn nicht gibt.</summary>
  TAtlasTrackerProviderHook = reference to function(const AName: string): IAtlasTrackerProvider;
  /// <summary>Transport für ATarget mit dem Token aus dem Anmeldespeicher; nil ohne Token. Läuft im
  /// Hintergrund-Thread.</summary>
  TAtlasTrackerTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  /// <summary>Zugang für ATarget abfragen und speichern (Dialog); True, wenn sich etwas geändert hat.</summary>
  TAtlasTrackerCredentialsHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): Boolean;

  /// <summary>Hooks der Komposition; jedes Feld darf fehlen. Vor Start setzen, Stop löst sie.</summary>
  TAtlasIdeIssuesHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    Credentials: TAtlasTrackerCredentialsHook;
    /// <summary>Tools › Optionen › Atlas › Issue-Tracker (Knopf „Tracker-Einstellungen“ der Vorschau).</summary>
    Settings: TProc;
    /// <summary>„zuordnen …“ (#1261): Seite Issue-Tracker mit einer Zeile für „Gilt für“ = Argument öffnen.</summary>
    AssignProject: TProc<string>;
    /// <summary>„Abfragen bearbeiten …“ (#1262): Seite Issue-Tracker bei der Tabelle Abfragen öffnen.</summary>
    EditQueries: TProc;
    /// <summary>Zusatzfeld des aktuellen Issues im Statusfeld: Zustand (#2124) und Zeit (#1267).</summary>
    TimeStatus: TAtlasIdeTimeStatus;
    /// <summary>Adapter der Kommentar-Hilfe auf IAtlasCommentAssist (#1278); ohne ihn bleiben die Felder einfach.
    /// </summary>
    CommentAssist: TAtlasCommentAssistAdapt;
    /// <summary>Nach „Jetzt abfragen“ oder einem neuen Token: auch die offenen Issues zu den Units (#2139) und die
    /// Zahlen an der unit-Zeile (#2440) neu holen.</summary>
    Requeried: TProc;
    /// <summary>Nach jedem Lesen der Rechte (#2437): Der offene Dialog „Issue anlegen“ prüft „Anlegen“ neu.</summary>
    RightsRead: TProc;
    /// <summary>Tests der Projektgruppe aus dem Modul Tests (#2644); nil ohne das Modul.</summary>
    TestCatalog: TFunc<IAtlasTestCatalog>;
    /// <summary>„Meine Issues“ auf ein Tag eingrenzen und auf der Startseite zeigen (#3803); False, wenn es die Kachel
    /// gerade nicht gibt oder sie den Tracker nicht zeigen kann.</summary>
    FilterTag: TAtlasTagFilterHook;
  end;

  /// <summary>Tracker eines Projekts mit Verbindung und Abfragen.</summary>
  TAtlasIssuesCachedTarget = record
    Target: TAtlasTrackerTarget;
    /// <summary>Name der Verbindung (#1261); '' ohne Tracker.</summary>
    Connection: string;
    /// <summary>Passende Abfragen (#1262) und die gewählte; Target.Query ist deren Abfrage.</summary>
    Queries: TArray<TAtlasTrackerQuery>;
    QueryIndex: Integer;
    Tick: UInt64;
    /// <summary>Ohne Tracker (Server '', keine Abfrage).</summary>
    class function Empty: TAtlasIssuesCachedTarget; static;
  end;

  /// <summary>Hinweis unter der Liste, nur für AProject.</summary>
  TAtlasIssuesNotice = record
    Project: string;
    Text: string;
    Failed: Boolean;
    /// <summary>Hinweis AText zum Projekt AProject; AFailed bei Fehlern.</summary>
    class function Create(const AProject, AText: string; AFailed: Boolean): TAtlasIssuesNotice; static;
  end;

  /// <summary>Filter der Sprint-Kachel (#1277): nur für Project.</summary>
  TAtlasIssuesFilter = record
    Caption: string;
    Project: string;
    Issues: TArray<TAtlasTrackerIssue>;
  end;

  /// <summary>Was die Teile beim Besitzer TAtlasIdeIssues auslösen.</summary>
  IAtlasIdeIssuesActions = interface
    ['{0D3C7B52-9E41-4A6F-B8D7-51C2E96A3F18}']
    /// <summary>„Beginnen“ im jetzt gewählten Projekt (#765).</summary>
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>„Beginnen“ in AProject, egal welches gerade gewählt ist.</summary>
    procedure StartIn(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>Das aktuelle Issue beenden (nach Rückfrage bzw. Dialog).</summary>
    procedure EndActive;
    /// <summary>Liste auf AIssues beschränken (Sprint-Kachel); ohne den Bereich öffnet es das Board.</summary>
    procedure SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>„zuordnen …“ (#1261).</summary>
    procedure AssignProject;
    /// <summary>Titel oder Schalter der Kachel geändert: der Willkommensseite melden.</summary>
    procedure UpdateTileInfo;
    /// <summary>Inhalt der Kachel für AProject.</summary>
    function ViewOf(const AProject: string): TAtlasIssuesView;
  end;

  /// <summary>Tracker eines Projekts ohne Zwischenspeicher, Ordner und Hilfen ohne Zustand.</summary>
  TAtlasIdeIssuesTargets = class
  public
    /// <summary>Tracker für AProject: .atlas, sonst persönliche Zuordnung, mit den passenden Abfragen (#1262);
    /// ohne Wahl der Abfrage (Target.Query leer, QueryIndex -1).</summary>
    class function Resolve(const AProject: string): TAtlasIssuesCachedTarget; static;
    /// <summary>Tracker des Projekts AProject mit dem Namen der Verbindung in AConnection ('' ohne bzw. aus der
    /// .atlas); für „Issue anlegen …“ (#1268). Ohne Netz.</summary>
    class function TrackerOf(const AProject: string; out AConnection: string): TAtlasTrackerTarget; static;
    /// <summary>Jetzt in UTC.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>%LOCALAPPDATA%\Atlas\issues: Zwischenspeicher der Vorschau, des Boards, Entwürfe der Kommentare
    /// (#1278) und notify.json (#1271).</summary>
    class function IssuesFolder: string; static;
    /// <summary>welcomePage.issues an?</summary>
    class function Active: Boolean; static;
    /// <summary>AUrl im Browser, nur Web-Adressen (http, https).</summary>
    class procedure OpenPage(const AUrl: string); static;
    /// <summary>Optionen für „Meine Issues“ aus den Einstellungen (issues.start, Branch-Muster, Basis,
    /// Commit-Präfix, issues.tags); Vorschau nur mit issues.preview und APreviewAvailable.</summary>
    class function IssuesOptions(APreviewAvailable: Boolean): TAtlasIssuesOptions; static;
    /// <summary>Tracker der persönlichen Verbindungen (issues.connections), nur mit Server.</summary>
    class function ConnectionTargets: TArray<TAtlasTrackerTarget>; static;
    /// <summary>Tracker-Projekte (issues.projects) und Verbindungen für Issue-Kennungen im Text (#2645).</summary>
    class function LinkTargets: TArray<TAtlasTrackerTarget>; static;
  end;

  TAtlasIdeIssuesContext = class;

  /// <summary>Welche Tracker-Projekte „Meine Issues“ zeigt (#1927, #1928) und der Branch in eigenen
  /// Arbeitskopien (#1926); gehört dem Kontext.</summary>
  TAtlasIdeIssuesSelection = class
  private
    FOwner: TAtlasIdeIssuesContext;
    // Branch in eigenen Arbeitskopien (#1926).
    FHeads: IAtlasTrackerWorkingHeads;
    // Bei „Alle Tracker-Projekte“ (#1928) und „Alle zusammen“ (#2645): Projekt der zuletzt bedienten Zeile.
    FFocus: string;
    FOrder: TAtlasMergeOrder;
    FFilter: TAtlasMergeFilter;
    /// <summary>Abfragen, ihre Wahl und der zusätzliche Filter (#2438, #2439).</summary>
    FChoice: TAtlasQueryChoice;
    /// <summary>Tracker der Projekte AProjects, in deren Reihenfolge.</summary>
    function TargetsOf(const AProjects: TArray<string>): TArray<TAtlasTrackerTarget>;
  public
    /// <summary>Auswahl von AOwner.</summary>
    constructor Create(AOwner: TAtlasIdeIssuesContext);
    destructor Destroy; override;
    /// <summary>Projekt des Bereichs: bei fest gewähltem Tracker-Projekt (#1927) dessen „Gilt für“, sonst
    /// AutomaticProject; '' ohne.</summary>
    function CurrentProject: string;
    /// <summary>Das in „Projekte“ gewählte, sonst das aktive der IDE, sonst das oberste der Liste; '' ohne.</summary>
    function AutomaticProject: string;
    /// <summary>Einträge der Klappliste „Tracker-Projekt“ (#1927) aus issues.projects.</summary>
    class function Choices: TArray<TAtlasTrackerChoice>; static;
    /// <summary>Geltende Wahl: '' = automatisch (auch mit issues.projectPicker aus oder wenn es die Zeile nicht
    /// mehr gibt), "*" = alle (#1928, nur mit issues.allProjects), "+" = alle zusammen (#2645, nur mit
    /// issues.allTogether), sonst „projekt@verbindung“.</summary>
    class function ChosenKey: string; static;
    /// <summary>Wahl AKey merken (issues.welcomeProject) und neu zeichnen.</summary>
    procedure Choose(const AKey: string);
    /// <summary>Mehrere Tracker-Projekte gezeigt: „Alle Tracker-Projekte“ (#1928) oder „Alle zusammen“ (#2645).
    /// </summary>
    class function AllMode: Boolean; static;
    /// <summary>„Alle zusammen“ gewählt (#2645).</summary>
    class function TogetherMode: Boolean; static;
    /// <summary>Sortierung AOrder und Filter AFilter für „Alle zusammen“; gelten bis zum Ende der IDE.</summary>
    procedure SetTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
    /// <summary>Gezeigte Projekte: bei „Alle“ das „Gilt für“ jedes Tracker-Projekts, sonst CurrentProject.
    /// </summary>
    function Projects: TArray<string>;
    /// <summary>Alle Projekte, bei denen Atlas sich etwas zu Issues gemerkt haben kann: die offenen der IDE, das
    /// aktuelle und das „Gilt für“ jedes Tracker-Projekts.</summary>
    function Known: TArray<string>;
    /// <summary>Bei „Alle“: AProject gilt als CurrentProject (Zeile, die „Beginnen“ bzw. die Vorschau bedient).
    /// </summary>
    procedure Focus(const AProject: string);
    /// <summary>Gezeigtes Projekt, dessen Tracker ATarget ist, zuerst CurrentProject; '' ohne (Issue aus einem
    /// fremden Repository).</summary>
    function ProjectOf(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Projekt, in dem ein Issue von ATarget begonnen wird, das nicht aus der Liste kommt (Kennung im
    /// Editor): wie ProjectOf, dazu das aktive Projekt der IDE und AutomaticProject, auch wenn im Bereich ein anderes
    /// Tracker-Projekt gewählt ist; '' ohne. ADialogProject: Projekt des Dialogs „Issue anlegen“, wenn das Issue von
    /// dort kommt (TAtlasMyIssuesPlan.StartProject), sonst ''.</summary>
    function StartProjectOf(const ATarget: TAtlasTrackerTarget; const ADialogProject: string): string;
    /// <summary>Das Projekt zum Tracker ATarget gilt für die folgende Aktion; False ohne ein solches.</summary>
    function FocusOn(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Kennung des aktuellen Issues von AProject; '' ohne.</summary>
    function ActiveKeyOf(const AProject: string): string;
    /// <summary>Art der Versionsverwaltung für AProject: in eigenen Arbeitskopien (#1926) deren, sonst aus der
    /// Projekt-Zusammenfassung.</summary>
    function VcsKindOf(const AProject: string): TAtlasVcsKind;
    /// <summary>Branch in AFolder neu abfragen (nach „Beginnen“).</summary>
    procedure ForgetHead(const AFolder: string);
    /// <summary>Kopf der eigenen Arbeitskopie von AProject (#1926); False ohne eigene oder noch nicht abgefragt.
    /// </summary>
    function OwnHeadOf(const AProject: string; out AHead: TAtlasTrackerWorkingHead): Boolean;
    /// <summary>Wahl des Tracker-Projekts (#1927) in die Ansicht.</summary>
    procedure AddChoices(var AView: TAtlasIssuesView);
    /// <summary>ACached (Tracker und eigene Abfragen von AProject) um die gespeicherten Suchen ergänzen, die Wahl aus
    /// AState treffen und den zusätzlichen Filter anwenden.</summary>
    procedure Complete(const AProject: string; const AState: TAtlasIssuesState;
      var ACached: TAtlasIssuesCachedTarget);
    /// <summary>Gewählte Abfrage des gezeigten Projekts zusätzlich auf AText eingrenzen; '' hebt es auf.</summary>
    procedure Narrow(const AText: string);
    /// <summary>Zusätzlicher Filter für AProject; '' ohne und bei „Alle“.</summary>
    function ExtraOf(const AProject: string): string;
    /// <summary>Sortierung von „Alle zusammen“, „Stimmen“ auch bei einem Projekt und je Gruppe (#2457); Vorgabe zuletzt
    /// geändert.</summary>
    property Order: TAtlasMergeOrder read FOrder;
    /// <summary>Filter von „Alle zusammen“; Vorgabe nur offene.</summary>
    property Filter: TAtlasMergeFilter read FFilter;
    /// <summary>Abfragen, ihre Wahl und die gespeicherten Suchen.</summary>
    property Choice: TAtlasQueryChoice read FChoice;
  end;

  TAtlasIdeIssuesContext = class
  public const
    /// <summary>Kennung der Kachel; dieselbe wie früher als Bereich der Willkommensseite (Layouts bleiben).
    /// </summary>
    cTileId = 'atlas.issues';
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts: nach „Testergebnisse“ (rechte Spalte, im
    /// Atlas-Layout ohne festen Platz).</summary>
    cOrder = 26;
    /// <summary>So lange gilt der gelesene Tracker aus .atlas, bevor er neu gelesen wird.</summary>
    cTargetCacheMs = 5000;
  private
    FWelcome: IAtlasTrackerWelcome;
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    // Normierter Pfad → Abschnitt "issues" (nicht bei jedem Zeichnen die Datei lesen).
    FStates: TDictionary<string, TAtlasIssuesState>;
    FTargets: TDictionary<string, TAtlasIssuesCachedTarget>;
    FHooks: TAtlasIdeIssuesHooks;
    FNotice: TAtlasIssuesNotice;
    FFilter: TAtlasIssuesFilter;
    FStartProject: string;
    FQueryProject: string;
    FActions: IAtlasIdeIssuesActions;
    FSelection: TAtlasIdeIssuesSelection;
  public
    /// <summary>AWelcome: Projekte der Willkommensseite und Meldungen an ihre Kacheln (gehört dem Aufrufer).
    /// AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(AWelcome: IAtlasTrackerWelcome; const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Inhalt der Kachel geändert: der Willkommensseite melden.</summary>
    procedure Changed;
    /// <summary>Anzeigename des Projekts AProject; '' ohne Willkommensseite.</summary>
    function ProjectName(const AProject: string): string;
    /// <summary>Tracker des Projekts AProject.</summary>
    function TargetOf(const AProject: string): TAtlasTrackerTarget;
    /// <summary>Ziel und Verbindung für AProject (#1261), cTargetCacheMs zwischengespeichert.</summary>
    function CachedTargetOf(const AProject: string): TAtlasIssuesCachedTarget;
    /// <summary>Alle Ziele neu lesen (Einstellungen, Zuordnung oder Abfragen geändert).</summary>
    procedure ForgetTargets;
    /// <summary>Ziel von AProject neu lesen (andere Abfrage gewählt).</summary>
    procedure ForgetTarget(const AProject: string);
    /// <summary>Anbieter zum Namen über Hooks.Provider; nil ohne.</summary>
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    /// <summary>Transport mit dem Token aus dem Anmeldespeicher; nil ohne Token. Auch im Hintergrund-Thread.
    /// </summary>
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    /// <summary>Gemerkter Zustand des Projekts AProject.</summary>
    function StateOf(const AProject: string): TAtlasIssuesState;
    /// <summary>Zustand AState des Projekts AProject speichern.</summary>
    procedure SaveState(const AProject: string; const AState: TAtlasIssuesState);
    /// <summary>Branch des Projekts AProject; '' ohne Versionsverwaltung.</summary>
    function BranchOf(const AProject: string): string;
    /// <summary>Kennung des aktuellen Issues im Projekt des Bereichs; '' ohne.</summary>
    function ActiveKey: string;
    /// <summary>Tracker des aktiven Projekts der IDE, sonst des Bereichs; nil ohne Tracker.</summary>
    function ActiveTarget(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
    /// <summary>„Beginnen“ gerade möglich (Bereich an, kein Beginnen läuft, Projekt vorhanden)?</summary>
    function CanStart: Boolean;
    /// <summary>Kann der Benutzer das Token hinterlegen (Einstellung an, Haken gesetzt)?</summary>
    function CanEnterCredentials: Boolean;
    /// <summary>Kann der Benutzer dem Projekt einen Tracker zuordnen?</summary>
    function CanAssign: Boolean;
    /// <summary>Gehört dem Aufrufer; Stop setzt nil.</summary>
    property Welcome: IAtlasTrackerWelcome read FWelcome write FWelcome;
    /// <summary>Ist „Meine Issues“ gestartet?</summary>
    property Started: Boolean read FStarted write FStarted;
    /// <summary>Haken der Komposition.</summary>
    property Hooks: TAtlasIdeIssuesHooks read FHooks write FHooks;
    /// <summary>Hinweis der Kachel.</summary>
    property Notice: TAtlasIssuesNotice read FNotice write FNotice;
    /// <summary>Filter der Kachel.</summary>
    property Filter: TAtlasIssuesFilter read FFilter write FFilter;
    /// <summary>Projekt, in dem „Beginnen“ läuft; sperrt ein zweites.</summary>
    property StartProject: string read FStartProject write FStartProject;
    /// <summary>Projekt, dessen Abfrage läuft.</summary>
    property QueryProject: string read FQueryProject write FQueryProject;
    /// <summary>Der Besitzer; Stop setzt nil (löst den Ring).</summary>
    property Actions: IAtlasIdeIssuesActions read FActions write FActions;
    /// <summary>Gezeigte Tracker-Projekte und Branches eigener Arbeitskopien.</summary>
    property Selection: TAtlasIdeIssuesSelection read FSelection;
    /// <summary>Zeile in die Meldungsansicht (Messages.Say).</summary>
    property Messages: TAtlasMessageSink read FMessage;
  end;

implementation

uses
  Winapi.Windows,
  System.DateUtils,
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Settings,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Projects,
  Atlas.IDE.Tracker.Issues.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

const
  cAppFolder = 'Atlas';
  cIssuesFolder = 'issues';
  cLocalAppData = 'LOCALAPPDATA';

{ TAtlasIssuesCachedTarget }

class function TAtlasIssuesCachedTarget.Empty: TAtlasIssuesCachedTarget;
begin
  Result := Default(TAtlasIssuesCachedTarget);
  Result.Target := TAtlasTrackerTarget.Create('', '', '', '');
  Result.Queries := nil;
  Result.QueryIndex := -1;
end;

{ TAtlasIssuesNotice }

class function TAtlasIssuesNotice.Create(const AProject, AText: string; AFailed: Boolean): TAtlasIssuesNotice;
begin
  Result.Project := AProject;
  Result.Text := AText;
  Result.Failed := AFailed;
end;

{ TAtlasIdeIssuesTargets }

class function TAtlasIdeIssuesTargets.Resolve(const AProject: string): TAtlasIssuesCachedTarget;
var
  mTeam: TAtlasTrackerTarget;
  mSettings: TAtlasTrackerIssuesValues;
  mResolution: TAtlasTrackerResolution;
  mConnections: TArray<TAtlasTrackerConnection>;
begin
  Result := TAtlasIssuesCachedTarget.Empty;
  if AProject = '' then
  begin
    Exit;
  end;
  try
    mTeam := TAtlasTrackerTarget.Create('', '', '', '');
    if Assigned(TAtlasTrackerViews.Services.TeamTracker) then
    begin
      mTeam := TAtlasTrackerViews.Services.TeamTracker(AProject);
    end;
    mSettings := TAtlasTrackerIssuesSettings.Current;
    mConnections := TAtlasTrackerConnections.Read(mSettings.IssuesConnections);
    // .atlas vor der persönlichen Zuordnung (.dproj, geöffnete .groupproj, längster Ordner).
    mResolution := TAtlasTrackerProjects.Resolve(mTeam, TAtlasTrackerProjects.Read(mSettings.IssuesProjects),
      mConnections, AProject, TAtlasIdeFiles.GroupOfProject(AProject));
    Result.Target := TAtlasMyIssues.TargetFor(mResolution, mSettings.IssuesTracker, '');
    // Sprache der Oberfläche (#1263): Vorgabe „Mir zugewiesen“ in der Sprache, die „Prüfen“ erkannt hat.
    Result.Target.Language := TAtlasTrackerConnections.LanguageOf(mConnections, Result.Target);
    if mResolution.Found then
    begin
      Result.Connection := mResolution.Connection.Name;
    end;
    Result.Queries := TAtlasQueryChoice.OwnQueries(mSettings, Result.Target, Result.Connection);
  except
    // .atlas nicht lesbar: ohne Tracker.
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
end;

class function TAtlasIdeIssuesTargets.TrackerOf(const AProject: string; out AConnection: string):
  TAtlasTrackerTarget;
var
  mCached: TAtlasIssuesCachedTarget;
begin
  mCached := Resolve(AProject);
  AConnection := mCached.Connection;
  Result := mCached.Target;
  // Die Abfrage gehört zu „Meine Issues“, nicht zum Anlegen.
  Result.Query := '';
end;

class function TAtlasIdeIssuesTargets.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasIdeIssuesTargets.IssuesFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(GetEnvironmentVariable(cLocalAppData), cAppFolder), cIssuesFolder);
end;

class function TAtlasIdeIssuesTargets.Active: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePageIssues;
end;

class procedure TAtlasIdeIssuesTargets.OpenPage(const AUrl: string);
begin
  // Nur Web-Adressen aus der eingetragenen Adresse, nie etwas aus der Antwort des Trackers.
  if TAtlasTrackerProjectPick.IsWebPage(AUrl) then
  begin
    TAtlasTrackerFiles.Shell.Open(AUrl);
  end;
end;

class function TAtlasIdeIssuesTargets.IssuesOptions(APreviewAvailable: Boolean): TAtlasIssuesOptions;
var
  mIssues: TAtlasTrackerIssuesValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mIssues := TAtlasTrackerIssuesSettings.From(mSettings);
  Result := TAtlasIssuesOptions.Create(TAtlasMyIssues.StartOf(mIssues.IssuesStart),
    mIssues.IssuesBranchPattern, mSettings.IssuesBranchBase,
    mIssues.IssuesCommitPattern);
  Result.Preview := mIssues.IssuesPreview and APreviewAvailable;
  Result.Tags := mSettings.IssuesTags;
end;

class function TAtlasIdeIssuesTargets.ConnectionTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := TAtlasTrackerProjectPick.ServerTargets(TAtlasTrackerConnections.Read(
    TAtlasTrackerIssuesSettings.Current.IssuesConnections));
end;

class function TAtlasIdeIssuesTargets.LinkTargets: TArray<TAtlasTrackerTarget>;
var
  mSettings: TAtlasTrackerIssuesValues;
begin
  mSettings := TAtlasTrackerIssuesSettings.Current;
  Result := TAtlasTrackerProjectPick.LinkTargets(TAtlasTrackerProjects.Read(mSettings.IssuesProjects),
    TAtlasTrackerConnections.Read(mSettings.IssuesConnections));
end;

/// <summary>Aktives Projekt der IDE als Projektdatei; '' ohne bzw. wenn es nicht lesbar ist.</summary>
function IdeProject: string;
begin
  Result := '';
  try
    Result := TAtlasIdeFiles.ActiveProjectFile;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
  if (Result <> '') and Assigned(TAtlasTrackerViews.Services.ProjectFileOf) then
  begin
    Result := TAtlasTrackerViews.Services.ProjectFileOf(Result);
  end;
end;

{ TAtlasIdeIssuesSelection }

constructor TAtlasIdeIssuesSelection.Create(AOwner: TAtlasIdeIssuesContext);
var
  mOwner: TAtlasIdeIssuesContext;
begin
  inherited Create;
  FOwner := AOwner;
  FOrder := TAtlasMergeOrder.Updated;
  FFilter := TAtlasMergeFilter.None;
  FFilter.OpenOnly := True;
  mOwner := AOwner;
  FHeads := TAtlasIdeTrackerWorkingCopies.CreateHeads(
    procedure
    begin
      mOwner.Changed;
    end);
  FChoice := TAtlasQueryChoice.Create(TAtlasIdeIssuesTargets.IssuesFolder);
end;

destructor TAtlasIdeIssuesSelection.Destroy;
begin
  // Eine laufende Abfrage hält den Zwischenspeicher, meldet aber nichts mehr.
  FHeads.Stop;
  FHeads := nil;
  FChoice.Free;
  inherited;
end;

function TAtlasIdeIssuesSelection.CurrentProject: string;
begin
  Result := '';
  if not FOwner.Started then
  begin
    Exit;
  end;
  // „Alle“ (#1928): die zuletzt bediente Gruppe, sonst die erste.
  if AllMode then
  begin
    Result := TAtlasTrackerProjectPick.FocusedProject(Projects, FFocus);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
  // Fest gewähltes Tracker-Projekt (#1927): Zustand und Auflösung über den Pfad seiner Zeile.
  if not TAtlasTrackerProjectPick.ChosenProject(Choices, ChosenKey, Result) then
  begin
    Result := AutomaticProject;
  end;
end;

function TAtlasIdeIssuesSelection.AutomaticProject: string;
var
  mProjects: TArray<TAtlasWelcomeProject>;
  mProject: TAtlasWelcomeProject;
  mActive: string;
begin
  Result := '';
  if FOwner.Started and (FOwner.Welcome <> nil) then
  begin
    Result := FOwner.Welcome.Selected;
  end;
  if not FOwner.Started or (FOwner.Welcome = nil) or (Result <> '') then
  begin
    Exit;
  end;
  mProjects := FOwner.Welcome.Projects;
  mActive := IdeProject;
  Result := mActive;
  for mProject in mProjects do
  begin
    if (mActive <> '') and (SummaryNormalizedPath(mProject.Project) =
      SummaryNormalizedPath(mActive)) then
    begin
      Exit(mProject.Project);
    end;
  end;
  if (mActive = '') and (Length(mProjects) > 0) then
  begin
    Result := mProjects[0].Project;
  end;
end;

class function TAtlasIdeIssuesSelection.Choices: TArray<TAtlasTrackerChoice>;
var
  mSettings: TAtlasTrackerIssuesValues;
begin
  Result := nil;
  try
    mSettings := TAtlasTrackerIssuesSettings.Current;
    Result := TAtlasTrackerProjects.Choices(TAtlasTrackerProjects.Read(mSettings.IssuesProjects),
      TAtlasTrackerConnections.Read(mSettings.IssuesConnections));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
end;

class function TAtlasIdeIssuesSelection.ChosenKey: string;
var
  mSettings: TAtlasTrackerIssuesValues;
  mChoices: TArray<TAtlasTrackerChoice>;
begin
  mSettings := TAtlasTrackerIssuesSettings.Current;
  mChoices := nil;
  // Die Zeilen nur lesen, wenn eine einzelne gemerkt ist.
  if mSettings.IssuesProjectPicker and (mSettings.IssuesWelcomeProject <> '') and
    not TAtlasTrackerProjectPick.CoversAll(mSettings.IssuesWelcomeProject) then
  begin
    mChoices := Choices;
  end;
  Result := TAtlasTrackerProjectPick.ChosenKey(mSettings.IssuesProjectPicker, mSettings.IssuesWelcomeProject,
    mSettings.IssuesAllProjects, mSettings.IssuesAllTogether, mChoices);
end;

procedure TAtlasIdeIssuesSelection.Choose(const AKey: string);
var
  mSettings: TAtlasTrackerIssuesValues;
begin
  mSettings := TAtlasTrackerIssuesSettings.Stored;
  if mSettings.IssuesWelcomeProject = AKey then
  begin
    Exit;
  end;
  mSettings.IssuesWelcomeProject := AKey;
  TAtlasTrackerIssuesSettings.Update(mSettings);
  FOwner.ForgetTargets;
  FOwner.Changed;
end;

class function TAtlasIdeIssuesSelection.AllMode: Boolean;
begin
  Result := TAtlasTrackerProjectPick.CoversAll(ChosenKey);
end;

class function TAtlasIdeIssuesSelection.TogetherMode: Boolean;
begin
  Result := ChosenKey = TAtlasTrackerProjects.cTogetherKey;
end;

procedure TAtlasIdeIssuesSelection.SetTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
begin
  FOrder := AOrder;
  FFilter := AFilter;
  FOwner.Changed;
end;

function TAtlasIdeIssuesSelection.Projects: TArray<string>;
begin
  if AllMode then
  begin
    Result := TAtlasTrackerProjectPick.Projects(TAtlasTrackerProjects.cAllKey, '', Choices);
    Exit;
  end;
  Result := TAtlasTrackerProjectPick.Projects('', CurrentProject, nil);
end;

function TAtlasIdeIssuesSelection.Known: TArray<string>;
var
  mProject: TAtlasWelcomeProject;
  mChoice: TAtlasTrackerChoice;
begin
  Result := nil;
  if not FOwner.Started then
  begin
    Exit;
  end;
  if FOwner.Welcome <> nil then
  begin
    for mProject in FOwner.Welcome.Projects do
    begin
      Result := Result + [mProject.Project];
    end;
  end;
  Result := Result + [CurrentProject];
  for mChoice in Choices do
  begin
    Result := Result + [mChoice.Match];
  end;
end;

procedure TAtlasIdeIssuesSelection.Focus(const AProject: string);
begin
  FFocus := AProject;
end;

function TAtlasIdeIssuesSelection.TargetsOf(const AProjects: TArray<string>): TArray<TAtlasTrackerTarget>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AProjects));
  for mIndex := 0 to High(AProjects) do
  begin
    Result[mIndex] := FOwner.TargetOf(AProjects[mIndex]);
  end;
end;

function TAtlasIdeIssuesSelection.ProjectOf(const ATarget: TAtlasTrackerTarget): string;
var
  mProjects: TArray<string>;
begin
  mProjects := TArray<string>.Create(CurrentProject) + Projects;
  Result := TAtlasMyIssuesPlan.ProjectOfTracker(mProjects, TargetsOf(mProjects), ATarget);
end;

function TAtlasIdeIssuesSelection.StartProjectOf(const ATarget: TAtlasTrackerTarget;
  const ADialogProject: string): string;
var
  mProjects: TArray<string>;
begin
  // Aus einer Notiz kann der Dialog zu einem Projekt offen sein, das der Bereich nicht zeigt.
  mProjects := TArray<string>.Create(CurrentProject, IdeProject, AutomaticProject) + Projects +
    TArray<string>.Create(ADialogProject);
  Result := TAtlasMyIssuesPlan.StartProject(mProjects, TargetsOf(mProjects), ATarget, ADialogProject);
end;

function TAtlasIdeIssuesSelection.FocusOn(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mProject: string;
begin
  mProject := ProjectOf(ATarget);
  Result := mProject <> '';
  if Result then
  begin
    Focus(mProject);
  end;
end;

function TAtlasIdeIssuesSelection.ActiveKeyOf(const AProject: string): string;
var
  mTarget: TAtlasTrackerTarget;
  mCurrent: TAtlasActiveIssue;
begin
  Result := '';
  if AProject = '' then
  begin
    Exit;
  end;
  mTarget := FOwner.TargetOf(AProject);
  mCurrent := TAtlasMyIssues.Effective(FOwner.StateOf(AProject), mTarget.Provider, mTarget.Project,
    FOwner.BranchOf(AProject));
  if mCurrent.Active then
  begin
    Result := mCurrent.Key;
  end;
end;

function TAtlasIdeIssuesSelection.VcsKindOf(const AProject: string): TAtlasVcsKind;
var
  mHead: TAtlasTrackerWorkingHead;
begin
  Result := TAtlasVcsKind.None;
  if (AProject <> '') and TAtlasIdeTrackerWorkingCopies.HasOwnFolders(AProject) then
  begin
    if OwnHeadOf(AProject, mHead) then
    begin
      Result := mHead.Kind;
    end;
    Exit;
  end;
  if FOwner.Welcome <> nil then
  begin
    Result := TAtlasMyIssues.VcsKindOf(FOwner.Welcome.VcsOf(AProject).Kind);
  end;
end;

procedure TAtlasIdeIssuesSelection.ForgetHead(const AFolder: string);
begin
  if (FHeads <> nil) and (AFolder <> '') then
  begin
    FHeads.Forget(AFolder);
  end;
end;

function TAtlasIdeIssuesSelection.OwnHeadOf(const AProject: string; out AHead: TAtlasTrackerWorkingHead):
  Boolean;
begin
  Result := (FHeads <> nil) and FHeads.HeadOf(TAtlasIdeTrackerWorkingCopies.FolderOf(AProject), AHead);
end;

procedure TAtlasIdeIssuesSelection.AddChoices(var AView: TAtlasIssuesView);
var
  mChoices: TArray<TAtlasTrackerChoice>;
begin
  AView.ProjectPicker := TAtlasTrackerIssuesSettings.Current.IssuesProjectPicker;
  AView.AllProjects := TAtlasTrackerIssuesSettings.Current.IssuesAllProjects;
  AView.AllTogether := TAtlasTrackerIssuesSettings.Current.IssuesAllTogether;
  mChoices := Choices;
  AView.ProjectChoices := mChoices;
  AView.ProjectKey := ChosenKey;
  AView.AutomaticName := FOwner.ProjectName(AutomaticProject);
  // Fest gewählt: Titel „Meine Issues · <Verbindung · Projekt>“ (die Kachel fragt dasselbe, TAtlasIdeIssuesTitle).
  AView.ProjectName := TAtlasMyIssuesPlan.ChosenName(mChoices, AView.ProjectKey, AView.ProjectName);
end;

function TAtlasIdeIssuesSelection.ExtraOf(const AProject: string): string;
begin
  Result := '';
  if not AllMode then
  begin
    Result := FChoice.ExtraOf(AProject);
  end;
end;

procedure TAtlasIdeIssuesSelection.Narrow(const AText: string);
var
  mProject: string;
begin
  mProject := CurrentProject;
  FChoice.Narrow(mProject, AText);
  FOwner.ForgetTarget(mProject);
  FOwner.Changed;
end;

procedure TAtlasIdeIssuesSelection.Complete(const AProject: string; const AState: TAtlasIssuesState;
  var ACached: TAtlasIssuesCachedTarget);
begin
  ACached.QueryIndex := FChoice.Choose(TAtlasSettings.Current, AState.Selected, ACached.Target, ACached.Queries);
  // Bei „Alle“ gibt es keine Zeile für den Filter.
  if not AllMode then
  begin
    ACached.Target.Query := FChoice.Narrowed(AProject, FOwner.ProviderOf(ACached.Target.Provider), ACached.Target);
  end;
end;

{ TAtlasIdeIssuesContext }

constructor TAtlasIdeIssuesContext.Create(AWelcome: IAtlasTrackerWelcome; const AMessage: TProc<string>);
begin
  inherited Create;
  FWelcome := AWelcome;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FStates := TDictionary<string, TAtlasIssuesState>.Create;
  FTargets := TDictionary<string, TAtlasIssuesCachedTarget>.Create;
  FSelection := TAtlasIdeIssuesSelection.Create(Self);
end;

destructor TAtlasIdeIssuesContext.Destroy;
begin
  FSelection.Free;
  FTargets.Free;
  FStates.Free;
  inherited;
end;

procedure TAtlasIdeIssuesContext.Changed;
begin
  if FStarted and (FWelcome <> nil) then
  begin
    FWelcome.TileChanged(cTileId);
  end;
end;

function TAtlasIdeIssuesContext.ProjectName(const AProject: string): string;
begin
  Result := '';
  if FWelcome <> nil then
  begin
    Result := FWelcome.NameOf(AProject);
  end;
end;

function TAtlasIdeIssuesContext.TargetOf(const AProject: string): TAtlasTrackerTarget;
begin
  Result := CachedTargetOf(AProject).Target;
end;

function TAtlasIdeIssuesContext.CachedTargetOf(const AProject: string): TAtlasIssuesCachedTarget;
var
  mKey: string;
begin
  Result := TAtlasIssuesCachedTarget.Empty;
  if AProject = '' then
  begin
    Exit;
  end;
  // .atlas nicht bei jedem Zeichnen lesen.
  mKey := SummaryNormalizedPath(AProject);
  if FTargets.TryGetValue(mKey, Result) and (GetTickCount64 - Result.Tick < cTargetCacheMs) then
  begin
    Exit;
  end;
  Result := TAtlasIdeIssuesTargets.Resolve(AProject);
  FSelection.Complete(AProject, StateOf(AProject), Result);
  Result.Tick := GetTickCount64;
  FTargets.AddOrSetValue(mKey, Result);
end;

procedure TAtlasIdeIssuesContext.ForgetTargets;
begin
  FTargets.Clear;
end;

procedure TAtlasIdeIssuesContext.ForgetTarget(const AProject: string);
begin
  FTargets.Remove(SummaryNormalizedPath(AProject));
end;

function TAtlasIdeIssuesContext.ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if Assigned(FHooks.Provider) and (AName <> '') then
  begin
    Result := FHooks.Provider(AName);
  end;
end;

function TAtlasIdeIssuesContext.TransportOf(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
var
  mFactory: TAtlasTrackerTransportHook;
begin
  Result := nil;
  // Einmal lesen: Stop setzt die Hooks im Hauptthread zurück.
  mFactory := FHooks.Transport;
  if Assigned(mFactory) and (AProvider <> nil) then
  begin
    Result := mFactory(AProvider, ATarget);
  end;
end;

function TAtlasIdeIssuesContext.StateOf(const AProject: string): TAtlasIssuesState;
var
  mKey: string;
  mSummary: TAtlasProjectSummary;
begin
  Result := TAtlasIssuesState.Empty;
  if AProject = '' then
  begin
    Exit;
  end;
  mKey := SummaryNormalizedPath(AProject);
  if FStates.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  if (FWelcome <> nil) and FWelcome.LoadSummary(AProject, mSummary) then
  begin
    TAtlasMyIssues.Read(mSummary, Result);
  end;
  FStates.AddOrSetValue(mKey, Result);
end;

procedure TAtlasIdeIssuesContext.SaveState(const AProject: string; const AState: TAtlasIssuesState);
var
  mState: TAtlasIssuesState;
begin
  if AProject = '' then
  begin
    Exit;
  end;
  mState := AState;
  FStates.AddOrSetValue(SummaryNormalizedPath(AProject), mState);
  if FWelcome <> nil then
  begin
    FWelcome.UpdateSummary(AProject,
      procedure(var ASummary: TAtlasProjectSummary)
      begin
        TAtlasMyIssues.Write(ASummary, mState);
      end);
  end;
end;

function TAtlasIdeIssuesContext.BranchOf(const AProject: string): string;
var
  mHead: TAtlasTrackerWorkingHead;
begin
  Result := '';
  // Eigene Arbeitskopien (#1926): Branch dort, im Hintergrund abgefragt.
  if (AProject <> '') and TAtlasIdeTrackerWorkingCopies.HasOwnFolders(AProject) then
  begin
    if FSelection.OwnHeadOf(AProject, mHead) then
    begin
      Result := mHead.Branch;
    end;
    Exit;
  end;
  if FWelcome <> nil then
  begin
    Result := FWelcome.VcsOf(AProject).Branch;
  end;
end;

function TAtlasIdeIssuesContext.ActiveKey: string;
begin
  Result := FSelection.ActiveKeyOf(FSelection.CurrentProject);
end;

function TAtlasIdeIssuesContext.ActiveTarget(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
var
  mProject: string;
begin
  // Das aktive Projekt der IDE, sonst das des Bereichs; Tracker wie im Bereich (.atlas, sonst Zuordnung #1261).
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if mProject = '' then
  begin
    mProject := FSelection.CurrentProject;
  end;
  ATarget := TAtlasIdeIssuesTargets.Resolve(mProject).Target;
  Result := ProviderOf(ATarget.Provider);
  if ATarget.Server = '' then
  begin
    Result := nil;
  end;
end;

function TAtlasIdeIssuesContext.CanStart: Boolean;
begin
  Result := FStarted and TAtlasIdeIssuesTargets.Active and (FStartProject = '') and
    (FSelection.CurrentProject <> '');
end;

function TAtlasIdeIssuesContext.CanEnterCredentials: Boolean;
begin
  Result := FStarted and TAtlasTrackerIssuesSettings.Current.TrackerLogin and Assigned(FHooks.Credentials);
end;

function TAtlasIdeIssuesContext.CanAssign: Boolean;
begin
  Result := FStarted and Assigned(FHooks.AssignProject);
end;

end.
