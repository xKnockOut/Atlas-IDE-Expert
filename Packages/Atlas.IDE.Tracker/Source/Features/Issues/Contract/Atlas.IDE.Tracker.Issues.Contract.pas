/// <summary>Vertrag der Issue-Tracker ohne VCL: Anbieter, Issues, Details, Schreiben und optionale
/// Fähigkeiten.</summary>
/// <remarks>
/// Issue-Tracker für den Bereich „Meine Issues“ der Willkommensseite (#765),
/// ohne VCL und Open Tools API.
/// - IAtlasTrackerProvider: ein Anbieter (GitHub,
///   Atlas.IDE.Tracker.Issues.Providers.GitHub; YouTrack,
///   Atlas.IDE.Tracker.Issues.Providers.YouTrack). Weitere (GitLab, Jira, Redmine)
///   kommen als eigene Umsetzung dazu, ohne dass sich der Bereich ändert; die
///   Komposition wählt sie über TAtlasTrackerTarget.Provider.
/// - Das Netz kommt wie beim Build-Server (#763) über IAtlasCiTransport; die
///   echte Umsetzung sendet das Token aus dem Anmeldespeicher von Windows als
///   „Authorization: Bearer“ nur über https und nur an ApiServer.
/// - TAtlasTrackerTarget: Anbieter, Adresse und Projekt aus der Projektdatei
///   .atlas (Abschnitt "tracker"), die Abfrage aus den Einstellungen; nie
///   Zugangsdaten.
/// - ProbeUrl: Adresse, an der „Verbindung prüfen“ (#1260) das Token einmal
///   ausprobiert; Auswertung in Atlas.IDE.Tracker.Issues.Internals.Connections.
/// - ListUrl, SentQuery, ParseList, LocaleUrl: „Testen“ im Dialog „Abfrage
///   bearbeiten“ (#1263) schickt die Abfrage einmal und zeigt die gesendete
///   Abfrage; LocaleUrl liefert die Sprache der Oberfläche (YouTrack), von der
///   die Vorgabe „Mir zugewiesen“ abhängt (TAtlasTrackerTarget.Language).
/// - TAtlasTrackerIssue: ein Issue der Liste mit den Feldern, die der Bereich
///   zeigt (GitHub: Labels und verknüpfter Pull Request mit CI-Ampel;
///   YouTrack: Zustand, Priorität, Sprint).
/// - TAtlasTrackerDetails (#1264): ein Issue für das Fenster „Atlas-Issue“ mit
///   Feldern, Beschreibung (Markdown), Kommentaren, Anhängen und verknüpften
///   Issues; IAtlasTrackerProvider.Details liest es. Kein Feld enthält ein
///   Token; Adressen kommen aus der Antwort des Trackers und werden vor dem
///   Öffnen geprüft (nur https bzw. derselbe Server).
/// - IAtlasTrackerWriter (#1266): Zustand, Zuständigkeit und Kommentar eines
///   Issues ändern (TAtlasTrackerWrite) und Werte für Klapplisten lesen
///   (Zustände, Felder, Benutzer); Anbieter, die schreiben können, setzen sie
///   zusätzlich um. Geschrieben wird über IAtlasCiSend, nur nach einem Klick
///   des Benutzers und nie wiederholt; Fehler kommen mit dem Text des Trackers
///   zurück (TAtlasTrackerWriteResult). Unter einer Zustandsmaschine
///   (#2122) trägt die Änderung statt des Zielwerts einen Übergang;
///   IAtlasTrackerStateRules liest die erlaubten Übergänge eines Issues.
///   Beim Beenden kann die Änderung einen Schließgrund tragen (#2135,
///   TAtlasTrackerClose: erledigt, nicht geplant, Duplikat, offen lassen);
///   nur GitHub wertet ihn aus.
/// - IAtlasTrackerFields (#2123): Felder des Projekts mit ihren Werten lesen
///   und einzelne Felder eines Issues setzen (Beenden-Dialog, issues.endFields);
///   nur Anbieter mit benannten Feldern (YouTrack) setzen es um.
/// - IAtlasTrackerTimeWriter (#1267): Zeit als Work Item buchen
///   (TAtlasTrackerWorkItem) und Zeiterfassung des Projekts mit Arbeitstypen
///   lesen; nur Anbieter mit Zeiterfassung (YouTrack) setzen sie um.
/// - IAtlasTrackerDescriptions (#1273): Beschreibung ungekürzt lesen und
///   zurückschreiben (abgehakte Checklisten); Anbieter, die schreiben können,
///   setzen sie zusätzlich um. Geschrieben wird über IAtlasCiSend.
/// - Verknüpfungen (#1279): TAtlasTrackerLink.Kind (hängt ab von, blockiert,
///   Unteraufgabe, übergeordnet, Duplikat, bezieht sich auf, Erwähnung) mit
///   Zustand des verknüpften Issues; Baum, Fortschritt und „blockiert“ in
///   Atlas.IDE.Tracker.Issues.Internals.Links. IAtlasTrackerLinkWriter (optional, über
///   Supports) legt Unteraufgaben an und verknüpft Issues über IAtlasCiSend.
/// - Search und Lookup (#1270): Suche der Befehlspalette, je eine Abfrage ohne
///   Pull Requests und Ampeln; Lookup liest ein Issue zur Kennung.
/// - IAtlasTrackerAccess: Anbieter, Token und Transport für Optionsseite und
///   „Meine Issues“; setzt Atlas.IDE.Tracker.Issues.Providers.TrackerAccess um
///   (Anmeldespeicher, Dialog).
/// - TAtlasIssueSearchQuery (#1270): Anfrage der Befehlspalette und der
///   Issue-Vorschläge im Kommentar-Editor (Kennung, Text oder zuletzt geöffnete).
/// - IAtlasTrackerPeople (#1278): Benutzer für @-Erwähnungen im
///   Kommentar-Editor (TAtlasTrackerUser mit Anmelde- und Anzeigename);
///   Filter und Ranked ordnen die Treffer zum getippten Text.
/// - TAtlasTrackerDevelopment (#1269): was der Tracker zur Entwicklung eines
///   Issues weiß, für den Reiter „Entwicklung“ der Vorschau: Pull Requests mit
///   Zustand (GitHub mit CI-Ampel, YouTrack aus der VCS-Anbindung) und
///   verknüpfte VCS-Änderungen (YouTrack);
///   IAtlasTrackerProvider.Development liest es. Branches und Commits kommen
///   nicht vom Tracker, sondern aus der Versionsverwaltung
///   (Atlas.IDE.Tracker.Issues.Internals.Development).
/// - TAtlasTrackerChange (#1271): eine Änderung an einem Issue (neuer
///   Kommentar, Zuweisung, Zustand) seit dem letzten Stand;
///   IAtlasTrackerProvider.Changes liest sie für die Meldungen in der
///   Benachrichtigungszentrale (Atlas.IDE.Tracker.Issues.Internals.Notify). TAtlasTrackerPoll
///   trägt den Stand von Abfrage zu Abfrage (seit wann, angemeldeter Benutzer,
///   Umfang, bei GitHub Last-Modified und X-Poll-Interval).
/// - IAtlasTrackerPullRequests (#2136, optional über Supports): beim Beenden
///   einen Pull Request anlegen (TAtlasTrackerPullSpec → TAtlasTrackerPullResult).
/// Abfragen laufen im Hintergrund; nichts davon zeigt einen Dialog.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Contract.IssueNotify;

const
  /// <summary>Beziehungen, die GitHub als Wort liefert (TAtlasTrackerLink.Relation); die Oberfläche übersetzt sie.
  /// </summary>
  cGitHubRelationPull = 'pull request';
  cGitHubRelationMentioned = 'cross-referenced';
  cGitHubRelationDependsOn = 'depends on';

