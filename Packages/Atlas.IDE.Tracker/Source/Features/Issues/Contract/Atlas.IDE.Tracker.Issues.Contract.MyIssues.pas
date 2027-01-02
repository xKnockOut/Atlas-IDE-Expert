/// <summary>Vertrag des Bereichs „Meine Issues“: was die Kachel zeigt und die Optionen von „Beginnen“.</summary>
/// <remarks>
/// Vertrag des Bereichs „Meine Issues“ (#765, #1443): was die Kachel zeigt
/// (TAtlasIssuesView mit aktivem Issue, Abfragen, Gruppen, wieder geöffneten
/// Issues und Sperren je Zeile, #2437) und die Optionen von „Beginnen“. Berechnet in
/// Atlas.IDE.Tracker.Issues.Internals.MyIssues
/// und Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues, gezeigt über
/// Atlas.IDE.Tracker.Issues.Contract.MyIssuesView.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.MyIssues;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

const
  /// <summary>Schlüssel der Wahl „Alle Tracker-Projekte“ (#1928, issues.welcomeProject).</summary>
  cAllTrackerProjects = '*';
  /// <summary>Schlüssel der Wahl „Alle zusammen“ (#2645, issues.welcomeProject): eine Liste über alle Quellen.
  /// </summary>
  cAllTrackersTogether = '+';
  /// <summary>Höchstens so viele Issues fragt und zeigt „Meine Issues“ je Abfrage.</summary>
  cAtlasIssuesMaxItems = 10;

