/// <summary>Texte der Seite „Auslieferung“ in der Sprache der Oberfläche: Kopfzeile und eine Zeile je Punkt.</summary>
/// <remarks>
/// Texte der Seite „Auslieferung“ (#2661) in der Sprache der Oberfläche, ohne Open Tools API: Kopfzeile und eine Zeile
/// je Punkt mit Ampel, Zahl der Befunde und Kurztext. Die Ausgabe ins Meldungsfenster liegt in der Shell.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage;

type
  TAtlasDeliveryPageTexts = class
  public
    /// <summary>Kopfzeile: „Auslieferung: Kasse.dproj (Release, Win64): Verstoß“.</summary>
    class function Headline(const AProjectFile, AConfiguration, APlatform: string;
      ALight: TAtlasDeliveryLight): string; static;
    /// <summary>Zeile eines Punkts: „  [Verstoß] Ressourcen (1): App.rc: ICON A“.</summary>
    class function RowText(const ARow: TAtlasDeliveryRow): string; static;
    /// <summary>Name des Punkts in der Sprache der Oberfläche.</summary>
    class function PointName(APoint: TAtlasDeliveryPoint): string; static;
    /// <summary>Wort zur Ampel: aus, unbekannt, in Ordnung, Hinweis, Verstoß.</summary>
    class function LightName(ALight: TAtlasDeliveryLight): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Uris,
  Atlas.Plugin.Localization.Strings;

const
  cHeadline: array[TAtlasLanguage] of string = (
    'Auslieferung: %s (%s, %s): %s',
    'Delivery: %s (%s, %s): %s');
  cPoints: array[TAtlasLanguage, TAtlasDeliveryPoint] of string = (
    ('Release-Optionen', 'Version', 'Manifest (DPI)', 'Symbol', 'Ressourcen', 'Bereitstellung'),
    ('Release options', 'Version', 'Manifest (DPI)', 'Icon', 'Resources', 'Deployment'));
  cLights: array[TAtlasLanguage, TAtlasDeliveryLight] of string = (
    ('aus', 'unbekannt', 'in Ordnung', 'Hinweis', 'Verstoß'),
    ('off', 'unknown', 'ok', 'hint', 'violation'));

class function TAtlasDeliveryPageTexts.Headline(const AProjectFile, AConfiguration, APlatform: string;
  ALight: TAtlasDeliveryLight): string;
begin
  Result := Format(cHeadline[TAtlasStrings.Language], [TTextUris.FileNameOf(AProjectFile), AConfiguration, APlatform,
    LightName(ALight)]);
end;

class function TAtlasDeliveryPageTexts.PointName(APoint: TAtlasDeliveryPoint): string;
begin
  Result := cPoints[TAtlasStrings.Language, APoint];
end;

class function TAtlasDeliveryPageTexts.LightName(ALight: TAtlasDeliveryLight): string;
begin
  Result := cLights[TAtlasStrings.Language, ALight];
end;

class function TAtlasDeliveryPageTexts.RowText(const ARow: TAtlasDeliveryRow): string;
begin
  Result := '  [' + LightName(ARow.Light) + '] ' + PointName(ARow.Point);
  if ARow.Count > 0 then
  begin
    Result := Result + ' (' + IntToStr(ARow.Count) + ')';
  end;
  if ARow.Detail <> '' then
  begin
    Result := Result + ': ' + ARow.Detail;
  end;
end;

end.