type
{$SCOPEDENUMS ON}
  /// <summary>Zustand der Prüfungen (CI) eines Pull Requests: Ampel im Bereich.</summary>
  TAtlasTrackerChecks = (Unknown, Pending, Success, Failure);
  /// <summary>Zuständigkeit bei einer Änderung (#1266): lassen, mir zuweisen oder an einen Benutzer übergeben.
  /// </summary>
  TAtlasTrackerAssign = (Keep, Me, User);
  /// <summary>Werte für die Klapplisten (#1266): Zustände des Zustandsfeldes (GitHub: Labels), Namen der
  /// Zustandsfelder, Namen der Benutzerfelder (YouTrack) und Benutzer, an die übergeben werden kann. Dazu bei GitHub
  /// (#2134) die Projekte des Repositorys („owner/nummer“) und die Optionen des Statusfeldes des Projekts
  /// AField ('' = erstes); andere Anbieter liefern dafür nichts. VersionFields: Namen der Versionsfelder (YouTrack).
  /// </summary>
  TAtlasTrackerValueKind = (States, StateFields, UserFields, Users, Projects, ProjectStates, VersionFields);
  /// <summary>Art einer Verknüpfung aus Sicht des gezeigten Issues (#1279). DependsOn: dieses hängt vom anderen
  /// ab (das andere blockiert dieses); Blocks: das andere hängt von diesem ab; Subtask: das andere ist
  /// Unteraufgabe; Parent: das andere ist übergeordnet; Duplicates: dieses ist Duplikat des anderen; DuplicatedBy:
  /// das andere ist Duplikat von diesem; Mentioned: Erwähnung (GitHub); PullRequest: Pull Request (GitHub).
  /// </summary>
  TAtlasTrackerLinkKind = (Other, DependsOn, Blocks, Subtask, Parent, Duplicates, DuplicatedBy, Relates, Mentioned,
    PullRequest);
  /// <summary>Zustand eines Pull Requests im Reiter „Entwicklung“ (#1269); Unknown: nicht geliefert (#2456).
  /// </summary>
  TAtlasTrackerPullState = (Unknown, Open, Draft, Merged, Closed);
  /// <summary>Art einer Änderung an einem Issue (#1271).</summary>
  TAtlasTrackerChangeKind = (
    /// <summary>Neuer Kommentar.</summary>
    Comment,
    /// <summary>Zuständig geändert (Value: neuer Zuständiger, ToMe: mir zugewiesen).</summary>
    Assigned,
    /// <summary>Zustand geändert (Value: neuer Zustand).</summary>
    State,
    /// <summary>Beschreibung neu oder geändert; gemeldet nur, wenn sie den Benutzer erwähnt (#2461).</summary>
    Description,
    /// <summary>Sonstige Änderung, die der Tracker meldet (GitHub-Benachrichtigung ohne erkennbare Einzelheit).
    /// </summary>
    Other);
  /// <summary>Ein Grund, ein Issue zu melden (issues.notify.scope, #1271, #2435, #2461).</summary>
  TAtlasTrackerNotifyPart = Atlas.Plugin.Settings.Contract.IssueNotify.TAtlasIssueNotifyPart;
  /// <summary>Wovon gemeldet wird; leer = nichts.</summary>
  TAtlasTrackerNotifyScope = Atlas.Plugin.Settings.Contract.IssueNotify.TAtlasIssueNotifyParts;
  /// <summary>Abschluss beim Beenden (#2135, GitHub-Schließgründe).</summary>
  TAtlasTrackerClose = (
    /// <summary>Wie bisher: ein Erledigt-Zustand schließt als „completed“, sonst bleibt das Issue offen.</summary>
    ByState,
    /// <summary>Schließen als erledigt ("completed").</summary>
    Completed,
    /// <summary>Schließen als „nicht geplant“ ("not_planned").</summary>
    NotPlanned,
    /// <summary>Schließen als Duplikat ("duplicate") von TAtlasTrackerWrite.DuplicateOf.</summary>
    Duplicate,
    /// <summary>Offen lassen, auch bei einem Erledigt-Zustand.</summary>
    KeepOpen);
{$SCOPEDENUMS OFF}

  /// <summary>Höchstlängen der Texte, die die Parser aus Tracker-Antworten übernehmen (Zeichen).</summary>
  TAtlasTrackerTextLimits = record
  public const
    /// <summary>Label, Art eines Issues.</summary>
    cLabel = 40;
    /// <summary>Login, Schlagwort, Beziehung, Sprint.</summary>
    cName = 60;
    /// <summary>Vollständiger Name einer Person.</summary>
    cPerson = 80;
    /// <summary>Titel in Listen und Verweisen, Name eines Anhangs.</summary>
    cTitle = 200;
    /// <summary>Fehlermeldung des Servers.</summary>
    cMessage = 300;
    /// <summary>Titel in der Detailansicht.</summary>
    cDetailsTitle = 500;
    /// <summary>Beschreibung eines Pull Requests.</summary>
    cBody = 4000;
  end;

  /// <summary>Offener Pull Request zu einem Issue (GitHub).</summary>
  TAtlasTrackerPullRequest = record
    /// <summary>0 = kein Pull Request.</summary>
    Number: Integer;
    Checks: TAtlasTrackerChecks;
    Draft: Boolean;
    /// <summary>"unknown", "pending", "success" bzw. "failure".</summary>
    class function ChecksKey(AChecks: TAtlasTrackerChecks): string; static;
    /// <summary>Umkehrung von ChecksKey; Unknown für fremde Texte.</summary>
    class function ChecksOf(const AKey: string): TAtlasTrackerChecks; static;
  end;

  /// <summary>Benutzer des Trackers für @-Erwähnungen (#1278).</summary>
  TAtlasTrackerUser = record
    /// <summary>Anmeldename, wie ihn eine Erwähnung braucht ("anna").</summary>
    Login: string;
    /// <summary>Anzeigename ("Anna Berger"); '' ohne (GitHub).</summary>
    Name: string;
    /// <summary>Adresse seines Bildes (#2455), vom Anbieter geprüft: https beim eingetragenen Server bzw. dessen
    /// Bildserver; '' ohne.</summary>
    Avatar: string;
    /// <summary>Benutzer mit Login und Namen, ohne Leerraum am Rand.</summary>
    class function Create(const ALogin, AName: string): TAtlasTrackerUser; static;
    /// <summary>Anmelde- oder Anzeigename enthält AText (ohne Groß-/Kleinschreibung); leerer Text passt immer.
    /// </summary>
    function Matches(const AText: string): Boolean;
    /// <summary>Rang zu AText: 0 Anmeldename beginnt damit, 1 ein Wort des Anzeigenamens, 2 enthalten, 3 sonst.
    /// </summary>
    function Rank(const AText: string): Integer;
    /// <summary>Nur passende Benutzer (Matches), nach Rang, sonst in der Reihenfolge der Liste; höchstens AMax,
    /// ohne leere und doppelte Anmeldenamen.</summary>
    class function Filter(const AUsers: TArray<TAtlasTrackerUser>; const AText: string;
      AMax: Integer): TArray<TAtlasTrackerUser>; static;
    /// <summary>Wie Filter, behält aber Benutzer ohne Treffer im Text (der Tracker hat sie gefunden, etwa über die
    /// E-Mail-Adresse) hinter den passenden.</summary>
    class function Ranked(const AUsers: TArray<TAtlasTrackerUser>; const AText: string;
      AMax: Integer): TArray<TAtlasTrackerUser>; static;
  end;
{$SCOPEDENUMS ON}
  /// <summary>Beobachtet der Benutzer das Issue (Stern, #2435)? Unknown: nicht gelesen oder der Tracker kennt keinen
  /// Stern.</summary>
  TAtlasTrackerStar = (Unknown, Off, Starred);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Issue der Liste.</summary>
  TAtlasTrackerIssue = record
  public const
    /// <summary>Höchstens so viele Labels werden gelesen und gespeichert.</summary>
    cMaxLabels = 6;
    /// <summary>Höchstens so viele Zeichen eines Titels werden gespeichert.</summary>
    cMaxTitle = 200;
  public
    /// <summary>Kennung wie im Tracker: "#753" (GitHub), "ATL-123" (YouTrack).</summary>
    Key: string;
    /// <summary>Nummer im Projekt (753 bzw. 123); 0 = unbekannt.</summary>
    Number: Integer;
    Title: string;
    /// <summary>GitHub: Namen der Labels.</summary>
    Labels: TArray<string>;
    /// <summary>Tags (YouTrack) bzw. Labels (GitHub) mit Kennung und Farben (#3803).</summary>
    Tags: TArray<TAtlasIssueTag>;
    /// <summary>YouTrack: Zustand, Priorität und Sprint bzw. Board; '' ohne.</summary>
    State: string;
    Priority: string;
    Sprint: string;
    /// <summary>GitHub: verknüpfter offener Pull Request.</summary>
    PullRequest: TAtlasTrackerPullRequest;
    /// <summary>Zuständig (Anzeigename bzw. Login, mehrere mit ", "); '' ohne (#1270).</summary>
    Assignee: string;
    /// <summary>Erster Zuständiger mit Bild (#2455); Login '' ohne.</summary>
    AssigneeUser: TAtlasTrackerUser;
    /// <summary>Zahl der Stimmen (#2457); 0 ohne bzw. unbekannt.</summary>
    Votes: Integer;
    /// <summary>Anmeldenamen der Zuständigen (mehrere mit ", ") für „mir zugewiesen“: YouTrack zeigt in Assignee den
    /// vollen Namen; '' = unbekannt (kein Zuständiger oder ein älterer Zwischenspeicher).</summary>
    AssigneeLogin: string;
    /// <summary>Anmeldename des Verfassers für die Rechte an eigenen Issues (#2437); '' = unbekannt.</summary>
    Author: string;
    /// <summary>Beobachtet der Benutzer das Issue (#2435)?</summary>
    Star: TAtlasTrackerStar;
    /// <summary>Zuletzt geändert (UTC) für die gemeinsame Sortierung von „Alle zusammen“ (#2645); 0 = unbekannt.
    /// </summary>
    Updated: TDateTime;
    /// <summary>Angelegt (UTC); 0 = unbekannt. Nur die Freitextsuche liefert es (#3805).</summary>
    Created: TDateTime;
    /// <summary>Laut Tracker erledigt, unabhängig von Name und Sprache des Zustands (#3805). Nur die Freitextsuche
    /// liefert es; False heißt sonst „unbekannt“.</summary>
    Resolved: Boolean;
    /// <summary>Leeres Issue ohne Labels.</summary>
    class function Empty: TAtlasTrackerIssue; static;
  end;

  /// <summary>Stimmen für ein Issue (#2457).</summary>
  TAtlasTrackerVotes = record
    /// <summary>Der Tracker hat Stimmen geliefert.</summary>
    Known: Boolean;
    Count: Integer;
    /// <summary>Der angemeldete Benutzer hat abgestimmt.</summary>
    Own: Boolean;
    /// <summary>Own ist sicher: Der Tracker hat die eigene Stimme genannt bzw. verneint. Nur beim Laden von Belang.
    /// </summary>
    OwnKnown: Boolean;
    /// <summary>Der angemeldete Benutzer darf nicht abstimmen, weil das Issue von ihm ist (YouTrack).</summary>
    Mine: Boolean;
    /// <summary>Die eigene Stimme steht nicht hier, sondern an einem Duplikat (YouTrack): Hier lässt sie sich nicht
    /// zurücknehmen.</summary>
    OnDuplicate: Boolean;
    /// <summary>Mine und OnDuplicate sind sicher: Der Anmeldename war bekannt. Nur beim Laden von Belang.</summary>
    MineKnown: Boolean;
    /// <summary>Kann man abstimmen bzw. die eigene Stimme zurücknehmen? Nicht beim eigenen Issue, mit der Stimme an
    /// einem Duplikat und ohne bekannte Stimmen.</summary>
    function CanVote: Boolean;
  end;

  /// <summary>Eine Reaktion auf einen Kommentar, zusammengefasst über alle Personen (#2457).</summary>
  TAtlasTrackerReaction = record
    /// <summary>Name beim Tracker ("thumbs-up", "+1").</summary>
    Name: string;
    Count: Integer;
    /// <summary>Der angemeldete Benutzer hat so reagiert.</summary>
    Own: Boolean;
    /// <summary>ID der eigenen Reaktion, falls der Tracker sie zum Entfernen braucht; sonst ''.</summary>
    OwnId: string;
    /// <summary>Namen der Personen für den Tooltip; kann kürzer als Count sein.</summary>
    People: TArray<string>;
  end;

  /// <summary>Kommentar eines Issues (#1264).</summary>
  TAtlasTrackerComment = record
    /// <summary>ID beim Tracker, um darauf zu reagieren (#2457); '' unbekannt.</summary>
    Id: string;
    /// <summary>Anzeigename.</summary>
    Author: string;
    /// <summary>Urheber mit Anmeldename und Bild (#2455); Login '' unbekannt.</summary>
    User: TAtlasTrackerUser;
    /// <summary>UTC; 0 = unbekannt.</summary>
    Created: TDateTime;
    /// <summary>Markdown wie im Tracker.</summary>
    Text: string;
    /// <summary>Reaktionen (#2457), in der Reihenfolge des Trackers; leer ohne.</summary>
    Reactions: TArray<TAtlasTrackerReaction>;
    /// <summary>Wer ihn sieht (#2436).</summary>
    Visibility: TAtlasCommentVisibility;
  end;

  /// <summary>Anhang eines Issues (#1264).</summary>
  TAtlasTrackerAttachment = record
    Name: string;
    /// <summary>Bytes; -1 = unbekannt.</summary>
    Size: Int64;
    /// <summary>Absolute Adresse zum Laden.</summary>
    Url: string;
    MimeType: string;
    /// <summary>Liegt nicht beim Server des Tokens (GitHub-Dateien): öffnet im Browser statt zu laden.</summary>
    External: Boolean;
    /// <summary>Ist der Anhang ein Bild (nach MIME-Typ, sonst nach Endung)?</summary>
    function IsImage: Boolean;
  end;

  /// <summary>Verknüpftes Issue (#1264): YouTrack-Link bzw. GitHub-Verweis.</summary>
  TAtlasTrackerLink = record
    /// <summary>Kennung im selben Tracker ("ATL-12", "#753"); bei GitHub aus einem anderen Repository
    /// "owner/repo#12".</summary>
    Key: string;
    Title: string;
    /// <summary>Art der Verknüpfung wie im Tracker ("relates to", "is required for", "mentioned").</summary>
    Relation: string;
    /// <summary>Seite im Browser, wenn das Issue nicht im selben Fenster geöffnet werden kann; '' sonst.</summary>
    Page: string;
    /// <summary>Im selben Tracker und Projekt: Klick öffnet es in „Atlas-Issue“.</summary>
    Local: Boolean;
    /// <summary>Art der Verknüpfung (#1279); Other, wenn der Tracker sie nicht nennt.</summary>
    Kind: TAtlasTrackerLinkKind;
    /// <summary>Zustand des verknüpften Issues ist bekannt (#1279); sonst gelten State und Resolved nicht.
    /// </summary>
    StateKnown: Boolean;
    /// <summary>Zustand wie im Tracker ("Offen", "In Arbeit", "closed"); '' ohne.</summary>
    State: string;
    /// <summary>Erledigt (YouTrack: resolved, GitHub: closed).</summary>
    Resolved: Boolean;
    /// <summary>Kennung der Art für den Zwischenspeicher: "dependsOn", "blocks", "subtask" …; "" für Other.</summary>
    class function KindKey(AKind: TAtlasTrackerLinkKind): string; static;
    /// <summary>Umkehrung von KindKey; Other für fremde Texte.</summary>
    class function KindOf(const AKey: string): TAtlasTrackerLinkKind; static;
    /// <summary>Offen und als „hängt ab von“ verknüpft: blockiert das gezeigte Issue.</summary>
    function Blocking: Boolean;
  end;

  /// <summary>Eigenes Feld vom Typ Text (#3640), z. B. „Akzeptanzkriterien“.</summary>
  TAtlasTrackerTextField = record
    /// <summary>Name wie im Tracker.</summary>
    Name: string;
    /// <summary>Markdown; '' = leer.</summary>
    Text: string;
    /// <summary>Feld AName mit dem Inhalt AText.</summary>
    class function Create(const AName, AText: string): TAtlasTrackerTextField; static;
    /// <summary>AFields mit AText im Feld AName (ohne Groß-/Kleinschreibung); ein fehlendes Feld bleibt weg.
    /// </summary>
    class function Replaced(const AFields: TArray<TAtlasTrackerTextField>; const AName, AText: string):
      TArray<TAtlasTrackerTextField>; static;
  end;

  /// <summary>Ein Issue mit allem, was das Fenster „Atlas-Issue“ zeigt (#1264).</summary>
  TAtlasTrackerDetails = record
  public const
    /// <summary>Höchstens so viele Kommentare werden gelesen.</summary>
    cMaxComments = 100;
    /// <summary>Höchstens so viele Anhänge bzw. Verknüpfungen.</summary>
    cMaxAttachments = 50;
    cMaxLinks = 50;
    /// <summary>Höchstens so viele Zeichen je Beschreibung bzw. Kommentar.</summary>
    cMaxText = 100000;
    /// <summary>Längste Beschreibung, die Atlas zurückschreibt (#1273); länger: Invalid, nichts wird geschrieben.
    /// </summary>
    cMaxDescription = 1000000;
  public
    Key: string;
    Number: Integer;
    Title: string;
    /// <summary>Seite des Issues im Browser.</summary>
    Page: string;
    State: string;
    Priority: string;
    /// <summary>Typ (Bug, Feature …).</summary>
    Kind: string;
    Assignee: string;
    /// <summary>Anmeldename des Verfassers für die Rechte an eigenen Issues (#2437); '' = unbekannt.</summary>
    Author: string;
    /// <summary>Beobachtet der Benutzer das Issue (#2435)?</summary>
    Star: TAtlasTrackerStar;
    /// <summary>Sprint bzw. Meilenstein.</summary>
    Sprint: string;
    /// <summary>Labels (GitHub) bzw. Tags (YouTrack).</summary>
    Labels: TArray<string>;
    /// <summary>Dieselben mit Kennung und Farben (#3803), höchstens TAtlasIssueTag.cMaxTags.</summary>
    Tags: TArray<TAtlasIssueTag>;
    /// <summary>UTC; 0 = unbekannt.</summary>
    Created: TDateTime;
    Updated: TDateTime;
    /// <summary>Markdown.</summary>
    Description: string;
    /// <summary>Eigene Textfelder (#3640) in der Reihenfolge des Trackers, auch leere; GitHub hat keine.</summary>
    TextFields: TArray<TAtlasTrackerTextField>;
    /// <summary>Kommentare wurden abgefragt (issues.preview.comments).</summary>
    CommentsLoaded: Boolean;
    /// <summary>Älteste zuerst.</summary>
    Comments: TArray<TAtlasTrackerComment>;
    Attachments: TArray<TAtlasTrackerAttachment>;
    Links: TArray<TAtlasTrackerLink>;
    /// <summary>Stimmen (#2457).</summary>
    Votes: TAtlasTrackerVotes;
    /// <summary>Erster Zuständiger mit Bild (#2455); Login '' ohne.</summary>
    AssigneeUser: TAtlasTrackerUser;
    /// <summary>Zeitpunkt der Abfrage (UTC); für „Stand vom …“.</summary>
    Fetched: TDateTime;
    /// <summary>Zeitpunkt der Abfrage, aus der der Stern stammt (UTC), wenn der Stand seither selbst geändert wurde
    /// (Edited); 0 = Fetched.</summary>
    StarAt: TDateTime;
    /// <summary>Leere Details ohne Labels, Kommentare und Anhänge.</summary>
    class function Empty: TAtlasTrackerDetails; static;
    /// <summary>Zeitpunkt der Abfrage, aus der der Stern stammt (UTC).</summary>
    function StarFetched: TDateTime;
    /// <summary>Atlas hat selbst etwas geändert (Checkliste): Der Stand gilt ab ANow (UTC), der Stern bleibt so alt
    /// wie seine Abfrage.</summary>
    procedure Edited(ANow: TDateTime);
    /// <summary>Für die Liste „Meine Issues“: Kennung, Titel und Felder.</summary>
    function Issue: TAtlasTrackerIssue;
    /// <summary>Anhang mit dem Namen AName (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function AttachmentIndex(const AName: string): Integer;
  end;

  /// <summary>Pull Request zu einem Issue im Reiter „Entwicklung“ (#1269), offen oder geschlossen.</summary>
  TAtlasTrackerPull = record
    /// <summary>Nummer im Repository; 0 = unbekannt.</summary>
    Number: Integer;
    /// <summary>Kennung beim Tracker („PR-12“), wenn die Nummer fehlt; '' ohne (#2456).</summary>
    Key: string;
    Title: string;
    /// <summary>Autor; '' = unbekannt.</summary>
    Author: string;
    /// <summary>Branch des Pull Requests (head.ref).</summary>
    Branch: string;
    State: TAtlasTrackerPullState;
    /// <summary>CI-Ampel des letzten Commits; Unknown, wenn nicht abgefragt.</summary>
    Checks: TAtlasTrackerChecks;
    /// <summary>Zuletzt geändert (UTC); 0 = unbekannt.</summary>
    Updated: TDateTime;
    /// <summary>Seite im Browser; '' = ohne Link. GitHub: aus der eingetragenen Adresse gebildet. Mit
    /// TAtlasTrackerDevelopment.PullSource stammt sie aus der Antwort und wird erst nach
    /// TAtlasTrackerPullLinks.Checked zum Link.</summary>
    Page: string;
  end;

  /// <summary>Änderung in der Versionsverwaltung, die der Tracker dem Issue zugeordnet hat (YouTrack, #1269).
  /// </summary>
  TAtlasTrackerVcsChange = record
    /// <summary>Commit bzw. Revision wie in der Versionsverwaltung.</summary>
    Version: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Text: string;
    Author: string;
    /// <summary>UTC; 0 = unbekannt.</summary>
    Date: TDateTime;
  end;

  /// <summary>Was der Tracker zur Entwicklung eines Issues liefert (#1269).</summary>
  TAtlasTrackerDevelopment = record
  public const
    /// <summary>Höchstens so viele Pull Requests bzw. Änderungen.</summary>
    cMaxPulls = 20;
    cMaxChanges = 100;
  public
    /// <summary>Neueste zuerst.</summary>
    Pulls: TArray<TAtlasTrackerPull>;
    /// <summary>Anzeigename des Trackers, wenn Pulls aus seiner VCS-Anbindung stammen (YouTrack); '' sonst. Dann
    /// kommt Page aus der Antwort und ist ungeprüft (#2456).</summary>
    PullSource: string;
    /// <summary>Die Pull Requests waren nicht vollständig lesbar; Changes gilt trotzdem.</summary>
    PullsFailed: Boolean;
    /// <summary>Neueste zuerst.</summary>
    Changes: TArray<TAtlasTrackerVcsChange>;
    /// <summary>Mit dem Issue verknüpfte Branches (GitHub „Development“, #2138), Namen ohne Remote; leer ohne.
    /// </summary>
    LinkedBranches: TArray<string>;
    /// <summary>Leere Entwicklung ohne Pull Requests.</summary>
    class function Empty: TAtlasTrackerDevelopment; static;
  end;

  /// <summary>Eine Änderung an einem Issue seit dem letzten Stand (#1271).</summary>
  TAtlasTrackerChange = record
  public const
    /// <summary>Höchstlänge von Text.</summary>
    cMaxText = 300;
    /// <summary>Spielraum zwischen zwei Zeiten desselben Kommentars: Aktivität und Kommentar tragen nicht immer
    /// dieselbe Millisekunde.</summary>
    cAnchorSlackMs = 2000;
  public
    /// <summary>Kennung wie im Tracker ("ATL-123", "#753").</summary>
    Key: string;
    /// <summary>GitHub: "owner/repo" des Issues (Benachrichtigungen kommen aus allen Repositories); sonst ''.
    /// </summary>
    Project: string;
    /// <summary>Titel des Issues; '' = unbekannt.</summary>
    Title: string;
    Kind: TAtlasTrackerChangeKind;
    /// <summary>Anmeldename des Urhebers (Vergleich mit dem angemeldeten Benutzer); '' = unbekannt.</summary>
    Author: string;
    /// <summary>Anzeigename des Urhebers; '' = wie Author.</summary>
    AuthorName: string;
    /// <summary>Adresse seines Bildes wie TAtlasTrackerUser.Avatar; '' ohne.</summary>
    AuthorAvatar: string;
    /// <summary>Zeitpunkt (UTC).</summary>
    Time: TDateTime;
    /// <summary>State: neuer Zustand; Assigned: neuer Zuständiger (Anzeigename); sonst ''.</summary>
    Value: string;
    /// <summary>Assigned: dem angemeldeten Benutzer zugewiesen.</summary>
    ToMe: Boolean;
    /// <summary>State: Zustand davor (#2127, wieder geöffnete Issues); '' = unbekannt.</summary>
    Previous: string;
    /// <summary>Comment: Text des Kommentars, gekürzt auf cMaxText (#2127, Grund in der Meldung); Description: Text
    /// der Beschreibung, ebenso gekürzt; sonst ''.</summary>
    Text: string;
    /// <summary>Der Text erwähnt den angemeldeten Benutzer (#2461), und Erwähnungen gehören zum Umfang.</summary>
    Mention: Boolean;
    /// <summary>Comment: wann der Kommentar entstand (UTC), dorthin springt die Vorschau; 0 = Time.</summary>
    Anchor: TDateTime;
    /// <summary>Änderung der Art AKind an AKey von AAuthor.</summary>
    class function Create(const AKey: string; AKind: TAtlasTrackerChangeKind; const AAuthor: string;
      ATime: TDateTime): TAtlasTrackerChange; static;
    /// <summary>Anzeigename, sonst der Anmeldename.</summary>
    function Who: string;
    /// <summary>Ist AOther dieselbe Erwähnung, vielleicht aus einer anderen Abfrage? Gleiches Issue, gleiche Art und
    /// derselbe Kommentar (Anchor), bei gleichem Urheber und Text mit cAnchorSlackMs Spielraum.</summary>
    function SameMention(const AOther: TAtlasTrackerChange): Boolean;
  end;

  /// <summary>Stand der Abfrage nach Änderungen einer Verbindung (#1271), von Abfrage zu Abfrage weitergereicht.
  /// </summary>
  TAtlasTrackerPoll = record
    /// <summary>Änderungen nach diesem Zeitpunkt (UTC) sind neu.</summary>
    Since: TDateTime;
    /// <summary>Anmeldename des angemeldeten Benutzers (eigene Änderungen entfallen, Zuweisung an mich).</summary>
    Me: string;
    Scope: TAtlasTrackerNotifyScope;
    /// <summary>GitHub: Last-Modified der letzten Antwort von /notifications (If-Modified-Since); '' ohne.
    /// </summary>
    LastModified: string;
    /// <summary>GitHub: X-Poll-Interval der letzten Antwort in Sekunden; 0 ohne.</summary>
    PollSeconds: Integer;
    /// <summary>Neuester Zeitpunkt, den die Abfrage gesehen hat (UTC; auch eigene Änderungen); 0 ohne. Wird zum
    /// nächsten Since, damit eine falsch gehende Uhr nichts verschluckt.</summary>
    Latest: TDateTime;
    /// <summary>YouTrack: Sprache der Suchabfrage ("de", "en"), mit der die letzte Abfrage gelang; '' = noch
    /// unbekannt. YouTrack liest Werte wie „me“ in der Systemsprache des Servers („assignee: meine“).
    /// </summary>
    Language: string;
    /// <summary>HTTP-Status der gescheiterten Abfrage; 0 ohne Antwort oder bei Erfolg.</summary>
    FailedStatus: Integer;
    /// <summary>Fehlertext des Trackers zur gescheiterten Abfrage (einzeilig, gekürzt); '' ohne.</summary>
    FailedMessage: string;
    /// <summary>YouTrack: Suchabfrage der gescheiterten Abfrage, der Anmeldename durch LOGIN ersetzt (fürs
    /// Protokoll); '' ohne.</summary>
    FailedQuery: string;
    /// <summary>Fehler beim Lesen der Erwähnungen (#2461): bei YouTrack die Abfrage in allen Issues, bei jedem der
    /// fehlende Anmeldename; die übrigen Änderungen gelten trotzdem. None = gelesen oder nicht verlangt.</summary>
    MentionError: TAtlasCiFetchError;
    /// <summary>HTTP-Status zu MentionError; 0 ohne Antwort oder ohne Anfrage.</summary>
    MentionStatus: Integer;
    /// <summary>Eigener Stand der Erwähnungen (UTC), wenn der Anbieter sie eigens abfragt: Was danach kam, ist neu.
    /// </summary>
    MentionSince: TDateTime;
    /// <summary>Bis hierher sind die Erwähnungen gelesen (UTC), mindestens MentionSince; 0 = nicht eigens abgefragt.
    /// Wird zum nächsten MentionSince. Latest und MentionLatest heben einander nicht: Was bei einer der Abfragen
    /// scheitert, holt die nächste nach.</summary>
    MentionLatest: TDateTime;
    /// <summary>So viele Aktivitäten sind gelesen, wenn es mehr gibt, als die Abfrage der Erwähnungen schaffte; 0 =
    /// alle gelesen.</summary>
    MentionCut: Integer;
    /// <summary>Abfrage der Änderungen und Erwähnungen seit ASince für AMe im Umfang AScope.</summary>
    class function Create(ASince: TDateTime; const AMe: string; AScope: TAtlasTrackerNotifyScope): TAtlasTrackerPoll;
      static;
    /// <summary>Anmeldename, nach dem Texte durchsucht werden (#2461); '' ohne Mentioned im Umfang.</summary>
    function MentionLogin: string;
    /// <summary>Gehören Erwähnungen zum Umfang, aber der Anmeldename fehlt? Dann ist keine zu erkennen.</summary>
    function LacksLogin: Boolean;
    /// <summary>Fehlt der Anmeldename (LacksLogin), nennt MentionError den Grund: ist noch keiner bekannt,
    /// NotConfigured.</summary>
    procedure NoteMissingLogin;
  end;

  /// <summary>Was abgefragt wird; ohne Zugangsdaten.</summary>
  TAtlasTrackerTarget = record
  public const
    cGitHub = 'github';
    cYouTrack = 'youtrack';
    /// <summary>Adresse von GitHub, wenn .atlas keine nennt.</summary>
    cGitHubUrl = 'https://github.com';
  public
    /// <summary>"github" oder "youtrack".</summary>
    Provider: string;
    /// <summary>Adresse ohne „/“ am Ende: "https://github.com", "https://firma.youtrack.cloud".</summary>
    Url: string;
    /// <summary>GitHub "owner/repo", YouTrack Projektkürzel ("ATL"); bei YouTrack darf es fehlen.</summary>
    Project: string;
    /// <summary>Abfrage in der Sprache des Trackers; '' = Vorgabe des Anbieters.</summary>
    Query: string;
    /// <summary>Sprache der Oberfläche des Trackers ("de", "en"), erkannt beim Prüfen der Verbindung (#1263);
    /// '' = unbekannt. Davon hängt die Vorgabe-Abfrage ab (Atlas.IDE.Tracker.Issues.Internals.Templates).</summary>
    Language: string;
    /// <summary>GitHub ohne Adresse: github.com; GitHub-Adresse mit "/owner/repo" und ohne Projekt: das Projekt
    /// kommt aus der Adresse.</summary>
    class function Create(const AProvider, AUrl, AProject, AQuery: string): TAtlasTrackerTarget; static;
    /// <summary>Anbieter und Server bekannt, bei GitHub auch "owner/repo".</summary>
    function Configured: Boolean;
    /// <summary>Schema, Rechner und Port in Kleinbuchstaben; '' bei ungültiger Adresse (wie TAtlasCiJob.Server).
    /// </summary>
    function Server: string;
    /// <summary>Name des Eintrags im Anmeldespeicher von Windows: "Atlas:tracker:" + Server.</summary>
    function CredentialTarget: string;
    /// <summary>Kennung für Vergleich und Merker (klein).</summary>
    function Key: string;
    /// <summary>Server mit https://.</summary>
    function Secure: Boolean;
  end;

  /// <summary>Verbindung einer Abfrage: Ziel, Transport und Zeitgrenze für die ganze Abfrage.</summary>
  TAtlasTrackerCall = record
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    TimeoutMs: Integer;
    /// <summary>Auch fragen, was vom angemeldeten Benutzer stammt (#2457): seine Stimme, ob das Issue von ihm ist und,
    /// mit Kommentaren, seine Reaktionen. Das kostet eine Anfrage mehr; wer keine Stimmen zeigt, lässt es weg.
    /// </summary>
    Own: Boolean;
    /// <summary>Aufruf beim Tracker ATarget über ATransport mit Zeitgrenze, ohne Own.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      ATimeoutMs: Integer): TAtlasTrackerCall; static;
    /// <summary>Derselbe Aufruf mit Own = AOwn.</summary>
    function WithOwn(AOwn: Boolean): TAtlasTrackerCall;
  end;