type
  /// <summary>Eine Abfrage aus issues.queries (#1262).</summary>
  TAtlasTrackerQuery = record
    Name: string;
    /// <summary>Syntax des Trackers; '' = Vorgabe des Anbieters.</summary>
    Query: string;
    /// <summary>Name der Verbindung; '' = überall.</summary>
    Connection: string;
    /// <summary>Tracker-Projekt; '' = jedes.</summary>
    Project: string;
    /// <summary>Vorgabe des Anbieters, wenn keine eigene Abfrage passt; nie gespeichert.</summary>
    Builtin: Boolean;
    /// <summary>Kennung einer im Tracker gespeicherten Suche (#2439); '' = eigene Abfrage.</summary>
    SavedId: string;
    /// <summary>Anbieter und Server, bei denen sie gespeichert ist; Kennungen wie „7-1“ hat jeder Server.</summary>
    SavedAt: string;
    /// <summary>Die gespeicherte Suche gehört dem angemeldeten Benutzer; sonst ist sie geteilt.</summary>
    Mine: Boolean;
    /// <summary>Abfrage ohne Leerraum am Rand; AQuery wird einzeilig.</summary>
    class function Create(const AName, AQuery, AConnection, AProject: string): TAtlasTrackerQuery; static;
    /// <summary>Vorgabe des Anbieters mit Anzeigename AName (z. B. „Mir zugewiesen“).</summary>
    class function Fallback(const AName: string): TAtlasTrackerQuery; static;
    /// <summary>Beim Tracker ATarget gespeicherte Suche ASaved; nur lesend.</summary>
    class function FromSaved(const ASaved: TAtlasSavedQuery; const ATarget: TAtlasTrackerTarget): TAtlasTrackerQuery;
      static;
    /// <summary>Im Tracker gespeichert, nicht in issues.queries?</summary>
    function IsSaved: Boolean;
    /// <summary>Kennung für Wahl und Trefferzahl: der Name, bei einer gespeicherten Suche "saved:" mit ihrer
    /// Kennung und dem Server. Umbenennen im Tracker ändert die Wahl nicht, gleiche Namen treffen sich nicht.</summary>
    function Key: string;
  end;

  /// <summary>Marke „wieder offen“ an einem Issue.</summary>
  TAtlasTrackerReopen = record
    Key: string;
    Title: string;
    /// <summary>Zustand jetzt und davor; '' unbekannt.</summary>
    State: string;
    Previous: string;
    /// <summary>Zeitpunkt der Rückkehr bzw. der Erkennung (UTC).</summary>
    At: TDateTime;
    /// <summary>Beendet am (UTC); 0 = nicht mit Atlas beendet. Kommentare danach sind der Grund.</summary>
    EndedAt: TDateTime;
    /// <summary>Branch aus dem Beenden; '' = nach dem Muster.</summary>
    Branch: string;
    /// <summary>Neuester Kommentar seit dem Beenden: Urheber, Zeitpunkt (UTC), Text gekürzt; '' bzw. 0 ohne.
    /// </summary>
    CommentBy: string;
    CommentAt: TDateTime;
    Comment: string;
  end;

  /// <summary>Ein Eintrag der Klappliste „Tracker-Projekt“ (#1927).</summary>
  TAtlasTrackerChoice = record
    /// <summary>„projekt@verbindung“.</summary>
    Key: string;
    Connection: string;
    Project: string;
    /// <summary>„Gilt für“ der ersten Zeile mit diesem Paar; dient als Projekt für Zustand und Auflösung.</summary>
    Match: string;
    /// <summary>Index dieser Zeile in den persönlichen Zeilen.</summary>
    Index: Integer;
    /// <summary>„Verbindung · Projekt“ (ohne Projekt nur die Verbindung).</summary>
    function Caption: string;
    /// <summary>Index des Eintrags mit AKey in AChoices (ohne Groß-/Kleinschreibung); -1 ohne bzw. bei leerem
    /// Schlüssel.</summary>
    class function IndexOf(const AChoices: TArray<TAtlasTrackerChoice>; const AKey: string): Integer; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>issues.start: Branch anlegen oder nur merken.</summary>
  TAtlasIssueStart = (Branch, Remember);
  /// <summary>Was der Bereich zeigt.</summary>
  TAtlasIssuesStatus = (
    /// <summary>Kein Tracker in .atlas (oder unbekannter Anbieter).</summary>
    NotConfigured,
    /// <summary>Noch keine Abfrage zu diesem Ziel.</summary>
    Waiting,
    Ready,
    /// <summary>Letzte Abfrage fehlgeschlagen, ein älterer Stand ist da („Stand vom …“).</summary>
    Stale,
    /// <summary>Fehlgeschlagen ohne älteren Stand.</summary>
    Failed);
  /// <summary>Gemeinsame Sortierung von „Alle zusammen“ (#2645).</summary>
  TAtlasMergeOrder = (
    /// <summary>Zuletzt geändert zuerst; unbekannt am Ende.</summary>
    Updated,
    /// <summary>Offen vor erledigt, dann nach Zustand, darin zuletzt geändert zuerst.</summary>
    State,
    /// <summary>Nach Quelle, darin in der Folge der Abfrage.</summary>
    Source,
    /// <summary>Die meisten Stimmen zuerst (#2457), bei gleich vielen zuletzt geändert zuerst.</summary>
    Votes);
{$SCOPEDENUMS OFF}

  /// <summary>Gemeinsame Filter von „Alle zusammen“ (#2645).</summary>
  TAtlasMergeFilter = record
    /// <summary>Nur offene Issues.</summary>
    OpenOnly: Boolean;
    /// <summary>Nur Issues, die der eigene Name (TAtlasMergeSource.Me) unter „Zuständig“ trägt.</summary>
    MineOnly: Boolean;
    /// <summary>Nur Issues mit diesem Label (ohne Groß-/Kleinschreibung); '' = alle.</summary>
    LabelName: string;
    /// <summary>Kein Filter.</summary>
    class function None: TAtlasMergeFilter; static;
  end;

  /// <summary>Aktuelles Issue eines Projekts.</summary>
  TAtlasActiveIssue = record
    Key: string;
    Title: string;
    Mode: TAtlasIssueStart;
    /// <summary>Branch, auf dem es begonnen wurde; '' bei Remember.</summary>
    Branch: string;
    /// <summary>UTC; 0 = aus dem Branch-Namen erkannt.</summary>
    StartedUtc: TDateTime;
    /// <summary>Nur aus dem Branch-Namen erkannt (nicht mit „Beginnen“).</summary>
    FromBranch: Boolean;
    /// <summary>Kein aktives Issue.</summary>
    class function Empty: TAtlasActiveIssue; static;
    /// <summary>Gibt es ein aktives Issue (Kennung gesetzt)?</summary>
    function Active: Boolean;
  end;

  /// <summary>Einstellungen issues.* für „Beginnen“.</summary>
  TAtlasIssuesOptions = record
    Start: TAtlasIssueStart;
    /// <summary>'' = je Versionsverwaltung (Git feature/{kennung}-{kurztitel}, SVN {kennung}-{kurztitel}).</summary>
    BranchPattern: string;
    /// <summary>'' = Git main (sonst master), SVN trunk.</summary>
    BranchBase: string;
    /// <summary>'' = aus; nicht gekürzt.</summary>
    CommitPattern: string;
    /// <summary>issues.preview (#1264): Klick auf Zeile bzw. Kennung zeigt das Issue in „Atlas-Issue“,
    /// Strg+Klick öffnet den Browser. Create setzt False.</summary>
    Preview: Boolean;
    /// <summary>Hauptbranch des Projekts (#1286, vcs.projects bzw. .atlas); '' = raten. BranchBase hat Vorrang.
    /// Setzt der Aufrufer je Projekt.</summary>
    MainBranch: string;
    /// <summary>SVN-Optionen (#1290, vcs.branch.svn.*): Ort, Quelle, Danach und Nachricht; Create setzt die
    /// Vorgaben, der Aufrufer die Einstellungen und den Projektnamen.</summary>
    Svn: TAtlasVcsSvnBranchOptions;
    /// <summary>issues.tags (#3803): Tags bzw. Labels als farbige Chips an der Zeile. Create setzt False.</summary>
    Tags: Boolean;
    /// <summary>Optionen von „Beginnen“ mit Modus AStart und Branch-Vorgaben ohne Leerraum am Rand.</summary>
    class function Create(AStart: TAtlasIssueStart; const ABranchPattern, ABranchBase,
      ACommitPattern: string): TAtlasIssuesOptions; static;
  end;

  /// <summary>Kopf einer Gruppe bei „Alle Tracker-Projekte“ (#1928).</summary>
  TAtlasIssuesGroup = record
    /// <summary>„Verbindung · Tracker-Projekt“.</summary>
    Caption: string;
    /// <summary>Projekt (Pfad aus „Gilt für“), für „Beginnen“ der Zeilen dieser Gruppe.</summary>
    Project: string;
    /// <summary>Index der ersten Zeile in Items; bei einer leeren Gruppe der der nächsten.</summary>
    First: Integer;
    /// <summary>Gezeigte und gefundene Zeilen.</summary>
    Shown: Integer;
    Total: Integer;
    Status: TAtlasIssuesStatus;
    Error: TAtlasCiFetchError;
    Querying: Boolean;
    /// <summary>Tracker der Zeilen dieser Gruppe.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Weitere, nicht gezeigte Zeilen („+ N weitere“).</summary>
    function More: Integer;
  end;

  /// <summary>Eine Quelle von „Alle zusammen“ (#2645) mit dem, was an einer Zeile von ihrem Projekt abhängt: „#12“
  /// gibt es in zwei Repositorys, deshalb gelten Punkt, Marke und „aktuell“ je Quelle.</summary>
  TAtlasIssuesOrigin = record
    /// <summary>Marke an der Zeile: Name der Verbindung, bei mehreren Projekten einer Verbindung das Projekt.
    /// </summary>
    Mark: string;
    /// <summary>„Verbindung · Tracker-Projekt“ für den Hinweis.</summary>
    Caption: string;
    /// <summary>Projekt (Pfad aus „Gilt für“) für „Beginnen“, Vorschau und Statusfeld.</summary>
    Project: string;
    /// <summary>Kennung des aktuellen Issues dieses Projekts; '' ohne.</summary>
    ActiveKey: string;
    /// <summary>Kennungen mit neuen Änderungen (#1271).</summary>
    Unseen: TArray<string>;
    /// <summary>Marken „wieder offen“ (#2127).</summary>
    Reopened: TArray<TAtlasTrackerReopen>;
    /// <summary>Prüfzustände des Trackers (#2126).</summary>
    ReviewStates: TArray<string>;
    /// <summary>Einstellungen für „Beginnen“ in diesem Projekt.</summary>
    Options: TAtlasIssuesOptions;
    /// <summary>Versionsverwaltung dieses Projekts.</summary>
    VcsKind: TAtlasVcsKind;
    /// <summary>Tracker der Zeilen dieser Quelle.</summary>
    Target: TAtlasTrackerTarget;
  end;

  /// <summary>Was „Alle zusammen“ (#2645) der Ansicht hinzufügt; sonst stehen hier nur Sortierung und Filter.</summary>
  TAtlasIssuesTogether = record
    /// <summary>„Alle zusammen“ ist gewählt.</summary>
    Active: Boolean;
    /// <summary>Quellen in der Folge der Klappliste.</summary>
    Origins: TArray<TAtlasIssuesOrigin>;
    /// <summary>Je Zeile der Index ihrer Quelle in Origins.</summary>
    Rows: TArray<Integer>;
    /// <summary>Geltende Sortierung. Ohne „Alle zusammen“ ordnet nur Votes (#2457) die Zeilen eines Projekts bzw. jeder
    /// Gruppe, sonst bleibt die Folge der Abfrage.</summary>
    Order: TAtlasMergeOrder;
    /// <summary>Sortierung vor Votes: Dorthin führt „Nach Stimmen sortieren“ beim Abwählen zurück.</summary>
    OrderBefore: TAtlasMergeOrder;
    /// <summary>Geltende Filter; ohne „Alle zusammen“ nur gemerkt.</summary>
    Filter: TAtlasMergeFilter;
    /// <summary>Labels aller Quellen für den Filter, sortiert und ohne Dubletten.</summary>
    Labels: TArray<string>;
    /// <summary>Mindestens eine Quelle kennt den eigenen Namen; sonst kann „mir zugewiesen“ nichts filtern.
    /// </summary>
    KnowsMe: Boolean;
    /// <summary>Quelle AOrigin der Zeile AIndex; False ohne „Alle zusammen“ bzw. ohne Zeile.</summary>
    function OriginOf(AIndex: Integer; out AOrigin: TAtlasIssuesOrigin): Boolean;
  end;

  /// <summary>Warum Aktionen an einer Zeile gesperrt sind (#2437, Rechte im Tracker); '' = frei.</summary>
  TAtlasIssueRowLocks = record
    /// <summary>Grund für „Beginnen“ und „Nur merken“.</summary>
    Start: string;
    /// <summary>Grund für „Weiterarbeiten“ an einem wieder geöffneten Issue; auf dem gemerkten Branch frei.</summary>
    Resume: string;
    /// <summary>Grund für „Prüfen …“.</summary>
    Review: string;
  end;

  /// <summary>Was die Kachel „Meine Issues“ zeigt.</summary>
  TAtlasIssuesView = record
    Status: TAtlasIssuesStatus;
    Error: TAtlasCiFetchError;
    /// <summary>Stand der Liste (UTC); 0 = keiner.</summary>
    At: TDateTime;
    Items: TArray<TAtlasTrackerIssue>;
    Active: TAtlasActiveIssue;
    /// <summary>Von der IDE gesetzt: Projekt (Datei und Name), Anzeigename des Trackers, Abfrage läuft, Hinweis
    /// in der Fußzeile (z. B. nach „Beginnen“), Einstellungen für „Beginnen“ und Versionsverwaltung des Projekts.
    /// </summary>
    Project: string;
    ProjectName: string;
    Tracker: string;
    /// <summary>Name der Verbindung (#1261): aus der Zuordnung bzw. der Projektname bei .atlas; '' ohne.</summary>
    Connection: string;
    /// <summary>Ohne Tracker: „zuordnen …“ anbieten (#1261).</summary>
    CanAssign: Boolean;
    /// <summary>Tracker-Projekt (YouTrack-ID, GitHub owner/repo) für die Fußzeile (#1262).</summary>
    TrackerProject: string;
    /// <summary>Passende Abfragen (#1262), die gewählte (Index, -1 ohne) und je Abfrage die Trefferzahl der
    /// letzten Abfrage (-1 = noch keine).</summary>
    Queries: TArray<TAtlasTrackerQuery>;
    QueryIndex: Integer;
    QueryCounts: TArray<Integer>;
    /// <summary>Der Tracker hat gezählt (#2440); sonst stammen die Zahlen aus Listen mit höchstens
    /// cAtlasIssuesMaxItems Zeilen, und eine volle Liste heißt „10+“.</summary>
    QueryCountsExact: Boolean;
    /// <summary>Zusätzlicher Filter der gewählten Abfrage (#2438); '' ohne.</summary>
    Extra: string;
    /// <summary>Zusätzlich filtern ist möglich: ein Projekt, nicht „Alle“.</summary>
    CanNarrow: Boolean;
    /// <summary>Gesendete Abfrage (bei der Vorgabe die des Anbieters) für die Fußzeile.</summary>
    QueryText: string;
    /// <summary>Klappliste zeigen (issues.queryPicker).</summary>
    Picker: Boolean;
    Querying: Boolean;
    Notice: string;
    /// <summary>Hinweis ist ein Fehler (rot).</summary>
    NoticeFailed: Boolean;
    /// <summary>„Beginnen“ läuft gerade.</summary>
    Starting: Boolean;
    Options: TAtlasIssuesOptions;
    VcsKind: TAtlasVcsKind;
    /// <summary>Filter aus der Sprint-Kachel (#1277), z. B. „„Sprint 12“, meine offen“: Items sind dann die Issues
    /// des Filters; '' ohne.</summary>
    Filter: string;
    /// <summary>Kennungen mit neuen Änderungen seit dem letzten Öffnen (#1271, Punkt an der Zeile).</summary>
    Unseen: TArray<string>;
    /// <summary>Marken „wieder offen“ (#2127, issues.reopened); leer ohne.</summary>
    Reopened: TArray<TAtlasTrackerReopen>;
    /// <summary>Prüfzustände des Trackers (#2126, issues.reviewStates): Zeilen in diesen Zuständen bieten „Prüfen“
    /// statt „Beginnen“; leer = nur im Kontextmenü.</summary>
    ReviewStates: TArray<string>;
    /// <summary>Klappliste „Tracker-Projekt“ (#1927, issues.projectPicker), ihre Einträge und die Wahl ('' =
    /// automatisch, "*" = alle, sonst „projekt@verbindung“).</summary>
    ProjectPicker: Boolean;
    ProjectChoices: TArray<TAtlasTrackerChoice>;
    ProjectKey: string;
    /// <summary>Eintrag „Alle Tracker-Projekte“ anbieten (issues.allProjects).</summary>
    AllProjects: Boolean;
    /// <summary>Name des Delphi-Projekts, nach dem „Automatisch“ wählt; '' ohne.</summary>
    AutomaticName: string;
    /// <summary>Gruppen bei „Alle“ (#1928); bei „Alle zusammen“ (#2645) nur Hinweise unter der Liste: je Quelle ohne
    /// frisches Ergebnis ein Kopf ohne Zeilen (Total = -1); leer sonst.</summary>
    Groups: TArray<TAtlasIssuesGroup>;
    /// <summary>Eintrag „Alle zusammen“ anbieten (issues.allTogether).</summary>
    AllTogether: Boolean;
    /// <summary>„Alle zusammen“ (#2645): Quellen der Zeilen, Sortierung und Filter.</summary>
    Together: TAtlasIssuesTogether;
    /// <summary>Tracker des gezeigten Projekts; den einer Zeile liefert TargetOf.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Die Zeilen zeigen Stimmen (#2457, issues.reactions): die Sortierung danach anbieten.</summary>
    OffersVotes: Boolean;
    /// <summary>Sperren je Zeile (#2437) in der Folge von Items; leer = alles frei.</summary>
    Locks: TArray<TAtlasIssueRowLocks>;
    /// <summary>Treffer der Abfrage, auch die nicht gezeigten; mit AAtLeast sind es mindestens so viele, weil eine
    /// Liste voll ist (cAtlasIssuesMaxItems) und der Tracker nicht gezählt hat.</summary>
    function Hits(out AAtLeast: Boolean): Integer;
    /// <summary>Hits als Text, z. B. für „ATL-123 · 3 offen“: „3“ oder „10+“.</summary>
    function OpenText: string;
    /// <summary>AKey trägt einen Punkt (ohne Groß-/Kleinschreibung).</summary>
    function IsUnseen(const AKey: string): Boolean;
    /// <summary>Marke „wieder offen“ von AKey; False ohne.</summary>
    function ReopenOf(const AKey: string; out AReopen: TAtlasTrackerReopen): Boolean;
    /// <summary>Ansicht für die Zeile AIndex: bei „Alle zusammen“ gelten Punkt, Marke „wieder offen“, aktuelles Issue,
    /// Prüfzustände und „Beginnen“ der Quelle dieser Zeile, sonst die Ansicht selbst.</summary>
    function ForRow(AIndex: Integer): TAtlasIssuesView;
    /// <summary>Gruppe der Zeile AIndex bei „Alle“ (#1928); -1 ohne.</summary>
    function GroupOf(AIndex: Integer): Integer;
    /// <summary>Tracker der Zeile AIndex: bei „Alle zusammen“ der ihrer Quelle, bei „Alle“ der ihrer Gruppe, sonst
    /// Target.</summary>
    function TargetOf(AIndex: Integer): TAtlasTrackerTarget;
    /// <summary>Sperren der Zeile AIndex; ohne Angabe alles frei.</summary>
    function LocksOf(AIndex: Integer): TAtlasIssueRowLocks;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Vor der Kennung einer gespeicherten Suche in TAtlasTrackerQuery.Key.</summary>
  cSavedKey = 'saved:';

