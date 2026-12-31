/// <summary>Einstellungen der Willkommensseite (welcomePage.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema. Eine neue Einstellung der
/// Willkommensseite ändert das Schema und diese Unit.
/// Was auch Base oder ein anderes Modul liest (Hauptschalter, Suchfeld, Testergebnisse, Kacheln des Trackers, Adresse
/// für Fehlerberichte), bleibt in Atlas.Plugin.Settings.Values.Welcome.
/// </remarks>
unit Atlas.IDE.Welcome.Page.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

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

  /// <summary>Zugang zu TAtlasWelcomeValues.</summary>
  TAtlasWelcomeSettings = class(TAtlasModuleSettings<TAtlasWelcomeValues>)
  public
    /// <summary>Hauptschalter der Willkommensseite (welcomePage.enabled); ihn lesen auch andere, deshalb steht er in
    /// TAtlasPluginSettings.</summary>
    class function PageEnabled: Boolean; static;
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasWelcomeValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasWelcomeValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Continue,
  Atlas.IDE.Welcome.Page.ContinueIssues,
  Atlas.IDE.Welcome.Page.Projects,
  Atlas.IDE.Welcome.Page.QuickActions,
  Atlas.IDE.Welcome.Page.Trends,
  Atlas.IDE.Welcome.Page.Unsaved,
  Atlas.IDE.Welcome.Page.WhatsNew;

const
  /// <summary>Werte von welcomePage.layout.</summary>
  cLayoutOff = 'off';
  cLayoutAtlas = 'atlas';
  /// <summary>welcomePage.widgets.items ohne Kacheln.</summary>
  cNoWidgets = '[]';

/// <summary>AText getrimmt; AEmpty, wenn nichts bleibt.</summary>
function TrimmedOr(const AText, AEmpty: string): string;
begin
  Result := Trim(AText);
  if Result = '' then
  begin
    Result := AEmpty;
  end;
end;

{ TAtlasWelcomeSettings }

class function TAtlasWelcomeSettings.PageEnabled: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage;
end;

