/// <summary>Einstellungen der Parameterhilfe, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Signature.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Parameterhilfe.</summary>
  TAtlasSignatureHelpValues = record
    /// <summary>Parameter-Hint bei "(" und "," (#436).</summary>
    ParameterHints: Boolean;
    /// <summary>Platzhalter von Format im Parameter-Hint zuordnen und im Editor einfärben (#451).</summary>
    FormatPlaceholders: Boolean;
    /// <summary>Erlaubte Werte des aktiven Parameters im Parameter-Hint (#2584, completion.parameterValues).
    /// </summary>
    ParameterValues: Boolean;
  end;

  /// <summary>Zugang zu TAtlasSignatureHelpValues.</summary>
  TAtlasSignatureSettings = class(TAtlasModuleSettings<TAtlasSignatureHelpValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasSignatureHelpValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasSignatureSettings }

class procedure TAtlasSignatureSettings.Exchange(var AValues: TAtlasSignatureHelpValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ParameterHints', AValues.ParameterHints);
  AIo.Flag('FormatPlaceholders', AValues.FormatPlaceholders);
  AIo.Flag('ParameterValues', AValues.ParameterValues);
end;

end.