{ TAtlasTrackerQuery }

class function TAtlasTrackerQuery.Create(const AName, AQuery, AConnection, AProject: string): TAtlasTrackerQuery;
begin
  Result.Name := Trim(AName);
  // Einzeilig: der Anbieter hängt die Abfrage an die Adresse.
  Result.Query := Trim(AQuery.Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' '));
  Result.Connection := Trim(AConnection);
  Result.Project := Trim(AProject);
  Result.Builtin := False;
  Result.SavedId := '';
  Result.SavedAt := '';
  Result.Mine := False;
end;

class function TAtlasTrackerQuery.Fallback(const AName: string): TAtlasTrackerQuery;
begin
  Result := Create(AName, '', '', '');
  Result.Builtin := True;
end;

class function TAtlasTrackerQuery.FromSaved(const ASaved: TAtlasSavedQuery;
  const ATarget: TAtlasTrackerTarget): TAtlasTrackerQuery;
begin
  Result := Create(ASaved.Name, ASaved.Query, '', '');
  Result.SavedId := ASaved.Id;
  Result.SavedAt := ATarget.Provider + '|' + ATarget.Server;
  Result.Mine := ASaved.Mine;
end;

function TAtlasTrackerQuery.IsSaved: Boolean;
begin
  Result := SavedId <> '';
