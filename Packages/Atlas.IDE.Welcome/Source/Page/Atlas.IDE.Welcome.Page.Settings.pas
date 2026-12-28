/// <summary>Einstellungen der Willkommensseite (welcomePage.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Vorgaben, Grenzen und Registry-Namen an einer Stelle. TAtlasPluginSettings trägt die Werte nur nach Namen
/// mit (TAtlasModuleValues); From und StoreIn übersetzen. Eine neue Einstellung der Willkommensseite ändert das
/// Schema und diese Unit.
/// Was auch Base oder ein anderes Modul liest (Hauptschalter, Suchfeld, Testergebnisse, Kacheln des Trackers, Adresse
/// für Fehlerberichte), bleibt in Atlas.Plugin.Settings.Values.Welcome.
/// </remarks>
unit Atlas.IDE.Welcome.Page.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleValues,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Einstellungen der Willkommensseite.</summary>
  TAtlasWelcomeSettings = record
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
    /// <summary>Vorgaben, dieselben wie im Schema.</summary>
    class function Defaults: TAtlasWelcomeSettings; static;
    /// <summary>Werte aus ASettings, in ihre Grenzen gebracht.</summary>
    class function From(const ASettings: TAtlasPluginSettings): TAtlasWelcomeSettings; static;
    /// <summary>Wirksame Werte (TAtlasSettings.Current).</summary>
    class function Current: TAtlasWelcomeSettings; static;
    /// <summary>Hauptschalter der Willkommensseite (welcomePage.enabled); ihn lesen auch andere, deshalb steht er in
    /// TAtlasPluginSettings.</summary>
    class function PageEnabled: Boolean; static;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte (TAtlasSettings.Stored).</summary>
    class function Stored: TAtlasWelcomeSettings; static;
    /// <summary>Prüfung für TAtlasModuleValueRules: bringt die Werte der Willkommensseite in ihre Grenzen.</summary>
    class function Rule: TAtlasNormalizeModuleValues; static;
    /// <summary>Legt die Werte, in ihre Grenzen gebracht, in ASettings ab.</summary>
    procedure StoreIn(var ASettings: TAtlasPluginSettings);
    /// <summary>Speichert die Werte über den gespeicherten Einstellungen (TAtlasSettings.Update).</summary>
    procedure Update;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Registry-Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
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
  /// <summary>Vorgaben: ab so vielen Stunden ungespeichert warnen bzw. dringend warnen.</summary>
  cUnsavedWarnHours = 24;
  cUnsavedAlertHours = 72;
  /// <summary>Vorgabe für welcomePage.continue.count (#755).</summary>
  cContinueCount = 5;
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

/// <summary>AValues mit den Werten von AOwn.</summary>
procedure WriteInto(const AOwn: TAtlasWelcomeSettings; var AValues: TAtlasModuleValues);
var
  mOwn: TAtlasWelcomeSettings;
begin
  mOwn := AOwn;
  mOwn.Normalize;
  AValues.Write(
    procedure(AIo: TAtlasSettingsExchange)
    begin
      mOwn.Exchange(AIo);
    end);
end;

/// <summary>Werte aus AValues, in ihre Grenzen gebracht.</summary>
function ReadFrom(const AValues: TAtlasModuleValues): TAtlasWelcomeSettings;
begin
  Result := TAtlasWelcomeSettings.Defaults;
  Result.Exchange(AValues.Reader);
  Result.Normalize;
end;

{ TAtlasWelcomeSettings }

