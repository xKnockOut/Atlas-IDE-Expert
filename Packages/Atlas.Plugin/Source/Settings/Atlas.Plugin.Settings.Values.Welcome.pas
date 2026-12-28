/// <summary>Einstellungen des Plugins, Bereich Willkommensseite (welcomePage.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Willkommensseite (welcomePage.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch. Hier steht nur, was auch Base oder ein
/// anderes Modul liest; was nur die Willkommensseite angeht, steht in Atlas.IDE.Welcome.Page.Settings.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Welcome;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Grenzen für welcomePage.trends.points (#758); wie TAtlasProjectTrendLog.cMinPoints/MaxPoints.</summary>
  cMinTrendPoints = 2;
  cMaxTrendPoints = 100;
  cDefaultTrendPoints = 30;
  /// <summary>Grenzen für welcomePage.tests.maxFailures und welcomePage.tests.ci.intervalMinutes (#763); wie
  /// TAtlasTestResults (Test prüft Gleichheit).</summary>
  cMinTestFailures = 1;
  cMaxTestFailures = 50;
  cDefaultTestFailures = 5;
  cMinCiIntervalMinutes = 1;
  cMaxCiIntervalMinutes = 1440;
  /// <summary>Vorgabe für welcomePage.tests.ci.provider (#763).</summary>
  cDefaultCiProvider = TAtlasCiJob.cJenkins;
  /// <summary>Vorgabe für welcomePage.help.reportUrl (#766): Seite für neue Issues des Atlas-Repositorys.
  /// </summary>
  cDefaultHelpReportUrl = 'https://github.com/xKnockOut/Atlas-IDE-Expert/issues/new';

type
  /// <summary>Plugin-Einstellungen: Willkommensseite, soweit auch Base oder ein anderes Modul sie liest.</summary>
  TAtlasPluginWelcomeSettings = record
    /// <summary>Hauptschalter der Atlas-Willkommensseite (#753, welcomePage.enabled): Atlas-Bereiche auf der
    /// Willkommensseite der IDE und Fenster „Atlas-Start“.</summary>
    WelcomePage: Boolean;
    /// <summary>Nutzung je Befehl lokal zählen (#757, tips.usageTracking; %LOCALAPPDATA%\Atlas\usage.json); aus =
    /// Tipps der Reihe nach ohne Bezug zur Nutzung, auch für die Tastenkürzel-Tipps (#600).</summary>
    TipsUsageTracking: Boolean;
    /// <summary>Suchfeld im Kopf (#760, welcomePage.search).</summary>
    WelcomePageSearch: Boolean;
    /// <summary>Branch und Änderungen beim Anzeigen frisch abfragen (#592, welcomePage.refreshVcs); sonst gilt
    /// der gespeicherte Stand.</summary>
    WelcomePageRefreshVcs: Boolean;
    /// <summary>Karte „Atlas entdecken“ (#757, welcomePage.discover).</summary>
    WelcomePageDiscover: Boolean;
    /// <summary>Ziel für „Issue-Seite öffnen“ (#766, welcomePage.help.reportUrl); nur http:// und https://, sonst
    /// die Vorgabe.</summary>
    WelcomePageHelpReportUrl: string;
    /// <summary>Bereich „Projektverlauf“ (#758, welcomePage.trends): Messpunkte je Build mitschreiben und als
    /// Linien zeigen; aus = kein Bereich, nichts wird mitgeschrieben.</summary>
    WelcomePageTrends: Boolean;
    /// <summary>Gespeicherte Builds je Projekt (#758, welcomePage.trends.points, 2–100).</summary>
    WelcomePageTrendsPoints: Integer;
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
    /// <summary>Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“ (#764, welcomePage.quickActions):
    /// Knöpfe in der Zeile unter der Maus bzw. mit dem Fokus; aus = keine Knöpfe, keine Tasten.</summary>
    WelcomePageQuickActions: Boolean;
    /// <summary>Befehl „Zugang zum Build-Server hinterlegen …“ (#763, Atlas.CiLogin) in der Befehlspalette und im
    /// Kontextmenü des Bereichs; aus = der Befehl und sein Tipp verschwinden.</summary>
    CiLogin: Boolean;
    /// <summary>Bereich „Meine Issues“ (#765, welcomePage.issues): offene Issues aus dem Tracker der .atlas
    /// (Abschnitt tracker) mit „Beginnen“; aus = kein Bereich, keine Abfrage, kein Netzzugriff.</summary>
    WelcomePageIssues: Boolean;
    /// <summary>Bereich „Sprint“ (#1277, welcomePage.sprint): aktueller Sprint des Boards (#1272) mit Resttagen,
    /// eigenen Zahlen und Burndown; aus = kein Bereich, keine Abfrage.</summary>
    WelcomePageSprint: Boolean;
    /// <summary>Kachel „Versionen“ (welcomePage.versions): unveröffentlichte Versionen bzw. Meilensteine des Trackers
    /// mit Datum und Zahlen; aus = keine Kachel, keine Abfrage für sie.</summary>
    WelcomePageVersions: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginWelcomeSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils;

