/// <summary>Einstellungen der Unit-Beziehungen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Unit-Beziehungen.</summary>
  TAtlasUnitRelationsValues = record
    /// <summary>Kosten einer Änderung im interface-Teil in der Statusleiste (#554, build.showInterfaceCost):
    /// „interface-Änderung: N Units werden neu kompiliert“, solange die Einfügemarke im interface steht. Aus = kein
    /// Feld.</summary>
    ShowInterfaceCost: Boolean;
    /// <summary>Zustand: Das Fenster „Unit-Beziehungen“ (#593) wurde einmal rechts neben die Projektverwaltung
    /// gelegt (ui.unitRelationsWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    UnitRelationsWindowPlaced: Boolean;
  end;

  /// <summary>Zugang zu TAtlasUnitRelationsValues.</summary>
  TAtlasUnitRelationsSettings = class(TAtlasModuleSettings<TAtlasUnitRelationsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasUnitRelationsValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasUnitRelationsSettings }

class procedure TAtlasUnitRelationsSettings.Exchange(
  var AValues: TAtlasUnitRelationsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ShowInterfaceCost', AValues.ShowInterfaceCost);
  AIo.Flag('UnitRelationsWindowPlaced', AValues.UnitRelationsWindowPlaced);
end;

end.
