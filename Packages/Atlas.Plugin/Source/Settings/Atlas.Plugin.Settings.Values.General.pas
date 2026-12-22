/// <summary>Einstellungen des Plugins, Bereich Allgemein (Statusfeld, Server, Index, Robustheit).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Allgemein (Statusfeld, Server, Index, Robustheit) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.General;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  cMinHangThreshold = 100;
  cMaxHangThreshold = 10000;
  cDefaultHangThreshold = 500;
  /// <summary>Wie TAtlasTimeLimit.cMinMs/MaxMs (#493).</summary>
  cMinProviderTimeLimit = 50;
  cMaxProviderTimeLimit = 5000;
  cDefaultProviderTimeLimit = 200;
  /// <summary>Vorgabe der Speichergrenze des Symbolindex in MB.</summary>
  cDefaultMemoryBudgetMb = 768;
  /// <summary>Vorgabe der Threads für Prüfläufe (#2952, checkThreads): 1 = ein Thread wie bisher.</summary>
  cDefaultCheckThreads = 1;
  /// <summary>Grenzen und Vorgabe für diagnostic.slowMs: ab so vielen ms gilt ein Aufruf als langsam.</summary>
  cMinDiagnosticSlowMs = 1;
  cMaxDiagnosticSlowMs = 1000;
  cDefaultDiagnosticSlowMs = 16;
  /// <summary>Grenzen und Vorgabe für diagnostics.stabilityDays: Aufbewahrung des Stabilitätsbuchs in Tagen (#4016).
  /// </summary>
  cMinStabilityDays = 1;
  cMaxStabilityDays = 365;
  cDefaultStabilityDays = 90;
  /// <summary>Vorgabe für diagnostics.hangGuardThresholdMs: ab so vielen ms zählt ein Hänger für die Sicherung je
  /// Funktion (#4009); Grenzen wie robustness.hangThresholdMs.</summary>
  cDefaultHangGuardThreshold = 1000;
  /// <summary>Obergrenze und Vorgabe für diagnostics.handleWarnPercent: Hinweis ab diesem Anteil der Grenze für
  /// GDI- und USER-Handles (#4010); 0 = kein Hinweis.</summary>
  cMaxHandleWarnPercent = 100;
  cDefaultHandleWarnPercent = 80;
  /// <summary>Grenzen und Vorgabe für architecture.centralUnits (Zahl der zentralen Units).</summary>
  cMinCentralUnits = 5;
  cMaxCentralUnits = 100;
  cDefaultCentralUnits = 15;
  /// <summary>Grenzen und Vorgaben für hotspots.months und hotspots.coupling.minCommits.</summary>
  cMinHotspotsMonths = 1;
  cMaxHotspotsMonths = 60;
  cDefaultHotspotsMonths = 12;
  cMinCouplingCommits = 2;
  cMaxCouplingCommits = 1000;
  cDefaultCouplingCommits = 5;
  /// <summary>Speichergrenze des Symbolindex im Server (#492); 0 = unbegrenzt.</summary>
  cMaxMemoryBudgetMb = 65536;
  /// <summary>Obergrenze von checkThreads (#2952); 0 = automatisch (Kerne minus 1).</summary>
  cMaxCheckThreads = 64;
  /// <summary>Obergrenze von server.statusPort (#1902); 0 = Statusseite aus.</summary>
  cMaxServerStatusPort = 65535;
  /// <summary>Grenzen für safeMode.startupTimeoutMs und safeMode.keepSettingsHistory (#722).</summary>
  cMinSafeStartupTimeout = 1000;
  cMaxSafeStartupTimeout = 120000;
  cMaxSafeSettingsHistory = 50;
  /// <summary>Vorgaben: Zeitgrenze des Starts in ms (gemessen bis zur freien Nachrichtenschleife, mit Desktop,
  /// übrigen Packages und Projekt, #874) und Zahl der aufbewahrten Einstellungsstände.</summary>
  cDefaultSafeStartupTimeout = 30000;
  cDefaultSafeSettingsHistory = 5;
  /// <summary>Grenzen für notifications.maxEntries (#601); wie TAtlasNotificationCenter.cMinEntries/MaxMaxEntries
  /// (Test prüft Gleichheit).</summary>
  cMinNotificationEntries = 10;
  cMaxNotificationEntries = 1000;
  cDefaultNotificationEntries = 200;
  /// <summary>Werte von help.source (#1886): GitHub-Doku des installierten Versionstags bzw. lokale HTML-Seiten.
  /// </summary>
  cHelpSourceOnline = 'online';
  cHelpSourceLocal = 'local';
  /// <summary>Werte von help.docBrowser.visibility (#2430): kleinste Sichtbarkeit im Fenster „Atlas-Doku“.
  /// </summary>
  cDocVisibilityPublished = 'published';
  cDocVisibilityPublic = 'public';
  cDocVisibilityProtected = 'protected';
  cDocVisibilityAll = 'all';

