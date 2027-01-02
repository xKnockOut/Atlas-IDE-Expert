/// <summary>„Meine Issues“ aus Sicht der Shell: Haken, Sitzung, Befehle, Kacheln und Dienste für andere
/// Module.</summary>
/// <remarks>
/// - TAtlasIdeIssuesHooks: was die Sitzung von IDE und Zugang braucht.
/// - IAtlasIssuesSession: Start, Stop und Auskunft; umgesetzt in
///   Atlas.IDE.Tracker.Issues.Providers.Session.
/// - IAtlasIssuesCommands, IAtlasIssuesTiles, IAtlasIssuesTests und
///   IAtlasIssuesOffers: ihre Teile. Jeder hält die Sitzung.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Session;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Contract.IssueLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueQueries,
  Atlas.IDE.Tracker.Issues.Contract.IssueWork,
  Atlas.IDE.Tracker.Issues.Contract.KnownErrors,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type

  /// <summary>Zusatzfeld im Statusfeld setzen; AText '' entfernt es.</summary>
  TAtlasIdeTimeStatus = reference to procedure(const AText, AHint: string; const AOnClick: TProc<TPoint>);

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
    /// <summary>Nach „Jetzt abfragen“ oder einem neuen Token: auch die offenen Issues zu den Units (#2139) und die
    /// Zahlen an der unit-Zeile (#2440) neu holen.</summary>
    Requeried: TProc;
    /// <summary>Tests der Projektgruppe aus dem Modul Tests (#2644); nil ohne das Modul.</summary>
    TestCatalog: TFunc<IAtlasTestCatalog>;
    /// <summary>„Meine Issues“ auf ein Tag eingrenzen und auf der Startseite zeigen (#3803); False, wenn es die Kachel
    /// gerade nicht gibt oder sie den Tracker nicht zeigen kann.</summary>
    FilterTag: TAtlasTagFilterHook;
  end;

  /// <summary>Befehle der Menüs, des Editors und der übrigen Teile an „Meine Issues“.</summary>
  IAtlasIssuesCommands = interface
    ['{9E5B71C3-0A4D-4F86-B2D7-43C8E1F6A05B}']
    /// <summary>Issue AKey zeigen: Vorschau „Atlas-Issue“ mit issues.preview, sonst im Browser.</summary>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Seite des Issues AKey im Browser.</summary>
    procedure BrowseIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>„Beginnen“ für AKey im Projekt mit dem Tracker ATarget.</summary>
    procedure StartIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Liste auf AIssues beschränken; ACaption steht in der Filterzeile.</summary>
    procedure SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Kachel auf das Tag ATag des Trackers ATarget eingrenzen (#3803); False, wenn sie ihn nicht zeigen
    /// kann.</summary>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    /// <summary>Befehl Atlas.IssueShow (#1264): Kennung abfragen und das Issue zeigen.</summary>
    procedure ShowPreviewPrompt;
    /// <summary>Befehl Atlas.IssueAttach (#1276): Dialog „An Issue anhängen“.</summary>
    procedure AttachPrompt;
    /// <summary>Fenster „Atlas-Board“ zeigen; nichts ohne Board.</summary>
    procedure ShowBoard;
    /// <summary>Fenster „Atlas-Ablauf“ zeigen; nichts ohne Ablauf.</summary>
    procedure ShowFlowMap;
    /// <summary>Offene Zeiten zeigen (#1267).</summary>
    procedure ShowTimeOpen;
    /// <summary>Befehl Atlas.TrackerLogin: Zugang für den Tracker des aktiven Projekts.</summary>
    procedure EnterCredentials;
    /// <summary>Ist „Issue anlegen“ (#1268) eingeschaltet und möglich?</summary>
    function CanCreateIssue: Boolean;
    /// <summary>„Issue anlegen“ mit der Stelle im Editor.</summary>
    procedure CreateIssue;
  end;

  /// <summary>Kacheln des Moduls auf der Willkommensseite: Kennung und Platz.</summary>
  TAtlasTrackerTileIds = record
  public const
    /// <summary>„Meine Issues“.</summary>
    cIssues = 'atlas.issues';
    /// <summary>Platz von „Meine Issues“.</summary>
    cIssuesOrder = 26;
    /// <summary>„Sprint“ (#1277).</summary>
    cSprint = 'atlas.sprint';
    /// <summary>Platz von „Sprint“.</summary>
    cSprintOrder = 27;
    /// <summary>„Versionen“ bzw. „Meilensteine“.</summary>
    cVersions = 'atlas.versions';
    /// <summary>Platz von „Versionen“.</summary>
    cVersionsOrder = 28;
  end;

  /// <summary>Quellen der Kacheln; die Sitzung lebt, solange eine Kachel sie hält.</summary>
  IAtlasIssuesTiles = interface
    ['{2C9A4F7E-61B8-4D05-8F3A-B7E20C5D9416}']
    /// <summary>Titel der Kachel „Meine Issues“, mit Punkt bei neuen Änderungen (#1271).</summary>
    function Title: string;
    /// <summary>Zeigt die Willkommensseite „Meine Issues“ (welcomePage.issues)?</summary>
    function IssuesActive: Boolean;
    /// <summary>Quelle der Kachel „Meine Issues“.</summary>
    function Issues: IAtlasIssuesSource;
    /// <summary>Ist die Kachel „Sprint“ eingeschaltet, und läuft ihre Steuerung?</summary>
    function SprintActive: Boolean;
    /// <summary>Quelle der Kachel „Sprint“; nil vor Start und nach Stop.</summary>
    function Sprint: IAtlasSprintSource;
    /// <summary>Ist die Kachel „Versionen“ eingeschaltet, und läuft ihre Steuerung?</summary>
    function VersionsActive: Boolean;
    /// <summary>Quelle der Kachel „Versionen“; nil vor Start und nach Stop.</summary>
    function Versions: IAtlasTrackerVersionsSource;
  end;

  /// <summary>Tests zu den Punkten der Checkliste (#2644) und die Prüfung beim Beenden (#2053).</summary>
  IAtlasIssuesTests = interface
    ['{70D3C6E9-B25A-4817-9C4F-E61A8F0D7B23}']
    /// <summary>Testliste des Moduls Tests kam oder ging.</summary>
    procedure Refresh;
    /// <summary>Ein Testlauf ist zu Ende: Ergebnisse an den Punkten der Checkliste.</summary>
    procedure ChecklistFinished;
    /// <summary>Ein Testlauf ist zu Ende: Prüfung beim Beenden.</summary>
    procedure FinishCheckFinished;
    /// <summary>Betroffene Tests von „Prüfen“ (#2126); nil, solange es „Prüfen“ nicht gibt.</summary>
    function Review: IAtlasReviewTests;
  end;

  /// <summary>Dienste der Sitzung für andere Module; nach Detach antworten sie leer.</summary>
  IAtlasIssuesOffers = interface
    ['{F4178D2A-5E93-4C60-A1BB-0D62E97C3F58}']
    /// <summary>Aktives Issue und Zustand für den Arbeitsstand je Issue (#2052).</summary>
    function Work: IAtlasTrackerIssueWork;
    /// <summary>Notizen an Issues weitergeben (#3336).</summary>
    function Handoff: IAtlasTrackerIssueHandoff;
    /// <summary>Abfragen für eigene Kacheln (#3807).</summary>
    function Queries: IAtlasTrackerIssueQueries;
    /// <summary>Bekannte Fehler beim Exception-Halt (#2460).</summary>
    function KnownErrors: IAtlasTrackerKnownErrors;
    /// <summary>Adressen für Issue-Links in Begründungen (#1123).</summary>
    function Links: IAtlasTrackerIssueLinks;
    /// <summary>„Issue anlegen“ aus Funden, Absturz und Fehlerberichten.</summary>
    function NewIssue: IAtlasNewIssueEntry;
    /// <summary>Löst alle von der Sitzung; danach kommt kein Rückruf mehr. Die Sitzung muss noch laufen.</summary>
    procedure Detach;
  end;

  /// <summary>Laufendes „Meine Issues“ mit „Issue anlegen“. Nur im Hauptthread.</summary>
  IAtlasIssuesSession = interface
    ['{A83F5C07-4D1E-4B92-8E6C-19B7D240FA35}']
    /// <summary>Dienste, Statuszeile und Takt anmelden, danach „Issue anlegen“.</summary>
    procedure Start;
    /// <summary>Zuerst „Issue anlegen“, dann alles andere abmelden; wartet kurz auf laufende Anfragen. Danach
    /// wirkungslos.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen oder anderem Projekt: Sichtbarkeit, Titel und Inhalt neu.</summary>
    procedure Refresh;
    /// <summary>„Jetzt abfragen“.</summary>
    procedure QueryNow;
    /// <summary>Token des Trackers eingetragen oder entfernt: Rechte und Sperren (#2437) neu lesen.</summary>
    procedure AccessChanged;
    /// <summary>Tracker des aktiven Projekts bzw. der Kachel, ohne Netz; False ohne.</summary>
    function CodeTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Tracker aus Einstellungen und Projekt, deren Links Atlas erkennt.</summary>
    function LinkTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Zeigt die Kachel alle Tracker-Projekte statt eines einzelnen?</summary>
    function ShowsAll: Boolean;
    /// <summary>Tracker des in der Kachel gewählten Projekts, mit Abfrage.</summary>
    function ShownTarget: TAtlasTrackerTarget;
    /// <summary>Ist „Beginnen“ möglich?</summary>
    function CanStart: Boolean;
    /// <summary>Eine Suche bei ATarget aus dem gemeinsamen Limit aller Zählungen nehmen; False, wenn es gerade
    /// verbraucht ist.</summary>
    function TakeSearch(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Ist die Leiste „offene Issues nennen diese Unit“ (#2139) zu AUnitName im Projekt AProject
    /// ausgeblendet?</summary>
    function MentionHidden(const AProject, AUnitName: string): Boolean;
    /// <summary>Diese Leiste aus- (AHidden) oder einblenden und merken; False, wenn sich nichts ändert.</summary>
    function HideMention(const AProject, AUnitName: string; AHidden: Boolean): Boolean;
    /// <summary>Kurzabfragen der Vorschau; nil ohne.</summary>
    function Lookups: IAtlasIssueLookups;
    /// <summary>Pull Requests zu Commits (#2588); nil ohne.</summary>
    function CommitPulls: IAtlasCommitPulls;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne.</summary>
    function PaletteSearch: IAtlasIssuePaletteSearch;
    /// <summary>Befehle an die Sitzung.</summary>
    function Commands: IAtlasIssuesCommands;
    /// <summary>Quellen der Kacheln.</summary>
    function Tiles: IAtlasIssuesTiles;
    /// <summary>Testläufe an die Sitzung.</summary>
    function Tests: IAtlasIssuesTests;
    /// <summary>Neue Dienste für andere Module; der Aufrufer löst sie vor Stop mit Detach.</summary>
    function NewOffers: IAtlasIssuesOffers;
  end;

implementation

end.