class procedure TAtlasWelcomeSettings.Exchange(var AValues: TAtlasWelcomeValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('WelcomePageIdePage', AValues.WelcomePageIdePage);
  AIo.Text('WelcomePageLayout', AValues.WelcomePageLayout);
  AIo.Flag('WelcomePageOpenOnStart', AValues.WelcomePageOpenOnStart);
  AIo.Flag('WelcomePageOpenWhenNoProject', AValues.WelcomePageOpenWhenNoProject);
  AIo.Flag('WelcomePageHeader', AValues.WelcomePageHeader);
  AIo.Flag('WelcomePageGreeting', AValues.WelcomePageGreeting);
  AIo.Text('WelcomePageWhatsNew', AValues.WelcomePageWhatsNew);
  AIo.Text('WhatsNewSeen', AValues.WhatsNewSeen);
  AIo.Flag('WelcomePageCustomLayout', AValues.WelcomePageCustomLayout);
  AIo.Number('WelcomePageColumns', AValues.WelcomePageColumns);
  AIo.Text('WelcomePageLayouts', AValues.WelcomePageLayouts);
  AIo.Text('WelcomePageActiveLayout', AValues.WelcomePageActiveLayout);
  AIo.Flag('WelcomePageSearchSymbols', AValues.WelcomePageSearchSymbols);
  AIo.Flag('WelcomePageProjectStatus', AValues.WelcomePageProjectStatus);
  AIo.Number('WelcomePageMaxProjects', AValues.WelcomePageMaxProjects);
  AIo.Flag('WelcomePageUnsaved', AValues.WelcomePageUnsaved);
  AIo.Number('WelcomePageUnsavedMinAgeHours', AValues.WelcomePageUnsavedMinAgeHours);
  AIo.Number('WelcomePageUnsavedWarnHours', AValues.WelcomePageUnsavedWarnHours);
  AIo.Number('WelcomePageUnsavedAlertHours', AValues.WelcomePageUnsavedAlertHours);
  AIo.Flag('WelcomePageUnsavedHideWhenClean', AValues.WelcomePageUnsavedHideWhenClean);
  AIo.Flag('WelcomePageStatusTile', AValues.WelcomePageStatusTile);
  AIo.Flag('WelcomePageStatusTileOnlyProblems', AValues.WelcomePageStatusTileOnlyProblems);
  AIo.Flag('WelcomePageHelp', AValues.WelcomePageHelp);
  AIo.Text('WelcomePageHelpReportFolder', AValues.WelcomePageHelpReportFolder);
  AIo.Flag('WelcomePageProjectSetup', AValues.WelcomePageProjectSetup);
  AIo.Flag('WelcomePageNewFromTemplate', AValues.WelcomePageNewFromTemplate);
  AIo.Flag('WelcomePageContinue', AValues.WelcomePageContinue);
  AIo.Number('WelcomePageContinueCount', AValues.WelcomePageContinueCount);
  AIo.Flag('WelcomePageContinueIncoming', AValues.WelcomePageContinueIncoming);
  AIo.Flag('WelcomePageContinueFetch', AValues.WelcomePageContinueFetch);
  AIo.Flag('WelcomePageContinueIssues', AValues.WelcomePageContinueIssues);
  AIo.Number('WelcomePageContinueIssuesCount', AValues.WelcomePageContinueIssuesCount);
  AIo.Flag('WelcomePageSaved', AValues.WelcomePageSaved);
  AIo.Text('WelcomePageTrendsSeries', AValues.WelcomePageTrendsSeries);
  AIo.Text('WelcomePageQuickActionsItems', AValues.WelcomePageQuickActionsItems);
  AIo.Text('WelcomePageQuickActionsConsole', AValues.WelcomePageQuickActionsConsole);
  AIo.Flag('WelcomePageWidgets', AValues.WelcomePageWidgets);
  AIo.Text('WelcomePageWidgetsItems', AValues.WelcomePageWidgetsItems);
  AIo.Text('WelcomePageWidgetsHidden', AValues.WelcomePageWidgetsHidden);
end;

class procedure TAtlasWelcomeSettings.Normalize(var AValues: TAtlasWelcomeValues);
begin
  if SameText(Trim(AValues.WelcomePageLayout), cLayoutAtlas) then
  begin
    AValues.WelcomePageLayout := cLayoutAtlas;
  end
  else
  begin
    AValues.WelcomePageLayout := cLayoutOff;
  end;
  AValues.WelcomePageWhatsNew := TAtlasWhatsNew.ModeName(TAtlasWhatsNew.ModeOf(AValues.WelcomePageWhatsNew));
  AValues.WhatsNewSeen := Trim(AValues.WhatsNewSeen);
  AValues.WelcomePageColumns := EnsureRange(AValues.WelcomePageColumns, TAtlasWelcomeLayout.cMinColumns,
    TAtlasWelcomeLayout.cMaxColumns);
  AValues.WelcomePageLayouts := Trim(AValues.WelcomePageLayouts);
  AValues.WelcomePageActiveLayout := TrimmedOr(AValues.WelcomePageActiveLayout, TAtlasWelcomeLayout.cDefaultName);
  AValues.WelcomePageMaxProjects := EnsureRange(AValues.WelcomePageMaxProjects, TAtlasWelcomeProjects.cMinMax,
    TAtlasWelcomeProjects.cMaxMax);
  AValues.WelcomePageUnsavedMinAgeHours := EnsureRange(AValues.WelcomePageUnsavedMinAgeHours, 0,
    TAtlasWelcomeUnsaved.cMaxHours);
  AValues.WelcomePageUnsavedWarnHours := EnsureRange(AValues.WelcomePageUnsavedWarnHours, 0,
    TAtlasWelcomeUnsaved.cMaxHours);
  // Rot nie vor gelb.
  AValues.WelcomePageUnsavedAlertHours := EnsureRange(AValues.WelcomePageUnsavedAlertHours,
    AValues.WelcomePageUnsavedWarnHours,
    TAtlasWelcomeUnsaved.cMaxHours);
  AValues.WelcomePageContinueCount := EnsureRange(AValues.WelcomePageContinueCount, TAtlasWelcomeContinue.cMinCount,
    TAtlasWelcomeContinue.cMaxCount);
  AValues.WelcomePageContinueIssuesCount := EnsureRange(AValues.WelcomePageContinueIssuesCount,
    TAtlasWelcomeContinueIssues.cMinCount,
    TAtlasWelcomeContinueIssues.cMaxCount);
  AValues.WelcomePageTrendsSeries := TAtlasWelcomeTrends.NormalizeSeries(AValues.WelcomePageTrendsSeries);
  AValues.WelcomePageQuickActionsItems := TAtlasWelcomeQuickActions.NormalizedItems(
    AValues.WelcomePageQuickActionsItems);
  AValues.WelcomePageQuickActionsConsole := TAtlasWelcomeQuickActions.NormalizedConsole(
    AValues.WelcomePageQuickActionsConsole);
  AValues.WelcomePageHelpReportFolder := Trim(AValues.WelcomePageHelpReportFolder);
  AValues.WelcomePageWidgetsItems := TrimmedOr(AValues.WelcomePageWidgetsItems, cNoWidgets);
  AValues.WelcomePageWidgetsHidden := Trim(AValues.WelcomePageWidgetsHidden);
end;

end.
