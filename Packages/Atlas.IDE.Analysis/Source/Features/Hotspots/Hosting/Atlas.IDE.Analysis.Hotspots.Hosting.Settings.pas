/// <summary>Einstellungen des Fensters „Hotspots“, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Fenster „Hotspots“.</summary>
  TAtlasHotspotsWindowValues = record
    /// <summary>Zustand: Das Fenster „Atlas-Hotspots“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.hotspotsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    HotspotsWindowPlaced: Boolean;
  end;

  /// <summary>Zugang zu TAtlasHotspotsWindowValues.</summary>
  TAtlasHotspotsWindowSettings = class(TAtlasModuleSettings<TAtlasHotspotsWindowValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasHotspotsWindowValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasHotspotsWindowSettings }

class procedure TAtlasHotspotsWindowSettings.Exchange(
  var AValues: TAtlasHotspotsWindowValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('HotspotsWindowPlaced', AValues.HotspotsWindowPlaced);
end;

end.
