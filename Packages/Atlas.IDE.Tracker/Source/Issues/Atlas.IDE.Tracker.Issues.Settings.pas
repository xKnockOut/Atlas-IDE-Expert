/// <summary>Einstellungen für Issues und Tracker (issues.*, welcomePage.tests.ci.*), die nur dieses Modul
/// liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Issues und Tracker.</summary>
  TAtlasTrackerIssuesValues = record
    /// <summary>Checkliste beim Beenden eines Issues vom KI-Anbieter einschätzen lassen (assistants.finishCheck,
    /// #2053).</summary>
    AssistantsFinishCheck: Boolean;
    /// <summary>Tracker (#765, issues.tracker): '' = aus der .atlas, "github" oder "youtrack".</summary>
    IssuesTracker: string;
    /// <summary>„Beginnen“ (#765, issues.start): "branch" legt einen Branch an und checkt ihn aus,
    /// "remember" merkt nur das Issue.</summary>
    IssuesStart: string;
    /// <summary>Muster für den Branch (#765, issues.branchPattern) mit {kennung}, {nummer},
    /// {kurztitel}; '' = Git feature/{kennung}-{kurztitel}, SVN {kennung}-{kurztitel} unter ^/branches/.</summary>
    IssuesBranchPattern: string;
    /// <summary>Anfang der Commit-Nachricht, solange ein Issue aktiv ist (#765, issues.commitPattern);
    /// '' = aus. Nicht gekürzt: das Leerzeichen der Vorgabe "{kennung} " bleibt.</summary>
    IssuesCommitPattern: string;
    /// <summary>Befehl „Zugang zum Issue-Tracker hinterlegen …“ (#765, issues.login, Atlas.TrackerLogin) in der
    /// Befehlspalette und im Kontextmenü des Bereichs; aus = der Befehl und sein Tipp verschwinden.</summary>
    TrackerLogin: Boolean;
    /// <summary>Persönliche Tracker-Verbindungen (#1260, issues.connections) als JSON-Liste mit name, provider und
    /// url; liegt in settings.json (TAtlasRoutedSettingsStore), gelesen mit TAtlasTrackerConnections. '[]' = keine.
    /// Nie ein Token.</summary>
    IssuesConnections: string;
    /// <summary>Persönliche Zuordnung Delphi-Projekt → Tracker-Projekt (#1261, issues.projects) als JSON-Liste mit
    /// match, connection und project; liegt in settings.json, gelesen mit TAtlasTrackerProjects. '[]' = keine.
    /// </summary>
    IssuesProjects: string;
    /// <summary>Benannte Abfragen für „Meine Issues“ (#1262, issues.queries) als JSON-Liste mit name, query und
    /// optional connection und project; liegt in settings.json, gelesen mit TAtlasTrackerQueries. '[]' = keine,
    /// dann gilt je Anbieter „Mir zugewiesen“. Ersetzt issues.query (wird einmal zur Abfrage „Standard“).
    /// </summary>
    IssuesQueries: string;
    /// <summary>Klappliste der Abfragen im Bereich „Meine Issues“ (#1262, issues.queryPicker); aus = keine
    /// Klappliste, es gilt die erste passende Abfrage.</summary>
    IssuesQueryPicker: Boolean;
    /// <summary>issues.savedQueries (#2439): gespeicherte Suchen aus YouTrack in der Klappliste.</summary>
    IssuesSavedQueries: Boolean;
    /// <summary>issues.counts.queries (#2440): Trefferzahl hinter jeder Abfrage, vom Tracker gezählt.</summary>
    IssuesCountsQueries: Boolean;
    /// <summary>issues.counts.editor (#2440): Hinweis auf offene Issues hinter der unit-Zeile.</summary>
    IssuesCountsEditor: Boolean;
    /// <summary>issues.queryAssist (#2438): Vorschläge und Fehlerstellen beim Tippen von Abfragen.</summary>
    IssuesQueryAssist: Boolean;
    /// <summary>issues.bulkCommands (#3804): mehrere Issues auswählen und einen Befehl auf alle anwenden.</summary>
    IssuesBulkCommands: Boolean;
    /// <summary>Klappliste „Tracker-Projekt“ im Bereich „Meine Issues“ (#1927, issues.projectPicker); aus = keine
    /// Klappliste, das Tracker-Projekt folgt dem Delphi-Projekt wie vorher.</summary>
    IssuesProjectPicker: Boolean;
    /// <summary>In „Meine Issues“ gewähltes Tracker-Projekt (#1927, issues.welcomeProject): '' = automatisch nach
    /// dem Delphi-Projekt, „projekt@verbindung“ = fest, "*" = alle (#1928).</summary>
    IssuesWelcomeProject: string;
    /// <summary>Eintrag „Alle Tracker-Projekte“ in der Klappliste (#1928, issues.allProjects).</summary>
    IssuesAllProjects: Boolean;
    /// <summary>issues.allTogether (#2645): Eintrag „Alle zusammen“ in „Meine Issues“.</summary>
    IssuesAllTogether: Boolean;
    /// <summary>Zeilen je Gruppe in „Alle Tracker-Projekte“ (#1928, issues.allProjects.perGroup, 1–20).</summary>
    IssuesAllProjectsPerGroup: Integer;
    /// <summary>Tracker beim Beginnen und Beenden nachführen (#1266, issues.syncState): Zustand, Zuweisung und
    /// Kommentar beim Beginnen, Dialog „… beenden“ mit Zielzustand und Kommentar, Kommentarfeld in der Vorschau;
    /// aus = „Beginnen“ und „Beenden“ ändern im Tracker nichts.</summary>
    IssuesSyncState: Boolean;
    /// <summary>Name des Zustandsfeldes im YouTrack-Projekt (#1266, issues.stateField); '' = "State".</summary>
    IssuesStateField: string;
    /// <summary>Name des Benutzerfeldes für die Zuständigkeit (#1266, issues.assigneeField); '' = "Assignee".
    /// </summary>
    IssuesAssigneeField: string;
    /// <summary>Zustand beim Beginnen (#1266, issues.startState); '' = nicht ändern. GitHub: Label.</summary>
    IssuesStartState: string;
    /// <summary>Beim Beginnen mir zuweisen (#1266, issues.assignOnStart).</summary>
    IssuesAssignOnStart: Boolean;
    /// <summary>Kommentarvorlage beim Beginnen (#1266, issues.startComment); '' = kein Kommentar.</summary>
    IssuesStartComment: string;
    /// <summary>Zielzustände im Beenden-Dialog (#1266, issues.endStates), mit Komma getrennt; '' = nur „Zustand
    /// nicht ändern“.</summary>
    IssuesEndStates: string;
    /// <summary>Kommentarvorlage beim Beenden (#1266, issues.endComment) mit {branch}, {commits}, {pr}, {time};
    /// "\n" = neue Zeile.</summary>
    IssuesEndComment: string;
    /// <summary>Felder im Beenden-Dialog (#2123, issues.endFields), mit Komma getrennt; '' = keine.</summary>
    IssuesEndFields: string;
    /// <summary>Erfasste Zeit im Beenden-Dialog buchen (#2123, issues.endTime) statt im Zeitdialog danach.
    /// </summary>
    IssuesEndTime: Boolean;
    /// <summary>Prüfzustände (#2126, #2127, issues.reviewStates), mit Komma getrennt: Ein Issue darin wartet auf
    /// die Prüfung; zurück in einen offenen Zustand gilt es als wieder offen. '' = keine.</summary>
    IssuesReviewStates: string;
    /// <summary>Kommentarvorlage beim Prüfen (#2126, issues.reviewComment) mit {build}, {tests}, {branch} und
    /// {kennung}; "\n" = neue Zeile.</summary>
    IssuesReviewComment: string;
    /// <summary>Wo GitHub den Zustand führt (#2134, issues.github.stateTarget): IssuesGitHubStateProject oder
    /// IssuesGitHubStateLabel.</summary>
    IssuesGitHubStateTarget: string;
    /// <summary>GitHub-Projekt „owner/nummer“ für Zustand und Aufnahme (#2134, issues.github.project); '' =
    /// erstes Projekt des Issues.</summary>
    IssuesGitHubProject: string;
    /// <summary>Issues ohne Projekt beim Beginnen aufnehmen (#2134, issues.github.addToProject).</summary>
    IssuesGitHubAddToProject: Boolean;
    /// <summary>„Beginnen“ legt den Branch auf GitHub an und verknüpft ihn mit dem Issue (#2138,
    /// issues.github.linkBranch).</summary>
    IssuesGitHubLinkBranch: Boolean;
    /// <summary>Vorbelegung der Felder einer Issue-Vorlage (#2137, issues.github.templateFields): "id=Text mit
    /// {version}, {ide}, {code}, {finding}, {stack}, {log}; …"; .atlas tracker.templateFields geht vor.</summary>
    IssuesGitHubTemplateFields: string;
    /// <summary>Beenden-Dialog: Abschnitt „Pull Request anlegen“ vorab angehakt (#2136, issues.github.createPr).
    /// </summary>
    IssuesGitHubCreatePr: Boolean;
    /// <summary>Ziel-Branch des Pull Requests (#2136, issues.github.prBase); '' = Standard-Branch.</summary>
    IssuesGitHubPrBase: string;
    /// <summary>Textvorlage des Pull Requests (#2136, issues.github.prBody).</summary>
    IssuesGitHubPrBody: string;
    /// <summary>Pull Request als Entwurf vorbelegen (#2136, issues.github.prDraft).</summary>
    IssuesGitHubPrDraft: Boolean;
    /// <summary>Issue-Vorschau (#1264, issues.preview): Klick auf ein Issue öffnet das Fenster „Atlas-Issue“ statt
    /// des Browsers, dazu der Befehl „Issue anzeigen …“; aus = Browser wie bisher.</summary>
    IssuesPreview: Boolean;
    /// <summary>issues.rights (#2437): Rechte im Tracker vorab lesen und Bedienelemente ohne Recht sperren; aus =
    /// keine Abfrage, keine Sperre.</summary>
    IssuesRights: Boolean;
    /// <summary>issues.preview.issueLinks (#2645): Issue-Kennungen im Fenster „Atlas-Issue“ verlinken.</summary>
    IssuesPreviewIssueLinks: Boolean;
    /// <summary>Kommentare in der Vorschau laden und zeigen (#1264, issues.preview.comments); aus = nicht abgefragt.
    /// </summary>
    IssuesPreviewComments: Boolean;
    /// <summary>Offene Issues, die eine Unit nennen (#2139, issues.mentions): Leiste und Marken im Editor, Befehl
    /// „Offene Issues zu dieser Unit“; aus = keine Abfrage, kein Befehl.</summary>
    IssuesMentions: Boolean;
    /// <summary>Auch Kommentare nach Nennungen durchsuchen (#2139, issues.mentions.comments).</summary>
    IssuesMentionsComments: Boolean;
    /// <summary>Genauigkeit, ab der eine Zeile eine Marke bekommt (#2139, issues.mentions.minimumKind):
    /// cIssuesMentionUnit, cIssuesMentionSymbol (Vorgabe) oder cIssuesMentionLine.</summary>
    IssuesMentionsMinimumKind: string;
    /// <summary>Codeausschnitt in der Beschreibung vorschlagen (#1268, issues.create.includeCode).</summary>
    IssuesCreateIncludeCode: Boolean;
    /// <summary>Issue-Vorlagen des Repositorys im Dialog anbieten (#2137, issues.create.templates).</summary>
    IssuesCreateTemplates: Boolean;
    /// <summary>„Issue anlegen …“ aus Exceptions, Absturz- und Leckberichten (#2643, issues.create.fromCrash).
    /// </summary>
    IssuesCreateFromCrash: Boolean;
    /// <summary>Fehlerberichte vor dem Anlegen prüfen (#2646, issues.create.bugCheck).</summary>
    IssuesCreateBugCheck: Boolean;
    /// <summary>Ähnliche Issues beim Anlegen zeigen (#3805, issues.create.duplicates); aus = keine Suche.</summary>
    IssuesCreateDuplicates: Boolean;
    /// <summary>Zeit für das aktuelle Issue erfassen und Buchen anbieten (#1267, issues.timeTracking); aus = weder
    /// Anzeige noch Datei noch Dialog.</summary>
    IssuesTimeTracking: Boolean;
    /// <summary>Minuten ohne Eingabe, nach denen die Uhr anhält (#1267, issues.idleMinutes, 1–120).</summary>
    IssuesIdleMinutes: Integer;
    /// <summary>Rundung der vorgeschlagenen Dauer in Minuten (#1267, issues.timeRounding, 1–60).</summary>
    IssuesTimeRounding: Integer;
    /// <summary>Reiter „Diese Woche“ mit den eigenen Buchungen aus dem Tracker im Dialog „Offene Zeitbuchungen“
    /// (#2441, issues.timeWeek); aus = kein Reiter, keine Anfrage.</summary>
    IssuesTimeWeek: Boolean;
    /// <summary>Checklisten in der Vorschau als Häkchen, Abhaken schreibt die Beschreibung zurück (#1273,
    /// issues.preview.checklists); aus = Liste als Text, nichts wird geschrieben.</summary>
    IssuesPreviewChecklists: Boolean;
    /// <summary>issues.checklistTests: Punkte der Checkliste mit Tests verknüpfen (#2644).</summary>
    IssuesChecklistTests: Boolean;
    /// <summary>issues.checklistTests.autoCheck: Belegte Punkte nach einem Testlauf abhaken (#2644).</summary>
    IssuesChecklistTestsAutoCheck: Boolean;
    /// <summary>issues.finishCheck: Prüfung vor dem Beenden eines Issues (#2053).</summary>
    IssuesFinishCheck: Boolean;
    /// <summary>issues.finishCheck.tests: Ergebnisse der betroffenen Tests (#2053).</summary>
    IssuesFinishCheckTests: Boolean;
    /// <summary>issues.finishCheck.findings: neue Befunde in geänderten Zeilen (#2053).</summary>
    IssuesFinishCheckFindings: Boolean;
    /// <summary>issues.finishCheck.timeoutSeconds: Zeitlimit der Prüfung (#2053, 5–120).</summary>
    IssuesFinishCheckTimeoutSeconds: Integer;
    /// <summary>Fortschritt der Checkliste des aktuellen Issues im Statusfeld (#1273, issues.checklistStatus); aus =
    /// keine Zeile.</summary>
    IssuesChecklistStatus: Boolean;
    /// <summary>Begonnenes Issue für KI-Assistenten in &lt;gitdir&gt;/atlas-current-issue.json bereitstellen (#2051,
    /// issues.shareWithAssistants); aus = keine Datei.</summary>
    IssuesShareWithAssistants: Boolean;
    /// <summary>Beim Exception-Halt bekannte Fehler aus dem Tracker in der Exception-Leiste zeigen (#2460,
    /// issues.debugKnownErrors); aus = keine Suche.</summary>
    IssuesDebugKnownErrors: Boolean;
    /// <summary>Zustand des aktuellen Issues im Statusfeld mit Menü der erlaubten Übergänge und Einträgen in der
    /// Befehlspalette (#2124, issues.statusState); aus = nur die Zeit.</summary>
    IssuesStatusState: Boolean;
    /// <summary>Beim Beginnen in den laufenden Sprint des Boards aufnehmen (#2128, issues.sprintOnStart):
    /// IssuesSprintAsk (Vorgabe), IssuesSprintAlways oder IssuesSprintNever.</summary>
    IssuesSprintOnStart: string;
    /// <summary>Verknüpfungen der Vorschau als Baum (#1279, issues.preview.links): hängt ab von, blockiert,
    /// Unteraufgaben mit Fortschritt, eingeklappt Duplikate und „bezieht sich auf“; dazu „Unteraufgabe anlegen …“
    /// und „Verknüpfen …“. Aus = flache Liste wie in #1264.</summary>
    IssuesPreviewLinks: Boolean;
    /// <summary>Warnung beim Beginnen (#1279, issues.warnBlocked), wenn ein „hängt ab von“-Issue noch offen ist.
    /// </summary>
    IssuesWarnBlocked: Boolean;
    /// <summary>Dockfenster „Atlas-Board“ mit Spalten und Karten (#1272, issues.board): Menü Ansicht › Atlas ›
    /// Board und Befehl Atlas.Board; aus = kein Menüeintrag, kein Befehl, keine Abfrage.</summary>
    IssuesBoard: Boolean;
    /// <summary>Beim Ziehen einer Karte nachfragen (#1272, issues.board.confirmMove); aus = sofort verschieben.
    /// „Nicht mehr fragen“ im Dialog schaltet es ab.</summary>
    IssuesBoardConfirmMove: Boolean;
    /// <summary>Board öffnet mit dem Filter „Nur meine“ (#1272, issues.board.onlyMine); aus = alle Karten.</summary>
    IssuesBoardOnlyMine: Boolean;
    /// <summary>Dockfenster „Atlas-Ablauf“ (#2125, issues.flowMap): Ablauf-Karte aus der Historie von YouTrack,
    /// Menü Ansicht › Atlas › Ablauf und Befehl Atlas.FlowMap; aus = kein Menüeintrag, kein Befehl, kein Abruf.
    /// </summary>
    IssuesFlowMap: Boolean;
    /// <summary>Zeitraum der Ablauf-Karte in Tagen (#2125, issues.flowMap.days), cMinIssuesFlowMapDays bis
    /// cMaxIssuesFlowMapDays.</summary>
    IssuesFlowMapDays: Integer;
    /// <summary>Ab so vielen Tagen im selben Zustand „liegt lange“ (#2125, issues.flowMap.stuckDays).</summary>
    IssuesFlowMapStuckDays: Integer;
    /// <summary>Burndown-Linie in der Sprint-Kachel (#1277, issues.sprint.burndown); aus = nur Kopf und Zahlen.
    /// </summary>
    IssuesSprintBurndown: Boolean;
    /// <summary>Burndown aus dem Bericht des Trackers zum Sprint, wo es einen gibt (#2441, issues.sprint.report); aus =
    /// immer eigene Rechnung, keine Anfrage nach dem Bericht.</summary>
    IssuesSprintReport: Boolean;
    /// <summary>Vergleich mit dem vorherigen Sprint und Velocity der letzten drei (#1277, issues.sprint.compare);
    /// aus = kein früherer Sprint wird gefragt.</summary>
    IssuesSprintCompare: Boolean;
    /// <summary>Issues in der Befehlspalette suchen (#1270, issues.paletteSearch): „#“ bzw. Projektkürzel mit „-“
    /// sucht im Tracker; aus = nur Befehle, ohne Netzzugriff.</summary>
    IssuesPaletteSearch: Boolean;
    /// <summary>Kommentar-Editor (#1278, issues.commentEditor): Vorschläge für @ und #, Textbausteine, Vorschau und
    /// Entwürfe; aus = einfaches Textfeld, Strg+Enter sendet.</summary>
    IssuesCommentEditor: Boolean;
    /// <summary>Textbausteine für Kommentare (#1278, issues.commentSnippets) als JSON-Liste [{"name",
    /// "text"}].</summary>
    IssuesCommentSnippets: string;
    /// <summary>Reiter „Entwicklung“ in der Vorschau (#1269, issues.preview.development): Branches, Commits, Pull
    /// Requests und geänderte Units zum Issue; aus = Reiter fehlt, kein Log wird abgefragt.</summary>
    IssuesPreviewDevelopment: Boolean;
    /// <summary>Feldleiste in der Vorschau (#2434, issues.preview.fields): alle Felder des Issues, jeder Wert per
    /// Klick änderbar; aus = Leiste fehlt, die Felder werden nicht abgefragt.</summary>
    IssuesPreviewFields: Boolean;
    /// <summary>Felder, die in der Feldleiste fehlen (#2434, issues.preview.hiddenFields): Namen, mit Komma
    /// getrennt, ohne Groß-/Kleinschreibung verglichen; '' = alle zeigen.</summary>
    IssuesPreviewHiddenFields: string;
    /// <summary>Reiter „Verlauf“ in der Vorschau (#2451, issues.preview.history): wer wann welches Feld geändert
    /// hat; aus = Reiter fehlt, der Verlauf wird nicht abgefragt.</summary>
    IssuesPreviewHistory: Boolean;
    /// <summary>Textfelder des Issues (#3640, issues.preview.textFields) als eigene Abschnitte unter der
    /// Beschreibung; aus = nur die Beschreibung, auch ohne Akzeptanzkriterien.</summary>
    IssuesPreviewTextFields: Boolean;
    /// <summary>Textfelder, die in der Vorschau fehlen (#3640, issues.preview.hiddenTextFields): Namen, mit Komma
    /// getrennt, ohne Groß-/Kleinschreibung verglichen; '' = alle zeigen.</summary>
    IssuesPreviewHiddenTextFields: string;
    /// <summary>Textfelder mit Akzeptanzkriterien (#3640, issues.acceptanceFields): Namen, mit Komma getrennt, ohne
    /// Groß-/Kleinschreibung verglichen; '' = keines.</summary>
    IssuesAcceptanceFields: string;
    /// <summary>Stimmen und Reaktionen in der Vorschau (#2457, issues.reactions) zeigen und per Klick setzen; aus =
    /// weder Abzeichen noch Reaktionen.</summary>
    IssuesReactions: Boolean;
    /// <summary>„Zusammenfassen“ im Fenster „Atlas-Issue“ (#2462, issues.aiSummary) über den KI-Anbieter des
    /// Moduls KI-Assistenten; aus = kein Knopf, nichts geht an den Anbieter.</summary>
    IssuesAiSummary: Boolean;
    /// <summary>Knopf „Zusammenfassen“ in der Werkzeugleiste ab so vielen Kommentaren (#2462,
    /// issues.aiSummary.minComments); im Kontextmenü immer.</summary>
    IssuesAiSummaryMinComments: Integer;
    /// <summary>Änderungen an meinen Issues melden (#1271, issues.notify): Atlas fragt jede Tracker-Verbindung alle
    /// IssuesNotifyIntervalMinutes und meldet neue Kommentare, Zuweisungen und Zustandswechsel in der
    /// Benachrichtigungszentrale; aus (Vorgabe) = keine Abfrage.</summary>
    IssuesNotify: Boolean;
    /// <summary>Abstand der Abfrage in Minuten (#1271, issues.notify.intervalMinutes), MinIssuesNotifyMinutes bis
    /// MaxIssuesNotifyMinutes.</summary>
    IssuesNotifyIntervalMinutes: Integer;
    /// <summary>So viele Tage bleiben Meldungen in der Benachrichtigungszentrale, auch nach einem Neustart (#3743,
    /// issues.notify.historyDays); 0 = nur für diese Sitzung.</summary>
    IssuesNotifyHistoryDays: Integer;
    /// <summary>Wovon Atlas meldet (#1271, #2435, #2461, issues.notify.scope): kommagetrennt, Namen in
    /// TAtlasIssueNotifyNames.</summary>
    IssuesNotifyScope: string;
    /// <summary>Wieder geöffnete Issues hervorheben (#2127, issues.reopened): Marke „wieder offen“ in „Meine
    /// Issues“ mit dem neuesten Kommentar und „Weiterarbeiten“ auf dem alten Branch, Grund in der Meldung; aus =
    /// wie bisher.</summary>
    IssuesReopened: Boolean;
    /// <summary>Beim Prüfen bauen und die betroffenen Tests laufen lassen (#2126, issues.reviewBuild); aus = nur
    /// Branch wechseln und entscheiden.</summary>
    IssuesReviewBuild: Boolean;
    /// <summary>„An Issue anhängen …“ (#1276, issues.attach): Bildschirmfoto, Formular, Log, Debug-Notiz und
    /// Exception-Verlauf an ein Issue hängen; aus = der Befehl fehlt überall.</summary>
    IssuesAttach: Boolean;
    /// <summary>Vorgeschlagene Logdateien (#1276, issues.attach.logFiles), getrennt durch „;“, mit $(ProjectDir)
    /// und * (TAtlasAttachLog.Candidates); '' = keine.</summary>
    IssuesAttachLogFiles: string;
    /// <summary>Bilder höchstens so breit (#1276, issues.attach.maxImageWidth, MinAttachImageWidth bis
    /// MaxAttachImageWidth).</summary>
    IssuesAttachMaxImageWidth: Integer;
    /// <summary>„Per Klick wählen“ holt das debuggte Programm nach vorn (issues.attach.raiseProgram).</summary>
    IssuesAttachRaiseProgram: Boolean;
    /// <summary>Bereich „Testergebnisse“ (#763, welcomePage.tests): letzter Testlauf je Projekt mit den
    /// fehlgeschlagenen Tests; aus = kein Bereich.</summary>
    WelcomePageTests: Boolean;
    /// <summary>Höchstens so viele fehlgeschlagene Tests in der Liste (#763, welcomePage.tests.maxFailures, 1–50).
    /// </summary>
    WelcomePageTestsMaxFailures: Integer;
    /// <summary>Build-Server abfragen (#763, welcomePage.tests.ci); aus = kein Netzzugriff. Server und Job stehen
    /// in .atlas (ci.url, ci.job).</summary>
    WelcomePageTestsCi: Boolean;
    /// <summary>Anbieter, wenn .atlas keinen nennt (#763, welcomePage.tests.ci.provider): einer aus
    /// TAtlasCiJob.cProviders.</summary>
    WelcomePageTestsCiProvider: string;
    /// <summary>Höchstens alle so viele Minuten fragen (#763, welcomePage.tests.ci.intervalMinutes, 1–1440).
    /// </summary>
    WelcomePageTestsCiIntervalMinutes: Integer;
    /// <summary>Hinweis in der Benachrichtigungszentrale, wenn der Build auf dem Server rot wird (#763,
    /// welcomePage.tests.ci.notify).</summary>
    WelcomePageTestsCiNotify: Boolean;
    /// <summary>Bereich „Sprint“ (#1277, welcomePage.sprint): aktueller Sprint des Boards (#1272) mit Resttagen,
    /// eigenen Zahlen und Burndown; aus = kein Bereich, keine Abfrage.</summary>
    WelcomePageSprint: Boolean;
    /// <summary>Kachel „Versionen“ (welcomePage.versions): unveröffentlichte Versionen bzw. Meilensteine des Trackers
    /// mit Datum und Zahlen; aus = keine Kachel, keine Abfrage für sie.</summary>
    WelcomePageVersions: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTrackerIssuesValues.</summary>
  TAtlasTrackerIssuesSettings = class(TAtlasModuleSettings<TAtlasTrackerIssuesValues>)
  private
    /// <summary>Tracker, Projekte und Abfragen.</summary>
    class procedure ExchangeConnections(var AValues: TAtlasTrackerIssuesValues;
      const AIo: TAtlasSettingsExchange); static;
    /// <summary>Beginnen, Prüfen, Beenden und Pull Request.</summary>
    class procedure ExchangeWorkflow(var AValues: TAtlasTrackerIssuesValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Vorschau, Erwähnungen, Anlegen, Zeit und Checklisten.</summary>
    class procedure ExchangePreview(var AValues: TAtlasTrackerIssuesValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Sprint, Board, Kommentare und Felder.</summary>
    class procedure ExchangeBoard(var AValues: TAtlasTrackerIssuesValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Meldungen, Anhänge und Willkommensseite.</summary>
    class procedure ExchangeNotify(var AValues: TAtlasTrackerIssuesValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Tracker, Projekte und Abfragen in ihre Grenzen bringen.</summary>
    class procedure NormalizeConnections(var AValues: TAtlasTrackerIssuesValues); static;
    /// <summary>Beginnen, Prüfen, Beenden und Felder der Vorschau in ihre Grenzen bringen.</summary>
    class procedure NormalizeWorkflow(var AValues: TAtlasTrackerIssuesValues); static;
    /// <summary>Anhänge, Zeit, Meldungen und Willkommensseite in ihre Grenzen bringen.</summary>
    class procedure NormalizeLimits(var AValues: TAtlasTrackerIssuesValues); static;
  public const
    /// <summary>Werte von issues.start (#765); wie TAtlasMyIssues.StartName.</summary>
    cIssuesStartBranch = 'branch';
    cIssuesStartRemember = 'remember';
    /// <summary>Höchstlänge der Kommentarvorlagen und der Liste der Zielzustände (#1266).</summary>
    cMaxIssuesTemplate = 2000;
    /// <summary>Grenzen und Vorgabe von issues.finishCheck.timeoutSeconds (#2053); wie TAtlasFinishOptions (Test prüft
    /// Gleichheit).</summary>
    cMinIssuesFinishCheckSeconds = 5;
    cMaxIssuesFinishCheckSeconds = 120;
    /// <summary>Werte von issues.sprintOnStart (#2128): fragen, ohne Frage aufnehmen, nie.</summary>
    cIssuesSprintAsk = 'ask';
    cIssuesSprintAlways = 'always';
    cIssuesSprintNever = 'never';
    /// <summary>Werte von issues.mentions.minimumKind (#2139): jede Nennung der Unit, Klassen und Methoden, nur
    /// genannte Zeilen.</summary>
    cIssuesMentionUnit = 'unit';
    cIssuesMentionSymbol = 'symbol';
    cIssuesMentionLine = 'line';
    /// <summary>Werte von issues.github.stateTarget (#2134): Projektfeld „Status“ (sonst Label) oder immer Label.
    /// </summary>
    cIssuesGitHubStateProject = 'project';
    cIssuesGitHubStateLabel = 'label';
    /// <summary>Grenzen und Vorgaben der Zeiterfassung (#1267, issues.idleMinutes, issues.timeRounding); wie
    /// TAtlasTimeClock bzw. TAtlasTimeRounding.</summary>
    cMinIssuesIdleMinutes = 1;
    /// <summary>Höchstwert für issues.timeRounding.</summary>
    cMaxIssuesTimeRounding = 60;
    /// <summary>Grenzen und Vorgabe von issues.notify.intervalMinutes (#1271); wie TAtlasTrackerNotify.cMinInterval
    /// und DefaultInterval (Test prüft Gleichheit).</summary>
    cMinIssuesNotifyMinutes = 2;
    /// <summary>Grenzen für welcomePage.tests.maxFailures und welcomePage.tests.ci.intervalMinutes (#763); wie
    /// TAtlasTestResults (Test prüft Gleichheit).</summary>
    cMinTestFailures = 1;
    cMaxTestFailures = 50;
    /// <summary>Mindestwert für welcomePage.tests.ci.intervalMinutes.</summary>
    cMinCiIntervalMinutes = 1;
    cMaxCiIntervalMinutes = 1440;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTrackerIssuesValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasTrackerIssuesValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.IssueNotify;

const
  /// <summary>Grenzen und Vorgabe von issues.attach.maxImageWidth (#1276), wie TAtlasAttachImage.</summary>
  cMinAttachImageWidth = 320;
  cMaxAttachImageWidth = 7680;
  /// <summary>Zeilen je Gruppe in „Alle Tracker-Projekte“ (#1928, issues.allProjects.perGroup).</summary>
  cMinIssuesAllProjectsPerGroup = 1;
  cMaxIssuesAllProjectsPerGroup = 20;
  /// <summary>Vorgaben für Zustand und Kommentar (#1266); wie TAtlasTrackerWorkflow.</summary>
  cDefaultIssuesStateField = 'State';
  /// <summary>Vorgabe für issues.assigneeField.</summary>
  cDefaultIssuesAssigneeField = 'Assignee';
  /// <summary>Höchstwert für issues.idleMinutes.</summary>
  cMaxIssuesIdleMinutes = 120;
  /// <summary>Mindestwert für issues.timeRounding.</summary>
  cMinIssuesTimeRounding = 1;
  /// <summary>Höchstwert für issues.notify.intervalMinutes.</summary>
  cMaxIssuesNotifyMinutes = 1440;
  /// <summary>Grenzen und Vorgabe von issues.notify.historyDays (#3743); 0 = kein gespeicherter Verlauf.</summary>
  cMinIssuesNotifyHistoryDays = 0;
  cMaxIssuesNotifyHistoryDays = 365;
  /// <summary>Grenzen und Vorgabe von issues.aiSummary.minComments (#2462).</summary>
  cMinIssuesAiSummaryComments = 0;
  cMaxIssuesAiSummaryComments = 1000;
  /// <summary>Grenzen und Vorgaben der Ablauf-Karte (#2125, issues.flowMap.days, issues.flowMap.stuckDays).
  /// </summary>
  cMinIssuesFlowMapDays = 7;
  cMaxIssuesFlowMapDays = 365;
  /// <summary>Mindestwert für issues.flowMap.stuckDays.</summary>
  cMinIssuesFlowMapStuckDays = 1;
  cMaxIssuesFlowMapStuckDays = 90;

/// <summary>Kommentarvorlage bzw. Liste (#1266): einzeilig (Zeilenumbruch als "\n"), außen ohne Leerraum,
/// höchstens cMaxIssuesTemplate Zeichen.</summary>
function NormalizedIssuesTemplate(const AText: string): string;
begin
  Result := ControlCharsAsSpaces(StringReplace(StringReplace(AText, #13#10, '\n', [rfReplaceAll]), #10, '\n',
    [rfReplaceAll]));
  Result := Trim(Result);
  if Length(Result) > TAtlasTrackerIssuesSettings.cMaxIssuesTemplate then
  begin
    Result := Copy(Result, 1, TAtlasTrackerIssuesSettings.cMaxIssuesTemplate);
  end;
end;

{ TAtlasTrackerIssuesSettings }

class procedure TAtlasTrackerIssuesSettings.Exchange(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  ExchangeConnections(AValues, AIo);
  ExchangeWorkflow(AValues, AIo);
  ExchangePreview(AValues, AIo);
  ExchangeBoard(AValues, AIo);
  ExchangeNotify(AValues, AIo);
end;

class procedure TAtlasTrackerIssuesSettings.ExchangeConnections(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('AssistantsFinishCheck', AValues.AssistantsFinishCheck);
  AIo.Text('IssuesTracker', AValues.IssuesTracker);
  AIo.Text('IssuesStart', AValues.IssuesStart);
  AIo.Text('IssuesBranchPattern', AValues.IssuesBranchPattern);
  AIo.Text('IssuesCommitPattern', AValues.IssuesCommitPattern);
  AIo.Flag('TrackerLogin', AValues.TrackerLogin);
  AIo.Text('IssuesConnections', AValues.IssuesConnections);
  AIo.Text('IssuesProjects', AValues.IssuesProjects);
  AIo.Text('IssuesQueries', AValues.IssuesQueries);
  AIo.Flag('IssuesQueryPicker', AValues.IssuesQueryPicker);
  AIo.Flag('IssuesSavedQueries', AValues.IssuesSavedQueries);
  AIo.Flag('IssuesCountsQueries', AValues.IssuesCountsQueries);
  AIo.Flag('IssuesCountsEditor', AValues.IssuesCountsEditor);
  AIo.Flag('IssuesQueryAssist', AValues.IssuesQueryAssist);
  AIo.Flag('IssuesBulkCommands', AValues.IssuesBulkCommands);
  AIo.Flag('IssuesProjectPicker', AValues.IssuesProjectPicker);
  AIo.Text('IssuesWelcomeProject', AValues.IssuesWelcomeProject);
  AIo.Flag('IssuesAllProjects', AValues.IssuesAllProjects);
  AIo.Flag('IssuesAllTogether', AValues.IssuesAllTogether);
  AIo.Number('IssuesAllProjectsPerGroup', AValues.IssuesAllProjectsPerGroup);
end;

class procedure TAtlasTrackerIssuesSettings.ExchangeWorkflow(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesSyncState', AValues.IssuesSyncState);
  AIo.Text('IssuesStateField', AValues.IssuesStateField);
  AIo.Text('IssuesAssigneeField', AValues.IssuesAssigneeField);
  AIo.Text('IssuesStartState', AValues.IssuesStartState);
  AIo.Flag('IssuesAssignOnStart', AValues.IssuesAssignOnStart);
  AIo.Text('IssuesStartComment', AValues.IssuesStartComment);
  AIo.Text('IssuesEndStates', AValues.IssuesEndStates);
  AIo.Text('IssuesEndComment', AValues.IssuesEndComment);
  AIo.Text('IssuesEndFields', AValues.IssuesEndFields);
  AIo.Flag('IssuesEndTime', AValues.IssuesEndTime);
  AIo.Text('IssuesReviewStates', AValues.IssuesReviewStates);
  AIo.Text('IssuesReviewComment', AValues.IssuesReviewComment);
  AIo.Text('IssuesGitHubStateTarget', AValues.IssuesGitHubStateTarget);
  AIo.Text('IssuesGitHubProject', AValues.IssuesGitHubProject);
  AIo.Flag('IssuesGitHubAddToProject', AValues.IssuesGitHubAddToProject);
  AIo.Flag('IssuesGitHubLinkBranch', AValues.IssuesGitHubLinkBranch);
  AIo.Text('IssuesGitHubTemplateFields', AValues.IssuesGitHubTemplateFields);
  AIo.Flag('IssuesGitHubCreatePr', AValues.IssuesGitHubCreatePr);
  AIo.Text('IssuesGitHubPrBase', AValues.IssuesGitHubPrBase);
  AIo.Text('IssuesGitHubPrBody', AValues.IssuesGitHubPrBody);
  AIo.Flag('IssuesGitHubPrDraft', AValues.IssuesGitHubPrDraft);
end;

class procedure TAtlasTrackerIssuesSettings.ExchangePreview(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesPreview', AValues.IssuesPreview);
  AIo.Flag('IssuesRights', AValues.IssuesRights);
  AIo.Flag('IssuesPreviewIssueLinks', AValues.IssuesPreviewIssueLinks);
  AIo.Flag('IssuesPreviewComments', AValues.IssuesPreviewComments);
  AIo.Flag('IssuesMentions', AValues.IssuesMentions);
  AIo.Flag('IssuesMentionsComments', AValues.IssuesMentionsComments);
  AIo.Text('IssuesMentionsMinimumKind', AValues.IssuesMentionsMinimumKind);
  AIo.Flag('IssuesCreateIncludeCode', AValues.IssuesCreateIncludeCode);
  AIo.Flag('IssuesCreateTemplates', AValues.IssuesCreateTemplates);
  AIo.Flag('IssuesCreateFromCrash', AValues.IssuesCreateFromCrash);
  AIo.Flag('IssuesCreateBugCheck', AValues.IssuesCreateBugCheck);
  AIo.Flag('IssuesCreateDuplicates', AValues.IssuesCreateDuplicates);
  AIo.Flag('IssuesTimeTracking', AValues.IssuesTimeTracking);
  AIo.Number('IssuesIdleMinutes', AValues.IssuesIdleMinutes);
  AIo.Number('IssuesTimeRounding', AValues.IssuesTimeRounding);
  AIo.Flag('IssuesTimeWeek', AValues.IssuesTimeWeek);
  AIo.Flag('IssuesPreviewChecklists', AValues.IssuesPreviewChecklists);
  AIo.Flag('IssuesChecklistTests', AValues.IssuesChecklistTests);
  AIo.Flag('IssuesChecklistTestsAutoCheck', AValues.IssuesChecklistTestsAutoCheck);
  AIo.Flag('IssuesFinishCheck', AValues.IssuesFinishCheck);
  AIo.Flag('IssuesFinishCheckTests', AValues.IssuesFinishCheckTests);
  AIo.Flag('IssuesFinishCheckFindings', AValues.IssuesFinishCheckFindings);
  AIo.Number('IssuesFinishCheckTimeoutSeconds', AValues.IssuesFinishCheckTimeoutSeconds);
  AIo.Flag('IssuesChecklistStatus', AValues.IssuesChecklistStatus);
  AIo.Flag('IssuesShareWithAssistants', AValues.IssuesShareWithAssistants);
  AIo.Flag('IssuesDebugKnownErrors', AValues.IssuesDebugKnownErrors);
  AIo.Flag('IssuesStatusState', AValues.IssuesStatusState);
end;

class procedure TAtlasTrackerIssuesSettings.ExchangeBoard(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('IssuesSprintOnStart', AValues.IssuesSprintOnStart);
  AIo.Flag('IssuesPreviewLinks', AValues.IssuesPreviewLinks);
  AIo.Flag('IssuesWarnBlocked', AValues.IssuesWarnBlocked);
  AIo.Flag('IssuesBoard', AValues.IssuesBoard);
  AIo.Flag('IssuesBoardConfirmMove', AValues.IssuesBoardConfirmMove);
  AIo.Flag('IssuesBoardOnlyMine', AValues.IssuesBoardOnlyMine);
  AIo.Flag('IssuesFlowMap', AValues.IssuesFlowMap);
  AIo.Number('IssuesFlowMapDays', AValues.IssuesFlowMapDays);
  AIo.Number('IssuesFlowMapStuckDays', AValues.IssuesFlowMapStuckDays);
  AIo.Flag('IssuesSprintBurndown', AValues.IssuesSprintBurndown);
  AIo.Flag('IssuesSprintReport', AValues.IssuesSprintReport);
  AIo.Flag('IssuesSprintCompare', AValues.IssuesSprintCompare);
  AIo.Flag('IssuesPaletteSearch', AValues.IssuesPaletteSearch);
  AIo.Flag('IssuesCommentEditor', AValues.IssuesCommentEditor);
  AIo.Text('IssuesCommentSnippets', AValues.IssuesCommentSnippets);
  AIo.Flag('IssuesPreviewDevelopment', AValues.IssuesPreviewDevelopment);
  AIo.Flag('IssuesPreviewFields', AValues.IssuesPreviewFields);
  AIo.Text('IssuesPreviewHiddenFields', AValues.IssuesPreviewHiddenFields);
  AIo.Flag('IssuesPreviewHistory', AValues.IssuesPreviewHistory);
  AIo.Flag('IssuesPreviewTextFields', AValues.IssuesPreviewTextFields);
  AIo.Text('IssuesPreviewHiddenTextFields', AValues.IssuesPreviewHiddenTextFields);
  AIo.Text('IssuesAcceptanceFields', AValues.IssuesAcceptanceFields);
  AIo.Flag('IssuesReactions', AValues.IssuesReactions);
  AIo.Flag('IssuesAiSummary', AValues.IssuesAiSummary);
  AIo.Number('IssuesAiSummaryMinComments', AValues.IssuesAiSummaryMinComments);
end;

class procedure TAtlasTrackerIssuesSettings.ExchangeNotify(var AValues: TAtlasTrackerIssuesValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('IssuesNotify', AValues.IssuesNotify);
  AIo.Number('IssuesNotifyIntervalMinutes', AValues.IssuesNotifyIntervalMinutes);
  AIo.Number('IssuesNotifyHistoryDays', AValues.IssuesNotifyHistoryDays);
  AIo.Text('IssuesNotifyScope', AValues.IssuesNotifyScope);
  AIo.Flag('IssuesReopened', AValues.IssuesReopened);
  AIo.Flag('IssuesReviewBuild', AValues.IssuesReviewBuild);
  AIo.Flag('IssuesAttach', AValues.IssuesAttach);
  AIo.Text('IssuesAttachLogFiles', AValues.IssuesAttachLogFiles);
  AIo.Number('IssuesAttachMaxImageWidth', AValues.IssuesAttachMaxImageWidth);
  AIo.Flag('IssuesAttachRaiseProgram', AValues.IssuesAttachRaiseProgram);
  AIo.Flag('WelcomePageTests', AValues.WelcomePageTests);
  AIo.Number('WelcomePageTestsMaxFailures', AValues.WelcomePageTestsMaxFailures);
  AIo.Flag('WelcomePageTestsCi', AValues.WelcomePageTestsCi);
  AIo.Text('WelcomePageTestsCiProvider', AValues.WelcomePageTestsCiProvider);
  AIo.Number('WelcomePageTestsCiIntervalMinutes', AValues.WelcomePageTestsCiIntervalMinutes);
  AIo.Flag('WelcomePageTestsCiNotify', AValues.WelcomePageTestsCiNotify);
  AIo.Flag('WelcomePageSprint', AValues.WelcomePageSprint);
  AIo.Flag('WelcomePageVersions', AValues.WelcomePageVersions);
end;

class procedure TAtlasTrackerIssuesSettings.Normalize(var AValues: TAtlasTrackerIssuesValues);
begin
  NormalizeConnections(AValues);
  NormalizeWorkflow(AValues);
  NormalizeLimits(AValues);
end;

class procedure TAtlasTrackerIssuesSettings.NormalizeConnections(var AValues: TAtlasTrackerIssuesValues);
begin
  AValues.IssuesTracker := Choice(AValues.IssuesTracker, ['', 'github', 'youtrack']);
  AValues.IssuesStart := Choice(AValues.IssuesStart, [cIssuesStartBranch, cIssuesStartRemember]);
  AValues.IssuesBranchPattern := NormalizedIssuesText(AValues.IssuesBranchPattern, True);
  // Leerraum am Ende gehört zum Muster ("{kennung} ").
  AValues.IssuesCommitPattern := NormalizedIssuesText(AValues.IssuesCommitPattern, False);
  AValues.IssuesConnections := Trim(AValues.IssuesConnections);
  if AValues.IssuesConnections = '' then
  begin
    AValues.IssuesConnections := '[]';
  end;
  AValues.IssuesProjects := Trim(AValues.IssuesProjects);
  if AValues.IssuesProjects = '' then
  begin
    AValues.IssuesProjects := '[]';
  end;
  AValues.IssuesQueries := Trim(AValues.IssuesQueries);
  if AValues.IssuesQueries = '' then
  begin
    AValues.IssuesQueries := '[]';
  end;
  AValues.IssuesWelcomeProject := Trim(AValues.IssuesWelcomeProject);
  AValues.IssuesAllProjectsPerGroup := EnsureRange(AValues.IssuesAllProjectsPerGroup, cMinIssuesAllProjectsPerGroup,
    cMaxIssuesAllProjectsPerGroup);
end;

class procedure TAtlasTrackerIssuesSettings.NormalizeWorkflow(var AValues: TAtlasTrackerIssuesValues);
begin
  AValues.IssuesStateField := NormalizedIssuesText(AValues.IssuesStateField, True);
  if AValues.IssuesStateField = '' then
  begin
    AValues.IssuesStateField := cDefaultIssuesStateField;
  end;
  AValues.IssuesAssigneeField := NormalizedIssuesText(AValues.IssuesAssigneeField, True);
  if AValues.IssuesAssigneeField = '' then
  begin
    AValues.IssuesAssigneeField := cDefaultIssuesAssigneeField;
  end;
  AValues.IssuesStartState := NormalizedIssuesText(AValues.IssuesStartState, True);
  AValues.IssuesStartComment := NormalizedIssuesTemplate(AValues.IssuesStartComment);
  AValues.IssuesEndStates := NormalizedIssuesTemplate(AValues.IssuesEndStates);
  AValues.IssuesReviewStates := NormalizedIssuesTemplate(AValues.IssuesReviewStates);
  AValues.IssuesEndComment := NormalizedIssuesTemplate(AValues.IssuesEndComment);
  AValues.IssuesReviewComment := NormalizedIssuesTemplate(AValues.IssuesReviewComment);
  AValues.IssuesEndFields := NormalizedIssuesTemplate(AValues.IssuesEndFields);
  AValues.IssuesGitHubStateTarget := Choice(AValues.IssuesGitHubStateTarget, [cIssuesGitHubStateProject,
    cIssuesGitHubStateLabel]);
  AValues.IssuesGitHubProject := NormalizedIssuesText(AValues.IssuesGitHubProject, True);
  AValues.IssuesGitHubTemplateFields := NormalizedIssuesTemplate(AValues.IssuesGitHubTemplateFields);
  AValues.IssuesPreviewHiddenFields := NormalizedIssuesTemplate(AValues.IssuesPreviewHiddenFields);
  AValues.IssuesPreviewHiddenTextFields := NormalizedIssuesTemplate(Trim(AValues.IssuesPreviewHiddenTextFields));
  AValues.IssuesAcceptanceFields := NormalizedIssuesTemplate(Trim(AValues.IssuesAcceptanceFields));
end;

class procedure TAtlasTrackerIssuesSettings.NormalizeLimits(var AValues: TAtlasTrackerIssuesValues);
begin
  AValues.IssuesAttachLogFiles := Trim(AValues.IssuesAttachLogFiles);
  AValues.IssuesAttachMaxImageWidth := EnsureRange(AValues.IssuesAttachMaxImageWidth, cMinAttachImageWidth,
    cMaxAttachImageWidth);
  AValues.IssuesIdleMinutes := EnsureRange(AValues.IssuesIdleMinutes, cMinIssuesIdleMinutes, cMaxIssuesIdleMinutes);
  AValues.IssuesTimeRounding := EnsureRange(AValues.IssuesTimeRounding, cMinIssuesTimeRounding, cMaxIssuesTimeRounding);
  // Leer heißt: keine Textbausteine (die Vorgaben kommen nur, wenn der Wert fehlt).
  AValues.IssuesCommentSnippets := Trim(AValues.IssuesCommentSnippets);
  if AValues.IssuesCommentSnippets = '' then
  begin
    AValues.IssuesCommentSnippets := '[]';
  end;
  AValues.IssuesNotifyIntervalMinutes := EnsureRange(AValues.IssuesNotifyIntervalMinutes, cMinIssuesNotifyMinutes,
    cMaxIssuesNotifyMinutes);
  AValues.IssuesNotifyHistoryDays := EnsureRange(AValues.IssuesNotifyHistoryDays, cMinIssuesNotifyHistoryDays,
    cMaxIssuesNotifyHistoryDays);
  AValues.IssuesAiSummaryMinComments := EnsureRange(AValues.IssuesAiSummaryMinComments, cMinIssuesAiSummaryComments,
    cMaxIssuesAiSummaryComments);
  AValues.IssuesNotifyScope := TAtlasIssueNotifyNames.Normalize(AValues.IssuesNotifyScope);
  AValues.IssuesSprintOnStart := Choice(AValues.IssuesSprintOnStart, [cIssuesSprintAsk, cIssuesSprintAlways,
    cIssuesSprintNever]);
  AValues.IssuesFinishCheckTimeoutSeconds := EnsureRange(AValues.IssuesFinishCheckTimeoutSeconds,
    cMinIssuesFinishCheckSeconds, cMaxIssuesFinishCheckSeconds);
  AValues.IssuesMentionsMinimumKind := Choice(AValues.IssuesMentionsMinimumKind, [cIssuesMentionSymbol,
    cIssuesMentionUnit,
    cIssuesMentionLine]);
  AValues.IssuesFlowMapDays := EnsureRange(AValues.IssuesFlowMapDays, cMinIssuesFlowMapDays, cMaxIssuesFlowMapDays);
  AValues.IssuesFlowMapStuckDays := EnsureRange(AValues.IssuesFlowMapStuckDays, cMinIssuesFlowMapStuckDays,
    cMaxIssuesFlowMapStuckDays);
  AValues.WelcomePageTestsMaxFailures := EnsureRange(AValues.WelcomePageTestsMaxFailures, cMinTestFailures,
    cMaxTestFailures);
  AValues.WelcomePageTestsCiIntervalMinutes := EnsureRange(AValues.WelcomePageTestsCiIntervalMinutes,
    cMinCiIntervalMinutes, cMaxCiIntervalMinutes);
  AValues.WelcomePageTestsCiProvider := Choice(AValues.WelcomePageTestsCiProvider, TAtlasCiJob.cProviders);
end;

end.
