/// <summary>Einstellungen des Architekturfensters, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Architekturfenster.</summary>
  TAtlasArchitectureWindowValues = record
    /// <summary>Zustand: Das Fenster „Atlas-Architektur“ wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.architectureWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    ArchitectureWindowPlaced: Boolean;
  end;

  /// <summary>Zugang zu TAtlasArchitectureWindowValues.</summary>
  TAtlasArchitectureWindowSettings = class(TAtlasModuleSettings<TAtlasArchitectureWindowValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasArchitectureWindowValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasArchitectureWindowSettings }

class procedure TAtlasArchitectureWindowSettings.Exchange(
  var AValues: TAtlasArchitectureWindowValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ArchitectureWindowPlaced', AValues.ArchitectureWindowPlaced);
end;

end.