/// <summary>Bekannter CI-Anbieter in Kleinbuchstaben; sonst die Vorgabe.</summary>
function NormalizedCiProvider(const AText: string): string;
var
  mName: string;
begin
  for mName in TAtlasCiJob.cProviders do
  begin
    if SameText(Trim(AText), mName) then
    begin
      Exit(mName);
    end;
  end;
  Result := cDefaultCiProvider;
end;

/// <summary>http:// oder https:// mit etwas danach, ohne Leer- und Steuerzeichen (#766).</summary>
function IsWebAddress(const AValue: string): Boolean;
const
  cHttps = 'https://';
  cHttp = 'http://';
var
  mIndex: Integer;
begin
  Result := (StartsText(cHttps, AValue) and (Length(AValue) > Length(cHttps))) or
    (StartsText(cHttp, AValue) and (Length(AValue) > Length(cHttp)));
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(AValue) do
  begin
    if AValue[mIndex] <= ' ' then
    begin
      Exit(False);
    end;
  end;
end;

{ TAtlasPluginWelcomeSettings }

class function TAtlasPluginWelcomeSettings.Defaults: TAtlasPluginWelcomeSettings;
begin
  Result.WelcomePage := True;
  Result.TipsUsageTracking := True;
  Result.WelcomePageSearch := True;
  Result.WelcomePageRefreshVcs := True;
  Result.WelcomePageDiscover := True;
  Result.WelcomePageHelpReportUrl := cDefaultHelpReportUrl;
  Result.WelcomePageTrends := True;
  Result.WelcomePageTrendsPoints := cDefaultTrendPoints;
  Result.WelcomePageTests := True;
  Result.WelcomePageTestsMaxFailures := cDefaultTestFailures;
  Result.WelcomePageTestsCi := False;
  Result.WelcomePageTestsCiProvider := cDefaultCiProvider;
  Result.WelcomePageTestsCiIntervalMinutes := 10;
  Result.WelcomePageTestsCiNotify := True;
  Result.WelcomePageQuickActions := True;
  Result.CiLogin := True;
  Result.WelcomePageIssues := False;
  Result.WelcomePageSprint := True;
  Result.WelcomePageVersions := True;
end;

procedure TAtlasPluginWelcomeSettings.Normalize;
begin
  WelcomePageTrendsPoints := EnsureRange(WelcomePageTrendsPoints, cMinTrendPoints, cMaxTrendPoints);
  WelcomePageTestsMaxFailures := EnsureRange(WelcomePageTestsMaxFailures, cMinTestFailures, cMaxTestFailures);
  WelcomePageTestsCiIntervalMinutes := EnsureRange(WelcomePageTestsCiIntervalMinutes, cMinCiIntervalMinutes,
    cMaxCiIntervalMinutes);
  WelcomePageTestsCiProvider := NormalizedCiProvider(WelcomePageTestsCiProvider);
  // Nur Webadressen: „Issue-Seite öffnen“ übergibt das Ziel dem Browser (#766).
  WelcomePageHelpReportUrl := Trim(WelcomePageHelpReportUrl);
  if not IsWebAddress(WelcomePageHelpReportUrl) then
  begin
    WelcomePageHelpReportUrl := cDefaultHelpReportUrl;
  end;
end;

procedure TAtlasPluginWelcomeSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('WelcomePage', WelcomePage);
  AIo.Flag('TipsUsageTracking', TipsUsageTracking);
  AIo.Flag('WelcomePageSearch', WelcomePageSearch);
  AIo.Flag('WelcomePageRefreshVcs', WelcomePageRefreshVcs);
  AIo.Flag('WelcomePageDiscover', WelcomePageDiscover);
  AIo.Text('WelcomePageHelpReportUrl', WelcomePageHelpReportUrl);
  AIo.Flag('WelcomePageTrends', WelcomePageTrends);
  AIo.Number('WelcomePageTrendsPoints', WelcomePageTrendsPoints);
  AIo.Flag('WelcomePageTests', WelcomePageTests);
  AIo.Number('WelcomePageTestsMaxFailures', WelcomePageTestsMaxFailures);
  AIo.Flag('WelcomePageTestsCi', WelcomePageTestsCi);
  AIo.Text('WelcomePageTestsCiProvider', WelcomePageTestsCiProvider);
  AIo.Number('WelcomePageTestsCiIntervalMinutes', WelcomePageTestsCiIntervalMinutes);
  AIo.Flag('WelcomePageTestsCiNotify', WelcomePageTestsCiNotify);
  AIo.Flag('WelcomePageQuickActions', WelcomePageQuickActions);
  AIo.Flag('CiLogin', CiLogin);
  AIo.Flag('WelcomePageIssues', WelcomePageIssues);
  AIo.Flag('WelcomePageSprint', WelcomePageSprint);
  AIo.Flag('WelcomePageVersions', WelcomePageVersions);
end;

end.
