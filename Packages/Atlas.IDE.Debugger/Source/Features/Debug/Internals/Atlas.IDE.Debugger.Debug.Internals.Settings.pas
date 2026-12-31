/// <summary>Einstellungen der Visualisierer, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Visualisierer.</summary>
  TAtlasVisualizerCoreValues = record
    /// <summary>Namensfelder für Objekte in Listen (debug.visualizers.nameFields).</summary>
    DebugVisualizerNameFields: string;
    /// <summary>Größtes gelesenes Bild in Pixeln (debug.visualizers.maxImagePixels).</summary>
    DebugVisualizerMaxImagePixels: Integer;
    /// <summary>fields, properties oder calls (debug.visualizers.evaluation).</summary>
    DebugVisualizerEvaluation: string;
  end;

  /// <summary>Zugang zu TAtlasVisualizerCoreValues.</summary>
  TAtlasVisualizerCoreSettings = class(TAtlasModuleSettings<TAtlasVisualizerCoreValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasVisualizerCoreValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasVisualizerCoreValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Settings.VisualizerKinds;

{ TAtlasVisualizerCoreSettings }

class procedure TAtlasVisualizerCoreSettings.Exchange(
  var AValues: TAtlasVisualizerCoreValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('DebugVisualizerNameFields', AValues.DebugVisualizerNameFields);
  AIo.Number('DebugVisualizerMaxImagePixels', AValues.DebugVisualizerMaxImagePixels);
  AIo.Text('DebugVisualizerEvaluation', AValues.DebugVisualizerEvaluation);
end;

class procedure TAtlasVisualizerCoreSettings.Normalize(var AValues: TAtlasVisualizerCoreValues);
begin
  AValues.DebugVisualizerNameFields := TAtlasVisualizerSettings.NormalizeNameFields(AValues.DebugVisualizerNameFields);
  AValues.DebugVisualizerMaxImagePixels := EnsureRange(AValues.DebugVisualizerMaxImagePixels,
    TAtlasVisualizerSettings.cMinMaxImagePixels, TAtlasVisualizerSettings.cMaxMaxImagePixels);
  AValues.DebugVisualizerEvaluation := Choice(AValues.DebugVisualizerEvaluation,
    TAtlasVisualizerSettings.cEvaluationNames);
end;

end.