{$SCOPEDENUMS ON}

  /// <summary>Ergebnis von „Branch auf dem Tracker anlegen und verknüpfen“ (#2138).</summary>
  TAtlasTrackerBranchLinkOutcome = (
    /// <summary>Nicht versucht.</summary>
    None,
    /// <summary>Branch auf dem Server angelegt und mit dem Issue verknüpft.</summary>
    Created,
    /// <summary>Das Issue hat schon einen verknüpften Branch (Branch nennt ihn); nichts angelegt.</summary>
    Found,
    /// <summary>Den Branch gibt es schon (lokal oder auf dem Server); nichts verknüpft.</summary>
    Exists,
    /// <summary>Der Remote origin ist nicht das Repository des Trackers.</summary>
    Foreign,
    /// <summary>Dem Token fehlt das Recht, Branches anzulegen.</summary>
    Denied,
    /// <summary>Anfrage gescheitert (Error, Message), bzw. der Abruf danach (Fetch).</summary>
    Failed);

{$SCOPEDENUMS OFF}

  /// <summary>Branch beim Beginnen auf dem Tracker anlegen (#2138).</summary>
  TAtlasTrackerBranchLink = record
    Outcome: TAtlasTrackerBranchLinkOutcome;
    /// <summary>Angelegter bzw. gefundener Branch ohne Remote; '' ohne.</summary>
    Branch: string;
    /// <summary>Branch, von dessen Kopf angelegt wurde; '' ohne.</summary>
    Base: string;
    Error: TAtlasCiFetchError;
    /// <summary>Erster Fehlertext des Servers; '' ohne.</summary>
    Message: string;
    /// <summary>Ergebnis AOutcome für den Branch ABranch.</summary>
    class function Make(AOutcome: TAtlasTrackerBranchLinkOutcome; const ABranch: string): TAtlasTrackerBranchLink;
      static;
    /// <summary>Fehlgeschlagen mit AError und Meldung AMessage.</summary>
    class function Failure(AError: TAtlasCiFetchError; const AMessage: string): TAtlasTrackerBranchLink; static;
    /// <summary>Created oder Found: Der Branch liegt auf dem Server und gehört zum Issue.</summary>
    function OnServer: Boolean;
  end;

  /// <summary>„Meine Issues“ auf das Tag ATag des Trackers ATarget eingrenzen und zeigen (#3803); False, wenn die
  /// Kachel ihn nicht zeigen kann.</summary>
  TAtlasTagFilterHook = reference to function(ATarget: TAtlasTrackerTarget; ATag: TAtlasIssueTag): Boolean;

  /// <summary>Branch beim Beginnen auf dem Tracker anlegen und mit dem Issue verknüpfen (#2138, GitHub
  /// createLinkedBranch); optional, „Beginnen“ fragt mit Supports. Läuft im Hintergrund.</summary>
  IAtlasTrackerBranchLinker = interface
    ['{3C9E1F74-8A25-4B6D-9E13-7F42D0B8C5A6}']
    /// <summary>AOriginUrl (Remote origin der Arbeitskopie) zeigt auf das Repository des Ziels.</summary>
    function SameRepository(const ATarget: TAtlasTrackerTarget; const AOriginUrl: string): Boolean;
    /// <summary>Hat Issue AKey schon einen verknüpften Branch, diesen (Found); gibt es ABranch auf dem Server,
    /// Exists; sonst ABranch vom Kopf von ABase (fehlt sie, vom Standard-Branch) anlegen und verknüpfen.</summary>
    function LinkBranch(const ACall: TAtlasTrackerCall; const AKey, ABranch, ABase: string): TAtlasTrackerBranchLink;
  end;