end;

function TAtlasTrackerQuery.Key: string;
begin
  Result := Name;
  if IsSaved then
  begin
    Result := cSavedKey + SavedId + '@' + SavedAt;
  end;
end;

{ TAtlasTrackerChoice }

function TAtlasTrackerChoice.Caption: string;
begin
  Result := Connection;
  if Project <> '' then
  begin
    Result := Result + ' ' + #$00B7 + ' ' + Project;
  end;
end;

class function TAtlasTrackerChoice.IndexOf(const AChoices: TArray<TAtlasTrackerChoice>; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if Trim(AKey) = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AChoices) do
  begin
    if SameText(AChoices[mIndex].Key, Trim(AKey)) then
    begin
      Exit(mIndex);
    end;
  end;
end;

{ TAtlasActiveIssue }

class function TAtlasActiveIssue.Empty: TAtlasActiveIssue;
begin
  Result := Default(TAtlasActiveIssue);
end;

function TAtlasActiveIssue.Active: Boolean;
begin
  Result := Key <> '';
end;

{ TAtlasIssuesOptions }

class function TAtlasIssuesOptions.Create(AStart: TAtlasIssueStart; const ABranchPattern, ABranchBase,
  ACommitPattern: string): TAtlasIssuesOptions;
begin
  Result.Start := AStart;
  Result.BranchPattern := Trim(ABranchPattern);
  Result.BranchBase := Trim(ABranchBase);
  Result.CommitPattern := ACommitPattern;
  Result.Preview := False;
  Result.MainBranch := '';
  Result.Svn := TAtlasVcsSvnBranchOptions.Default;
  Result.Tags := False;
