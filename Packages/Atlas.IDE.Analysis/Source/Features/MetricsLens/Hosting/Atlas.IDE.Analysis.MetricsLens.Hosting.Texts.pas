/// <summary>Texte der Einstellungen zur Code Lens mit Code-Metriken auf Deutsch und Englisch.</summary>
unit Atlas.IDE.Analysis.MetricsLens.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Einstellungen.</summary>
  TAtlasMetricsLensSettingTextId = (
    SettingsCodeLensMetrics);

  /// <summary>Zugang zu den Texten.</summary>
  TAtlasMetricsLensSettingTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasMetricsLensSettingTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMetricsLensSettingTextId] of string = (
    ('Code Lens mit Code-Metriken hinter dem Methodenkopf'),
    ('Code lens with code metrics after the method header'));

{ TAtlasMetricsLensSettingTexts }

class function TAtlasMetricsLensSettingTexts.Text(AId: TAtlasMetricsLensSettingTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
