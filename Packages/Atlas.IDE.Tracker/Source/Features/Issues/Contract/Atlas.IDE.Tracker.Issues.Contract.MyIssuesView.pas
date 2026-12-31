/// <summary>Vertrag der Kachel „Meine Issues“ zwischen IDE und Oberfläche: Quelle, Aktionen und Regeln der
/// Ansicht.</summary>
/// <remarks>
/// Vertrag der Kachel „Meine Issues“ zwischen IDE und Oberfläche (#765, #1443): was
/// die Kachel auslöst (IAtlasIssuesSource), die Aktionen an einer Zeile und die
/// Regeln, die die Ansicht zum Zeichnen braucht (IAtlasMyIssuesRules, #3093). Die
/// Quelle setzt Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues um, gezeichnet wird in
/// Atlas.IDE.Tracker.Issues.Hosting.MyIssues.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.Plugin.Calls.Contract;

type
  /// <summary>Aktionen an einer Zeile: an einem wieder geöffneten Issue (#2127) Weiterarbeiten auf dem alten
  /// Branch, Marke ausblenden, Grund in der Vorschau am Kommentar zeigen; „Prüfen“ (#2126); beobachten oder
  /// nicht mehr beobachten (#2435).</summary>
  // Mit Gültigkeitsbereich: Ein Wert Continue verdeckte sonst in der ganzen Unit die Anweisung Continue (E2014).
  {$SCOPEDENUMS ON}
  TAtlasIssueAction = (Continue, Dismiss, Reason, Review, Star);
  {$SCOPEDENUMS OFF}

  /// <summary>Regeln für die Ansicht „Meine Issues“, berechnet im Feature.</summary>
  IAtlasMyIssuesRules = interface
    ['{7E2A5C93-4B1D-4F86-9C3A-1D8B6E40F27C}']
    /// <summary>Zeile AIssue bietet „Prüfen …“ statt „Beginnen“ (#2126).</summary>
    function Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
    /// <summary>Felder einer Zeile: GitHub die Labels, YouTrack Zustand, Priorität und Sprint; ohne Labels, wenn
    /// AView die Tags daneben als farbige Chips zeigt (#3803).</summary>
    function Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
    /// <summary>Branch, den „Beginnen“ für AIssue anlegt; '' = „Beginnen“ merkt das Issue nur.</summary>
    function StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
  end;

  /// <summary>Was die Liste über das Zeigen und Beginnen hinaus kann (#2435, #2438, #2439, #3803).</summary>
  IAtlasIssuesTools = interface
    ['{4C8E1B73-A2D9-4F05-B6E4-9D17C3A85F20}']
    /// <summary>Im Tracker gespeicherte Suche AKey (TAtlasTrackerQuery.Key) als eigene Abfrage in issues.queries
    /// übernehmen; ist sie gewählt, gilt danach die eigene. Der Hinweis unter der Liste nennt das Ergebnis.</summary>
    procedure TakeOver(const AKey: string);
    /// <summary>Die gewählte Abfrage zusätzlich auf AText eingrenzen und gleich fragen; '' hebt es auf. Gilt für das
    /// gezeigte Projekt, bis die IDE endet.</summary>
    procedure Narrow(const AText: string);
    /// <summary>Beispiel für einen solchen Filter in der Suchsprache des Trackers.</summary>
    function NarrowExample: string;
    /// <summary>Hilfe beim Tippen des Filters (#2438); nil mit issues.queryAssist aus.</summary>
    function Assist: IAtlasQueryAssist;
    /// <summary>Tracker des gezeigten Projekts, bei dem die Hilfe fragt; False ohne.</summary>
    function AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>„Abfragen bearbeiten …“: Seite Issue-Tracker öffnen.</summary>
    procedure EditQueries;
    /// <summary>Nur noch Issues mit dem Tag ATag des Trackers ATarget zeigen (#3803): bei „Alle zusammen“ über den
    /// Filter der gemeinsamen Liste, sonst als zusätzlicher Filter seines Projekts. True, wenn die Kachel jetzt
    /// danach filtert; False, wenn sie diesen Tracker nicht zeigen kann, dann ist nichts geändert.</summary>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    /// <summary>Beobachtet der Benutzer die Zeile AIssue der gezeigten Listen AView (#2435)? Gefragt, wenn das
    /// Kontextmenü aufgeht.</summary>
    function StarOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
    /// <summary>Auswahl mehrerer Issues für einen Befehl (#3804).</summary>
    function Bulk: IAtlasIssuesBulk;
  end;

  IAtlasIssuesSource = interface(IAtlasShownSource)
    ['{8D3F6A21-5C4B-4E97-A1D8-2B7E9C05F364}']
    /// <summary>Was die Kachel jetzt zeigt.</summary>
    function View: TAtlasIssuesView;
    /// <summary>Regeln für die Ansicht; nie nil.</summary>
    function Rules: IAtlasMyIssuesRules;
    // Shown (IAtlasShownSource): Der Bereich wird gezeigt: bei Bedarf den Tracker im Hintergrund fragen.
    /// <summary>„Beginnen“ mit AMode (Branch anlegen oder nur merken).</summary>
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <summary>Issue im Browser öffnen.</summary>
    procedure Browse(const AIssue: TAtlasTrackerIssue);
    /// <summary>Issue im Fenster „Atlas-Issue“ zeigen (#1264).</summary>
    procedure Preview(const AIssue: TAtlasTrackerIssue);
    /// <summary>Pull Request des Issues im Browser öffnen.</summary>
    procedure BrowsePullRequest(const AIssue: TAtlasTrackerIssue);
    /// <summary>Tracker jetzt abfragen (ohne auf den Abstand zu warten).</summary>
    procedure QueryNow;
    /// <summary>„Zugang zum Issue-Tracker hinterlegen …“.</summary>
    procedure Credentials;
    /// <summary>Befehl für den Zugang eingeschaltet (Einstellung TrackerLogin).</summary>
    function CanEnterCredentials: Boolean;
    /// <summary>Aktuelles Issue beenden (mit Rückfrage).</summary>
    procedure EndActive;
    /// <summary>„zuordnen …“ (#1261): Seite Issue-Tracker mit einer Zeile für das Projekt öffnen.</summary>
    procedure AssignProject;
    /// <summary>Abfrage AKey (TAtlasTrackerQuery.Key) für das Projekt wählen und gleich abfragen (#1262).</summary>
    procedure SelectQuery(const AKey: string);
    /// <summary>Filter der Sprint-Kachel aufheben (#1277): wieder alle meine Issues.</summary>
    procedure ClearFilter;
    /// <summary>Tracker-Projekt wählen (#1927): '' = automatisch, "*" = alle (#1928), "+" = alle zusammen (#2645),
    /// sonst „projekt@verbindung“.</summary>
    procedure SelectProject(const AKey: string);
    /// <summary>Sortierung und Filter von „Alle zusammen“ (#2645), Votes auch für ein Projekt und je Gruppe (#2457);
    /// gilt, bis die IDE endet.</summary>
    procedure SelectTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
    /// <summary>„Tracker-Projekte bearbeiten …“: Seite Issue-Tracker öffnen.</summary>
    procedure EditProjects;
    /// <summary>Aktion AAction an der Zeile AIssue (wieder geöffnet #2127, „Prüfen“ #2126, beobachten #2435).</summary>
    procedure IssueAction(const AIssue: TAtlasTrackerIssue; AAction: TAtlasIssueAction);
    /// <summary>Klappliste „Abfrage“: übernehmen, zusätzlich filtern, bearbeiten; nie nil.</summary>
    function Tools: IAtlasIssuesTools;
  end;

implementation

end.