type
  /// <summary>Plugin-Einstellungen: Server, Index, sicherer Modus, Architektur und Hotspots.</summary>
  TAtlasPluginGeneralServerSettings = record
    /// <summary>Ab so vielen Millisekunden ohne Antwort gilt die IDE als hängend (#501).</summary>
    HangThresholdMs: Integer;
    /// <summary>Zeitlimit für Aufrufe von Datenquellen aus dem Hauptthread (#493); länger gilt als Fehler.</summary>
    ProviderTimeLimitMs: Integer;
    /// <summary>Hinweis im Meldungsfenster nach langen Hängern (ab 2 s, #501).</summary>
    HangHint: Boolean;
    /// <summary>Pfad zu AtlasServer.exe; leer: neben dem Plugin bzw. Output\Win64\Debug\Bin.</summary>
    ServerPath: string;
    /// <summary>Projektdatei .atlas lesen (#486): Einstellungen für alle im Team aus dem Repository, Vorrang vor
    /// den persönlichen; dazu der Befehl „Projektdatei .atlas öffnen“ (Atlas.TeamFile) mit Tipp. Aus = nur die
    /// persönlichen Einstellungen gelten, Befehl und Tipp verschwinden.</summary>
    TeamFile: Boolean;
    /// <summary>Umfang des Symbolindex für alle Projekte (#652, index.* in settings.json).</summary>
    IndexProjectGroup: Boolean;
    IndexSearchPaths: Boolean;
    IndexLibraryPaths: Boolean;
    /// <summary>Verwendungen der Bezeichner mit indizieren (#492, index.usages).</summary>
    IndexUsages: Boolean;
    /// <summary>Speichergrenze des Symbolindex in MB (#492, memoryBudgetMb); darüber lagert der Server
    /// zuerst die Verwendungen aus. 0 = unbegrenzt.</summary>
    MemoryBudgetMb: Integer;
    /// <summary>Arbeitsthreads für Prüfläufe über mehrere Dateien (#2952, checkThreads): --check und die
    /// Projektprüfung in der IDE. 1 = ein Thread wie bisher, 0 = automatisch (Kerne minus 1).</summary>
    CheckThreads: Integer;
    /// <summary>Port der Statusseite aller Atlas-Server an 127.0.0.1 (#1902, server.statusPort in settings.json);
    /// 0 (Vorgabe) = aus.</summary>
    ServerStatusPort: Integer;
    /// <summary>Diagnosemodus (#479, diagnosticMode.enabled): Diagnosefenster mit Zeitmessung je Abfrage der
    /// Vervollständigung; Vorgabe aus. Aus heißt: keine Messung, kein Fenster, keine Statuszeile.</summary>
    DiagnosticMode: Boolean;
    /// <summary>Zeiten des Plugins im Diagnosefenster (diagnosticMode.pluginTimings): Hauptthread je
    /// Funktion, Server-Anfragen, Quellen im Hintergrund, Hänger; Vorgabe an, wirkt nur im Diagnosemodus.</summary>
    DiagnosticPluginTimings: Boolean;
    /// <summary>Ab so vielen ms eigener Zeit gilt ein Aufruf als langsam (diagnosticMode.slowThresholdMs,
    /// 1 bis 1000); Vorgabe 16, ein Bild bei 60 Hz.</summary>
    DiagnosticSlowMs: Integer;
    /// <summary>Menüeintrag „Prozesse am Projekt…“ (#62, diagnostics.processes): Index-Cache, Sperre und
    /// angemeldete LSP- und MCP-Prozesse; Vorgabe an.</summary>
    DiagnosticsProcesses: Boolean;
    /// <summary>Knopf „Auswerten“ für die Hänger des Diagnosepakets (#3636, diagnostics.hangAnalysis): im Dialog
    /// „Problem melden“ und im Fenster „Atlas-Diagnose“; Vorgabe an.</summary>
    DiagnosticsHangAnalysis: Boolean;
    /// <summary>Ladezeit je Package beim Start der IDE messen (#516, diagnostics.packageLoadTimes); die Ansicht
    /// „Ladezeit der Packages…“ bleibt auf Abruf; Vorgabe an.</summary>
    DiagnosticsPackageLoadTimes: Boolean;
    /// <summary>Hauptthread-Zeit je Modul messen (#3925, diagnostics.mainThreadByModule): Reiter im Fenster
    /// „Atlas-Diagnose“ und Abschnitt im Diagnosepaket; Vorgabe an.</summary>
    DiagnosticsMainThreadByModule: Boolean;
    /// <summary>Stabilitätsbuch führen (#4016, diagnostics.stabilityLog): Abstürze, Hänger, Abschaltungen,
    /// Server-Abstürze und interne Compilerfehler über Wochen; Vorgabe an.</summary>
    DiagnosticsStabilityLog: Boolean;
    /// <summary>Aufbewahrung des Stabilitätsbuchs in Tagen (#4016, diagnostics.stabilityDays, 1 bis 365); Vorgabe 90.
    /// </summary>
    DiagnosticsStabilityDays: Integer;
    /// <summary>Hänger-Sicherung je Funktion (#4009, diagnostics.hangGuard): wiederholte Hänger bremsen den Takt
    /// der Funktion erst und schalten sie danach ab; Vorgabe an.</summary>
    DiagnosticsHangGuard: Boolean;
    /// <summary>Ab so vielen Millisekunden zählt ein Hänger für die Hänger-Sicherung (#4009,
    /// diagnostics.hangGuardThresholdMs, 100 bis 10000); Vorgabe 1000. Kürzere als HangThresholdMs meldet der
    /// Wächter nicht, sie zählen also nie.</summary>
    DiagnosticsHangGuardThresholdMs: Integer;
    /// <summary>Hinweis ab diesem Anteil der Grenze für GDI- und USER-Handles in Prozent (#4010,
    /// diagnostics.handleWarnPercent, 0 bis 100, 0 = kein Hinweis); Vorgabe 80.</summary>
    DiagnosticsHandleWarnPercent: Integer;
    /// <summary>Fenster „Atlas-Server“ (#1356, server.statusWindow): Speicher, langsamste Units, Regeln und
    /// Anfragen, Diagnosepaket; Befehl Atlas.ServerStatus und Klick in Statusfenster und Statusleiste; Vorgabe an.
    /// </summary>
    ServerStatusWindow: Boolean;
    /// <summary>Architekturübersicht (#1118, architecture.enabled in settings.json): Fenster „Atlas-Architektur“,
    /// Bericht und get_architecture; Vorgabe an.</summary>
    ArchitectureEnabled: Boolean;
    /// <summary>Code-Abfragen (#1351, query.enabled in settings.json): Fenster „Atlas-Abfrage“, Befehl und
    /// query_code; Vorgabe an.</summary>
    QueryEnabled: Boolean;
    /// <summary>Umfang der Übersicht (architecture.scope): 'project' oder 'projectGroup' (Vorgabe).</summary>
    ArchitectureScope: string;
    /// <summary>Bibliotheks-Units (RTL, VCL, Fremdbibliotheken) mitzählen (architecture.includeLibraryUnits).
    /// </summary>
    ArchitectureIncludeLibraryUnits: Boolean;
    /// <summary>So viele zentrale Units (architecture.centralUnits, 5–100, Vorgabe 15).</summary>
    ArchitectureCentralUnits: Integer;
    /// <summary>Hotspots (#1354, hotspots.enabled in settings.json): Fenster „Atlas-Hotspots“, Bericht
    /// (--hotspots) und get_hotspots; Vorgabe an.</summary>
    HotspotsEnabled: Boolean;
    /// <summary>Ausgewerteter Zeitraum in Monaten (hotspots.months, 1–60, Vorgabe 12).</summary>
    HotspotsMonths: Integer;
    /// <summary>Mindestzahl gemeinsamer Commits der Änderungskopplung (hotspots.coupling.minCommits, 2–1000,
    /// Vorgabe 5).</summary>
    HotspotsCouplingMinCommits: Integer;
    /// <summary>Hauptschalter der experimentellen Funktionen (#834, experimental.enabled, liegt in settings.json):
    /// aus = keine Einstellung mit x-experimental wirkt, auch wenn sie an ist; Vorgabe aus.</summary>
    ExperimentalEnabled: Boolean;
    /// <summary>Abgesicherter Start (#722): nach einem Absturz fragen (safeMode.askAfterCrash).</summary>
    SafeAskAfterCrash: Boolean;
    /// <summary>Nach zwei Abstürzen kurz hintereinander ohne Rückfrage abgesichert
    /// (safeMode.autoAfterRepeatedCrash).</summary>
    SafeAutoAfterRepeatedCrash: Boolean;
    /// <summary>Taste beim Laden für den abgesicherten Start: shift, ctrl, none (safeMode.startupKey).</summary>
    SafeStartupKey: string;
    /// <summary>Langsamer Start ab dieser Zeit bis zur freien Nachrichtenschleife: Atlas nennt seine Startanteile
    /// im Meldungsfenster; kein Absturz, abgesichert startet Atlas deshalb nicht
    /// (safeMode.startupTimeoutMs).</summary>
    SafeStartupTimeoutMs: Integer;
    /// <summary>Gemerkte Einstellungsstände zum Zurücksetzen (safeMode.keepSettingsHistory).</summary>
    SafeKeepSettingsHistory: Integer;
    /// <summary>Fehlerbericht anonymisieren (#108, diagnostics.bugReport.anonymize): Pfade, Benutzername und
    /// Bezeichner ersetzen; Vorgabe an.</summary>
    BugReportAnonymize: Boolean;
    /// <summary>Protokoll atlas.log mit Klarnamen (#1478, diagnostics.log.names); Vorgabe aus: Namen, Pfade und
    /// Meldungen stehen als name#N, datei#N, text#N.</summary>
    LogNames: Boolean;
    /// <summary>Modul-Schalter analysis.enabled (#1454): Analysefenster (Architektur, Unit-Beziehungen, Symbolpfad,
    /// Hotspots); aus = die wirksamen Werte aller Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    AnalysisEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginGeneralServerSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

  /// <summary>Plugin-Einstellungen: Oberfläche, Statusfeld, Benachrichtigungen und Einstellungsübertragung.</summary>
  TAtlasPluginGeneralSettings = record
    /// <summary>Atlas-Feld in der Statusleiste (#591, statusField.enabled).</summary>
    StatusField: Boolean;
    /// <summary>Kennungen der Zeilen, die im Fenster des Felds nicht erscheinen, durch Komma getrennt
    /// (#591, statusField.hidden).</summary>
    StatusFieldHidden: string;
    /// <summary>Kurztext neben „Atlas“ (#591, statusField.showSummary).</summary>
    StatusFieldSummary: Boolean;
    /// <summary>Womit das Feld die Schnellschalter öffnet: 'both' (Rechts- und Doppelklick, Vorgabe),
    /// 'rightClick' oder 'doubleClick' (statusField.openToggles).</summary>
    StatusFieldToggles: string;
    /// <summary>Wo der Fortschritt beim Aufbau des Symbol-Index steht: 'statusField' (Vorgabe; mit
    /// abgeschaltetem Statusfeld im Menütitel), 'menu' (Titel des Menüs Atlas) oder 'off'
    /// (statusField.indexProgress).</summary>
    IndexProgressPlace: string;
    /// <summary>Zustand: Das Fenster „Atlas-Architektur“ wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.architectureWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    ArchitectureWindowPlaced: Boolean;
    /// <summary>Zustand: Das Fenster „Unit-Beziehungen“ (#593) wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.unitRelationsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    UnitRelationsWindowPlaced: Boolean;
    /// <summary>Zustand: Das Fenster „Atlas-Hotspots“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.hotspotsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    HotspotsWindowPlaced: Boolean;
    /// <summary>Zustand: Das Fenster „Atlas-Branches“ (#2586) wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.branchesWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    BranchesWindowPlaced: Boolean;
    /// <summary>Prüfliste „Atlas-Einrichtung“ beim IDE-Start zeigen, solange nicht alles grün ist (#625,
    /// ui.setupChecklist); aus: nur auf Abruf (Menü Atlas, Befehlspalette, Statusfeld).</summary>
    SetupChecklist: Boolean;
    /// <summary>Die Prüfliste war schon einmal offen (#625); vorher öffnet sie beim Start in jedem Fall. Kein
    /// Schlüssel in atlas.json, nur Zustand des Plugins.</summary>
    SetupChecklistSeen: Boolean;
    /// <summary>Aktivitätsleisten links und rechts am IDE-Hauptfenster (#3055, ui.activityBar.enabled); Vorgabe aus.
    /// </summary>
    ActivityBar: Boolean;
    /// <summary>Klickverhalten der Aktivitätsleisten: toggle (Vorgabe) oder switch (ui.activityBar.mode).</summary>
    ActivityBarMode: string;
    /// <summary>Lage der Einträge (ui.activityBar.items), Form in TAtlasActivityLayout; '' = Vorgabe.</summary>
    ActivityBarItems: string;
    /// <summary>Zähler an den Symbolen der Aktivitätsleisten (ui.activityBar.badges).</summary>
    ActivityBarBadges: Boolean;
    /// <summary>Ausgeblendete Elemente der Leisten der Andockfenster (ui.windowBars.hiddenControls), Form in
    /// TAtlasWindowBars; '' = alles sichtbar.</summary>
    WindowBarsHidden: string;
    /// <summary>Tastenkürzel-Tipps (#600, shortcutTips.enabled): nach einem Aufruf per Maus kurz das Kürzel
    /// zeigen; aus: Atlas beobachtet keine Aufrufe und zählt nichts.</summary>
    ShortcutTips: Boolean;
    /// <summary>atlas (nur Befehle von Atlas) oder all (auch die der IDE und anderer Erweiterungen,
    /// shortcutTips.scope).</summary>
    ShortcutTipsScope: string;
    /// <summary>Alle zwölf Stunden nach einer neuen Version sehen (#495, updates.check); Vorgabe aus, beim ersten
    /// Start wird gefragt.</summary>
    UpdatesCheck: Boolean;
    /// <summary>Updates installieren (#1519, updates.install): off (nur Hinweis wie #495), ask (Vorgabe: auf Klick
    /// laden und beim Beenden installieren) oder auto (gleich laden, beim Beenden installieren). Wirkt nur mit
    /// UpdatesCheck.</summary>
    UpdatesInstall: string;
    /// <summary>stable (Vorgabe) oder prerelease (auch Vorabversionen, #1519, updates.channel).</summary>
    UpdatesChannel: string;
    /// <summary>Neue Module eines Updates (#1519, updates.newModules): ask (Vorgabe, Auswahl zeigen), install oder
    /// skip.</summary>
    UpdatesNewModules: string;
    /// <summary>Benachrichtigungszentrale (#601, notifications.enabled): Hinweise sammeln, Zähler im
    /// Atlas-Statusfeld, Liste und Befehl Atlas.Notifications; aus = jede Funktion zeigt ihre Einblendung wie
    /// vor #601, nichts wird gesammelt.</summary>
    Notifications: Boolean;
    /// <summary>Verhalten je Quelle (#601, notifications.sources): "quelle=verhalten" mit Komma getrennt,
    /// verhalten show, collect oder off; nicht genannte Quellen zeigen (show).</summary>
    NotificationsSources: string;
    /// <summary>Höchstens so viele Einträge in der Liste (#601, notifications.maxEntries, 10–1000).</summary>
    NotificationsMaxEntries: Integer;
    /// <summary>Einstellungen exportieren, importieren und zurücksetzen (#723, settings.exportImport): Befehle der
    /// Befehlspalette, Knöpfe der Optionsseite und Kontextmenü „Auf Standard zurücksetzen“; aus = alles davon
    /// verschwindet samt Tipps.</summary>
    SettingsExportImport: Boolean;
    /// <summary>Geänderte Werte auf der Optionsseite mit einem Punkt vor der Beschriftung markieren (#723,
    /// settings.markModified).</summary>
    SettingsMarkModified: Boolean;
    /// <summary>Suchfeld über dem Baum der Optionsseite und Suche auf der Übersicht „Atlas“ (#1884,
    /// settings.search).</summary>
    SettingsSearch: Boolean;
    /// <summary>Präfix @ in der Befehlspalette listet Einstellungen (#1884, palette.settingsPrefix).</summary>
    PaletteSettingsPrefix: Boolean;
    /// <summary>Modul Hilfe (#1886, help.enabled): F1 auf Befund, Einstellung und Atlas-Fenster.</summary>
    HelpEnabled: Boolean;
    /// <summary>Quelle der Hilfe (#1886, help.source): cHelpSourceOnline oder cHelpSourceLocal.</summary>
    HelpSource: string;
    /// <summary>Fenster „Atlas-Doku“ anbieten (#2430, help.docBrowser).</summary>
    HelpDocBrowser: Boolean;
    /// <summary>Auswahl im Fenster „Atlas-Doku“ folgt dem Cursor (#2430, help.docBrowser.linkWithEditor).</summary>
    HelpDocBrowserLinkWithEditor: Boolean;
    /// <summary>Kleinste gezeigte Sichtbarkeit (#2430, help.docBrowser.visibility): cDocVisibility…, Vorgabe alle.
    /// Name in der Ablage HelpDocBrowserMembers: Unter dem früheren Namen HelpDocBrowserVisibility steht bei fast allen
    /// Installationen die alte Vorgabe „public“, weil Save alle Werte schreibt; er gilt bewusst nicht mehr.</summary>
    HelpDocBrowserVisibility: string;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.docBrowserWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    DocBrowserWindowPlaced: Boolean;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ zeigt den Baum nach Ordnern statt flach nach Projekt (#3885,
    /// ui.docBrowserByFolder).</summary>
    DocBrowserByFolder: Boolean;
    /// <summary>Kommandozeilen-Compiler prüfen (#1822, diagnostics.editionCheck): ohne dcc32/dcc64 Hinweis und
    /// Projektaufgaben mit dcc oder MSBuild abgeschaltet.</summary>
    DiagnosticsEditionCheck: Boolean;
    /// <summary>Hinweis „kein Kommandozeilen-Compiler“ wurde gezeigt (#1822, Zustand).</summary>
    EditionNoticeShown: Boolean;
    /// <summary>Vor jedem Import und vor „Alles zurücksetzen“ den aktuellen Stand als Datei sichern (#723,
    /// settings.backupBeforeImport; %APPDATA%\Atlas\Backups).</summary>
    SettingsBackupBeforeImport: Boolean;
    /// <summary>Zugangsdaten beim Export (#723, settings.exportSecrets): "omit" lässt sie aus, "placeholder"
    /// schreibt den Platzhalter.</summary>
    SettingsExportSecrets: string;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginGeneralSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Layout,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Settings.WindowBars;

{ TAtlasPluginGeneralServerSettings }

class function TAtlasPluginGeneralServerSettings.Defaults: TAtlasPluginGeneralServerSettings;
begin
  Result.HangThresholdMs := cDefaultHangThreshold;
  Result.ProviderTimeLimitMs := cDefaultProviderTimeLimit;
  Result.HangHint := True;
  Result.ServerPath := '';
  Result.TeamFile := True;
  // Wie die Vorgaben im Schema (atlas.schema.json, index).
  Result.IndexProjectGroup := True;
  Result.IndexSearchPaths := True;
  Result.IndexLibraryPaths := False;
  Result.IndexUsages := True;
  Result.MemoryBudgetMb := cDefaultMemoryBudgetMb;
  Result.CheckThreads := cDefaultCheckThreads;
  Result.ServerStatusPort := 0;
  Result.DiagnosticMode := False;
  Result.DiagnosticPluginTimings := True;
  Result.DiagnosticSlowMs := cDefaultDiagnosticSlowMs;
  Result.DiagnosticsProcesses := True;
  Result.DiagnosticsHangAnalysis := True;
  Result.DiagnosticsPackageLoadTimes := True;
  Result.DiagnosticsMainThreadByModule := True;
  Result.DiagnosticsStabilityLog := True;
  Result.DiagnosticsStabilityDays := cDefaultStabilityDays;
  Result.DiagnosticsHangGuard := True;
  Result.DiagnosticsHangGuardThresholdMs := cDefaultHangGuardThreshold;
  Result.DiagnosticsHandleWarnPercent := cDefaultHandleWarnPercent;
  Result.ServerStatusWindow := True;
  // Wie die Vorgaben im Schema (atlas.schema.json, architecture).
  Result.ArchitectureEnabled := True;
  Result.QueryEnabled := True;
  Result.ArchitectureScope := 'projectGroup';
  Result.ArchitectureIncludeLibraryUnits := False;
  Result.ArchitectureCentralUnits := cDefaultCentralUnits;
  // Wie die Vorgaben im Schema (atlas.schema.json, hotspots).
  Result.HotspotsEnabled := True;
  Result.HotspotsMonths := cDefaultHotspotsMonths;
  Result.HotspotsCouplingMinCommits := cDefaultCouplingCommits;
  Result.ExperimentalEnabled := False;
  Result.SafeAskAfterCrash := True;
  Result.SafeAutoAfterRepeatedCrash := True;
  Result.SafeStartupKey := 'shift';
  Result.SafeStartupTimeoutMs := cDefaultSafeStartupTimeout;
  Result.SafeKeepSettingsHistory := cDefaultSafeSettingsHistory;
  Result.BugReportAnonymize := True;
  Result.LogNames := False;
  Result.AnalysisEnabled := True;
end;

procedure TAtlasPluginGeneralServerSettings.Normalize;
begin
  DiagnosticSlowMs := EnsureRange(DiagnosticSlowMs, cMinDiagnosticSlowMs, cMaxDiagnosticSlowMs);
  DiagnosticsStabilityDays := EnsureRange(DiagnosticsStabilityDays, cMinStabilityDays, cMaxStabilityDays);
  DiagnosticsHangGuardThresholdMs := EnsureRange(DiagnosticsHangGuardThresholdMs, cMinHangThreshold,
    cMaxHangThreshold);
  DiagnosticsHandleWarnPercent := EnsureRange(DiagnosticsHandleWarnPercent, 0, cMaxHandleWarnPercent);
  HangThresholdMs := EnsureRange(HangThresholdMs, cMinHangThreshold, cMaxHangThreshold);
  ProviderTimeLimitMs := EnsureRange(ProviderTimeLimitMs, cMinProviderTimeLimit, cMaxProviderTimeLimit);
  MemoryBudgetMb := EnsureRange(MemoryBudgetMb, 0, cMaxMemoryBudgetMb);
  CheckThreads := EnsureRange(CheckThreads, 0, cMaxCheckThreads);
  ServerStatusPort := EnsureRange(ServerStatusPort, 0, cMaxServerStatusPort);
  ArchitectureScope := Choice(ArchitectureScope, ['projectGroup', 'project']);
  ArchitectureCentralUnits := EnsureRange(ArchitectureCentralUnits, cMinCentralUnits, cMaxCentralUnits);
  HotspotsMonths := EnsureRange(HotspotsMonths, cMinHotspotsMonths, cMaxHotspotsMonths);
  HotspotsCouplingMinCommits := EnsureRange(HotspotsCouplingMinCommits, cMinCouplingCommits, cMaxCouplingCommits);
  SafeStartupTimeoutMs := EnsureRange(SafeStartupTimeoutMs, cMinSafeStartupTimeout, cMaxSafeStartupTimeout);
  SafeKeepSettingsHistory := EnsureRange(SafeKeepSettingsHistory, 0, cMaxSafeSettingsHistory);
  SafeStartupKey := LowerCase(Trim(SafeStartupKey));
  if (SafeStartupKey <> 'shift') and (SafeStartupKey <> 'ctrl') and (SafeStartupKey <> 'none') then
  begin
    SafeStartupKey := 'shift';
  end;
end;

procedure TAtlasPluginGeneralServerSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Number('HangThresholdMs', HangThresholdMs);
  AIo.Number('ProviderTimeLimitMs', ProviderTimeLimitMs);
  AIo.Flag('HangHint', HangHint);
  AIo.TrimmedText('ServerPath', ServerPath);
  AIo.Flag('TeamFile', TeamFile);
  AIo.Flag('IndexProjectGroup', IndexProjectGroup);
  AIo.Flag('IndexSearchPaths', IndexSearchPaths);
  AIo.Flag('IndexLibraryPaths', IndexLibraryPaths);
  AIo.Flag('IndexUsages', IndexUsages);
  AIo.Number('MemoryBudgetMb', MemoryBudgetMb);
  AIo.Number('CheckThreads', CheckThreads);
  AIo.Number('ServerStatusPort', ServerStatusPort);
  AIo.Flag('DiagnosticMode', DiagnosticMode);
  AIo.Flag('DiagnosticPluginTimings', DiagnosticPluginTimings);
  AIo.Number('DiagnosticSlowMs', DiagnosticSlowMs);
  AIo.Flag('DiagnosticsProcesses', DiagnosticsProcesses);
  AIo.Flag('DiagnosticsHangAnalysis', DiagnosticsHangAnalysis);
  AIo.Flag('DiagnosticsPackageLoadTimes', DiagnosticsPackageLoadTimes);
  AIo.Flag('DiagnosticsMainThreadByModule', DiagnosticsMainThreadByModule);
  AIo.Flag('DiagnosticsStabilityLog', DiagnosticsStabilityLog);
  AIo.Number('DiagnosticsStabilityDays', DiagnosticsStabilityDays);
  AIo.Flag('DiagnosticsHangGuard', DiagnosticsHangGuard);
  AIo.Number('DiagnosticsHangGuardThresholdMs', DiagnosticsHangGuardThresholdMs);
  AIo.Number('DiagnosticsHandleWarnPercent', DiagnosticsHandleWarnPercent);
  AIo.Flag('ServerStatusWindow', ServerStatusWindow);
  AIo.Flag('ArchitectureEnabled', ArchitectureEnabled);
  AIo.Flag('QueryEnabled', QueryEnabled);
  AIo.Text('ArchitectureScope', ArchitectureScope);
  AIo.Flag('ArchitectureIncludeLibraryUnits', ArchitectureIncludeLibraryUnits);
  AIo.Number('ArchitectureCentralUnits', ArchitectureCentralUnits);
  AIo.Flag('HotspotsEnabled', HotspotsEnabled);
  AIo.Number('HotspotsMonths', HotspotsMonths);
  AIo.Number('HotspotsCouplingMinCommits', HotspotsCouplingMinCommits);
  AIo.Flag('ExperimentalEnabled', ExperimentalEnabled);
  AIo.Flag('SafeAskAfterCrash', SafeAskAfterCrash);
  AIo.Flag('SafeAutoAfterRepeatedCrash', SafeAutoAfterRepeatedCrash);
  AIo.Text('SafeStartupKey', SafeStartupKey);
  AIo.Number('SafeStartupTimeoutMs', SafeStartupTimeoutMs);
  AIo.Number('SafeKeepSettingsHistory', SafeKeepSettingsHistory);
  AIo.Flag('BugReportAnonymize', BugReportAnonymize);
  AIo.Flag('LogNames', LogNames);
  AIo.Flag('AnalysisEnabled', AnalysisEnabled);
end;

{ TAtlasPluginGeneralSettings }

class function TAtlasPluginGeneralSettings.Defaults: TAtlasPluginGeneralSettings;
begin
  Result.StatusField := True;
  Result.StatusFieldHidden := '';
  Result.StatusFieldSummary := True;
  Result.StatusFieldToggles := 'both';
  Result.IndexProgressPlace := 'statusField';
  Result.ArchitectureWindowPlaced := False;
  Result.UnitRelationsWindowPlaced := False;
  Result.HotspotsWindowPlaced := False;
  Result.BranchesWindowPlaced := False;
  Result.SetupChecklist := True;
  Result.SetupChecklistSeen := False;
  Result.ActivityBar := False;
  Result.ActivityBarMode := TAtlasActivityLayout.cToggle;
  Result.ActivityBarItems := '';
  Result.ActivityBarBadges := True;
  Result.WindowBarsHidden := '';
  Result.ShortcutTips := True;
  Result.ShortcutTipsScope := 'all';
  Result.UpdatesCheck := False;
  Result.UpdatesInstall := 'ask';
  Result.UpdatesChannel := 'stable';
  Result.UpdatesNewModules := 'ask';
  Result.Notifications := True;
  Result.NotificationsSources := '';
  Result.NotificationsMaxEntries := cDefaultNotificationEntries;
  Result.SettingsExportImport := True;
  Result.SettingsMarkModified := True;
  Result.SettingsSearch := True;
  Result.PaletteSettingsPrefix := True;
  Result.HelpEnabled := True;
  Result.HelpSource := cHelpSourceOnline;
  Result.HelpDocBrowser := True;
  Result.HelpDocBrowserLinkWithEditor := False;
  Result.HelpDocBrowserVisibility := cDocVisibilityAll;
  Result.DocBrowserWindowPlaced := False;
  Result.DocBrowserByFolder := False;
  Result.DiagnosticsEditionCheck := True;
  Result.EditionNoticeShown := False;
  Result.SettingsBackupBeforeImport := True;
  Result.SettingsExportSecrets := 'omit';
end;

procedure TAtlasPluginGeneralSettings.Normalize;
begin
  if SameText(Trim(StatusFieldToggles), 'rightClick') then
  begin
    StatusFieldToggles := 'rightClick';
  end
  else if SameText(Trim(StatusFieldToggles), 'doubleClick') then
  begin
    StatusFieldToggles := 'doubleClick';
  end
  else
  begin
    StatusFieldToggles := 'both';
  end;
  if SameText(Trim(IndexProgressPlace), 'menu') then
  begin
    IndexProgressPlace := 'menu';
  end
  else if SameText(Trim(IndexProgressPlace), 'off') then
  begin
    IndexProgressPlace := 'off';
  end
  else
  begin
    IndexProgressPlace := 'statusField';
  end;
  if SameText(Trim(ShortcutTipsScope), 'atlas') then
  begin
    ShortcutTipsScope := 'atlas';
  end
  else
  begin
    ShortcutTipsScope := 'all';
  end;
  NotificationsSources := TAtlasNotificationSources.Normalize(NotificationsSources);
  NotificationsMaxEntries := EnsureRange(NotificationsMaxEntries, cMinNotificationEntries, cMaxNotificationEntries);
  SettingsExportSecrets := Choice(SettingsExportSecrets, ['omit', 'placeholder']);
  UpdatesInstall := Choice(UpdatesInstall, ['ask', 'off', 'auto']);
  UpdatesChannel := Choice(UpdatesChannel, ['stable', 'prerelease']);
  UpdatesNewModules := Choice(UpdatesNewModules, ['ask', 'install', 'skip']);
  HelpSource := Choice(HelpSource, [cHelpSourceOnline, cHelpSourceLocal]);
  HelpDocBrowserVisibility := Choice(HelpDocBrowserVisibility, [cDocVisibilityAll, cDocVisibilityPublic,
    cDocVisibilityPublished, cDocVisibilityProtected]);
  ActivityBarMode := Choice(ActivityBarMode, [TAtlasActivityLayout.cToggle, TAtlasActivityLayout.cSwitch]);
  ActivityBarItems := TAtlasActivityLayout.Normalize(ActivityBarItems);
  WindowBarsHidden := TAtlasWindowBars.Normalize(WindowBarsHidden);
end;

procedure TAtlasPluginGeneralSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('StatusField', StatusField);
  AIo.TrimmedText('StatusFieldHidden', StatusFieldHidden);
  AIo.Flag('StatusFieldSummary', StatusFieldSummary);
  AIo.Text('StatusFieldToggles', StatusFieldToggles);
  AIo.Text('IndexProgressPlace', IndexProgressPlace);
  AIo.Flag('ArchitectureWindowPlaced', ArchitectureWindowPlaced);
  AIo.Flag('UnitRelationsWindowPlaced', UnitRelationsWindowPlaced);
  AIo.Flag('HotspotsWindowPlaced', HotspotsWindowPlaced);
  AIo.Flag('BranchesWindowPlaced', BranchesWindowPlaced);
  AIo.Flag('SetupChecklist', SetupChecklist);
  AIo.Flag('SetupChecklistSeen', SetupChecklistSeen);
  AIo.Flag('ActivityBar', ActivityBar);
  AIo.Text('ActivityBarMode', ActivityBarMode);
  AIo.Text('ActivityBarItems', ActivityBarItems);
  AIo.Flag('ActivityBarBadges', ActivityBarBadges);
  AIo.Text('WindowBarsHidden', WindowBarsHidden);
  AIo.Flag('ShortcutTips', ShortcutTips);
  AIo.Text('ShortcutTipsScope', ShortcutTipsScope);
  AIo.Flag('UpdatesCheck', UpdatesCheck);
  AIo.Text('UpdatesInstall', UpdatesInstall);
  AIo.Text('UpdatesChannel', UpdatesChannel);
  AIo.Text('UpdatesNewModules', UpdatesNewModules);
  AIo.Flag('Notifications', Notifications);
  AIo.Text('NotificationsSources', NotificationsSources);
  AIo.Number('NotificationsMaxEntries', NotificationsMaxEntries);
  AIo.Flag('SettingsExportImport', SettingsExportImport);
  AIo.Flag('SettingsMarkModified', SettingsMarkModified);
  AIo.Flag('SettingsSearch', SettingsSearch);
  AIo.Flag('PaletteSettingsPrefix', PaletteSettingsPrefix);
  AIo.Flag('HelpEnabled', HelpEnabled);
  AIo.Text('HelpSource', HelpSource);
  AIo.Flag('HelpDocBrowser', HelpDocBrowser);
  AIo.Flag('HelpDocBrowserLinkWithEditor', HelpDocBrowserLinkWithEditor);
  AIo.Text('HelpDocBrowserMembers', HelpDocBrowserVisibility);
  AIo.Flag('DocBrowserWindowPlaced', DocBrowserWindowPlaced);
  AIo.Flag('DocBrowserByFolder', DocBrowserByFolder);
  AIo.Flag('DiagnosticsEditionCheck', DiagnosticsEditionCheck);
  AIo.Flag('EditionNoticeShown', EditionNoticeShown);
  AIo.Flag('SettingsBackupBeforeImport', SettingsBackupBeforeImport);
  AIo.Text('SettingsExportSecrets', SettingsExportSecrets);
end;

end.