end;

{ TAtlasMergeFilter }

class function TAtlasMergeFilter.None: TAtlasMergeFilter;
begin
  Result := Default(TAtlasMergeFilter);
end;

{ TAtlasIssuesTogether }

function TAtlasIssuesTogether.OriginOf(AIndex: Integer; out AOrigin: TAtlasIssuesOrigin): Boolean;
begin
  AOrigin := Default(TAtlasIssuesOrigin);
  Result := Active and (AIndex >= 0) and (AIndex <= High(Rows)) and (Rows[AIndex] >= 0) and
    (Rows[AIndex] <= High(Origins));
  if Result then
  begin
    AOrigin := Origins[Rows[AIndex]];
  end;
end;

{ TAtlasIssuesGroup }

function TAtlasIssuesGroup.More: Integer;
begin
  Result := Total - Shown;
end;

{ TAtlasIssuesView }

/// <summary>Eine der Quellen von ATogether füllt ihre Liste ganz; dann kann es weitere Treffer geben.</summary>
function AnySourceFull(const ATogether: TAtlasIssuesTogether): Boolean;
var
  mSource, mRow, mCount: Integer;
begin
  Result := False;
  for mSource in ATogether.Rows do
  begin
    mCount := 0;
    for mRow in ATogether.Rows do
    begin
      if mRow = mSource then
      begin
        Inc(mCount);
      end;
    end;
    if mCount >= cAtlasIssuesMaxItems then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Summe der Treffer aller Gruppen AGroups; eine negative Zahl ist noch unbekannt.</summary>
