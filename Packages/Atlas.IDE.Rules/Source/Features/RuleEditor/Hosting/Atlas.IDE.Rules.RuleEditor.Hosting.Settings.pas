/// <summary>Einstellungen des Regeleditors, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Rules.RuleEditor.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Regeleditor.</summary>
  TAtlasRuleEditorValues = record
    /// <summary>„Folgen prüfen …“ im Regel-Editor (#2602, rules.preview): Probelauf einer Regel vor dem Einschalten.
    /// </summary>
    RulesPreview: Boolean;
  end;

  /// <summary>Zugang zu TAtlasRuleEditorValues.</summary>
  TAtlasRuleEditorSettings = class(TAtlasModuleSettings<TAtlasRuleEditorValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasRuleEditorValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasRuleEditorSettings }

class procedure TAtlasRuleEditorSettings.Exchange(
  var AValues: TAtlasRuleEditorValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('RulesPreview', AValues.RulesPreview);
end;

end.
