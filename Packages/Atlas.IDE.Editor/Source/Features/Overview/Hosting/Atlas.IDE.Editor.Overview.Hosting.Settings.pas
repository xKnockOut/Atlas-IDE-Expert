/// <summary>Einstellungen von Übersichtsleiste und Minimap, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Übersichtsleiste und Minimap.</summary>
  TAtlasOverviewValues = record
    /// <summary>Minimap neben der Scrollleiste (#873, editor.minimap, experimentell).</summary>
    Minimap: Boolean;
    /// <summary>Darstellung: blocks oder characters (#873, editor.minimap.render).</summary>
    MinimapRender: string;
    /// <summary>Breite in Pixeln bei 96 DPI, cMinMinimapWidth bis cMaxMinimapWidth (#873).</summary>
    MinimapWidth: Integer;
    /// <summary>Maßstab 1 bis 3, Pixel je Zeile = 2 × Maßstab (#873).</summary>
    MinimapScale: Integer;
    /// <summary>Höchste gezeigte Spalte (#873).</summary>
    MinimapMaxColumn: Integer;
    /// <summary>Seite: right oder left (#873).</summary>
    MinimapSide: string;
    /// <summary>Schieber: always oder mouseover (#873).</summary>
    MinimapShowSlider: string;
    /// <summary>Überschriften für Klassen und Methoden (#873).</summary>
    MinimapSectionHeaders: Boolean;
    /// <summary>Aktuelle Methode hinterlegen (#873).</summary>
    MinimapHighlightMethod: Boolean;
    /// <summary>Marken zeigen: Fehler, Suchtreffer, Git-Änderungen (#873).</summary>
    MinimapMarkers: Boolean;
    /// <summary>Klick springt an die Stelle; sonst scrollt er nur (#873).</summary>
    MinimapClickJumps: Boolean;
    /// <summary>Hinweis „IDE-Minimap ist auch sichtbar“ schon gezeigt (#873, interner Zustand).</summary>
    MinimapNoticeShown: Boolean;
    /// <summary>Übersichtsleiste an der Scrollleiste (#519, editor.overviewRuler).</summary>
    OverviewRuler: Boolean;
    /// <summary>Arten der Übersichtsleiste, kommagetrennt (#519, editor.overviewRulerKinds); siehe
    /// TAtlasOverviewKindNames.</summary>
    OverviewRulerKinds: string;
  end;

  /// <summary>Zugang zu TAtlasOverviewValues.</summary>
  TAtlasOverviewSettings = class(TAtlasModuleSettings<TAtlasOverviewValues>)
  public const
    /// <summary>Grenzen für editor.minimap.width, .scale und .maxColumn (#873).</summary>
    cMinMinimapWidth = 40;
    cMaxMinimapWidth = 400;
    /// <summary>Mindestwert für editor.minimap.scale.</summary>
    cMinMinimapScale = 1;
    cMaxMinimapScale = 3;
    /// <summary>Mindestwert für editor.minimap.maxColumn.</summary>
    cMinMinimapColumn = 20;
    cMaxMinimapColumn = 500;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasOverviewValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasOverviewValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Settings.OverviewKinds;

{ TAtlasOverviewSettings }

class procedure TAtlasOverviewSettings.Exchange(var AValues: TAtlasOverviewValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('Minimap', AValues.Minimap);
  AIo.Text('MinimapRender', AValues.MinimapRender);
  AIo.Number('MinimapWidth', AValues.MinimapWidth);
  AIo.Number('MinimapScale', AValues.MinimapScale);
  AIo.Number('MinimapMaxColumn', AValues.MinimapMaxColumn);
  AIo.Text('MinimapSide', AValues.MinimapSide);
  AIo.Text('MinimapShowSlider', AValues.MinimapShowSlider);
  AIo.Flag('MinimapSectionHeaders', AValues.MinimapSectionHeaders);
  AIo.Flag('MinimapHighlightMethod', AValues.MinimapHighlightMethod);
  AIo.Flag('MinimapMarkers', AValues.MinimapMarkers);
  AIo.Flag('MinimapClickJumps', AValues.MinimapClickJumps);
  AIo.Flag('MinimapNoticeShown', AValues.MinimapNoticeShown);
  AIo.Flag('OverviewRuler', AValues.OverviewRuler);
  AIo.Text('OverviewRulerKinds', AValues.OverviewRulerKinds);
end;

class procedure TAtlasOverviewSettings.Normalize(var AValues: TAtlasOverviewValues);
begin
  AValues.MinimapRender := Choice(AValues.MinimapRender, ['characters', 'blocks']);
  AValues.MinimapWidth := EnsureRange(AValues.MinimapWidth, cMinMinimapWidth, cMaxMinimapWidth);
  AValues.MinimapScale := EnsureRange(AValues.MinimapScale, cMinMinimapScale, cMaxMinimapScale);
  AValues.MinimapMaxColumn := EnsureRange(AValues.MinimapMaxColumn, cMinMinimapColumn, cMaxMinimapColumn);
  AValues.MinimapSide := Choice(AValues.MinimapSide, ['right', 'left']);
  AValues.MinimapShowSlider := Choice(AValues.MinimapShowSlider, ['always', 'mouseover']);
  AValues.OverviewRulerKinds := TAtlasOverviewKindNames.Normalize(AValues.OverviewRulerKinds);
end;

end.
