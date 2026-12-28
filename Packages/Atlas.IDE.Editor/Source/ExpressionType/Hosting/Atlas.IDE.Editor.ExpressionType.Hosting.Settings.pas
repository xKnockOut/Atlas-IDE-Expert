/// <summary>Einstellungen der Anzeige des Ausdruckstyps, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.ExpressionType.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Anzeige des Ausdruckstyps.</summary>
  TAtlasExpressionTypeValues = record
    /// <summary>Implizite Umwandlungen im Tooltip nennen (#689).</summary>
    ExpressionTypeConversions: Boolean;
    /// <summary>Wert konstanter Ausdrücke im Tooltip zeigen (#689).</summary>
    ExpressionTypeConstValue: Boolean;
    /// <summary>Ganzzahlige Werte zusätzlich hexadezimal und binär (#2561, hints.expressionType.radix).</summary>
    ExpressionTypeRadix: Boolean;
  end;

  /// <summary>Zugang zu TAtlasExpressionTypeValues.</summary>
  TAtlasExpressionTypeSettings = class(TAtlasModuleSettings<TAtlasExpressionTypeValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasExpressionTypeValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasExpressionTypeSettings }

class procedure TAtlasExpressionTypeSettings.Exchange(
  var AValues: TAtlasExpressionTypeValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ExpressionTypeConversions', AValues.ExpressionTypeConversions);
  AIo.Flag('ExpressionTypeConstValue', AValues.ExpressionTypeConstValue);
  AIo.Flag('ExpressionTypeRadix', AValues.ExpressionTypeRadix);
end;

end.
