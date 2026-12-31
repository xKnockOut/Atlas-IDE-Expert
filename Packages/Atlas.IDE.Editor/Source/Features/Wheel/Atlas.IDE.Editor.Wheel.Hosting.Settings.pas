/// <summary>Einstellungen des Mausrads, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Wheel.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Mausrad.</summary>
  TAtlasWheelValues = record
    /// <summary>Umschalt+Mausrad scrollt waagerecht (#3412, editor.shiftWheelHScroll).</summary>
    ShiftWheelHScroll: Boolean;
    /// <summary>Mausrad bei gedrückter linker Maustaste lässt die Markierung mitwachsen (#3412,
    /// editor.selectWhileWheel).</summary>
    SelectWhileWheel: Boolean;
  end;

  /// <summary>Zugang zu TAtlasWheelValues.</summary>
  TAtlasWheelSettings = class(TAtlasModuleSettings<TAtlasWheelValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasWheelValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasWheelSettings }

class procedure TAtlasWheelSettings.Exchange(var AValues: TAtlasWheelValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ShiftWheelHScroll', AValues.ShiftWheelHScroll);
  AIo.Flag('SelectWhileWheel', AValues.SelectWhileWheel);
end;

end.