{$SCOPEDENUMS ON}

  /// <summary>Ergebnis von „Pull Request anlegen“ beim Beenden (#2136).</summary>
  TAtlasTrackerPullOutcome = (
    /// <summary>Nicht versucht.</summary>
    None,
    /// <summary>Gepusht und angelegt.</summary>
    Created,
    /// <summary>Gepusht; für den Branch gab es schon einen offenen Pull Request, kein zweiter.</summary>
    Existing,
    /// <summary>Die Arbeitskopie hat ungesicherte Änderungen; nichts gepusht.</summary>
    Dirty,
    /// <summary>Der Remote origin ist nicht das Repository des Trackers (Fork); nichts gepusht.</summary>
    Foreign,
    /// <summary>Der Push scheiterte (Message nennt den Grund); nichts angelegt.</summary>
    PushFailed,
    /// <summary>Anfrage an den Tracker gescheitert (Error, Status, Message).</summary>
    Failed);

{$SCOPEDENUMS OFF}

  /// <summary>Was beim Beenden als Pull Request angelegt werden soll (#2136).</summary>
  TAtlasTrackerPullSpec = record
    /// <summary>False = kein Pull Request.</summary>
    Wanted: Boolean;
    /// <summary>Branch des Issues (Quelle) und Ziel; Base '' = Standard-Branch des Repositorys.</summary>
    Head: string;
    Base: string;
    Title: string;
    Body: string;
    /// <summary>Labels und Meilenstein des Issues übernehmen.</summary>
    CopyIssue: Boolean;
    /// <summary>Anmeldenamen der Prüfer.</summary>
    Reviewers: TArray<string>;
    Draft: Boolean;
    /// <summary>Kein Pull Request gewünscht.</summary>
    class function None: TAtlasTrackerPullSpec; static;
  end;

  /// <summary>Angelegter bzw. vorhandener Pull Request (#2136).</summary>
  TAtlasTrackerPullResult = record
    Outcome: TAtlasTrackerPullOutcome;
    /// <summary>0 ohne Pull Request.</summary>
    Number: Integer;
    /// <summary>Seite im Browser; '' ohne.</summary>
    Url: string;
    /// <summary>Ziel des Pull Requests; '' unbekannt.</summary>
    Base: string;
    Draft: Boolean;
    Error: TAtlasCiFetchError;
    Status: Integer;
    /// <summary>Fehlertext des Servers bzw. Grund des gescheiterten Pushs; '' ohne.</summary>
    Message: string;
    /// <summary>Der Pull Request steht, aber Labels und Meilenstein bzw. Prüfer ließen sich nicht setzen.</summary>
    DecorateFailed: Boolean;
    ReviewersFailed: Boolean;
    /// <summary>Ergebnis AOutcome ohne Fehler.</summary>
    class function Make(AOutcome: TAtlasTrackerPullOutcome): TAtlasTrackerPullResult; static;
    /// <summary>Fehlgeschlagen mit AError, HTTP-Status AStatus und Meldung.</summary>
    class function Failure(AError: TAtlasCiFetchError; AStatus: Integer;
      const AMessage: string): TAtlasTrackerPullResult; static;
    /// <summary>Created oder Existing: Es gibt einen offenen Pull Request für den Branch.</summary>
    function Stands: Boolean;
  end;

  /// <summary>Pull Requests anlegen (#2136, GitHub); optional, der Beenden-Dialog fragt mit Supports. Der Transport
  /// muss IAtlasCiSend können, sonst NotConfigured. Läuft im Hintergrund.</summary>
  IAtlasTrackerPullRequests = interface
    ['{6A1D3F85-2C47-4E9B-8B05-D3E7F19A2C64}']
    /// <summary>AOriginUrl (Remote origin der Arbeitskopie) zeigt auf das Repository des Ziels.</summary>
    function SameRepository(const ATarget: TAtlasTrackerTarget; const AOriginUrl: string): Boolean;
    /// <summary>Gibt es einen offenen Pull Request mit Kopf ASpec.Head, diesen (Existing); sonst anlegen, dann
    /// Labels und Meilenstein des Issues AKey (ASpec.CopyIssue) und Prüfer setzen.</summary>
    function CreatePull(const ACall: TAtlasTrackerCall; const AKey: string;
      const ASpec: TAtlasTrackerPullSpec): TAtlasTrackerPullResult;
  end;

  /// <summary>Unteraufgaben anlegen und Issues verknüpfen (#1279); optional, die Vorschau fragt mit Supports. Der
  /// Transport muss IAtlasCiSend können, sonst NotConfigured. Läuft im Hintergrund.</summary>
  IAtlasTrackerLinkWriter = interface
    ['{8B3E5D21-4A7C-4F96-B2E8-1C6D9A4F7E53}']
    /// <summary>Neues Issue ATitle (ADescription als Markdown) im Projekt des Issues AParentKey anlegen und als
    /// Unteraufgabe verknüpfen. AKey: Kennung des neuen Issues, auch wenn nur das Verknüpfen scheiterte (dann
    /// False mit AError); '' wenn nichts angelegt wurde.</summary>
    function CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle,
      ADescription: string; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>AKey mit AOtherKey verknüpfen: DependsOn (AKey hängt von AOtherKey ab) bzw. Blocks (AOtherKey
    /// hängt von AKey ab); andere Arten: False mit Invalid.</summary>
    function AddLink(const ACall: TAtlasTrackerCall; const AKey: string; AKind: TAtlasTrackerLinkKind;
      const AOtherKey: string; out AError: TAtlasCiFetchError): Boolean;
  end;

  IAtlasTrackerProvider = interface
    ['{6F2A9C47-3E1B-4D85-B7A0-92C4E8D15F36}']
    /// <summary>Kennung wie in .atlas, z. B. "github".</summary>
    function Name: string;
    /// <summary>Anzeigename, z. B. "GitHub".</summary>
    function Caption: string;
    /// <summary>Abfrage, wenn issues.query leer ist.</summary>
    function DefaultQuery: string;
    /// <summary>Server der Schnittstelle (Origin), an den das Token gehen darf; '' ohne.</summary>
    function ApiServer(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Höchstens AMax Issues zur Abfrage, insgesamt höchstens ATimeoutMs; im Hintergrund. False mit AError,
    /// wenn keine Liste gelesen werden konnte.</summary>
    function Fetch(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs, AMax: Integer;
      out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Seite des Issues für den Browser, aus der eingetragenen Adresse; '' ohne.</summary>
    function IssuePage(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Seite eines Pull Requests; '' ohne (YouTrack).</summary>
    function PullRequestPage(const ATarget: TAtlasTrackerTarget; ANumber: Integer): string;
    /// <summary>Adresse für „Verbindung prüfen“ (#1260): der angemeldete Benutzer mit "login" in der Antwort
    /// (YouTrack /api/users/me?fields=login, GitHub /user); '' ohne gültigen Server.</summary>
    function ProbeUrl(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Adresse der Liste wie in Fetch (#1263); '' ohne gültigen Server bzw. ohne Projekt (GitHub).
    /// </summary>
    function ListUrl(const ATarget: TAtlasTrackerTarget; AMax: Integer): string;
    /// <summary>Abfrage, wie sie an den Tracker geht (mit Projekt bzw. Repository, ohne Token).</summary>
    function SentQuery(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Antwort von ListUrl lesen; False, wenn sie keine Liste ist (z. B. eine Anmeldeseite).</summary>
    function ParseList(const AText: string; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
    /// <summary>Sprache der Oberfläche (YouTrack /api/admin/globalSettings/localeSettings); '' ohne (GitHub).
    /// </summary>
    function LocaleUrl(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Issue AKey mit Feldern, Beschreibung, Anhängen und Verknüpfungen, mit AComments auch die
    /// Kommentare (sonst nicht abgefragt), insgesamt höchstens ACall.TimeoutMs; im Hintergrund (#1264). False mit
    /// AError, wenn das Issue nicht gelesen werden konnte.</summary>
    function Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Freitextsuche der Befehlspalette (#1270): höchstens AMax Issues zu AText im Projekt des Ziels, eine
    /// Abfrage ohne Pull Requests und Ampeln, höchstens ACall.TimeoutMs; im Hintergrund. Die Abfrage aus den
    /// Einstellungen (ACall.Target.Query) gilt hier nicht.</summary>
    function Search(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
      out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Issue AKey mit den Feldern der Liste (#1270), eine Abfrage, höchstens ATimeoutMs; im Hintergrund.
    /// False mit AError (NotFound, wenn es die Kennung nicht gibt).</summary>
    function Lookup(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out AIssue: TAtlasTrackerIssue; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Pull Requests (GitHub mit CI-Ampel, YouTrack aus der VCS-Anbindung) und verknüpfte VCS-Änderungen
    /// (YouTrack) zu Issue AKey, insgesamt höchstens ATimeoutMs; im Hintergrund (#1269). Ein Tracker ohne solche
    /// Angaben liefert True mit leerem Ergebnis. False mit AError, wenn die Abfrage scheiterte.</summary>
    function Development(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out ADevelopment: TAtlasTrackerDevelopment; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Änderungen an den Issues im Umfang APoll.Scope nach APoll.Since, über alle Projekte des Servers
    /// (#1271): neue Kommentare, Zuweisungen und Zustandswechsel, älteste zuerst; eigene sind noch dabei
    /// (Atlas.IDE.Tracker.Issues.Internals.Notify filtert sie). Setzt APoll.Latest (und bei GitHub LastModified und
    /// PollSeconds).
    /// Insgesamt höchstens ATimeoutMs; im Hintergrund. False mit AError, wenn nichts gelesen werden konnte.
    /// </summary>
    function Changes(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Übergang einer Zustandsmaschine (Workflow von YouTrack, #1569, #2122): Ereignis mit Kennung und
  /// Anzeigename.</summary>
  TAtlasTrackerTransition = record
    /// <summary>Kennung des Ereignisses ("in-progress"); '' = kein Übergang.</summary>
    Id: string;
    /// <summary>Anzeigename ("In Progress", "Beginnen").</summary>
    Name: string;
    /// <summary>Übergang mit Kennung AId und Namen AName.</summary>
    class function Create(const AId, AName: string): TAtlasTrackerTransition; static;
    /// <summary>Anzeigename, ohne Namen die Kennung.</summary>
    function Caption: string;
  end;

  /// <summary>Sprint eines Boards, in den „Beginnen“ das Issue aufnimmt (#2128): Namen wie im Befehl des Trackers
  /// (YouTrack „Board“, Name des Boards, Name des Sprints).</summary>
  TAtlasTrackerSprintRef = record
    Board: string;
    Sprint: string;
    /// <summary>Ende des Sprints (UTC); 0 = unbekannt.</summary>
    Finish: TDateTime;
    /// <summary>Sprint ASprint des Boards ABoard mit Ende AFinish, ohne Leerraum am Rand.</summary>
    class function Create(const ABoard, ASprint: string; AFinish: TDateTime): TAtlasTrackerSprintRef; static;
    /// <summary>Kein Sprint.</summary>
    class function None: TAtlasTrackerSprintRef; static;
    /// <summary>Board und Sprint sind gesetzt.</summary>
    function IsSet: Boolean;
  end;

  /// <summary>Regeln des Zustandsfeldes eines Issues (#1569, #2122). Steuert eine Zustandsmaschine das Feld
  /// (YouTrack „StateMachineIssueCustomField“), sind ab dem aktuellen Wert nur die Übergänge in Transitions
  /// erlaubt.</summary>
  TAtlasTrackerStateRules = record
    /// <summary>Das Feld steht unter einer Zustandsmaschine.</summary>
    StateMachine: Boolean;
    /// <summary>ID des Feldes am Issue ("82-11"), um einen Übergang auszulösen; '' unbekannt.</summary>
    FieldId: string;
    /// <summary>Aktueller Wert des Feldes; '' unbekannt.</summary>
    Current: string;
    /// <summary>Übergänge ab dem aktuellen Wert.</summary>
    Transitions: TArray<TAtlasTrackerTransition>;
  end;

  /// <summary>Wo GitHub den Zustand führt (#2134, issues.github.*): ToProject = im Projektfeld „Status“ (Projects
  /// v2), wenn das Issue in einem Projekt liegt, sonst als Label.</summary>
  TAtlasTrackerGitHubState = record
    ToProject: Boolean;
    /// <summary>Projekt „owner/nummer“ bei mehreren Projekten und für die Aufnahme; '' = erstes.</summary>
    Project: string;
    /// <summary>Issues ohne Projekt in Project aufnehmen.</summary>
    AddToProject: Boolean;
    /// <summary>„Beginnen“ legt den Branch auf GitHub an und verknüpft ihn mit dem Issue (#2138).</summary>
    LinkBranch: Boolean;
    /// <summary>Beenden-Dialog: Abschnitt „Pull Request anlegen“ vorab angehakt (#2136).</summary>
    CreatePr: Boolean;
    /// <summary>Ziel-Branch des Pull Requests; '' = Standard-Branch.</summary>
    PrBase: string;
    /// <summary>Textvorlage mit {closes}, {branch}, {commits}, {time}.</summary>
    PrBody: string;
    /// <summary>Als Entwurf vorbelegen.</summary>
    PrDraft: Boolean;
  end;

  /// <summary>Zustand im Projekt (#2134) nach einem Schreibzugriff, für die Meldung: Projekt '' = kein Projekt
  /// berührt.</summary>
  TAtlasTrackerProjectStatus = record
    Project: string;
    Before: string;
    After: string;
    /// <summary>Das Issue liegt in mehreren Projekten; Project ist das gewählte.</summary>
    Several: Boolean;
    /// <summary>Das Issue wurde erst ins Projekt aufgenommen.</summary>
    Added: Boolean;
    /// <summary>Projekte nicht lesbar (Berechtigung „project“ fehlt); der Zustand ging als Label.</summary>
    Denied: Boolean;
    /// <summary>Zustand ohne passende Option im Statusfeld; '' sonst.</summary>
    MissingOption: string;
  end;

  /// <summary>Eine Änderung an einem Issue (#1266): Zustand, Zuständigkeit und Kommentar in einem Schritt.</summary>
  TAtlasTrackerWrite = record
    /// <summary>Name des Zustandsfeldes (YouTrack, z. B. "State" oder "Status"); GitHub ohne Bedeutung.</summary>
    StateField: string;
    /// <summary>Neuer Zustand; '' = nicht ändern. GitHub: Name des Labels; ein Erledigt-Zustand schließt das
    /// Issue.</summary>
    State: string;
    /// <summary>Bisheriger Zustand aus „Beginnen“ (GitHub: dieses Label entfällt beim neuen Zustand); '' ohne.
    /// </summary>
    PreviousState: string;
    /// <summary>Name des Benutzerfeldes für die Zuständigkeit (YouTrack, z. B. "Assignee").</summary>
    AssigneeField: string;
    Assign: TAtlasTrackerAssign;
    /// <summary>Anmeldename bei Assign = User.</summary>
    Assignee: string;
    /// <summary>Kommentar (Markdown); '' = keiner.</summary>
    Comment: string;
    /// <summary>Wer den Kommentar sieht (#2436); GitHub ohne Bedeutung.</summary>
    Audience: TAtlasCommentAudience;
    /// <summary>Übergang der Zustandsmaschine statt State (#2122); Id '' = keiner. Kommentar und Zuständigkeit
    /// gehen vorher hinaus.</summary>
    Transition: TAtlasTrackerTransition;
    /// <summary>ID des Zustandsfeldes am Issue für Transition (TAtlasTrackerStateRules.FieldId).</summary>
    FieldId: string;
    /// <summary>In diesen Sprint aufnehmen (#2128); nicht gesetzt = keiner. Geht mit Zuständigkeit und Kommentar
    /// hinaus.</summary>
    Sprint: TAtlasTrackerSprintRef;
    /// <summary>Abschluss beim Beenden (#2135, GitHub); ByState = wie bisher nach State.</summary>
    Close: TAtlasTrackerClose;
    /// <summary>Close = Duplicate: Kennung des Issues, von dem dieses ein Duplikat ist ("#418").</summary>
    DuplicateOf: string;
    /// <summary>Close = Duplicate: Kommentar, falls der Tracker „Duplikat“ nicht annimmt und als „nicht geplant“
    /// schließt (ältere GitHub-Enterprise-Server); '' = der Kommentar nennt das Duplikat schon.</summary>
    DuplicateNote: string;
    /// <summary>Wo GitHub den Zustand führt (#2134).</summary>
    GitHub: TAtlasTrackerGitHubState;
    /// <summary>Nichts zu schreiben.</summary>
    class function Empty: TAtlasTrackerWrite; static;
    /// <summary>Nur ein Kommentar.</summary>
    class function CommentOnly(const AText: string): TAtlasTrackerWrite; static;
    /// <summary>Es gibt etwas zu schreiben.</summary>
    function HasWork: Boolean;
    /// <summary>Close schließt das Issue ausdrücklich (erledigt, nicht geplant, Duplikat).</summary>
    function Closes: Boolean;
  end;

  /// <summary>Ergebnis eines Schreibzugriffs (#1266).</summary>
  TAtlasTrackerWriteResult = record
    /// <summary>None = geschrieben.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>HTTP-Status der fehlgeschlagenen Anfrage; 0 ohne Antwort.</summary>
    Status: Integer;
    /// <summary>Fehlertext des Trackers ("error_description", "message"), gekürzt; '' ohne.</summary>
    Message: string;
    /// <summary>Geschrieben, aber auf einem Ersatzweg (#2135: „Duplikat“ abgelehnt, als „nicht geplant“ mit
    /// Kommentar geschlossen).</summary>
    Fallback: Boolean;
    /// <summary>Zustand im Projekt (#2134, GitHub).</summary>
    Project: TAtlasTrackerProjectStatus;
    /// <summary>Gruppe, für die der Kommentar bestimmt war und die es nicht gibt oder die der Benutzer nicht sehen
    /// darf (#2436): Nichts wurde geschrieben. '' sonst.</summary>
    MissingGroup: string;
    /// <summary>Gescheitert, aber der Kommentar steht schon am Issue: Zu einer Änderung an einem Feld (#2434) und
    /// beschränkt auf eine Gruppe (#2436) geht er als eigene Anfrage voraus. Eine Wiederholung schreibt nur noch den
    /// Rest.</summary>
    CommentWritten: Boolean;
    /// <summary>Erfolgreich.</summary>
    class function Ok: TAtlasTrackerWriteResult; static;
    /// <summary>Fehlgeschlagen mit AError, HTTP-Status AStatus und Meldung AMessage.</summary>
    class function Failed(AError: TAtlasCiFetchError; AStatus: Integer;
      const AMessage: string): TAtlasTrackerWriteResult; static;
    /// <summary>Ohne Fehler?</summary>
    function Succeeded: Boolean;
  end;

  /// <summary>Issues ändern und Werte für Klapplisten lesen (#1266). Im Hintergrund; ATransport muss zum Schreiben
  /// IAtlasCiSend unterstützen. Nichts wird wiederholt.</summary>
  IAtlasTrackerWriter = interface
    ['{C3E81F57-4A2D-4B96-8E0F-7D5A1B9C2E63}']
    /// <summary>AChange auf AKey anwenden, insgesamt höchstens ATimeoutMs (YouTrack: ein Befehl bzw. Kommentar;
    /// GitHub: Kommentar, dann Labels, Zuständigkeit und Zustand mit einem PATCH).</summary>
    function Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <summary>Werte der Art AKind; AField = Zustandsfeld bei States (YouTrack). Ohne Leserecht auf die Felder
    /// des Projekts kommt ein Fehler zurück, die Klappliste bleibt dann frei beschreibbar.</summary>
    function Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
      out AValues: TArray<string>): TAtlasTrackerWriteResult;
  end;

  /// <summary>Regeln des Zustandsfeldes eines Issues lesen (#2122): Zustandsmaschine, aktueller Wert und erlaubte
  /// Übergänge. Anbieter mit Workflow-Regeln (YouTrack) setzen es zusätzlich um; ausgelöst wird ein Übergang über
  /// IAtlasTrackerWriter.Apply mit TAtlasTrackerWrite.Transition. Im Hintergrund.</summary>
  IAtlasTrackerStateRules = interface
    ['{6A2D9E41-7C58-4B13-9F06-3E8B1D5C7A92}']
    /// <summary>Regeln des Feldes AField am Issue AKey. Ohne Zustandsmaschine ist ARules.StateMachine False (dann
    /// gilt ein Befehl mit dem Wert).</summary>
    function StateRules(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out ARules: TAtlasTrackerStateRules): TAtlasTrackerWriteResult;
  end;

  /// <summary>Felder eines Issues beim Beenden (#2123): Namen und Werte der Felder des Projekts lesen und einzelne
  /// Felder setzen. Anbieter mit benannten Feldern (YouTrack) setzen es zusätzlich um. Im Hintergrund; ATransport
  /// muss zum Schreiben IAtlasCiSend unterstützen. Nichts wird wiederholt.</summary>
  IAtlasTrackerFields = interface
    ['{998A3C54-16A0-419D-916D-13C98F50B923}']
    /// <summary>AField '': Namen der Felder des Projekts von AKey; sonst die Werte von AField (Versionen,
    /// Aufzählungen, Zustände; nicht archiviert). Ein Feld ohne Werteliste (Text, Zahl) liefert leer.</summary>
    function FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
    /// <summary>Feld AField von AKey auf AValue setzen (YouTrack: Befehl „Feld Wert“). Lehnt eine Regel des
    /// Ablaufs ab, steht ihr Text in Message.</summary>
    function SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey, AField,
      AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
  end;

  /// <summary>Eine Zeitbuchung (#1267).</summary>
  TAtlasTrackerWorkItem = record
    /// <summary>Dauer in Minuten (> 0).</summary>
    Minutes: Integer;
    /// <summary>Tag der Arbeit (lokal).</summary>
    Date: TDateTime;
    /// <summary>Arbeitstyp des Trackers; '' = ohne.</summary>
    WorkType: string;
    /// <summary>Beschreibung; '' = ohne.</summary>
    Text: string;
    /// <summary>Arbeitszeit von AMinutes Minuten am ADate mit Arbeitstyp und Text.</summary>
    class function Create(AMinutes: Integer; ADate: TDateTime; const AWorkType, AText: string): TAtlasTrackerWorkItem;
      static;
  end;

  /// <summary>Zeiterfassung im Projekt des Trackers (#1267).</summary>
  TAtlasTrackerTimeSettings = record
    /// <summary>Zeiterfassung im Projekt eingeschaltet.</summary>
    Enabled: Boolean;
    /// <summary>Arbeitstypen für die Klappliste; leer = frei.</summary>
    WorkTypes: TArray<string>;
  end;

  /// <summary>Zeit im Tracker buchen (#1267). Im Hintergrund; ATransport muss zum Buchen IAtlasCiSend unterstützen.
  /// Nichts wird wiederholt.</summary>
  IAtlasTrackerTimeWriter = interface
    ['{5B7D0E92-6C1A-4F38-9A24-E8C3F1D07B65}']
    /// <summary>Zeiterfassung und Arbeitstypen des Projekts von AKey. Ohne Leserecht auf die Einstellungen des
    /// Projekts gilt die Zeiterfassung als an (Enabled) mit den allgemeinen Arbeitstypen.</summary>
    function TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
    /// <summary>AItem auf AKey buchen.</summary>
    function BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <summary>AResult von BookTime heißt „Zeiterfassung im Projekt aus“ (die Zeit bleibt dann lokal).</summary>
    function IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
  end;

  /// <summary>Beschreibung eines Issues lesen und schreiben (#1273, Checklisten). Im Hintergrund; ATransport muss
  /// zum Schreiben IAtlasCiSend unterstützen.</summary>
  IAtlasTrackerDescriptions = interface
    ['{8A3E6D52-1F4B-4C97-B2E0-5D7A9C1F3E84}']
    /// <summary>Aktuelle Beschreibung von AKey (Markdown, ungekürzt, '' ohne). False mit AError, wenn sie nicht
    /// gelesen werden konnte oder länger als TAtlasTrackerDetails.cMaxDescription ist.</summary>
    function Description(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out AText: string; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Beschreibung von AKey durch AText ersetzen (YouTrack POST /api/issues/&lt;Kennung&gt;, GitHub PATCH
    /// …/issues/&lt;n&gt;). False mit AError; ohne Schreibrecht Unauthorized.</summary>
    function UpdateDescription(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AKey, AText: string; ATimeoutMs: Integer; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Ein Textfeld eines Issues lesen und schreiben (#3640, Akzeptanzkriterien); nur Anbieter mit eigenen
  /// Textfeldern (YouTrack). Im Hintergrund; der Transport muss zum Schreiben IAtlasCiSend unterstützen.</summary>
  IAtlasTrackerTextFields = interface
    ['{3D0B7C51-6E0A-4B7E-9C0F-2A5E1D8F7B36}']
    /// <summary>Aktueller Text des Felds AName von AKey (Markdown, ungekürzt, '' leer). False mit AError, wenn er
    /// nicht gelesen werden konnte, das Feld fehlt oder länger als TAtlasTrackerDetails.cMaxDescription ist.</summary>
    function TextField(const ACall: TAtlasTrackerCall; const AKey, AName: string; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Feld AName von AKey durch AText ersetzen; alles andere bleibt. False mit AError; ohne Schreibrecht
    /// Unauthorized.</summary>
    function UpdateTextField(const ACall: TAtlasTrackerCall; const AKey, AName, AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Benutzer für @-Erwähnungen suchen (#1278); Anbieter, die das können, setzen es zusätzlich um.
  /// </summary>
  IAtlasTrackerPeople = interface
    ['{CBC85BCF-7164-48F0-84AE-466842C69E1C}']
    /// <summary>Höchstens AMax Benutzer zu AText (YouTrack: Suche des Trackers, GitHub: mögliche Zuständige des
    /// Repositorys, hier gefiltert), eine Abfrage, höchstens ACall.TimeoutMs; im Hintergrund.</summary>
    function Users(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
      out AUsers: TArray<TAtlasTrackerUser>; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Anbieter, Token und Transport; setzt die Komposition um. Token nie im Protokoll.</summary>
  IAtlasTrackerAccess = interface
    ['{4C7E2A91-8B3D-4F06-9E15-A2D6C8B04F73}']
    /// <summary>Alle Anbieter in fester Reihenfolge (Auswahl der Optionsseite).</summary>
    function Providers: TArray<IAtlasTrackerProvider>;
    /// <summary>Anbieter zum Namen; nil, wenn es ihn nicht gibt.</summary>
    function Provider(const AName: string): IAtlasTrackerProvider;
    /// <summary>Im Anmeldespeicher steht ein Token für den Server von ATarget.</summary>
    function HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Token abfragen (verdeckter Dialog) und speichern, leer entfernt es; nur über https. True, wenn
    /// sich etwas geändert hat.</summary>
    function EnterToken(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Token des Servers entfernen; True auch, wenn es keins gab.</summary>
    function RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Transport mit dem Token, das nur an AProvider.ApiServer geht; nil ohne Token. Im Hintergrund
    /// erlaubt.</summary>
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  end;

{$SCOPEDENUMS ON}
  /// <summary>None: Befehle; Recent: zuletzt geöffnete; Key: eine Kennung; Text: Freitextsuche.</summary>
  TAtlasIssueSearchKind = (None, Recent, Key, Text);
{$SCOPEDENUMS OFF}

  TAtlasIssueSearchQuery = record
    Kind: TAtlasIssueSearchKind;
    /// <summary>Key: Kennung wie im Tracker ("ATL-12", "#42").</summary>
    Key: string;
    /// <summary>Text: Suchtext ohne Auslöser ("Speicherleck").</summary>
    Text: string;
    /// <summary>Text: zweite Suche mit weniger Begriffen, wenn die erste zu wenig findet; '' = keine (#3805).
    /// </summary>
    Wider: string;
    /// <summary>Keine Suche.</summary>
    class function None: TAtlasIssueSearchQuery; static;
    /// <summary>Gleiche Anfrage (Art, Kennung, Text und zweite Suche ohne Groß-/Kleinschreibung).</summary>
    function SameAs(const AOther: TAtlasIssueSearchQuery): Boolean;
    /// <summary>Text, dessen Zeichen in den Zeilen hervorgehoben werden.</summary>
    function Highlight: string;
  end;

  /// <summary>Ergebnis des Schreibens, im Hauptthread.</summary>
  TAtlasTrackerSendDone = reference to procedure(const AResult: TAtlasTrackerWriteResult);

implementation

uses
  System.DateUtils,
  System.Generics.Collections,
  System.StrUtils;

const
  cHttps = 'https://';
  /// <summary>Rang eines Benutzers ohne Treffer (TAtlasTrackerUser.Rank).</summary>
  cRankNone = 3;

{ TAtlasTrackerVotes }

function TAtlasTrackerVotes.CanVote: Boolean;
begin
  Result := Known and not Mine and not OnDuplicate;
end;

{ TAtlasTrackerCall }

class function TAtlasTrackerCall.Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer): TAtlasTrackerCall;
begin
  Result.Target := ATarget;
  Result.Transport := ATransport;
  Result.TimeoutMs := ATimeoutMs;
  Result.Own := False;
end;

function TAtlasTrackerCall.WithOwn(AOwn: Boolean): TAtlasTrackerCall;
begin
  Result := Self;
  Result.Own := AOwn;
end;

const
  /// <summary>Endung einer Klon-Adresse.</summary>
  cGitSuffix = '.git';
  cChecksKeys: array[TAtlasTrackerChecks] of string = ('unknown', 'pending', 'success', 'failure');
  cLinkKindKeys: array[TAtlasTrackerLinkKind] of string = ('', 'dependsOn', 'blocks', 'subtask', 'parent',
    'duplicates', 'duplicatedBy', 'relates', 'mentioned', 'pullRequest');

{ TAtlasTrackerPullRequest }

class function TAtlasTrackerPullRequest.ChecksKey(AChecks: TAtlasTrackerChecks): string;
begin
  Result := cChecksKeys[AChecks];
end;

class function TAtlasTrackerPullRequest.ChecksOf(const AKey: string): TAtlasTrackerChecks;
var
  mChecks: TAtlasTrackerChecks;
begin
  for mChecks := Low(TAtlasTrackerChecks) to High(TAtlasTrackerChecks) do
  begin
    if SameText(cChecksKeys[mChecks], AKey) then
    begin
      Exit(mChecks);
    end;
  end;
  Result := TAtlasTrackerChecks.Unknown;
end;

{ TAtlasTrackerLink }

class function TAtlasTrackerLink.KindKey(AKind: TAtlasTrackerLinkKind): string;
begin
  Result := cLinkKindKeys[AKind];
end;

class function TAtlasTrackerLink.KindOf(const AKey: string): TAtlasTrackerLinkKind;
var
  mKind: TAtlasTrackerLinkKind;
begin
  Result := TAtlasTrackerLinkKind.Other;
  if AKey = '' then
  begin
    Exit;
  end;
  for mKind := Low(TAtlasTrackerLinkKind) to High(TAtlasTrackerLinkKind) do
  begin
    if SameText(cLinkKindKeys[mKind], AKey) then
    begin
      Exit(mKind);
    end;
  end;
end;

function TAtlasTrackerLink.Blocking: Boolean;
begin
  Result := (Kind = TAtlasTrackerLinkKind.DependsOn) and StateKnown and not Resolved;
end;

{ TAtlasTrackerChange }

class function TAtlasTrackerChange.Create(const AKey: string; AKind: TAtlasTrackerChangeKind; const AAuthor: string;
  ATime: TDateTime): TAtlasTrackerChange;
begin
  Result := Default(TAtlasTrackerChange);
  Result.Key := AKey;
  Result.Kind := AKind;
  Result.Author := AAuthor;
  Result.Time := ATime;
end;

function TAtlasTrackerChange.Who: string;
begin
  Result := AuthorName;
  if Result = '' then
  begin
    Result := Author;
  end;
end;

function TAtlasTrackerChange.SameMention(const AOther: TAtlasTrackerChange): Boolean;
begin
  Result := Mention and AOther.Mention and (Kind = AOther.Kind) and SameText(Key, AOther.Key) and
    SameText(Project, AOther.Project);
  if Result and not SameDateTime(Anchor, AOther.Anchor) then
  begin
    Result := (Abs(Anchor - AOther.Anchor) * MSecsPerDay <= cAnchorSlackMs) and SameText(Author, AOther.Author) and
      (Text = AOther.Text);
  end;
end;

{ TAtlasTrackerPoll }

class function TAtlasTrackerPoll.Create(ASince: TDateTime; const AMe: string;
  AScope: TAtlasTrackerNotifyScope): TAtlasTrackerPoll;
begin
  Result := Default(TAtlasTrackerPoll);
  Result.Since := ASince;
  Result.MentionSince := ASince;
  Result.Me := AMe;
  Result.Scope := AScope;
end;

function TAtlasTrackerPoll.MentionLogin: string;
begin
  Result := '';
  if TAtlasTrackerNotifyPart.Mentioned in Scope then
  begin
    Result := Trim(Me);
  end;
end;

function TAtlasTrackerPoll.LacksLogin: Boolean;
begin
  Result := (TAtlasTrackerNotifyPart.Mentioned in Scope) and (MentionLogin = '');
end;

procedure TAtlasTrackerPoll.NoteMissingLogin;
begin
  if LacksLogin and (MentionError = TAtlasCiFetchError.None) then
  begin
    MentionError := TAtlasCiFetchError.NotConfigured;
  end;
end;

{ TAtlasTrackerIssue }

class function TAtlasTrackerIssue.Empty: TAtlasTrackerIssue;
begin
  Result := Default(TAtlasTrackerIssue);
  Result.Labels := nil;
  Result.Tags := nil;
end;

{ TAtlasTrackerUser }

class function TAtlasTrackerUser.Create(const ALogin, AName: string): TAtlasTrackerUser;
begin
  Result.Login := Trim(ALogin);
  Result.Name := Trim(AName);
  Result.Avatar := '';
end;

function TAtlasTrackerUser.Matches(const AText: string): Boolean;
begin
  Result := Rank(AText) < cRankNone;
end;

function TAtlasTrackerUser.Rank(const AText: string): Integer;
var
  mText, mName: string;
begin
  mText := LowerCase(Trim(AText));
  if (mText = '') or LowerCase(Login).StartsWith(mText) then
  begin
    Exit(0);
  end;
  mName := ' ' + LowerCase(Name);
  if Pos(' ' + mText, mName) > 0 then
  begin
    Exit(1);
  end;
  if (Pos(mText, LowerCase(Login)) > 0) or (Pos(mText, mName) > 0) then
  begin
    Exit(2);
  end;
  Result := cRankNone;
end;

function RankedUsers(const AUsers: TArray<TAtlasTrackerUser>; const AText: string; AMax: Integer;
  AKeepOthers: Boolean): TArray<TAtlasTrackerUser>;
var
  mRank, mIndex: Integer;
  mUser: TAtlasTrackerUser;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    // Stabil: je Rang in der Reihenfolge der Liste (TArray.Sort ist nicht stabil).
    for mRank := 0 to cRankNone do
    begin
      if (mRank = cRankNone) and not AKeepOthers then
      begin
        Break;
      end;
      for mIndex := 0 to High(AUsers) do
      begin
        if Length(Result) >= AMax then
        begin
          Exit;
        end;
        mUser := AUsers[mIndex];
        if (Trim(mUser.Login) = '') or (mUser.Rank(AText) <> mRank) or mSeen.ContainsKey(LowerCase(mUser.Login)) then
        begin
          Continue;
        end;
        mSeen.Add(LowerCase(mUser.Login), True);
        Result := Result + [mUser];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TAtlasTrackerUser.Filter(const AUsers: TArray<TAtlasTrackerUser>; const AText: string;
  AMax: Integer): TArray<TAtlasTrackerUser>;
begin
  Result := RankedUsers(AUsers, AText, AMax, False);
end;

class function TAtlasTrackerUser.Ranked(const AUsers: TArray<TAtlasTrackerUser>; const AText: string;
  AMax: Integer): TArray<TAtlasTrackerUser>;
begin
  Result := RankedUsers(AUsers, AText, AMax, True);
end;

{ TAtlasTrackerAttachment }

function TAtlasTrackerAttachment.IsImage: Boolean;
var
  mExt: string;
begin
  Result := MimeType.StartsWith('image/', True);
  if Result or (MimeType <> '') then
  begin
    Exit;
  end;
  mExt := LowerCase(ExtractFileExt(Name));
  Result := (mExt = '.png') or (mExt = '.jpg') or (mExt = '.jpeg') or (mExt = '.gif') or (mExt = '.bmp');
end;

{ TAtlasTrackerTextField }

class function TAtlasTrackerTextField.Create(const AName, AText: string): TAtlasTrackerTextField;
begin
  Result.Name := AName;
  Result.Text := AText;
end;

{ TAtlasTrackerDetails }

class function TAtlasTrackerDetails.Empty: TAtlasTrackerDetails;
begin
  Result := Default(TAtlasTrackerDetails);
  Result.Labels := nil;
  Result.Tags := nil;
  Result.Comments := nil;
  Result.Attachments := nil;
  Result.Links := nil;
end;

function TAtlasTrackerDetails.Issue: TAtlasTrackerIssue;
var
  mCount: Integer;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := Key;
  Result.Number := Number;
  Result.Title := Copy(Title, 1, TAtlasTrackerIssue.cMaxTitle);
  mCount := Length(Labels);
  if mCount > TAtlasTrackerIssue.cMaxLabels then
  begin
    mCount := TAtlasTrackerIssue.cMaxLabels;
  end;
  Result.Labels := Copy(Labels, 0, mCount);
  Result.Tags := Copy(Tags);
  Result.State := State;
  Result.Priority := Priority;
  Result.Sprint := Sprint;
  Result.Assignee := Assignee;
  Result.AssigneeUser := AssigneeUser;
  Result.Votes := Votes.Count;
  Result.Author := Author;
  Result.Star := Star;
end;

function TAtlasTrackerDetails.StarFetched: TDateTime;
begin
  Result := StarAt;
  if Result <= 0 then
  begin
    Result := Fetched;
  end;
end;

class function TAtlasTrackerTextField.Replaced(const AFields: TArray<TAtlasTrackerTextField>; const AName,
  AText: string): TArray<TAtlasTrackerTextField>;
var
  mIndex: Integer;
begin
  Result := Copy(AFields);
  for mIndex := 0 to High(Result) do
  begin
    if AnsiSameText(Result[mIndex].Name, AName) then
    begin
      Result[mIndex].Text := AText;
    end;
  end;
end;

procedure TAtlasTrackerDetails.Edited(ANow: TDateTime);
begin
  StarAt := StarFetched;
  Fetched := ANow;
end;

function TAtlasTrackerDetails.AttachmentIndex(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Attachments) do
  begin
    if SameText(Attachments[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TAtlasTrackerWrite }

class function TAtlasTrackerWrite.Empty: TAtlasTrackerWrite;
begin
  Result := Default(TAtlasTrackerWrite);
  Result.Assign := TAtlasTrackerAssign.Keep;
end;

class function TAtlasTrackerWrite.CommentOnly(const AText: string): TAtlasTrackerWrite;
begin
  Result := Empty;
  Result.Comment := AText;
end;

function TAtlasTrackerWrite.HasWork: Boolean;
begin
  Result := (Trim(State) <> '') or (Assign <> TAtlasTrackerAssign.Keep) or (Trim(Comment) <> '') or
    (Transition.Id <> '') or Sprint.IsSet or Closes;
end;

function TAtlasTrackerWrite.Closes: Boolean;
begin
  Result := Close in [TAtlasTrackerClose.Completed, TAtlasTrackerClose.NotPlanned, TAtlasTrackerClose.Duplicate];
end;

{ TAtlasTrackerTransition }

class function TAtlasTrackerTransition.Create(const AId, AName: string): TAtlasTrackerTransition;
begin
  Result.Id := AId;
  Result.Name := AName;
end;

function TAtlasTrackerTransition.Caption: string;
begin
  Result := Name;
  if Result = '' then
  begin
    Result := Id;
  end;
end;

{ TAtlasTrackerSprintRef }

class function TAtlasTrackerSprintRef.Create(const ABoard, ASprint: string;
  AFinish: TDateTime): TAtlasTrackerSprintRef;
begin
  Result.Board := Trim(ABoard);
  Result.Sprint := Trim(ASprint);
  Result.Finish := AFinish;
end;

class function TAtlasTrackerSprintRef.None: TAtlasTrackerSprintRef;
begin
  Result := Create('', '', 0);
end;

function TAtlasTrackerSprintRef.IsSet: Boolean;
begin
  Result := (Board <> '') and (Sprint <> '');
end;

{ TAtlasTrackerWorkItem }

class function TAtlasTrackerWorkItem.Create(AMinutes: Integer; ADate: TDateTime; const AWorkType,
  AText: string): TAtlasTrackerWorkItem;
begin
  Result.Minutes := AMinutes;
  Result.Date := ADate;
  Result.WorkType := Trim(AWorkType);
  Result.Text := AText;
end;

{ TAtlasTrackerWriteResult }

class function TAtlasTrackerWriteResult.Ok: TAtlasTrackerWriteResult;
begin
  Result.Error := TAtlasCiFetchError.None;
  Result.Status := 0;
  Result.Message := '';
  Result.Fallback := False;
  Result.Project := Default(TAtlasTrackerProjectStatus);
  Result.MissingGroup := '';
  Result.CommentWritten := False;
end;

class function TAtlasTrackerWriteResult.Failed(AError: TAtlasCiFetchError; AStatus: Integer;
  const AMessage: string): TAtlasTrackerWriteResult;
begin
  Result.Error := AError;
  Result.Status := AStatus;
  Result.Message := AMessage;
  Result.Fallback := False;
  Result.Project := Default(TAtlasTrackerProjectStatus);
  Result.MissingGroup := '';
  Result.CommentWritten := False;
end;

function TAtlasTrackerWriteResult.Succeeded: Boolean;
begin
  Result := Error = TAtlasCiFetchError.None;
end;

{ TAtlasTrackerDevelopment }

class function TAtlasTrackerDevelopment.Empty: TAtlasTrackerDevelopment;
begin
  Result := Default(TAtlasTrackerDevelopment);
  Result.Pulls := nil;
  Result.Changes := nil;
  Result.LinkedBranches := nil;
end;

{ TAtlasTrackerBranchLink }

class function TAtlasTrackerBranchLink.Make(AOutcome: TAtlasTrackerBranchLinkOutcome;
  const ABranch: string): TAtlasTrackerBranchLink;
begin
  Result := Default(TAtlasTrackerBranchLink);
  Result.Outcome := AOutcome;
  Result.Branch := ABranch;
  Result.Error := TAtlasCiFetchError.None;
end;

class function TAtlasTrackerBranchLink.Failure(AError: TAtlasCiFetchError;
  const AMessage: string): TAtlasTrackerBranchLink;
begin
  Result := Make(TAtlasTrackerBranchLinkOutcome.Failed, '');
  if AError = TAtlasCiFetchError.Unauthorized then
  begin
    Result.Outcome := TAtlasTrackerBranchLinkOutcome.Denied;
  end;
  Result.Error := AError;
  Result.Message := AMessage;
end;

function TAtlasTrackerBranchLink.OnServer: Boolean;
begin
  Result := Outcome in [TAtlasTrackerBranchLinkOutcome.Created, TAtlasTrackerBranchLinkOutcome.Found];
end;

{ TAtlasTrackerPullSpec }

class function TAtlasTrackerPullSpec.None: TAtlasTrackerPullSpec;
begin
  Result := Default(TAtlasTrackerPullSpec);
  Result.Wanted := False;
end;

{ TAtlasTrackerPullResult }

class function TAtlasTrackerPullResult.Make(AOutcome: TAtlasTrackerPullOutcome): TAtlasTrackerPullResult;
begin
  Result := Default(TAtlasTrackerPullResult);
  Result.Outcome := AOutcome;
  Result.Error := TAtlasCiFetchError.None;
end;

class function TAtlasTrackerPullResult.Failure(AError: TAtlasCiFetchError; AStatus: Integer;
  const AMessage: string): TAtlasTrackerPullResult;
begin
  Result := Make(TAtlasTrackerPullOutcome.Failed);
  Result.Error := AError;
  Result.Status := AStatus;
  Result.Message := AMessage;
end;

function TAtlasTrackerPullResult.Stands: Boolean;
begin
  Result := Outcome in [TAtlasTrackerPullOutcome.Created, TAtlasTrackerPullOutcome.Existing];
end;

{ TAtlasTrackerTarget }

function TrimSlashes(const AText: string): string;
begin
  Result := Trim(AText);
  while (Result <> '') and (Result[1] = '/') do
  begin
    Delete(Result, 1, 1);
  end;
  while (Result <> '') and (Result[Length(Result)] = '/') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

{ TAtlasTrackerTarget }

class function TAtlasTrackerTarget.Create(const AProvider, AUrl, AProject, AQuery: string): TAtlasTrackerTarget;
var
  mOrigin, mPath: string;
  mParts: TArray<string>;
begin
  Result.Provider := LowerCase(Trim(AProvider));
  Result.Url := Trim(AUrl);
  while (Result.Url <> '') and (Result.Url[Length(Result.Url)] = '/') do
  begin
    Delete(Result.Url, Length(Result.Url), 1);
  end;
  Result.Project := TrimSlashes(AProject);
  Result.Query := Trim(AQuery);
  Result.Language := '';
  if Result.Provider <> cGitHub then
  begin
    Exit;
  end;
  if Result.Url = '' then
  begin
    Result.Url := cGitHubUrl;
  end;
  // "https://github.com/owner/repo" ohne Projekt: Projekt aus der Adresse.
  mOrigin := Result.Server;
  if mOrigin = '' then
  begin
    Exit;
  end;
  mPath := TrimSlashes(Copy(Result.Url, Length(mOrigin) + 1, MaxInt));
  // Klon-Adresse „…/owner/repo.git“ (aus git remote kopiert): ohne „.git“, sonst sucht GitHub ein Repo
  // „repo.git“ (Suche 422, Sprint 404).
  if EndsText(cGitSuffix, mPath) then
  begin
    mPath := TrimSlashes(Copy(mPath, 1, Length(mPath) - Length(cGitSuffix)));
  end;
  if mPath = '' then
  begin
    Exit;
  end;
  mParts := mPath.Split(['/']);
  if Length(mParts) = 2 then
  begin
    if Result.Project = '' then
    begin
      Result.Project := mPath;
    end;
    Result.Url := Copy(Result.Url, 1, Length(mOrigin));
  end;
end;

function TAtlasTrackerTarget.Configured: Boolean;
begin
  Result := (Provider <> '') and (Server <> '');
  if Result and (Provider = cGitHub) then
  begin
    Result := (Pos('/', Project) > 1) and (Pos('/', Project) < Length(Project));
  end;
end;

function TAtlasTrackerTarget.Server: string;
begin
  // Dieselben Regeln wie beim Build-Server: nur http(s), nie ein Benutzer in der Adresse.
  Result := TAtlasCiJob.Create('', Url, '', False, '').Server;
end;

function TAtlasTrackerTarget.CredentialTarget: string;
begin
  Result := '';
  if Server <> '' then
  begin
    Result := 'Atlas:tracker:' + Server;
  end;
end;

function TAtlasTrackerTarget.Key: string;
begin
  Result := LowerCase(Provider + '|' + Url + '|' + Project + '|' + Query);
end;

function TAtlasTrackerTarget.Secure: Boolean;
begin
  Result := SameText(Copy(Server, 1, Length(cHttps)), cHttps);
end;

{ TAtlasIssueSearchQuery }

class function TAtlasIssueSearchQuery.None: TAtlasIssueSearchQuery;
begin
  Result.Kind := TAtlasIssueSearchKind.None;
  Result.Key := '';
  Result.Text := '';
  Result.Wider := '';
end;

function TAtlasIssueSearchQuery.SameAs(const AOther: TAtlasIssueSearchQuery): Boolean;
begin
  Result := (Kind = AOther.Kind) and SameText(Key, AOther.Key) and SameText(Text, AOther.Text) and
    SameText(Wider, AOther.Wider);
end;

function TAtlasIssueSearchQuery.Highlight: string;
begin
  case Kind of
    TAtlasIssueSearchKind.Key:
      Result := Key;
    TAtlasIssueSearchKind.Text:
      Result := Text;
  else
    Result := '';
  end;
end;

end.
