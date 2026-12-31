/// <summary>Einstellungen der Anzeige der Testunit über einer Unit, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Anzeige der Testunit.</summary>
  TAtlasTestUnitLensValues = record
    /// <summary>Code Lens „Testunit“ bzw. „Unit“ hinter der Zeile unit … (#189, codeLens.testUnit);
    /// der Befehl bleibt auch ohne sie verfügbar.</summary>
    CodeLensTestUnit: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTestUnitLensValues.</summary>
  TAtlasTestUnitLensSettings = class(TAtlasModuleSettings<TAtlasTestUnitLensValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTestUnitLensValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasTestUnitLensSettings }

class procedure TAtlasTestUnitLensSettings.Exchange(
  var AValues: TAtlasTestUnitLensValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('CodeLensTestUnit', AValues.CodeLensTestUnit);
end;

end.
