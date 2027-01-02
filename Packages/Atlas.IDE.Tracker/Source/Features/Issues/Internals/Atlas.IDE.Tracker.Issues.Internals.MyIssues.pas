/// <summary>Bereich „Meine Issues“ ohne VCL: was abgefragt wird, wann, was der Bereich zeigt und was „Beginnen“
/// tut.</summary>
/// <remarks>
/// Bereich „Meine Issues“ der Willkommensseite (#765), Teil ohne VCL und Open
/// Tools API: was abgefragt wird, wann, was der Bereich zeigt, welches Issue
/// aktiv ist und was „Beginnen“ tut.
/// - Ziel: Anbieter, Adresse und Projekt aus .atlas (Abschnitt "tracker");
///   issues.tracker ersetzt den Anbieter. Ohne tracker in der .atlas gilt die
///   persönliche Zuordnung (#1261, issues.projects): Verbindung und
///   Tracker-Projekt der passenden Zeile.
/// - Abfrage (#1262): die je Projekt gewählte aus issues.queries
///   (TAtlasTrackerQueries); gemerkt wird ihre Kennung ("selected",
///   TAtlasTrackerQuery.Key) und je Kennung die Trefferzahl der letzten
///   Abfrage ("counts") für die Klappliste.
/// - Abfrage beim Anzeigen, höchstens alle cDueMinutes Minuten, Zeitlimit
///   cFetchTimeoutMs; ohne Netz bleibt der letzte Stand („Stand vom …“).
/// - Aktives Issue: mit „Beginnen“ gemerkt (Branch oder nur gemerkt); sonst
///   aus dem Namen des aktuellen Branchs (Branch → Ticket). Ein mit Branch
///   begonnenes Issue gilt nur auf diesem Branch. „Beenden“ merkt den Branch,
///   damit er das Issue nicht gleich wieder aktiviert.
/// - Gespeichert wird im Abschnitt "issues" der Projekt-Zusammenfassung
///   (#592), damit die Seite sofort den letzten Stand zeigt:
///     "issues": {"provider": "github", "server": "https://github.com",
///                "project": "owner/repo", "query": "",
///                "selected": "Mir zugewiesen", "counts": {"Mir zugewiesen": 3},
///                "attempt": "…", "error": "network", "at": "…",
///                "items": [{"key": "#753", "number": 753, "title": "…",
///                           "labels": ["plugin"], "state": "", "priority": "",
///                           "sprint": "", "assignee": "…",
///                           "assigneeUser": {"login": "…", "name": "…",
///                           "avatar": "https://…"}, "votes": 4, "updated": "…",
///                           "pr": 760, "checks": "success",
///                           "draft": false}, …],
///                "active": {"key": "#753", "title": "…", "mode": "branch",
///                           "branch": "feature/753-…", "started": "…"},
///                "endedBranch": "feature/612-…", "hook": "yes|no|foreign",
///                "gitDir": "C:\\…\\.git",
///                "ended": [{"key": "#753", "branch": "…", "at": "…",
///                           "state": "Fixed", "done": true}],
///                "reopened": [{"key": "#753", "title": "…", "state": "Open",
///                              "previous": "Fixed", "at": "…", "endedAt": "…",
///                              "branch": "…", "commentBy": "…",
///                              "commentAt": "…", "comment": "…"}],
///                "mentionsHidden": ["Shop.Kasse"],
///                "tests": [{"tracker": "…", "key": "#753", "links": […]}]}
///   (#2127, Atlas.IDE.Tracker.Issues.Internals.Reopened; #2644,
///   Atlas.IDE.Tracker.Issues.Internals.ChecklistTestStore).
///   Unbekannte Felder im Abschnitt gehen beim Schreiben verloren; die übrige
///   Datei bleibt unverändert (Format 1). Nie Zugangsdaten.
/// - Tracker-Projekt wählen (#1927) und „Alle Tracker-Projekte“ (#1928): Die
///   IDE legt die Wahl in die Ansicht (ProjectChoices, ProjectKey); bei „Alle“
///   hängt AddGroup je Tracker-Projekt höchstens APerGroup Zeilen an Items und
///   merkt Kopf, Trefferzahl und Zustand der Gruppe in Groups.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MyIssues;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestStore,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Reopened,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von „Beginnen“.</summary>
  TAtlasIssueStartOutcome = (
    /// <summary>Branch neu angelegt und ausgecheckt.</summary>
    Started,
    /// <summary>Branch gab es schon; ausgecheckt.</summary>
    Switched,
    /// <summary>Nur gemerkt (start=remember oder ohne Git/SVN).</summary>
    Remembered,
    /// <summary>Versionsverwaltung meldete einen Fehler (Reason).</summary>
    Failed,
    /// <summary>Aus dem Muster entsteht kein gültiger Branch-Name.</summary>
    InvalidName);
{$SCOPEDENUMS OFF}

  /// <summary>Trefferzahl der letzten Abfrage mit dieser Kennung (TAtlasTrackerQuery.Key, #1262).</summary>
  TAtlasIssuesQueryCount = record
    Name: string;
    Count: Integer;
  end;

  /// <summary>Abschnitt "issues" der Zusammenfassung.</summary>
  TAtlasIssuesState = record
    Provider: string;
    Server: string;
    Project: string;
    Query: string;
    /// <summary>Letzter Versuch (UTC); 0 = noch keiner.</summary>
    Attempt: TDateTime;
    Error: TAtlasCiFetchError;
    /// <summary>Letzte gelungene Abfrage (UTC); Items gelten für diesen Stand.</summary>
    At: TDateTime;
    Items: TArray<TAtlasTrackerIssue>;
    Active: TAtlasActiveIssue;
    /// <summary>Branch, dessen erkanntes Issue beendet wurde.</summary>
    EndedBranch: string;
    /// <summary>Zustimmung zum Git-Hook: '' = noch nicht gefragt, "yes", "no", "foreign" (fremder Hook).</summary>
    Hook: string;
    /// <summary>Verwaltungsordner von Git (für die Präfix-Datei des Hooks); '' ohne Git oder unbekannt.</summary>
    GitDir: string;
    /// <summary>Kennung der gewählten Abfrage (TAtlasTrackerQuery.Key, #1262); '' = erste passende.</summary>
    Selected: string;
    Counts: TArray<TAtlasIssuesQueryCount>;
    /// <summary>Counts hat der Tracker gezählt (#2440); sonst Längen von Listen mit höchstens cMaxItems.</summary>
    CountsExact: Boolean;
    /// <summary>Tracker und Tracker-Projekt, für die Counts gilt (CountFor); '' ohne Zahlen.</summary>
    CountsAt: string;
    /// <summary>Mit Atlas beendete Issues und Marken „wieder offen“ (#2127).</summary>
    Ended: TArray<TAtlasTrackerEnded>;
    Reopened: TArray<TAtlasTrackerReopen>;
    /// <summary>Units ohne Leiste „offene Issues nennen diese Unit“ (#2139).</summary>
    MentionsHidden: TArray<string>;
    /// <summary>Tests je Punkt der Checklisten (#2644).</summary>
    Tests: TArray<TAtlasIssueTestLinks>;
    /// <summary>Leerer Zustand ohne Issues.</summary>
    class function Empty: TAtlasIssuesState; static;
    /// <summary>Die Liste gehört zu ATarget (Anbieter, Server, Projekt und Abfrage gleich).</summary>
    function Matches(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Die Liste gehört zum Tracker von ATarget (Anbieter, Server und Projekt gleich), mit welcher Abfrage
    /// auch immer.</summary>
    function SameTracker(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Issue AKey in den gemerkten Issues; False ohne.</summary>
    function Find(const AKey: string; out AIssue: TAtlasTrackerIssue): Boolean;
    /// <summary>Trefferzahl der letzten Abfrage AName; -1 = noch keine.</summary>
    function CountOf(const AName: string): Integer;
    /// <summary>Anzahl ACount der Abfrage AName merken; ohne Namen nichts.</summary>
    procedure SetCount(const AName: string; ACount: Integer);
    /// <summary>Ab jetzt gelten die Trefferzahlen für ATarget: Die eines anderen Trackers oder Tracker-Projekts
    /// entfallen (Projekt neu zugeordnet, .atlas geändert).</summary>
    procedure CountFor(const ATarget: TAtlasTrackerTarget);
    /// <summary>Die Liste der Abfrage AKey hat ALength Zeilen: Trefferzahl merken. Eine volle Liste ist nur ein
    /// Teil der Treffer und ersetzt keine größere gezählte Zahl (#2440).</summary>
    procedure ListCounted(const AKey: string; ALength: Integer);
    /// <summary>Die bei AAsked gefragte Liste der Abfrage AKey mit ALength Zeilen ist da; das Projekt gehört jetzt zu
    /// ANow. Ist es ein anderer Tracker, ändert sich nichts: Die späte Liste des vorigen verwirft nicht die Zahlen des
    /// neuen.</summary>
    procedure ListTaken(const AAsked, ANow: TAtlasTrackerTarget; const AKey: string; ALength: Integer);
    /// <summary>Gezählte Trefferzahlen ACounts der Abfragen AQueries (gleicher Index; -1 = unbekannt, die alte
    /// bleibt); Zahlen anderer Abfragen entfallen. Ganz ohne Zahl ändert sich nichts.</summary>
    procedure KeepCounts(const AQueries: TArray<TAtlasTrackerQuery>; const ACounts: TArray<Integer>);
    /// <summary>Ist die Leiste für AUnitName ausgeblendet (#2139)?</summary>
    function MentionHidden(const AUnitName: string): Boolean;
    /// <summary>Leiste für AUnitName aus- bzw. einblenden; False, wenn sich nichts ändert.</summary>
    function HideMention(const AUnitName: string; AHidden: Boolean): Boolean;
  end;

  /// <summary>Was „Beginnen“ tut.</summary>
  TAtlasIssueStartPlan = record
    Mode: TAtlasIssueStart;
    Kind: TAtlasVcsKind;
    /// <summary>Name des Branchs (Git) bzw. unter ^/branches/ (SVN).</summary>
    Branch: string;
    /// <summary>Basen der Reihe nach (Git: main, dann master).</summary>
    Bases: TArray<string>;
    /// <summary>Commit-Präfix; '' = aus.</summary>
    Prefix: string;
    /// <summary>Nachricht für svn copy (#1290: aus vcs.branch.svn.message).</summary>
    Message: string;
    /// <summary>SVN-Optionen mit Kennung und Titel des Issues (#1290); BranchExists, SwitchBranch und das Anlegen
    /// ohne Dialog nutzen denselben Ort.</summary>
    Svn: TAtlasVcsSvnBranchOptions;
    /// <summary>False: kein gültiger Branch-Name aus dem Muster.</summary>
    Valid: Boolean;
  end;

  TAtlasIssueStartResult = record
    Outcome: TAtlasIssueStartOutcome;
    /// <summary>Angelegter bzw. ausgecheckter Branch.</summary>
    Branch: string;
    /// <summary>Basis, von der angelegt wurde.</summary>
    Base: string;
    /// <summary>Fehler der Versionsverwaltung bei Failed.</summary>
    Reason: TAtlasVcsOutcome;
    /// <summary>Git: Hook-Ordner und Verwaltungsordner (für Hook und Präfix-Datei); sonst ''.</summary>
    Hooks: string;
    GitDir: string;
    /// <summary>Beim Anlegen (#1288): die Schritte aus TAtlasVcsBranchPlan und wie weit sie kamen; sonst leer.
    /// </summary>
    Steps: TArray<TAtlasVcsBranchStep>;
    Run: TAtlasVcsBranchRun;
    /// <summary>SVN „frisch auschecken“ (#1290): neuer Ordner (für das Angebot, die Gruppe dort zu öffnen);
    /// sonst ''.</summary>
    CheckoutFolder: string;
    /// <summary>Angelegt: Wurzel der bisherigen Arbeitskopie (SVN „frisch auschecken“ #1290, Git worktree #1289).
    /// </summary>
    WorkingRoot: string;
    /// <summary>SVN-Externals (#1291): Der Branch hat Externals festgeschrieben bzw. mitverzweigt und die
    /// Arbeitskopie wurde umgeschaltet; danach den Index neu aufbauen.</summary>
    IndexRebuild: Boolean;
    /// <summary>Git (#1289): angelegt, aber der Push danach scheiterte (Reason nennt den Grund); der lokale
    /// Branch bleibt, Outcome ist Started.</summary>
    PushFailed: Boolean;
    /// <summary>Git: Ordner des worktree, in dem der Branch angelegt wurde ('' = in dieser Arbeitskopie; bei
    /// FolderTaken der belegte Ordner).</summary>
    Folder: string;
    /// <summary>Den Ordner für den worktree gab es schon: nichts angelegt (Outcome Failed).</summary>
    FolderTaken: Boolean;
    /// <summary>Begonnen, gewechselt oder gemerkt?</summary>
    function Succeeded: Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>#3410: Was eine weitere Arbeitskopie (issues.projects[].paths ab dem zweiten Eintrag) bei „Beginnen“
  /// bekam.</summary>
  TAtlasIssueFollowNotice = (
    /// <summary>Branch dort angelegt.</summary>
    Created,
    /// <summary>Auf den vorhandenen Branch umgeschaltet.</summary>
    Switched,
    /// <summary>SVN „frisch auschecken“: in einen eigenen Ordner ausgecheckt (Started.CheckoutFolder).</summary>
    CheckedOut,
    /// <summary>SVN „nichts“, den Branch gab es schon: nichts geändert.</summary>
    Kept,
    /// <summary>Andere Versionsverwaltung als die Haupt-Arbeitskopie: übersprungen.</summary>
    OtherKind,
    /// <summary>Lokale Änderungen, und der Branch käme an Ort und Stelle: übersprungen.</summary>
    Changes,
    /// <summary>Im Ordner ist keine Arbeitskopie.</summary>
    NoWorkingCopy,
    /// <summary>Die Versionsverwaltung meldete einen Fehler (Started.Reason).</summary>
    Failed);
{$SCOPEDENUMS OFF}

  /// <summary>#3410: Ergebnis einer weiteren Arbeitskopie nach „Beginnen“.</summary>
  TAtlasIssueFollowResult = record
    Folder: string;
    Notice: TAtlasIssueFollowNotice;
    /// <summary>Ergebnis wie bei der Haupt-Arbeitskopie; bei OtherKind, Changes und NoWorkingCopy leer.</summary>
    Started: TAtlasIssueStartResult;
  end;

  TAtlasMyIssues = class
  private
    /// <summary>Gemeinsamer Teil von Execute; AUseRequest False: Vorgabe aus TAtlasVcsBranchPlan.</summary>
    class function Start(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan; AUseRequest: Boolean;
      const ARequest: TAtlasVcsBranchRequest; const AProgress: TAtlasVcsBranchProgress): TAtlasIssueStartResult;
      static;
  public const
    cSectionName = 'issues';
    /// <summary>Höchstens so oft wird abgefragt.</summary>
    cDueMinutes = 10;
    cFetchTimeoutMs = 5000;
    /// <summary>Höchstens so viele Issues fragt und zeigt der Bereich.</summary>
    cMaxItems = cAtlasIssuesMaxItems;
    cHookYes = 'yes';
    cHookNo = 'no';
    cHookForeign = 'foreign';
    /// <summary>Kennung des aktuellen Issues im Statusfeld (#591).</summary>
    cStatusId = 'atlas.issue';
    /// <summary>Nach Server, Version, Index und Datei.</summary>
    cStatusOrder = 30;
    /// <summary>Fortschritt der Checkliste des aktuellen Issues im Statusfeld (#1273): „ATL-131 · 3/5“.</summary>
    cChecklistStatusId = 'atlas.issue.checklist';
    /// <summary>Direkt hinter dem aktuellen Issue.</summary>
    cChecklistStatusOrder = 31;
    /// <summary>Zeile „An ATL-123 anhängen …“ direkt unter dem aktuellen Issue (#1276).</summary>
    cAttachStatusId = 'atlas.issue.attach';
    cAttachStatusOrder = 31;
  public
    /// <summary>Name der Art von „Beginnen“ AStart für die Einstellungen.</summary>
    class function StartName(AStart: TAtlasIssueStart): string; static;
    /// <summary>Versionsverwaltung aus der Projekt-Zusammenfassung ("git", "svn", sonst None).</summary>
    class function VcsKindOf(const AText: string): TAtlasVcsKind; static;
    /// <summary>Umkehrung von StartName; Branch für fremde Texte.</summary>
    class function StartOf(const AText: string): TAtlasIssueStart; static;
    /// <summary>Ziel aus .atlas und den Einstellungen; ASettingTracker '' = Anbieter aus .atlas.</summary>
    class function TargetFor(const ATeamProvider, ATeamUrl, ATeamProject, ASettingTracker,
      ASettingQuery: string): TAtlasTrackerTarget; overload; static;
    /// <summary>Ziel aus der Auflösung (#1261): .atlas wie oben (ASettingTracker ersetzt den Anbieter), sonst
    /// Anbieter und Adresse der Verbindung mit dem Tracker-Projekt der Zuordnung; ohne Treffer leer.</summary>
    class function TargetFor(const AResolution: TAtlasTrackerResolution; const ASettingTracker,
      ASettingQuery: string): TAtlasTrackerTarget; overload; static;
    /// <summary>Abfrage fällig: anderes Ziel, noch keine oder letzte vor mindestens cDueMinutes; AForce immer.
    /// </summary>
    class function Due(const AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget; ANowUtc: TDateTime;
      AForce: Boolean): Boolean; static;
    /// <summary>Ergebnis einer Abfrage eintragen. Fehlgeschlagen: der ältere Stand bleibt, wenn er zum Ziel
    /// gehört.</summary>
    class procedure Recorded(var AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget; ANowUtc: TDateTime;
      AOk: Boolean; const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError); static;
    /// <summary>Issue AKey in AItems hat jetzt ACount Stimmen (#2457); False, wenn sich nichts ändert. Geändert wird
    /// eine eigene Kopie: Die Ansicht zeigt dieselben Zeilen.</summary>
    class function KeepVotes(var AItems: TArray<TAtlasTrackerIssue>; const AKey: string;
      ACount: Integer): Boolean; static;
    /// <summary>Aktives Issue: gemerkt (mit Branch nur auf diesem Branch), sonst aus ABranch erkannt (außer
    /// EndedBranch); Titel aus der Liste.</summary>
    class function Effective(const AState: TAtlasIssuesState; const AProvider, AProject,
      ABranch: string): TAtlasActiveIssue; static;
    /// <summary>Was der Bereich für ATarget aus AState zeigt.</summary>
    class function View(const AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget;
      const ABranch: string): TAtlasIssuesView; static;
    /// <summary>„Alle Tracker-Projekte“ (#1928): höchstens APerGroup Zeilen aus AGroup an AView.Items hängen und
    /// den Kopf (ACaption, AProject) an AView.Groups.</summary>
    class procedure AddGroup(var AView: TAtlasIssuesView; const ACaption, AProject: string;
      const AGroup: TAtlasIssuesView; APerGroup: Integer); static;
    /// <summary>Gruppe der Zeile AIndex; -1 ohne Gruppen.</summary>
    class function GroupOf(const AView: TAtlasIssuesView; AIndex: Integer): Integer; static;
    /// <summary>Je Abfrage aus AQueries die Trefferzahl der letzten Abfrage (-1 = noch keine), für die Klappliste
    /// (#1262).</summary>
    class function QueryCounts(const AState: TAtlasIssuesState;
      const AQueries: TArray<TAtlasTrackerQuery>): TArray<Integer>; static;
    /// <summary>Plan für „Beginnen“ auf AIssue. Ohne Git oder SVN wird nur gemerkt.</summary>
    class function PlanStart(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
      const AIssue: TAtlasTrackerIssue): TAtlasIssueStartPlan; static;
    /// <summary>„Weiterarbeiten“ (#2127): APlan auf den gemerkten Branch ABranch statt des Musters umstellen;
    /// nur bei Branch-Modus und gültigem Namen, sonst unverändert.</summary>
    class procedure ResumeOn(var APlan: TAtlasIssueStartPlan; const ABranch: string); static;
    /// <summary>#3410: Weitere Arbeitskopien mitverzweigen, wenn die Haupt-Arbeitskopie nach AMain auf dem Branch
    /// steht (angelegt oder umgeschaltet, nicht im neuen worktree) und APlan einen Branch will.</summary>
    class function Follows(const AMain: TAtlasIssueStartResult; const APlan: TAtlasIssueStartPlan): Boolean; static;
    /// <summary>#3410: Plan für eine weitere Arbeitskopie der Art AKind: derselbe Branch ABranch wie in der
    /// Haupt-Arbeitskopie, Basen ohne den Hauptbranch des Projekts (issues.branchBase gilt weiter), SVN-Ort und
    /// -Ordner nach der eigenen Arbeitskopie ({projekt} = deren Ordner).</summary>
    class function PlanFollow(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
      const AIssue: TAtlasTrackerIssue; const ABranch: string): TAtlasIssueStartPlan; static;
    /// <summary>#3410: Weitere Arbeitskopie AVcs im Ordner AFolder mitverzweigen (aus einem Hintergrund-Thread):
    /// andere Art als AMainKind und lokale Änderungen vor einem Wechsel an Ort und Stelle (Git, SVN „umschalten“)
    /// überspringen, sonst wie Execute ohne Dialog. AVcs nil = keine Arbeitskopie.</summary>
    class function Follow(const AVcs: IAtlasVersionControl; const AFolder: string; AMainKind: TAtlasVcsKind;
      const APlan: TAtlasIssueStartPlan): TAtlasIssueFollowResult; static;
    /// <summary>„Beginnen“ ausführen (aus einem Hintergrund-Thread): vorhandenen Branch auschecken, sonst mit
    /// der Vorgabe aus TAtlasVcsBranchPlan anlegen (erster vorhandener Kandidat aus APlan.Bases) und auschecken;
    /// Remember ändert nichts. Git liefert zusätzlich die Ordner für Hook und Präfix-Datei. AVcs nil = nur
    /// merken.</summary>
    class function Execute(const AVcs: IAtlasVersionControl;
      const APlan: TAtlasIssueStartPlan): TAtlasIssueStartResult; overload; static;
    /// <summary>Wie oben mit der Anfrage aus dem Dialog „Branch anlegen“ (#1288): Name und Basis aus ARequest.
    /// </summary>
    class function Execute(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
      const ARequest: TAtlasVcsBranchRequest): TAtlasIssueStartResult; overload; static;
    /// <summary>Wie oben; AProgress vor jedem Schritt (im Hintergrund-Thread).</summary>
    class function Execute(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
      const ARequest: TAtlasVcsBranchRequest; const AProgress: TAtlasVcsBranchProgress): TAtlasIssueStartResult;
      overload; static;
    /// <summary>Nach „Beginnen“: aktiv setzen, EndedBranch löschen; Marke „wieder offen“ und gemerktes Beenden des
    /// Issues entfallen (#2127).</summary>
    class procedure Started(var AState: TAtlasIssuesState; const AIssue: TAtlasTrackerIssue;
      AMode: TAtlasIssueStart; const ABranch: string; ANowUtc: TDateTime); static;
    /// <summary>„Beenden“: gemerktes Issue löschen; ein erkanntes Issue bleibt für ABranch aus.</summary>
    class procedure Ended(var AState: TAtlasIssuesState; const ABranch: string); static;
    /// <summary>Commit-Präfix für AActive nach APattern; '' ohne aktives Issue oder bei leerem Muster.</summary>
    class function CommitPrefix(const AActive: TAtlasActiveIssue; const APattern: string): string; static;
    /// <summary>Nummer aus einer Kennung ("#753" → 753, "ATL-123" → 123); 0 ohne.</summary>
    class function NumberOfKey(const AKey: string): Integer; static;
    /// <summary>Felder einer Zeile: GitHub die Labels, YouTrack Zustand, Priorität und Sprint. Mit AShowsTags zeigt
    /// die Zeile die Tags daneben (#3803): dann ohne Labels, außer das Issue kennt noch keine Tags.</summary>
    class function Fields(const AIssue: TAtlasTrackerIssue; AShowsTags: Boolean): TArray<string>; static;
    /// <summary>Abschnitt "issues" aus der Zusammenfassung; False ohne.</summary>
    class function Read(const ASummary: TAtlasProjectSummary; out AState: TAtlasIssuesState): Boolean; static;
    /// <summary>Abschnitt "issues" in die Zusammenfassung (über Raw; TAtlasProjectSummaries.ToJson behält ihn).
    /// </summary>
    class procedure Write(var ASummary: TAtlasProjectSummary; const AState: TAtlasIssuesState); static;
    /// <summary>Zustand AState als JSON.</summary>
    class function ToJson(const AState: TAtlasIssuesState): string; static;
    /// <summary>Zustand aus AJson; False bei ungültigem Text.</summary>
    class function FromJson(const AJson: string; out AState: TAtlasIssuesState): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.IDE.Tracker.Issues.Internals.Naming,
  Atlas.IDE.Tracker.Issues.Internals.StarJson,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.IDE.Tracker.Issues.Internals.UserJson,
  Atlas.Text.Json,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.VersionControl.Repository.BranchPlan;

const
  cStartNames: array[TAtlasIssueStart] of string = ('branch', 'remember');
  cMinutesPerDay = 24 * 60;
  cNumberDigits = 9;

type
  /// <summary>Ein Lauf von TAtlasMyIssues.Start in Stufen; jede Stufe liefert False, wenn der Lauf damit endet
  /// (Outcome steht dann fest).</summary>
  TAtlasIssueStartRun = record
    Vcs: IAtlasVersionControl;
    Branching: IAtlasVcsBranching;
    Plan: TAtlasIssueStartPlan;
    UseRequest: Boolean;
    Request: TAtlasVcsBranchRequest;
    Outcome: TAtlasIssueStartResult;
    class function Create(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
      AUseRequest: Boolean; const ARequest: TAtlasVcsBranchRequest): TAtlasIssueStartRun; static;
    /// <summary>Nur merken endet hier; sonst gültiger Name und Arbeitskopie mit Branches.</summary>
    function Named: Boolean;
    /// <summary>Gibt es den Branch schon, wird auf ihn geschaltet und der Lauf endet (SVN nach
    /// vcs.branch.svn.after, siehe Existing).</summary>
    function Missing: Boolean;
    /// <summary>SVN, Branch vorhanden (#3410): after = checkout holt ihn in den eigenen Ordner (eine Arbeitskopie
    /// dort wird nur übernommen, anderer Inhalt bricht ab), after = none merkt nur; die Haupt-Arbeitskopie bleibt
    /// in beiden Fällen. after = switch schaltet wie bisher um.</summary>
    procedure Existing(const ASvn: TAtlasVcsSvnBranchOptions);
    /// <summary>SVN, Branch vorhanden, after = checkout: Ort und Ordner wie beim Anlegen.</summary>
    procedure CheckoutExisting(const ASvn: TAtlasVcsSvnBranchOptions);
    /// <summary>Ohne Dialog die Vorgabe aus dem Plan (#1288): erster Kandidat, den es gibt.</summary>
    function Resolved: Boolean;
    /// <summary>Eigener Ordner (#1289): gibt es ihn schon, nichts anlegen; ohne Schritte ebenso.</summary>
    function FolderFree: Boolean;
    procedure Run(const AProgress: TAtlasVcsBranchProgress);
  end;

{ TAtlasIssueStartRun }

class function TAtlasIssueStartRun.Create(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
  AUseRequest: Boolean; const ARequest: TAtlasVcsBranchRequest): TAtlasIssueStartRun;
var
  mHooks, mGitDir: string;
begin
  Result := Default(TAtlasIssueStartRun);
  Result.Vcs := AVcs;
  Result.Plan := APlan;
  Result.UseRequest := AUseRequest;
  Result.Request := ARequest;
  Result.Outcome := Default(TAtlasIssueStartResult);
  Result.Outcome.Reason := TAtlasVcsOutcome.Ok;
  Result.Outcome.Steps := nil;
  Result.Outcome.Run.Outcome := TAtlasVcsOutcome.Ok;
  Result.Outcome.Run.Done := 0;
  Result.Outcome.Run.Failed := -1;
  Result.Branching := nil;
  if AVcs <> nil then
  begin
    Supports(AVcs, IAtlasVcsBranching, Result.Branching);
  end;
  // Git: Ordner für Hook und Präfix-Datei, auch beim bloßen Merken (das Präfix gilt dann ebenso).
  if (Result.Branching <> nil) and (AVcs.Kind = TAtlasVcsKind.Git) and
    (Result.Branching.HookFolders(mHooks, mGitDir) = TAtlasVcsOutcome.Ok) then
  begin
    Result.Outcome.Hooks := mHooks;
    Result.Outcome.GitDir := mGitDir;
  end;
end;

function TAtlasIssueStartRun.Named: Boolean;
begin
  Result := False;
  if Plan.Mode = TAtlasIssueStart.Remember then
  begin
    Outcome.Outcome := TAtlasIssueStartOutcome.Remembered;
  end
  else
  begin
    if not UseRequest then
    begin
      Request.Name := Plan.Branch;
    end;
    if not Plan.Valid or not TAtlasVcsBranchPlan.SafeName(Request.Name) then
    begin
      Outcome.Outcome := TAtlasIssueStartOutcome.InvalidName;
    end
    else
    begin
      Outcome.Branch := Request.Name;
      Outcome.Outcome := TAtlasIssueStartOutcome.Failed;
      Result := Branching <> nil;
      if not Result then
      begin
        Outcome.Reason := TAtlasVcsOutcome.NoWorkingCopy;
      end;
    end;
  end;
end;

function TAtlasIssueStartRun.Missing: Boolean;
var
  mSvn: TAtlasVcsSvnBranchOptions;
  mExists: Boolean;
begin
  // SVN sucht und schaltet am Ort aus den Optionen (#1290), an dem auch angelegt wird; mit Dialog am Ort der
  // Anfrage.
  mSvn := Plan.Svn;
  if UseRequest and (Request.Kind = TAtlasVcsKind.Svn) then
  begin
    if Request.Location <> '' then
    begin
      mSvn.Location := '^/' + Request.Location;
    end;
    mSvn.After := Request.After;
    if Request.CheckoutFolder <> '' then
    begin
      mSvn.CheckoutFolder := Request.CheckoutFolder;
    end;
  end;
  mExists := False;
  Outcome.Reason := Branching.BranchExists(Request.Name, mSvn, mExists);
  Result := (Outcome.Reason = TAtlasVcsOutcome.Ok) and not mExists;
  if (Outcome.Reason = TAtlasVcsOutcome.Ok) and mExists then
  begin
    Existing(mSvn);
  end;
end;

procedure TAtlasIssueStartRun.Existing(const ASvn: TAtlasVcsSvnBranchOptions);
begin
  if (Vcs.Kind = TAtlasVcsKind.Svn) and (ASvn.After = TAtlasVcsSvnAfter.None) then
  begin
    Outcome.Outcome := TAtlasIssueStartOutcome.Remembered;
    Exit;
  end;
  if (Vcs.Kind = TAtlasVcsKind.Svn) and (ASvn.After = TAtlasVcsSvnAfter.Checkout) then
  begin
    CheckoutExisting(ASvn);
    Exit;
  end;
  Outcome.Reason := Branching.SwitchBranch(Request.Name, ASvn);
  if Outcome.Reason = TAtlasVcsOutcome.Ok then
  begin
    Outcome.Outcome := TAtlasIssueStartOutcome.Switched;
  end;
end;

procedure TAtlasIssueStartRun.CheckoutExisting(const ASvn: TAtlasVcsSvnBranchOptions);
var
  mPath, mFolder: string;
  mStep: TAtlasVcsBranchStep;
begin
  Outcome.Reason := TAtlasVcsOutcome.Ok;
  if not TAtlasVcsBranchPlan.SvnCheckoutTarget(Branching, Vcs.WorkingCopy.Root, ASvn, Request.Name, mPath,
    mFolder) then
  begin
    Outcome.Reason := TAtlasVcsOutcome.Failed;
    Exit;
  end;
  // Ein Ordner mit eigener Arbeitskopie ist der frühere Checkout dieses Branchs: nur übernehmen.
  if DirectoryExists(mFolder) and not DirectoryExists(IncludeTrailingPathDelimiter(mFolder) + '.svn') then
  begin
    Outcome.FolderTaken := True;
    Outcome.Folder := mFolder;
    Outcome.Reason := TAtlasVcsOutcome.Failed;
    Exit;
  end;
  if not DirectoryExists(mFolder) then
  begin
    mStep := TAtlasVcsBranchStep.Make(TArray<string>.Create('checkout', '^/' + mPath + '@', mFolder), True, False,
      True);
    Outcome.Steps := [mStep];
    Outcome.Reason := Branching.RunStep(mStep);
    Outcome.Run.Done := Ord(Outcome.Reason = TAtlasVcsOutcome.Ok);
    if Outcome.Reason <> TAtlasVcsOutcome.Ok then
    begin
      Outcome.Run.Outcome := Outcome.Reason;
      Outcome.Run.Failed := 0;
      Exit;
    end;
  end;
  Outcome.Outcome := TAtlasIssueStartOutcome.Switched;
  Outcome.CheckoutFolder := mFolder;
  Outcome.WorkingRoot := Vcs.WorkingCopy.Root;
end;

function TAtlasIssueStartRun.Resolved: Boolean;
var
  mFacts: TAtlasVcsBranchFacts;
begin
  Result := True;
  if not UseRequest then
  begin
    mFacts := TAtlasVcsBranchPlan.Inspect(Vcs, Plan.Bases);
    Outcome.Reason := mFacts.Outcome;
    Result := Outcome.Reason = TAtlasVcsOutcome.Ok;
    if Result and not TAtlasVcsBranchPlan.DefaultRequest(mFacts, Plan.Branch, Plan.Message, Plan.Svn, Request) then
    begin
      Outcome.Reason := TAtlasVcsOutcome.Failed;
      Result := False;
    end;
  end;
end;

function TAtlasIssueStartRun.FolderFree: Boolean;
begin
  if (Request.WorktreeFolder <> '') and DirectoryExists(Request.WorktreeFolder) then
  begin
    Outcome.FolderTaken := True;
    Outcome.Folder := Request.WorktreeFolder;
    Outcome.Reason := TAtlasVcsOutcome.Failed;
    Result := False;
  end
  else
  begin
    Outcome.Steps := TAtlasVcsBranchPlan.Steps(Request);
    Result := Length(Outcome.Steps) > 0;
    if not Result then
    begin
      Outcome.Reason := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

procedure TAtlasIssueStartRun.Run(const AProgress: TAtlasVcsBranchProgress);
begin
  // Mit der Anfrage: Der Arbeitsordner für das Umschreiben der Externals (#1291) wird davor und danach gelöscht.
  Outcome.Run := TAtlasVcsBranchPlan.Execute(Branching, Request, Outcome.Steps, AProgress);
  Outcome.Reason := Outcome.Run.Outcome;
  // Scheitert nur der Push danach, ist der Branch trotzdem angelegt und ausgecheckt.
  if Outcome.Run.Succeeded or TAtlasVcsBranchPlan.OnlyPushFailed(Outcome.Steps, Outcome.Run) then
  begin
    Outcome.Base := TAtlasVcsBranchPlan.BaseName(Request.Kind, Request.Base);
    Outcome.Outcome := TAtlasIssueStartOutcome.Started;
    Outcome.IndexRebuild := TAtlasVcsBranchPlan.ChangesExternals(Request);
    if (Request.Kind = TAtlasVcsKind.Svn) and (Request.After = TAtlasVcsSvnAfter.Checkout) then
    begin
      Outcome.CheckoutFolder := Request.CheckoutFolder;
    end;
    Outcome.WorkingRoot := Vcs.WorkingCopy.Root;
    Outcome.PushFailed := not Outcome.Run.Succeeded;
    Outcome.Folder := Request.WorktreeFolder;
  end;
end;

/// <summary>Wert von TAtlasIssuesState.CountsAt.</summary>
function CountsPlace(const AProvider, AServer, AProject: string): string;
begin
  Result := LowerCase(AProvider + '|' + AServer + '|' + AProject);
end;

{ TAtlasIssuesState }

class function TAtlasIssuesState.Empty: TAtlasIssuesState;
begin
  Result := Default(TAtlasIssuesState);
  Result.Items := nil;
  Result.Counts := nil;
  Result.Ended := nil;
  Result.Reopened := nil;
  Result.MentionsHidden := nil;
  Result.Tests := nil;
  Result.Active := TAtlasActiveIssue.Empty;
end;

function TAtlasIssuesState.SameTracker(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (Provider <> '') and SameText(Provider, ATarget.Provider) and SameText(Server, ATarget.Server) and
    SameText(Project, ATarget.Project);
end;

function TAtlasIssuesState.Matches(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := SameTracker(ATarget) and (Query = ATarget.Query);
end;

function TAtlasIssuesState.Find(const AKey: string; out AIssue: TAtlasTrackerIssue): Boolean;
var
  mItem: TAtlasTrackerIssue;
begin
  AIssue := TAtlasTrackerIssue.Empty;
  Result := False;
  for mItem in Items do
  begin
    if SameText(mItem.Key, AKey) then
    begin
      AIssue := mItem;
      Exit(True);
    end;
  end;
end;

function TAtlasIssuesState.CountOf(const AName: string): Integer;
var
  mCount: TAtlasIssuesQueryCount;
begin
  Result := -1;
  for mCount in Counts do
  begin
    if SameText(mCount.Name, AName) then
    begin
      Exit(mCount.Count);
    end;
  end;
end;

function TAtlasIssuesState.MentionHidden(const AUnitName: string): Boolean;
begin
  Result := MatchText(AUnitName, MentionsHidden);
end;

function TAtlasIssuesState.HideMention(const AUnitName: string; AHidden: Boolean): Boolean;
begin
  Result := AHidden <> MentionHidden(AUnitName);
  if not Result then
  begin
    Exit;
  end;
  // Eigene Kopie: Der gespeicherte Zustand teilt sich sonst dieses Array.
  MentionsHidden := Copy(MentionsHidden);
  if AHidden then
  begin
    MentionsHidden := MentionsHidden + [AUnitName];
  end
  else
  begin
    Delete(MentionsHidden, IndexText(AUnitName, MentionsHidden), 1);
  end;
end;

procedure TAtlasIssuesState.SetCount(const AName: string; ACount: Integer);
var
  mIndex: Integer;
  mCount: TAtlasIssuesQueryCount;
begin
  if Trim(AName) = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Counts) do
  begin
    if SameText(Counts[mIndex].Name, AName) then
    begin
      Counts[mIndex].Count := ACount;
      Exit;
    end;
  end;
  mCount.Name := Trim(AName);
  mCount.Count := ACount;
  Counts := Counts + [mCount];
end;

procedure TAtlasIssuesState.CountFor(const ATarget: TAtlasTrackerTarget);
var
  mAt: string;
begin
  mAt := CountsPlace(ATarget.Provider, ATarget.Server, ATarget.Project);
  if mAt <> CountsAt then
  begin
    CountsAt := mAt;
    Counts := nil;
    CountsExact := False;
  end;
end;

procedure TAtlasIssuesState.ListCounted(const AKey: string; ALength: Integer);
begin
  // Eigene Kopie: Der gespeicherte Zustand teilt sich sonst dieses Array.
  Counts := Copy(Counts);
  if not CountsExact or (ALength < TAtlasMyIssues.cMaxItems) then
  begin
    SetCount(AKey, ALength);
  end
  else if CountOf(AKey) < ALength then
  begin
    // Eine volle Liste heißt „mindestens so viele“ und stünde neben gezählten Zahlen als genaue da.
    SetCount(AKey, -1);
  end;
end;

procedure TAtlasIssuesState.ListTaken(const AAsked, ANow: TAtlasTrackerTarget; const AKey: string; ALength: Integer);
var
  mNow: TAtlasTrackerTarget;
begin
  mNow := ANow;
  // Eine andere Abfrage desselben Trackers ist kein Wechsel.
  mNow.Query := AAsked.Query;
  if mNow.Key = AAsked.Key then
  begin
    CountFor(AAsked);
    ListCounted(AKey, ALength);
  end;
end;

procedure TAtlasIssuesState.KeepCounts(const AQueries: TArray<TAtlasTrackerQuery>; const ACounts: TArray<Integer>);
var
  mIndex, mCount: Integer;
  mKnown: Boolean;
  mKept: TAtlasIssuesState;
begin
  mKnown := False;
  for mCount in ACounts do
  begin
    mKnown := mKnown or (mCount >= 0);
  end;
  if not mKnown then
  begin
    Exit;
  end;
  // Neues Array: Der gespeicherte Zustand teilt sich sonst dieses.
  mKept := Empty;
  for mIndex := 0 to High(AQueries) do
  begin
    mCount := -1;
    if mIndex <= High(ACounts) then
    begin
      mCount := ACounts[mIndex];
    end;
    if mCount < 0 then
    begin
      mCount := CountOf(AQueries[mIndex].Key);
      if not CountsExact and (mCount >= TAtlasMyIssues.cMaxItems) then
      begin
        // Länge einer vollen Liste, keine Zahl.
        mCount := -1;
      end;
    end;
    if mCount >= 0 then
    begin
      mKept.SetCount(AQueries[mIndex].Key, mCount);
    end;
  end;
  Counts := mKept.Counts;
  CountsExact := True;
end;

{ TAtlasIssueStartResult }

function TAtlasIssueStartResult.Succeeded: Boolean;
begin
  Result := (Outcome = TAtlasIssueStartOutcome.Started) or (Outcome = TAtlasIssueStartOutcome.Switched) or
    (Outcome = TAtlasIssueStartOutcome.Remembered);
end;

{ TAtlasMyIssues }

class function TAtlasMyIssues.Start(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
  AUseRequest: Boolean; const ARequest: TAtlasVcsBranchRequest;
  const AProgress: TAtlasVcsBranchProgress): TAtlasIssueStartResult;
var
  mRun: TAtlasIssueStartRun;
begin
  mRun := TAtlasIssueStartRun.Create(AVcs, APlan, AUseRequest, ARequest);
  if mRun.Named and mRun.Missing and mRun.Resolved and mRun.FolderFree then
  begin
    mRun.Run(AProgress);
  end;
  Result := mRun.Outcome;
end;

class function TAtlasMyIssues.StartName(AStart: TAtlasIssueStart): string;
begin
  Result := cStartNames[AStart];
end;

class function TAtlasMyIssues.VcsKindOf(const AText: string): TAtlasVcsKind;
begin
  if SameText(Trim(AText), 'git') then
  begin
    Result := TAtlasVcsKind.Git;
  end
  else if SameText(Trim(AText), 'svn') then
  begin
    Result := TAtlasVcsKind.Svn;
  end
  else
  begin
    Result := TAtlasVcsKind.None;
  end;
end;

class function TAtlasMyIssues.StartOf(const AText: string): TAtlasIssueStart;
begin
  if SameText(Trim(AText), cStartNames[TAtlasIssueStart.Remember]) then
  begin
    Result := TAtlasIssueStart.Remember;
  end
  else
  begin
    Result := TAtlasIssueStart.Branch;
  end;
end;

class function TAtlasMyIssues.TargetFor(const ATeamProvider, ATeamUrl, ATeamProject, ASettingTracker,
  ASettingQuery: string): TAtlasTrackerTarget;
var
  mProvider: string;
begin
  mProvider := LowerCase(Trim(ASettingTracker));
  if mProvider = '' then
  begin
    mProvider := LowerCase(Trim(ATeamProvider));
  end;
  if (mProvider <> TAtlasTrackerTarget.cGitHub) and (mProvider <> TAtlasTrackerTarget.cYouTrack) then
  begin
    mProvider := '';
  end;
  Result := TAtlasTrackerTarget.Create(mProvider, ATeamUrl, ATeamProject, ASettingQuery);
end;

class function TAtlasMyIssues.TargetFor(const AResolution: TAtlasTrackerResolution; const ASettingTracker,
  ASettingQuery: string): TAtlasTrackerTarget;
begin
  case AResolution.Match of
    TAtlasTrackerMatch.None:
      Result := TAtlasTrackerTarget.Create('', '', '', '');
    TAtlasTrackerMatch.TeamFile:
      Result := TargetFor(AResolution.Connection.Provider, AResolution.Connection.Url, AResolution.Project,
        ASettingTracker, ASettingQuery);
  else
    // Persönliche Zuordnung: Die Verbindung nennt ihren Anbieter selbst.
    Result := TargetFor(AResolution.Connection.Provider, AResolution.Connection.Url, AResolution.Project, '',
      ASettingQuery);
  end;
end;

class function TAtlasMyIssues.Due(const AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget;
  ANowUtc: TDateTime; AForce: Boolean): Boolean;
begin
  if not ATarget.Configured then
  begin
    Exit(False);
  end;
  if AForce or not AState.Matches(ATarget) or (AState.Attempt <= 0) or (AState.Attempt > ANowUtc) then
  begin
    Exit(True);
  end;
  Result := (ANowUtc - AState.Attempt) * cMinutesPerDay >= cDueMinutes;
end;

class procedure TAtlasMyIssues.Recorded(var AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget;
  ANowUtc: TDateTime; AOk: Boolean; const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
var
  mSame: Boolean;
  mIndex: Integer;
begin
  mSame := AState.Matches(ATarget);
  AState.Provider := ATarget.Provider;
  AState.Server := ATarget.Server;
  AState.Project := ATarget.Project;
  AState.Query := ATarget.Query;
  AState.Attempt := ANowUtc;
  if AOk then
  begin
    AState.Error := TAtlasCiFetchError.None;
    AState.At := ANowUtc;
    AState.Items := nil;
    for mIndex := 0 to High(AIssues) do
    begin
      if mIndex < cMaxItems then
      begin
        AState.Items := AState.Items + [AIssues[mIndex]];
      end;
    end;
    Exit;
  end;
  AState.Error := AError;
  if AState.Error = TAtlasCiFetchError.None then
  begin
    AState.Error := TAtlasCiFetchError.Network;
  end;
  // Anderes Ziel: der alte Stand gehört nicht dazu.
  if not mSame then
  begin
    AState.At := 0;
    AState.Items := nil;
  end;
end;

class function TAtlasMyIssues.KeepVotes(var AItems: TArray<TAtlasTrackerIssue>; const AKey: string;
  ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex].Key, AKey) and (AItems[mIndex].Votes <> ACount) then
    begin
      if not Result then
      begin
        AItems := Copy(AItems);
        Result := True;
      end;
      AItems[mIndex].Votes := ACount;
    end;
  end;
end;

class function TAtlasMyIssues.Effective(const AState: TAtlasIssuesState; const AProvider, AProject,
  ABranch: string): TAtlasActiveIssue;
var
  mKey: string;
  mIssue: TAtlasTrackerIssue;
begin
  Result := TAtlasActiveIssue.Empty;
  if AState.Active.Active then
  begin
    // Mit Branch begonnen: gilt nur, solange dieser Branch ausgecheckt ist (ohne bekannten Branch weiter).
    if (AState.Active.Mode = TAtlasIssueStart.Remember) or (ABranch = '') or (AState.Active.Branch = '') or
      SameText(AState.Active.Branch, ABranch) then
    begin
      Exit(AState.Active);
    end;
  end;
  if (ABranch = '') or SameText(ABranch, AState.EndedBranch) then
  begin
    Exit;
  end;
  mKey := TAtlasTrackerNaming.KeyOfBranch(AProvider, AProject, ABranch);
  if mKey = '' then
  begin
    Exit;
  end;
  Result.Key := mKey;
  Result.Mode := TAtlasIssueStart.Branch;
  Result.Branch := ABranch;
  Result.FromBranch := True;
  if AState.Find(mKey, mIssue) then
  begin
    Result.Title := mIssue.Title;
  end;
end;

class function TAtlasMyIssues.View(const AState: TAtlasIssuesState; const ATarget: TAtlasTrackerTarget;
  const ABranch: string): TAtlasIssuesView;
begin
  Result := Default(TAtlasIssuesView);
  Result.Items := nil;
  Result.Unseen := nil;
  Result.Reopened := nil;
  Result.Target := ATarget;
  Result.Active := Effective(AState, ATarget.Provider, ATarget.Project, ABranch);
  if not ATarget.Configured then
  begin
    Result.Status := TAtlasIssuesStatus.NotConfigured;
    Exit;
  end;
  if not AState.Matches(ATarget) or (AState.Attempt <= 0) then
  begin
    Result.Status := TAtlasIssuesStatus.Waiting;
    Exit;
  end;
  Result.Error := AState.Error;
  Result.At := AState.At;
  Result.Items := AState.Items;
  if AState.Error = TAtlasCiFetchError.None then
  begin
    Result.Status := TAtlasIssuesStatus.Ready;
  end
  else if AState.At > 0 then
  begin
    Result.Status := TAtlasIssuesStatus.Stale;
  end
  else
  begin
    Result.Status := TAtlasIssuesStatus.Failed;
  end;
end;

class procedure TAtlasMyIssues.AddGroup(var AView: TAtlasIssuesView; const ACaption, AProject: string;
  const AGroup: TAtlasIssuesView; APerGroup: Integer);
var
  mGroup: TAtlasIssuesGroup;
  mIndex: Integer;
begin
  mGroup := Default(TAtlasIssuesGroup);
  mGroup.Caption := ACaption;
  mGroup.Project := AProject;
  mGroup.First := Length(AView.Items);
  mGroup.Total := Length(AGroup.Items);
  mGroup.Shown := Min(mGroup.Total, Max(1, APerGroup));
  mGroup.Status := AGroup.Status;
  mGroup.Error := AGroup.Error;
  mGroup.Querying := AGroup.Querying;
  mGroup.Target := AGroup.Target;
  for mIndex := 0 to mGroup.Shown - 1 do
  begin
    AView.Items := AView.Items + [AGroup.Items[mIndex]];
  end;
  AView.Unseen := AView.Unseen + AGroup.Unseen;
  AView.Reopened := AView.Reopened + AGroup.Reopened;
  AView.Groups := AView.Groups + [mGroup];
end;

class function TAtlasMyIssues.GroupOf(const AView: TAtlasIssuesView; AIndex: Integer): Integer;
begin
  Result := AView.GroupOf(AIndex);
end;

class function TAtlasMyIssues.QueryCounts(const AState: TAtlasIssuesState;
  const AQueries: TArray<TAtlasTrackerQuery>): TArray<Integer>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AQueries));
  for mIndex := 0 to High(AQueries) do
  begin
    Result[mIndex] := AState.CountOf(AQueries[mIndex].Key);
  end;
end;

class function TAtlasMyIssues.PlanStart(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
  const AIssue: TAtlasTrackerIssue): TAtlasIssueStartPlan;
var
  mPattern: string;
begin
  Result := Default(TAtlasIssueStartPlan);
  Result.Bases := nil;
  Result.Kind := AKind;
  Result.Mode := AOptions.Start;
  Result.Prefix := TAtlasTrackerNaming.CommitPrefix(AOptions.CommitPattern, AIssue);
  Result.Valid := Trim(AIssue.Key) <> '';
  if (AKind <> TAtlasVcsKind.Git) and (AKind <> TAtlasVcsKind.Svn) then
  begin
    Result.Mode := TAtlasIssueStart.Remember;
  end;
  if (Result.Mode = TAtlasIssueStart.Remember) or not Result.Valid then
  begin
    Exit;
  end;
  mPattern := AOptions.BranchPattern;
  if mPattern = '' then
  begin
    if AKind = TAtlasVcsKind.Svn then
    begin
      mPattern := TAtlasTrackerNaming.cSvnBranchPattern;
    end
    else
    begin
      mPattern := TAtlasTrackerNaming.cGitBranchPattern;
    end;
  end;
  Result.Branch := TAtlasTrackerNaming.BranchName(mPattern, AIssue);
  Result.Valid := Result.Branch <> '';
  Result.Bases := TAtlasVcsBranchNames.Bases(AKind = TAtlasVcsKind.Svn, AOptions.BranchBase, AOptions.MainBranch);
  Result.Svn := AOptions.Svn;
  Result.Svn.Key := Trim(AIssue.Key);
  Result.Svn.Title := Trim(AIssue.Title);
  Result.Message := TAtlasVcsBranchPlan.SvnMessage(Result.Svn, Result.Branch);
end;

class procedure TAtlasMyIssues.ResumeOn(var APlan: TAtlasIssueStartPlan; const ABranch: string);
begin
  if (APlan.Mode <> TAtlasIssueStart.Branch) or not APlan.Valid or (Trim(ABranch) = '') then
  begin
    Exit;
  end;
  APlan.Branch := Trim(ABranch);
  APlan.Message := TAtlasVcsBranchPlan.SvnMessage(APlan.Svn, APlan.Branch);
end;

class function TAtlasMyIssues.Follows(const AMain: TAtlasIssueStartResult; const APlan: TAtlasIssueStartPlan): Boolean;
begin
  Result := (APlan.Mode = TAtlasIssueStart.Branch) and (AMain.Folder = '') and
    ((AMain.Outcome = TAtlasIssueStartOutcome.Started) or (AMain.Outcome = TAtlasIssueStartOutcome.Switched));
end;

class function TAtlasMyIssues.PlanFollow(AKind: TAtlasVcsKind; const AOptions: TAtlasIssuesOptions;
  const AIssue: TAtlasTrackerIssue; const ABranch: string): TAtlasIssueStartPlan;
var
  mOptions: TAtlasIssuesOptions;
begin
  mOptions := AOptions;
  mOptions.Start := TAtlasIssueStart.Branch;
  mOptions.MainBranch := '';
  mOptions.Svn.Project := '';
  Result := PlanStart(AKind, mOptions, AIssue);
  ResumeOn(Result, ABranch);
end;

/// <summary>Der Branch käme an Ort und Stelle (Git, SVN „umschalten“): dann stören lokale Änderungen.</summary>
function InPlace(AKind: TAtlasVcsKind; const ASvn: TAtlasVcsSvnBranchOptions): Boolean;
begin
  Result := (AKind = TAtlasVcsKind.Git) or (ASvn.After = TAtlasVcsSvnAfter.Switch);
end;

/// <summary>Hinweis zum Ergebnis von Execute in einer weiteren Arbeitskopie.</summary>
function FollowNoticeOf(const AStarted: TAtlasIssueStartResult): TAtlasIssueFollowNotice;
begin
  case AStarted.Outcome of
    TAtlasIssueStartOutcome.Started:
      Result := TAtlasIssueFollowNotice.Created;
    TAtlasIssueStartOutcome.Switched:
      Result := TAtlasIssueFollowNotice.Switched;
    TAtlasIssueStartOutcome.Remembered:
      Result := TAtlasIssueFollowNotice.Kept;
  else
    Result := TAtlasIssueFollowNotice.Failed;
  end;
  if AStarted.Succeeded and (AStarted.CheckoutFolder <> '') then
  begin
    Result := TAtlasIssueFollowNotice.CheckedOut;
  end;
end;

class function TAtlasMyIssues.Follow(const AVcs: IAtlasVersionControl; const AFolder: string;
  AMainKind: TAtlasVcsKind; const APlan: TAtlasIssueStartPlan): TAtlasIssueFollowResult;
var
  mItems: TArray<TAtlasVcsChange>;
  mRead: TAtlasVcsOutcome;
begin
  Result := Default(TAtlasIssueFollowResult);
  Result.Folder := AFolder;
  Result.Started := Default(TAtlasIssueStartResult);
  Result.Started.Reason := TAtlasVcsOutcome.Ok;
  Result.Notice := TAtlasIssueFollowNotice.NoWorkingCopy;
  if (AVcs = nil) or (AVcs.Kind = TAtlasVcsKind.None) then
  begin
    Exit;
  end;
  Result.Notice := TAtlasIssueFollowNotice.OtherKind;
  if AVcs.Kind <> AMainKind then
  begin
    Exit;
  end;
  if InPlace(AVcs.Kind, APlan.Svn) then
  begin
    mRead := AVcs.Changes(mItems);
    if mRead <> TAtlasVcsOutcome.Ok then
    begin
      Result.Notice := TAtlasIssueFollowNotice.Failed;
      Result.Started.Outcome := TAtlasIssueStartOutcome.Failed;
      Result.Started.Branch := APlan.Branch;
      Result.Started.Reason := mRead;
      Exit;
    end;
    Result.Notice := TAtlasIssueFollowNotice.Changes;
    if TAtlasVcsBranchPlan.LocalChanges(mItems) > 0 then
    begin
      Exit;
    end;
  end;
  Result.Started := Execute(AVcs, APlan);
  Result.Notice := FollowNoticeOf(Result.Started);
end;

class function TAtlasMyIssues.Execute(const AVcs: IAtlasVersionControl;
  const APlan: TAtlasIssueStartPlan): TAtlasIssueStartResult;
begin
  Result := Start(AVcs, APlan, False, Default(TAtlasVcsBranchRequest), nil);
end;

class function TAtlasMyIssues.Execute(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
  const ARequest: TAtlasVcsBranchRequest): TAtlasIssueStartResult;
begin
  Result := Start(AVcs, APlan, True, ARequest, nil);
end;

class function TAtlasMyIssues.Execute(const AVcs: IAtlasVersionControl; const APlan: TAtlasIssueStartPlan;
  const ARequest: TAtlasVcsBranchRequest; const AProgress: TAtlasVcsBranchProgress): TAtlasIssueStartResult;
begin
  Result := Start(AVcs, APlan, True, ARequest, AProgress);
end;

class procedure TAtlasMyIssues.Started(var AState: TAtlasIssuesState; const AIssue: TAtlasTrackerIssue;
  AMode: TAtlasIssueStart; const ABranch: string; ANowUtc: TDateTime);
var
  mIndex: Integer;
begin
  AState.Active := TAtlasActiveIssue.Empty;
  AState.Active.Key := AIssue.Key;
  AState.Active.Title := AIssue.Title;
  AState.Active.Mode := AMode;
  if AMode = TAtlasIssueStart.Branch then
  begin
    AState.Active.Branch := ABranch;
  end;
  AState.Active.StartedUtc := ANowUtc;
  AState.EndedBranch := '';
  TAtlasTrackerReopened.Dismiss(AState.Reopened, AIssue.Key);
  mIndex := TAtlasTrackerReopened.IndexOfEnded(AState.Ended, AIssue.Key);
  if mIndex >= 0 then
  begin
    Delete(AState.Ended, mIndex, 1);
  end;
end;

class procedure TAtlasMyIssues.Ended(var AState: TAtlasIssuesState; const ABranch: string);
begin
  AState.Active := TAtlasActiveIssue.Empty;
  AState.EndedBranch := ABranch;
end;

class function TAtlasMyIssues.CommitPrefix(const AActive: TAtlasActiveIssue; const APattern: string): string;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := '';
  if not AActive.Active then
  begin
    Exit;
  end;
  mIssue := TAtlasTrackerIssue.Empty;
  mIssue.Key := AActive.Key;
  mIssue.Number := NumberOfKey(AActive.Key);
  mIssue.Title := AActive.Title;
  Result := TAtlasTrackerNaming.CommitPrefix(APattern, mIssue);
end;

class function TAtlasMyIssues.NumberOfKey(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  mIndex := Length(AKey);
  while (mIndex >= 1) and CharInSet(AKey[mIndex], ['0'..'9']) do
  begin
    Dec(mIndex);
  end;
  if (mIndex < Length(AKey)) and ((mIndex = 0) or CharInSet(AKey[mIndex], ['#', '-'])) then
  begin
    Result := StrToIntDef(Copy(AKey, mIndex + 1, cNumberDigits), 0);
  end;
end;

class function TAtlasMyIssues.Fields(const AIssue: TAtlasTrackerIssue; AShowsTags: Boolean): TArray<string>;
begin
  Result := nil;
  // Als Chip steht jedes Label schon da. Ein Zwischenspeicher von vor #3803 kennt keine Tags: dann bleiben sie grau.
  if (Length(AIssue.Labels) > 0) and not (AShowsTags and (Length(AIssue.Tags) > 0)) then
  begin
    Result := Copy(AIssue.Labels);
  end;
  if AIssue.Priority <> '' then
  begin
    Result := Result + [AIssue.Priority];
  end;
  // GitHub liefert "open" als Zustand; das steht schon in der Abfrage und wird nicht gezeigt.
  if (AIssue.State <> '') and (AIssue.Key <> '') and (AIssue.Key[1] <> '#') then
  begin
    Result := [AIssue.State] + Result;
  end;
  if AIssue.Sprint <> '' then
  begin
    Result := Result + [AIssue.Sprint];
  end;
end;

{ JSON }

procedure AddTime(AObject: TJSONObject; const AName: string; AValue: TDateTime);
begin
  if AValue > 0 then
  begin
    AObject.AddPair(AName, SummaryTimeText(AValue));
  end;
end;

function ItemJson(const AItem: TAtlasTrackerIssue): TJSONObject;
var
  mLabels: TJSONArray;
  mLabelName: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('key', AItem.Key);
  if AItem.Number > 0 then
  begin
    Result.AddPair('number', TJSONNumber.Create(AItem.Number));
  end;
  Result.AddPair('title', AItem.Title);
  if Length(AItem.Labels) > 0 then
  begin
    mLabels := TJSONArray.Create;
    Result.AddPair('labels', mLabels);
    for mLabelName in AItem.Labels do
    begin
      mLabels.Add(mLabelName);
    end;
  end;
  TAtlasTagJson.Save(Result, AItem.Tags);
  TJsonBuild.AddText(Result, 'state', AItem.State);
  TJsonBuild.AddText(Result, 'priority', AItem.Priority);
  TJsonBuild.AddText(Result, 'sprint', AItem.Sprint);
  TJsonBuild.AddText(Result, 'assignee', AItem.Assignee);
  TAtlasTrackerUserJson.Write(Result, 'assigneeUser', AItem.AssigneeUser);
  TJsonBuild.AddNumber(Result, 'votes', AItem.Votes);
  TJsonBuild.AddText(Result, 'assigneeLogin', AItem.AssigneeLogin);
  TJsonBuild.AddText(Result, 'author', AItem.Author);
  TAtlasStarJson.Add(Result, 'star', AItem.Star);
  AddTime(Result, 'updated', AItem.Updated);
  if AItem.PullRequest.Number > 0 then
  begin
    Result.AddPair('pr', TJSONNumber.Create(AItem.PullRequest.Number));
    Result.AddPair('checks', TAtlasTrackerPullRequest.ChecksKey(AItem.PullRequest.Checks));
    if AItem.PullRequest.Draft then
    begin
      Result.AddPair('draft', TJSONBool.Create(True));
    end;
  end;
end;

function ActiveJson(const AActive: TAtlasActiveIssue): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('key', AActive.Key);
  TJsonBuild.AddText(Result, 'title', AActive.Title);
  Result.AddPair('mode', TAtlasMyIssues.StartName(AActive.Mode));
  TJsonBuild.AddText(Result, 'branch', AActive.Branch);
  AddTime(Result, 'started', AActive.StartedUtc);
end;

function CountsJson(const ACounts: TArray<TAtlasIssuesQueryCount>): TJSONObject;
var
  mCount: TAtlasIssuesQueryCount;
begin
  Result := TJSONObject.Create;
  for mCount in ACounts do
  begin
    Result.AddPair(mCount.Name, TJSONNumber.Create(mCount.Count));
  end;
end;

function SectionJson(const AState: TAtlasIssuesState): TJSONObject;
var
  mItems: TJSONArray;
  mItem: TAtlasTrackerIssue;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'provider', AState.Provider);
  TJsonBuild.AddText(Result, 'server', AState.Server);
  TJsonBuild.AddText(Result, 'project', AState.Project);
  TJsonBuild.AddText(Result, 'query', AState.Query);
  AddTime(Result, 'attempt', AState.Attempt);
  TJsonBuild.AddText(Result, 'error', TAtlasCiBuild.ErrorKey(AState.Error));
  AddTime(Result, 'at', AState.At);
  mItems := TJSONArray.Create;
  Result.AddPair('items', mItems);
  for mItem in AState.Items do
  begin
    mItems.AddElement(ItemJson(mItem));
  end;
  if AState.Active.Active and not AState.Active.FromBranch then
  begin
    Result.AddPair('active', ActiveJson(AState.Active));
  end;
  TJsonBuild.AddText(Result, 'endedBranch', AState.EndedBranch);
  TJsonBuild.AddText(Result, 'hook', AState.Hook);
  TJsonBuild.AddText(Result, 'gitDir', AState.GitDir);
  TJsonBuild.AddText(Result, 'selected', AState.Selected);
  if Length(AState.Counts) > 0 then
  begin
    Result.AddPair('counts', CountsJson(AState.Counts));
    TJsonBuild.AddFlag(Result, 'countsExact', AState.CountsExact);
    TJsonBuild.AddText(Result, 'countsAt', AState.CountsAt);
  end;
  TAtlasTrackerReopened.WriteJson(Result, AState.Ended, AState.Reopened);
  if Length(AState.MentionsHidden) > 0 then
  begin
    Result.AddPair('mentionsHidden', TJsonBuild.Strings(AState.MentionsHidden));
  end;
  TAtlasChecklistTestStore.WriteJson(Result, AState.Tests);
end;

function LabelsOf(AEntry: TJSONObject): TArray<string>;
begin
  Result := Copy(TJsonRead.Strings(AEntry, 'labels'), 0, TAtlasTrackerIssue.cMaxLabels);
end;

/// <summary>Ein Eintrag aus "items"; False ohne Schlüssel.</summary>
function ItemOf(AEntry: TJSONObject; out AItem: TAtlasTrackerIssue): Boolean;
begin
  AItem := TAtlasTrackerIssue.Empty;
  AItem.Key := TJsonRead.Text(AEntry, 'key');
  Result := AItem.Key <> '';
  if Result then
  begin
    AItem.Number := Max(0, TJsonRead.Int(AEntry, 'number'));
    AItem.Title := TJsonRead.Text(AEntry, 'title');
    AItem.Labels := LabelsOf(AEntry);
    AItem.Tags := TAtlasTagJson.Load(AEntry);
    AItem.State := TJsonRead.Text(AEntry, 'state');
    AItem.Priority := TJsonRead.Text(AEntry, 'priority');
    AItem.Sprint := TJsonRead.Text(AEntry, 'sprint');
    AItem.Assignee := TJsonRead.Text(AEntry, 'assignee');
    AItem.AssigneeUser := TAtlasTrackerUserJson.Read(AEntry, 'assigneeUser');
    AItem.Votes := Max(0, TJsonRead.Int(AEntry, 'votes'));
    AItem.AssigneeLogin := TJsonRead.Text(AEntry, 'assigneeLogin');
    AItem.Author := TJsonRead.Text(AEntry, 'author');
    AItem.Star := TAtlasStarJson.Read(AEntry, 'star');
    AItem.Updated := SummaryTimeOf(TJsonRead.Text(AEntry, 'updated'));
    AItem.PullRequest.Number := Max(0, TJsonRead.Int(AEntry, 'pr'));
    AItem.PullRequest.Checks := TAtlasTrackerPullRequest.ChecksOf(TJsonRead.Text(AEntry, 'checks'));
    AItem.PullRequest.Draft := TJsonRead.Flag(AEntry, 'draft');
  end;
end;

procedure ItemsOf(ASection: TJSONObject; var AState: TAtlasIssuesState);
var
  mItems, mValue: TJSONValue;
  mItem: TAtlasTrackerIssue;
begin
  mItems := ASection.GetValue('items');
  if mItems is TJSONArray then
  begin
    for mValue in TJSONArray(mItems) do
    begin
      if (mValue is TJSONObject) and (Length(AState.Items) < TAtlasMyIssues.cMaxItems) and
        ItemOf(TJSONObject(mValue), mItem) then
      begin
        AState.Items := AState.Items + [mItem];
      end;
    end;
  end;
end;

procedure ActiveOf(ASection: TJSONObject; var AState: TAtlasIssuesState);
var
  mActive: TJSONObject;
begin
  mActive := TJsonRead.Obj(ASection, 'active');
  if (mActive <> nil) and (TJsonRead.Text(mActive, 'key') <> '') then
  begin
    AState.Active.Key := TJsonRead.Text(mActive, 'key');
    AState.Active.Title := TJsonRead.Text(mActive, 'title');
    AState.Active.Mode := TAtlasMyIssues.StartOf(TJsonRead.Text(mActive, 'mode'));
    AState.Active.Branch := TJsonRead.Text(mActive, 'branch');
    AState.Active.StartedUtc := SummaryTimeOf(TJsonRead.Text(mActive, 'started'));
  end;
end;

procedure CountsOf(ASection: TJSONObject; var AState: TAtlasIssuesState);
var
  mCounts: TJSONObject;
  mIndex: Integer;
begin
  mCounts := TJsonRead.Obj(ASection, 'counts');
  if mCounts <> nil then
  begin
    for mIndex := 0 to mCounts.Count - 1 do
    begin
      if mCounts.Pairs[mIndex].JsonValue is TJSONNumber then
      begin
        AState.SetCount(mCounts.Pairs[mIndex].JsonString.Value, TJSONNumber(mCounts.Pairs[mIndex].JsonValue).AsInt);
      end;
    end;
  end;
end;

function StateOf(ASection: TJSONObject; out AState: TAtlasIssuesState): Boolean;
begin
  AState := TAtlasIssuesState.Empty;
  Result := ASection <> nil;
  if Result then
  begin
    AState.Provider := TJsonRead.Text(ASection, 'provider');
    AState.Server := TJsonRead.Text(ASection, 'server');
    AState.Project := TJsonRead.Text(ASection, 'project');
    AState.Query := TJsonRead.Text(ASection, 'query');
    AState.Attempt := SummaryTimeOf(TJsonRead.Text(ASection, 'attempt'));
    AState.Error := TAtlasCiBuild.ErrorOf(TJsonRead.Text(ASection, 'error'));
    AState.At := SummaryTimeOf(TJsonRead.Text(ASection, 'at'));
    ItemsOf(ASection, AState);
    ActiveOf(ASection, AState);
    AState.EndedBranch := TJsonRead.Text(ASection, 'endedBranch');
    AState.Hook := TJsonRead.Text(ASection, 'hook');
    AState.GitDir := TJsonRead.Text(ASection, 'gitDir');
    AState.Selected := TJsonRead.Text(ASection, 'selected');
    CountsOf(ASection, AState);
    AState.CountsExact := TJsonRead.Flag(ASection, 'countsExact');
    AState.CountsAt := TJsonRead.Text(ASection, 'countsAt');
    if AState.CountsAt = '' then
    begin
      // Vor #2440 geschrieben: Die Zahlen gehören zur Liste.
      AState.CountsAt := CountsPlace(AState.Provider, AState.Server, AState.Project);
    end;
    TAtlasTrackerReopened.ReadJson(ASection, AState.Ended, AState.Reopened);
    AState.MentionsHidden := TJsonRead.Strings(ASection, 'mentionsHidden');
    AState.Tests := TAtlasChecklistTestStore.ReadJson(ASection);
  end;
end;

class function TAtlasMyIssues.Read(const ASummary: TAtlasProjectSummary; out AState: TAtlasIssuesState): Boolean;
var
  mValue: TJSONValue;
begin
  AState := TAtlasIssuesState.Empty;
  mValue := TJsonRead.Parse(ASummary.Raw);
  try
    Result := (mValue is TJSONObject) and StateOf(TJsonRead.Obj(TJSONObject(mValue), cSectionName), AState);
  finally
    mValue.Free;
  end;
end;

class procedure TAtlasMyIssues.Write(var ASummary: TAtlasProjectSummary; const AState: TAtlasIssuesState);
begin
  // Ohne Datei schreibt TAtlasProjectSummaries.ToJson die übrigen Felder aus dem Datensatz.
  ASummary.Raw := ReplaceSection(ASummary.Raw, cSectionName, SectionJson(AState));
end;

class function TAtlasMyIssues.ToJson(const AState: TAtlasIssuesState): string;
begin
  Result := TJsonBuild.TextAndFree(SectionJson(AState));
end;

class function TAtlasMyIssues.FromJson(const AJson: string; out AState: TAtlasIssuesState): Boolean;
var
  mValue: TJSONValue;
begin
  AState := TAtlasIssuesState.Empty;
  mValue := TJsonRead.Parse(AJson);
  try
    Result := (mValue is TJSONObject) and StateOf(TJSONObject(mValue), AState);
  finally
    mValue.Free;
  end;
end;

end.
