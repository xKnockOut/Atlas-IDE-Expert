/// <summary>Einstellungen des Plugins, Bereich Willkommensseite (welcomePage.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Willkommensseite (welcomePage.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.Values)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch. Hier steht nur, was auch Base oder ein
/// anderes Modul liest; was nur die Willkommensseite angeht, steht in Atlas.IDE.Welcome.Shell.Settings.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Welcome;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Grenzen für welcomePage.trends.points (#758); wie TAtlasProjectTrendLog.cMinPoints/cMaxPoints.</summary>
  cMinTrendPoints = 2;
  cMaxTrendPoints = 100;
  cDefaultTrendPoints = 30;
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
    /// <summary>Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“ (#764, welcomePage.quickActions):
    /// Knöpfe in der Zeile unter der Maus bzw. mit dem Fokus; aus = keine Knöpfe, keine Tasten.</summary>
    WelcomePageQuickActions: Boolean;
    /// <summary>Befehl „Zugang zum Build-Server hinterlegen …“ (#763, Atlas.CiLogin) in der Befehlspalette und im
    /// Kontextmenü des Bereichs; aus = der Befehl und sein Tipp verschwinden.</summary>
    CiLogin: Boolean;
    /// <summary>Bereich „Meine Issues“ (#765, welcomePage.issues): offene Issues aus dem Tracker der .atlas
    /// (Abschnitt tracker) mit „Beginnen“; aus = kein Bereich, keine Abfrage, kein Netzzugriff.</summary>
    WelcomePageIssues: Boolean;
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
  Result.WelcomePageQuickActions := True;
  Result.CiLogin := True;
  Result.WelcomePageIssues := False;
end;

procedure TAtlasPluginWelcomeSettings.Normalize;
begin
  WelcomePageTrendsPoints := EnsureRange(WelcomePageTrendsPoints, cMinTrendPoints, cMaxTrendPoints);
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
  AIo.Flag('WelcomePageQuickActions', WelcomePageQuickActions);
  AIo.Flag('CiLogin', CiLogin);
  AIo.Flag('WelcomePageIssues', WelcomePageIssues);
end;

end.
