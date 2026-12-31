/// <summary>Werte der Einstellungen der Willkommensseite (welcomePage.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Nur Felder und der Zugang für Adapter. Lesen, Grenzen und Registry-Namen stehen in
/// Atlas.IDE.Welcome.Shell.Settings; die Shell reicht den Zugang herein.
/// </remarks>
unit Atlas.IDE.Welcome.Foundation.Settings;

interface

uses
  System.SysUtils;

type
  /// <summary>Einstellungen der Willkommensseite.</summary>
  TAtlasWelcomeValues = record
    /// <summary>Atlas-Bereiche auf der Willkommensseite der IDE (welcomePage.ideWelcomePage, #761); unabhängig
    /// vom Fenster „Atlas-Start“. Ohne Schnittstelle der IDE wirkungslos.</summary>
    WelcomePageIdePage: Boolean;
    /// <summary>off oder atlas (welcomePage.layout); setzt der Befehl „Atlas-Layout anwenden“. Gilt nur auf
    /// der Willkommensseite der IDE.</summary>
    WelcomePageLayout: string;
    /// <summary>Fenster „Atlas-Start“ beim Start der IDE öffnen (welcomePage.openOnStart, #1114); sonst nur
    /// über Menü, Palette und Desktop.</summary>
    WelcomePageOpenOnStart: Boolean;
    /// <summary>Fenster „Atlas-Start“ öffnen, sobald das letzte Projekt geschlossen ist
    /// (welcomePage.openWhenNoProject, #1114).</summary>
    WelcomePageOpenWhenNoProject: Boolean;
    /// <summary>Kopf mit Symbol und Version (welcomePage.header).</summary>
    WelcomePageHeader: Boolean;
    /// <summary>Grußzeile im Kopf (welcomePage.greeting).</summary>
    WelcomePageGreeting: Boolean;
    /// <summary>Karte „Neu in Atlas“ (#756, welcomePage.whatsNew): off, afterUpdate (einmalig nach einem
    /// Versionswechsel) oder always.</summary>
    WelcomePageWhatsNew: string;
    /// <summary>Zuletzt gesehene Version der Karte „Neu in Atlas“ (#756); kein Schlüssel in atlas.json, nur
    /// Zustand des Plugins. '' vor dem ersten Start.</summary>
    WhatsNewSeen: string;
    /// <summary>Willkommensseite frei anordnen (#767, welcomePage.customLayout): Bearbeitungsleiste „Seite
    /// anpassen“, Rechtsklick „Ausblenden“ und Befehl Atlas.WelcomeCustomize; aus = festes Atlas-Layout.</summary>
    WelcomePageCustomLayout: Boolean;
    /// <summary>Spalten des aktiven Layouts (#767, welcomePage.columns, 1–3).</summary>
    WelcomePageColumns: Integer;
    /// <summary>Gespeicherte Layouts als JSON-Liste (#767, welcomePage.layouts); '' = nur das Layout „Standard“
    /// mit den Plätzen von Atlas.</summary>
    WelcomePageLayouts: string;
    /// <summary>Name des aktiven Layouts (#767, welcomePage.activeLayout); unbekannt = das erste Layout.</summary>
    WelcomePageActiveLayout: string;
    /// <summary>Gruppe „Symbole“ der Suche im Kopf (#760, welcomePage.search.symbols); braucht laufenden Server.
    /// </summary>
    WelcomePageSearchSymbols: Boolean;
    /// <summary>Bereich „Projekte“ mit Zustand je Projekt (#592, welcomePage.projectStatus).</summary>
    WelcomePageProjectStatus: Boolean;
    /// <summary>Anzahl der gezeigten Projekte (#592, welcomePage.maxProjects, 1–30).</summary>
    WelcomePageMaxProjects: Integer;
    /// <summary>Bereich „Nicht gesichert“ (#762, welcomePage.unsaved).</summary>
    WelcomePageUnsaved: Boolean;
    /// <summary>Nicht Gesichertes erst ab diesem Alter zeigen (#762, welcomePage.unsaved.minAgeHours,
    /// 0–8760).</summary>
    WelcomePageUnsavedMinAgeHours: Integer;
    /// <summary>Ab diesem Alter gelb (#762, welcomePage.unsaved.warnHours, 0–8760).</summary>
    WelcomePageUnsavedWarnHours: Integer;
    /// <summary>Ab diesem Alter rot (#762, welcomePage.unsaved.alertHours, 0–8760, nie unter warnHours).</summary>
    WelcomePageUnsavedAlertHours: Integer;
    /// <summary>Bereich ausblenden, wenn nichts zu zeigen ist (#762, welcomePage.unsaved.hideWhenClean).</summary>
    WelcomePageUnsavedHideWhenClean: Boolean;
    /// <summary>Zustandskachel „Atlas“ (#754, welcomePage.statusTile).</summary>
    WelcomePageStatusTile: Boolean;
    /// <summary>Zustandskachel nur zeigen, wenn eine Zeile gelb oder rot ist (#754,
    /// welcomePage.statusTile.onlyProblems).</summary>
    WelcomePageStatusTileOnlyProblems: Boolean;
    /// <summary>Bereich „Hilfe und Rückmeldung“ (#766, welcomePage.help): Atlas-Doku, Tastenkürzel, Problem
    /// melden.</summary>
    WelcomePageHelp: Boolean;
    /// <summary>Ordner für das Diagnosepaket (#766, welcomePage.help.reportFolder); '' = Desktop.</summary>
    WelcomePageHelpReportFolder: string;
    /// <summary>Karte „Projekt für Atlas einrichten“ und Befehl Atlas.ProjectSetup (#759,
    /// welcomePage.projectSetup); aus = kein Bereich, auch keine Knöpfe „Neu mit Atlas“.</summary>
    WelcomePageProjectSetup: Boolean;
    /// <summary>Knöpfe „Neu mit Atlas“ (Unit, Formular, Testklasse) unter der Karte (#759,
    /// welcomePage.newFromTemplate).</summary>
    WelcomePageNewFromTemplate: Boolean;
    /// <summary>Bereich „Weiterarbeiten“ (#755, welcomePage.continue): Arbeitsstände merken und fortsetzen.
    /// </summary>
    WelcomePageContinue: Boolean;
    /// <summary>Anzahl der Arbeitsstände (#755, welcomePage.continue.count, 1–20).</summary>
    WelcomePageContinueCount: Integer;
    /// <summary>„Neu seit deinem letzten Öffnen“: eingehende Commits (#755, welcomePage.continue.incoming).</summary>
    WelcomePageContinueIncoming: Boolean;
    /// <summary>Vor dem Anzeigen im Hintergrund fetch ausführen (#755, welcomePage.continue.fetch).</summary>
    WelcomePageContinueFetch: Boolean;
    /// <summary>Reiter „Issues“ in „Weiterarbeiten“: Arbeitsstand je aktivem Issue (#2052,
    /// welcomePage.continue.issues).</summary>
    WelcomePageContinueIssues: Boolean;
    /// <summary>Anzahl der Arbeitsstände je Issue (#2052, welcomePage.continue.issues.count, 1–30).</summary>
    WelcomePageContinueIssuesCount: Integer;
    /// <summary>Reiter „Gemerkt“ mit Notizen, Lesezeichen und Favoriten (#755, welcomePage.saved).</summary>
    WelcomePageSaved: Boolean;
    /// <summary>Gezeigte Reihen (#758, welcomePage.trends.series): Namen durch Komma getrennt, in der Reihenfolge
    /// warnings, ruleHits, todos, duration, methodLength; '' = keine.</summary>
    WelcomePageTrendsSeries: string;
    /// <summary>Gezeigte Knöpfe (#764, welcomePage.quickActions.items): Namen durch Komma getrennt, in der
    /// Reihenfolge build, tests, run, pull, folder, console, tasks (#900); '' = keiner.</summary>
    WelcomePageQuickActionsItems: string;
    /// <summary>Programm für „Konsole“ (#764, welcomePage.quickActions.console): wt.exe (Vorgabe), cmd.exe,
    /// powershell.exe, pwsh.exe oder ein anderes; ohne Windows-Terminal nimmt Atlas cmd.exe.</summary>
    WelcomePageQuickActionsConsole: string;
    /// <summary>Eigene Kacheln (#3807, welcomePage.widgets.enabled): Abfragen, Notizen, Links und Zahlen aus den
    /// Einstellungen und der .atlas; aus = keine eigene Kachel, kein Netzzugriff.</summary>
    WelcomePageWidgets: Boolean;
    /// <summary>Persönliche eigene Kacheln (#3807, welcomePage.widgets.items) als JSON-Text eines Arrays; Format in
    /// Atlas.Plugin.OwnTiles.Store. Kacheln für alle im Team stehen in der .atlas (welcomeTiles).</summary>
    WelcomePageWidgetsItems: string;
    /// <summary>Persönlich ausgeblendete Kacheln der .atlas (#3807, welcomePage.widgets.hidden): Kennungen auf der
    /// Seite, durch Komma getrennt.</summary>
    WelcomePageWidgetsHidden: string;
  end;

  /// <summary>Zugang zu den Einstellungen für Adapter; alle Felder sind gesetzt.</summary>
  TAtlasWelcomeSettingsAccess = record
    /// <summary>Wirksame Werte.</summary>
    Current: TFunc<TAtlasWelcomeValues>;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte.</summary>
    Stored: TFunc<TAtlasWelcomeValues>;
    /// <summary>Speichert Werte über den gespeicherten Einstellungen.</summary>
    Update: TProc<TAtlasWelcomeValues>;
  end;

implementation

end.