class function TAtlasWelcomeSettings.Defaults: TAtlasWelcomeSettings;
begin
  Result.WelcomePageIdePage := True;
  Result.WelcomePageLayout := 'off';
  Result.WelcomePageOpenOnStart := False;
  Result.WelcomePageOpenWhenNoProject := True;
  Result.WelcomePageHeader := True;
  Result.WelcomePageGreeting := True;
  Result.WelcomePageWhatsNew := TAtlasWhatsNew.cModeAfterUpdate;
  Result.WhatsNewSeen := '';
  Result.WelcomePageCustomLayout := True;
  Result.WelcomePageColumns := 2;
  Result.WelcomePageLayouts := '';
  Result.WelcomePageActiveLayout := TAtlasWelcomeLayout.cDefaultName;
  Result.WelcomePageSearchSymbols := True;
  Result.WelcomePageProjectStatus := True;
  Result.WelcomePageMaxProjects := TAtlasWelcomeProjects.cDefaultMax;
  Result.WelcomePageUnsaved := True;
  Result.WelcomePageUnsavedMinAgeHours := 0;
  Result.WelcomePageUnsavedWarnHours := cUnsavedWarnHours;
  Result.WelcomePageUnsavedAlertHours := cUnsavedAlertHours;
  Result.WelcomePageUnsavedHideWhenClean := False;
  Result.WelcomePageStatusTile := True;
  Result.WelcomePageStatusTileOnlyProblems := False;
  Result.WelcomePageHelp := True;
  Result.WelcomePageHelpReportFolder := '';
  Result.WelcomePageProjectSetup := True;
  Result.WelcomePageNewFromTemplate := True;
  Result.WelcomePageContinue := True;
  Result.WelcomePageContinueCount := cContinueCount;
  Result.WelcomePageContinueIncoming := True;
  Result.WelcomePageContinueFetch := False;
  Result.WelcomePageContinueIssues := True;
  Result.WelcomePageContinueIssuesCount := TAtlasWelcomeContinueIssues.cDefaultCount;
  Result.WelcomePageSaved := True;
  Result.WelcomePageTrendsSeries := TAtlasWelcomeTrends.cDefaultSeries;
  Result.WelcomePageQuickActionsItems := TAtlasWelcomeQuickActions.cDefaultItems;
  Result.WelcomePageQuickActionsConsole := TAtlasWelcomeQuickActions.cDefaultConsole;
  Result.WelcomePageWidgets := True;
  Result.WelcomePageWidgetsItems := '[]';
  Result.WelcomePageWidgetsHidden := '';
end;

class function TAtlasWelcomeSettings.From(const ASettings: TAtlasPluginSettings): TAtlasWelcomeSettings;
begin
  Result := ReadFrom(ASettings.ModuleValues);
end;

class function TAtlasWelcomeSettings.Current: TAtlasWelcomeSettings;
begin
  Result := From(TAtlasSettings.Current);
end;

class function TAtlasWelcomeSettings.PageEnabled: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage;
end;

class function TAtlasWelcomeSettings.Stored: TAtlasWelcomeSettings;
begin
  Result := From(TAtlasSettings.Stored);
end;

class function TAtlasWelcomeSettings.Rule: TAtlasNormalizeModuleValues;
begin
  Result :=
    procedure(var AValues: TAtlasModuleValues)
    begin
      WriteInto(ReadFrom(AValues), AValues);
    end;
end;

procedure TAtlasWelcomeSettings.StoreIn(var ASettings: TAtlasPluginSettings);
var
  mValues: TAtlasModuleValues;
begin
  mValues := ASettings.ModuleValues;
  WriteInto(Self, mValues);
  ASettings.ModuleValues := mValues;
end;

procedure TAtlasWelcomeSettings.Update;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  StoreIn(mSettings);
  TAtlasSettings.Update(mSettings);
end;

procedure TAtlasWelcomeSettings.Normalize;
begin
  if SameText(Trim(WelcomePageLayout), cLayoutAtlas) then
  begin
    WelcomePageLayout := cLayoutAtlas;
  end
  else
  begin
    WelcomePageLayout := cLayoutOff;
  end;
  WelcomePageWhatsNew := TAtlasWhatsNew.ModeName(TAtlasWhatsNew.ModeOf(WelcomePageWhatsNew));
  WhatsNewSeen := Trim(WhatsNewSeen);
  WelcomePageColumns := EnsureRange(WelcomePageColumns, TAtlasWelcomeLayout.cMinColumns,
    TAtlasWelcomeLayout.cMaxColumns);
  WelcomePageLayouts := Trim(WelcomePageLayouts);
  WelcomePageActiveLayout := TrimmedOr(WelcomePageActiveLayout, TAtlasWelcomeLayout.cDefaultName);
  WelcomePageMaxProjects := EnsureRange(WelcomePageMaxProjects, TAtlasWelcomeProjects.cMinMax,
    TAtlasWelcomeProjects.cMaxMax);
  WelcomePageUnsavedMinAgeHours := EnsureRange(WelcomePageUnsavedMinAgeHours, 0, TAtlasWelcomeUnsaved.cMaxHours);
  WelcomePageUnsavedWarnHours := EnsureRange(WelcomePageUnsavedWarnHours, 0, TAtlasWelcomeUnsaved.cMaxHours);
  // Rot nie vor gelb.
  WelcomePageUnsavedAlertHours := EnsureRange(WelcomePageUnsavedAlertHours, WelcomePageUnsavedWarnHours,
    TAtlasWelcomeUnsaved.cMaxHours);
  WelcomePageContinueCount := EnsureRange(WelcomePageContinueCount, TAtlasWelcomeContinue.cMinCount,
    TAtlasWelcomeContinue.cMaxCount);
  WelcomePageContinueIssuesCount := EnsureRange(WelcomePageContinueIssuesCount, TAtlasWelcomeContinueIssues.cMinCount,
    TAtlasWelcomeContinueIssues.cMaxCount);
  WelcomePageTrendsSeries := TAtlasWelcomeTrends.NormalizeSeries(WelcomePageTrendsSeries);
  WelcomePageQuickActionsItems := TAtlasWelcomeQuickActions.NormalizedItems(WelcomePageQuickActionsItems);
  WelcomePageQuickActionsConsole := TAtlasWelcomeQuickActions.NormalizedConsole(WelcomePageQuickActionsConsole);
  WelcomePageHelpReportFolder := Trim(WelcomePageHelpReportFolder);
  WelcomePageWidgetsItems := TrimmedOr(WelcomePageWidgetsItems, cNoWidgets);
  WelcomePageWidgetsHidden := Trim(WelcomePageWidgetsHidden);
