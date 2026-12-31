/// <summary>Einstellungen der Faltung von Regionen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Faltung von Regionen.</summary>
  TAtlasFoldsValues = record
    /// <summary>Regionen beim Öffnen (#1814, editor.regionFolds): keep, collapse, expand oder off; off schaltet auch
    /// die Befehle „Alle Regionen zu-/aufklappen“ ab.</summary>
    RegionFolds: string;
  end;

  /// <summary>Zugang zu TAtlasFoldsValues.</summary>
  TAtlasFoldsSettings = class(TAtlasModuleSettings<TAtlasFoldsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasFoldsValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasFoldsValues); override;
  end;

implementation

{ TAtlasFoldsSettings }

class procedure TAtlasFoldsSettings.Exchange(var AValues: TAtlasFoldsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('RegionFolds', AValues.RegionFolds);
end;

class procedure TAtlasFoldsSettings.Normalize(var AValues: TAtlasFoldsValues);
begin
  AValues.RegionFolds := Choice(AValues.RegionFolds, cAtlasRegionFoldModes);
end;

end.
