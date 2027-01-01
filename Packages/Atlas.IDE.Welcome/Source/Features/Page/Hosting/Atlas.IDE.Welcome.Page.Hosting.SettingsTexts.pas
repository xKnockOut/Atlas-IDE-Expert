/// <summary>Texte der Willkommensseite im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Für Atlas.IDE.Welcome.Page.Hosting.SettingsSection und deren Layouts. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.SettingsTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasWelcomeSettingsTextId = (
    CiLogin, ResetUsage, TipsUsageTracking, UnblockTips, ActiveLayout, Columns, Continue, ContinueCount,
    ContinueFetch, ContinueIncoming, CustomLayout, Discover, Greeting, Header, Help, HelpDesktop, HelpReportFolder,
    HelpReportUrl, IdePage, IssuesLink, Layout, LayoutDelete, LayoutNew, LayoutRename, MaxProjects, NewFromTemplate,
    OpenOnStart, OpenWhenNoProject, ProjectSetup, Projects, QuickActions, QuickActionsConsole, QuickActionsItem,
    RefreshVcs, Saved, Search, SearchSymbols, StatusTile, StatusTileOnlyProblems, Tests, TestsCi, TestsCiInterval,
    TestsCiNotify, TestsCiProvider, TestsMaxFailures, Trends, TrendsPoints, TrendsSeries, Unsaved, UnsavedAlert,
    UnsavedHideClean, UnsavedMinAge, UnsavedWarn, WhatsNew, WhatsNewAfterUpdate, WhatsNewAlways, WhatsNewOff,
    ContinueIssues, ContinueIssuesCount);

  TAtlasWelcomeSettingsTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasWelcomeSettingsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasWelcomeSettingsTextId] of string = (
    ('Befehl „Zugang zum Build-Server hinterlegen …“',
     'Zählung zurücksetzen',
     'Nutzung je Befehl lokal zählen (für die Auswahl der Tipps)',
     'Gesperrte Tipps wieder zeigen',
     'Aktives Layout:',
     'Spalten der Seite:',
     'Bereich „Weiterarbeiten“ (Arbeitsstand beim Schließen merken und fortsetzen)',
     'Anzahl der Arbeitsstände (1–20)',
     'Vorher im Hintergrund abrufen (fetch, 5 s, ohne Anmeldung)',
     'Eingehende Commits zu den eigenen Dateien zeigen',
     'Willkommensseite frei anordnen („Seite anpassen“, Befehl Atlas.WelcomeCustomize)',
     'Karte „Atlas entdecken“ (ein Tipp je Start)',
     'Grußzeile im Kopf',
     'Kopf mit Symbol und Version',
     'Bereich „Hilfe und Rückmeldung“ (Atlas-Doku, Tastenkürzel, Problem melden)',
     'Desktop',
     'Ordner für das Diagnosepaket (leer: Desktop):',
     'Ziel für „Issue-Seite öffnen“ (http:// oder https://):',
     'Auf der Willkommensseite der IDE zeigen',
     'Einstellungen …',
     'Atlas-Layout verwenden (ein Bereich „Atlas“ oben)',
     'Löschen',
     'Neu …',
     'Umbenennen …',
     'Anzahl der gezeigten Projekte (1–30):',
     'Knöpfe „Neu mit Atlas“ (Unit, Formular, Testklasse)',
     '„Atlas-Start“ beim Start der IDE öffnen',
     '„Atlas-Start“ öffnen, wenn kein Projekt mehr geladen ist',
     'Karte „Projekt für Atlas einrichten“ (atlas.json, Baseline, Suchpfade und Defines)',
     'Bereich „Projekte“ mit Branch, Build und Prüfung je Projekt',
     'Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“',
     'Programm für „Konsole“ (leer = wt.exe; ohne Windows-Terminal cmd.exe)',
     'Knopf „%s“',
     'Branch und Änderungen beim Anzeigen frisch abfragen',
     'Reiter „Gemerkt“ (Notizen, Lesezeichen und Favoriten aller Projekte)',
     'Suchfeld zeigen',
     'Gruppe „Symbole“ im Suchfeld (braucht laufenden Server)',
     'Zustandskachel „Atlas“ (Server, Version, Index, Einrichtung, Diagnosemodus)',
     'Zustandskachel nur zeigen, wenn eine Zeile gelb oder rot ist',
     'Bereich „Testergebnisse“ mit dem letzten Testlauf je Projekt',
     'Ergebnisse vom Build-Server (Server und Job aus der .atlas des Projekts)',
     'Build-Server höchstens alle so viele Minuten abfragen (1–1440):',
     'Hinweis, wenn der Build auf dem Server rot wird',
     'Anbieter, wenn die .atlas keinen nennt:',
     'Gezeigte fehlgeschlagene Tests (1–50):',
     'Bereich „Projektverlauf“ mit Linien über die letzten Builds',
     'Gespeicherte Builds je Projekt (2–100):',
     'Reihe im Projektverlauf: %s',
     'Bereich „Nicht gesichert“ (Änderungen, Commits und Stashes aller Projekte)',
     'Rot ab Stunden:',
     'Bereich ausblenden, wenn alles gesichert ist',
     'Nicht Gesichertes erst ab Stunden zeigen (0–8760):',
     'Gelb ab Stunden:',
     'Karte „Neu in Atlas“ zeigen:',
     'einmalig nach einem Update',
     'immer',
     'nie',
     'Reiter „Issues“ (Arbeitsstand je aktivem Issue merken)',
     'Anzahl der Arbeitsstände je Issue (1–30)'),
    ('Command “Store build server access …”',
     'Reset usage count',
     'Count command usage locally (to choose tips)',
     'Show blocked tips again',
     'Active layout:',
     'Page columns:',
     '“Continue working” section (remember the work state when closing and resume it)',
     'Number of work states (1–20)',
     'Fetch in the background first (5 s, without sign-in)',
     'Show incoming commits touching your files',
     'Arrange the welcome page freely (“Customize page”, command Atlas.WelcomeCustomize)',
     'Card "Discover Atlas" (one tip per start)',
     'Greeting in the header',
     'Header with symbol and version',
     '“Help and feedback” section (Atlas docs, shortcuts, report a problem)',
     'Desktop',
     'Folder for the diagnostic package (empty: desktop):',
     'Target of “Open issue page” (http:// or https://):',
     'Show on the IDE welcome page',
     'Settings …',
     'Use Atlas layout (one “Atlas” section on top)',
     'Delete',
     'New…',
     'Rename…',
     'Number of projects shown (1–30):',
     '“New with Atlas” buttons (unit, form, test class)',
     'Open “Atlas Start” when the IDE starts',
     'Open “Atlas Start” when no project is loaded any more',
     '“Set up project for Atlas” card (atlas.json, baseline, search paths and defines)',
     '"Projects" section with branch, build and check per project',
     'Quick actions per project in “Projects” and “Continue”',
     'Program for “Console” (empty = wt.exe; without Windows Terminal cmd.exe)',
     'Button “%s”',
     'Query branch and changes when shown',
     '“Saved” tab (notes, bookmarks and favorites of all projects)',
     'Show search field',
     '“Symbols” group in the search field (needs a running server)',
     'Status tile "Atlas" (server, version, index, setup, diagnostic mode)',
     'Show the status tile only when a row is yellow or red',
     '“Test results” section with the last test run per project',
     'Results from the build server (server and job from the project’s .atlas)',
     'Query the build server at most every so many minutes (1–1440):',
     'Notify when the build on the server turns red',
     'Provider if .atlas names none:',
     'Failed tests shown (1–50):',
     '"Project history" section with lines over the last builds',
     'Stored builds per project (2–100):',
     'Series in project history: %s',
     '"Not saved" section (changes, commits and stashes of all projects)',
     'Red after hours:',
     'Hide the section when everything is saved',
     'Show unsaved work only after hours (0–8760):',
     'Yellow after hours:',
     'Show the "New in Atlas" card:',
     'once after an update',
     'always',
     'never',
     '"Issues" tab (remember the work state per active issue)',
     'Number of work states per issue (1–30)'));

{ TAtlasWelcomeSettingsTexts }

class function TAtlasWelcomeSettingsTexts.Text(AId: TAtlasWelcomeSettingsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