function GroupHits(const AGroups: TArray<TAtlasIssuesGroup>; out AAtLeast: Boolean): Integer;
var
  mGroup: TAtlasIssuesGroup;
begin
  Result := 0;
  AAtLeast := False;
  for mGroup in AGroups do
  begin
    Inc(Result, Max(0, mGroup.Total));
    AAtLeast := AAtLeast or (mGroup.Total >= cAtlasIssuesMaxItems);
  end;
end;

function TAtlasIssuesView.Hits(out AAtLeast: Boolean): Integer;
begin
  Result := Length(Items);
  AAtLeast := False;
  if Together.Active then
  begin
    AAtLeast := AnySourceFull(Together);
  end
  else if Groups <> nil then
  begin
    Result := GroupHits(Groups, AAtLeast);
  end
  // Der Filter der Sprint-Kachel zeigt seine Issues vollständig.
  else if Filter = '' then
  begin
    // Gezählt ist die Abfrage ohne den Zusatzfilter; eine negative Zahl ist noch unbekannt.
    if QueryCountsExact and (Extra = '') and (QueryIndex >= 0) and (QueryIndex <= High(QueryCounts)) and
      (QueryCounts[QueryIndex] >= 0) then
    begin
      Result := Max(Result, QueryCounts[QueryIndex]);
    end
    else
    begin
      AAtLeast := Result >= cAtlasIssuesMaxItems;
    end;
  end;
