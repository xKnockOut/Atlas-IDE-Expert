/// <summary>Einstellungen des Hovers (hover.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Hover.</summary>
  TAtlasHoverValues = record
    /// <summary>Aktionszeile im Befund-Hover (#909): Schnellkorrektur, für diese Zeile unterdrücken, Regel einstellen.
    /// </summary>
    HoverProblemActions: Boolean;
    /// <summary>Compilermeldungen im Hover erklären (#54, hover.explainMessages): typische Ursache, Links
    /// „Erklären“ und „DocWiki“.</summary>
    HoverExplainMessages: Boolean;
    /// <summary>Link „Beispiel zeigen“ in der Aktionszeile des Befund-Hovers (#145, hover.ruleExamples): klappt
    /// Beschreibung und Beispiel falsch/richtig aus dem Regelkatalog auf.</summary>
    HoverRuleExamples: Boolean;
    /// <summary>Zeilen der published-Mitglieder im Hover ohne Scrollen (#1841, hover.membersMaxLines);
    /// 0 = bis zur Bildschirmhöhe.</summary>
    HoverMembersMaxLines: Integer;
    /// <summary>Parameter und Rückgabe im Hover immer offen, auch ohne XMLDoc (#1919, hover.signatureParams).
    /// </summary>
    HoverSignatureParams: Boolean;
  end;

  /// <summary>Zugang zu TAtlasHoverValues.</summary>
  TAtlasHoverSettings = class(TAtlasModuleSettings<TAtlasHoverValues>)
  public const
    /// <summary>Grenze für hover.membersMaxLines (#1841).</summary>
    cMaxHoverMembersLines = 100;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasHoverValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasHoverValues); override;
  end;

implementation

uses
  System.Math;

{ TAtlasHoverSettings }

class procedure TAtlasHoverSettings.Exchange(var AValues: TAtlasHoverValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('HoverProblemActions', AValues.HoverProblemActions);
  AIo.Flag('HoverExplainMessages', AValues.HoverExplainMessages);
  AIo.Flag('HoverRuleExamples', AValues.HoverRuleExamples);
  AIo.Number('HoverMembersMaxLines', AValues.HoverMembersMaxLines);
  AIo.Flag('HoverSignatureParams', AValues.HoverSignatureParams);
end;

class procedure TAtlasHoverSettings.Normalize(var AValues: TAtlasHoverValues);
begin
  AValues.HoverMembersMaxLines := EnsureRange(AValues.HoverMembersMaxLines, 0, cMaxHoverMembersLines);
end;

end.
