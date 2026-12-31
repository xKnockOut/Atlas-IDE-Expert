/// <summary>Einstellungen des Vergleichs nach Deklarationen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Vergleich nach Deklarationen.</summary>
  TAtlasUnitCompareValues = record
    /// <summary>Fenster „Atlas-Vergleich“ (#2055, vcs.structuredDiff): zwei Stände einer Unit nach Klassen und Methoden
    /// vergleichen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    VcsStructuredDiff: Boolean;
    /// <summary>„Verschobene ausblenden“ im Fenster „Atlas-Vergleich“ ab Werk an (#2055,
    /// vcs.structuredDiff.hideMoved). Persönlich (Registry).</summary>
    VcsStructuredDiffHideMoved: Boolean;
  end;

  /// <summary>Zugang zu TAtlasUnitCompareValues.</summary>
  TAtlasUnitCompareSettings = class(TAtlasModuleSettings<TAtlasUnitCompareValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasUnitCompareValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasUnitCompareSettings }

class procedure TAtlasUnitCompareSettings.Exchange(
  var AValues: TAtlasUnitCompareValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsStructuredDiff', AValues.VcsStructuredDiff);
  AIo.Flag('VcsStructuredDiffHideMoved', AValues.VcsStructuredDiffHideMoved);
end;

end.