end;

function TAtlasIssuesView.OpenText: string;
var
  mAtLeast: Boolean;
begin
  Result := IntToStr(Hits(mAtLeast));
  if mAtLeast then
  begin
    Result := Result + '+';
  end;
end;

function TAtlasIssuesView.IsUnseen(const AKey: string): Boolean;
var
  mKey: string;
begin
  Result := False;
  if AKey = '' then
  begin
    Exit;
  end;
  for mKey in Unseen do
  begin
    if SameText(mKey, AKey) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasIssuesView.ForRow(AIndex: Integer): TAtlasIssuesView;
var
  mOrigin: TAtlasIssuesOrigin;
begin
  Result := Self;
  if Together.OriginOf(AIndex, mOrigin) then
  begin
    if not SameText(Active.Key, mOrigin.ActiveKey) then
    begin
      Result.Active := TAtlasActiveIssue.Empty;
      Result.Active.Key := mOrigin.ActiveKey;
    end;
    Result.Project := mOrigin.Project;
    Result.Unseen := mOrigin.Unseen;
    Result.Reopened := mOrigin.Reopened;
    Result.ReviewStates := mOrigin.ReviewStates;
    Result.Options := mOrigin.Options;
    Result.VcsKind := mOrigin.VcsKind;
  end;
end;

function TAtlasIssuesView.GroupOf(AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Groups) do
  begin
    if Groups[mIndex].First <= AIndex then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasIssuesView.TargetOf(AIndex: Integer): TAtlasTrackerTarget;
var
  mOrigin: TAtlasIssuesOrigin;
  mGroup: Integer;
begin
  Result := Target;
  if Together.OriginOf(AIndex, mOrigin) then
  begin
    Exit(mOrigin.Target);
  end;
  mGroup := GroupOf(AIndex);
  if mGroup >= 0 then
  begin
    Result := Groups[mGroup].Target;
  end;
end;

function TAtlasIssuesView.LocksOf(AIndex: Integer): TAtlasIssueRowLocks;
begin
  Result := Default(TAtlasIssueRowLocks);
  if (AIndex >= 0) and (AIndex <= High(Locks)) then
  begin
    Result := Locks[AIndex];
  end;
end;

function TAtlasIssuesView.ReopenOf(const AKey: string; out AReopen: TAtlasTrackerReopen): Boolean;
var
  mReopen: TAtlasTrackerReopen;
begin
  AReopen := Default(TAtlasTrackerReopen);
  Result := False;
  if AKey = '' then
  begin
    Exit;
  end;
  for mReopen in Reopened do
  begin
    if SameText(mReopen.Key, AKey) then
    begin
      AReopen := mReopen;
      Exit(True);
    end;
  end;
end;

end.