end;

procedure TAtlasWelcomeSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('WelcomePageIdePage', WelcomePageIdePage);
  AIo.Text('WelcomePageLayout', WelcomePageLayout);
  AIo.Flag('WelcomePageOpenOnStart', WelcomePageOpenOnStart);
  AIo.Flag('WelcomePageOpenWhenNoProject', WelcomePageOpenWhenNoProject);
  AIo.Flag('WelcomePageHeader', WelcomePageHeader);
  AIo.Flag('WelcomePageGreeting', WelcomePageGreeting);
  AIo.Text('WelcomePageWhatsNew', WelcomePageWhatsNew);
  AIo.Text('WhatsNewSeen', WhatsNewSeen);
  AIo.Flag('WelcomePageCustomLayout', WelcomePageCustomLayout);
  AIo.Number('WelcomePageColumns', WelcomePageColumns);
  AIo.Text('WelcomePageLayouts', WelcomePageLayouts);
  AIo.Text('WelcomePageActiveLayout', WelcomePageActiveLayout);
  AIo.Flag('WelcomePageSearchSymbols', WelcomePageSearchSymbols);
  AIo.Flag('WelcomePageProjectStatus', WelcomePageProjectStatus);
  AIo.Number('WelcomePageMaxProjects', WelcomePageMaxProjects);
  AIo.Flag('WelcomePageUnsaved', WelcomePageUnsaved);
  AIo.Number('WelcomePageUnsavedMinAgeHours', WelcomePageUnsavedMinAgeHours);
  AIo.Number('WelcomePageUnsavedWarnHours', WelcomePageUnsavedWarnHours);
  AIo.Number('WelcomePageUnsavedAlertHours', WelcomePageUnsavedAlertHours);
  AIo.Flag('WelcomePageUnsavedHideWhenClean', WelcomePageUnsavedHideWhenClean);
  AIo.Flag('WelcomePageStatusTile', WelcomePageStatusTile);
  AIo.Flag('WelcomePageStatusTileOnlyProblems', WelcomePageStatusTileOnlyProblems);
  AIo.Flag('WelcomePageHelp', WelcomePageHelp);
  AIo.Text('WelcomePageHelpReportFolder', WelcomePageHelpReportFolder);
  AIo.Flag('WelcomePageProjectSetup', WelcomePageProjectSetup);
  AIo.Flag('WelcomePageNewFromTemplate', WelcomePageNewFromTemplate);
  AIo.Flag('WelcomePageContinue', WelcomePageContinue);
  AIo.Number('WelcomePageContinueCount', WelcomePageContinueCount);
  AIo.Flag('WelcomePageContinueIncoming', WelcomePageContinueIncoming);
  AIo.Flag('WelcomePageContinueFetch', WelcomePageContinueFetch);
  AIo.Flag('WelcomePageContinueIssues', WelcomePageContinueIssues);
  AIo.Number('WelcomePageContinueIssuesCount', WelcomePageContinueIssuesCount);
  AIo.Flag('WelcomePageSaved', WelcomePageSaved);
  AIo.Text('WelcomePageTrendsSeries', WelcomePageTrendsSeries);
  AIo.Text('WelcomePageQuickActionsItems', WelcomePageQuickActionsItems);
  AIo.Text('WelcomePageQuickActionsConsole', WelcomePageQuickActionsConsole);
  AIo.Flag('WelcomePageWidgets', WelcomePageWidgets);
  AIo.Text('WelcomePageWidgetsItems', WelcomePageWidgetsItems);
  AIo.Text('WelcomePageWidgetsHidden', WelcomePageWidgetsHidden);
end;

end.
