/// <summary>Einstellungen von angehefteten Zeilen und Blocklinien, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Structure.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Editor.Structure.Contract;

type
  /// <summary>Einstellungen: Angeheftete Zeilen und Blocklinien.</summary>
  TAtlasStructureValues = record
    /// <summary>Mitlaufender Kopf (#506, editor.stickyScroll, experimentell).</summary>
    StickyScroll: Boolean;
    /// <summary>Höchstzahl seiner Zeilen, cMinStickyLines bis cMaxStickyLines (#506,
    /// editor.stickyScrollMaxLines).</summary>
    StickyScrollMaxLines: Integer;
    /// <summary>Mindestlänge solcher Blöcke in Zeilen, cMinStickyBlockLines bis
    /// cMaxStickyBlockLines (#1230, editor.stickyScrollBlockMinLines).</summary>
    StickyScrollBlockMinLines: Integer;
    /// <summary>Breite der Blocklinien in Pixeln bei 100 % (1–3, #653).</summary>
    PairGuideWidth: Integer;
    /// <summary>Deckkraft der Blocklinien in Prozent; der Rest ist Hintergrund.</summary>
    PairGuideOpacity: Integer;
  end;

  /// <summary>Zugang zu TAtlasStructureValues.</summary>
  TAtlasStructureSettings = class(TAtlasModuleSettings<TAtlasStructureValues>)
  public const
    /// <summary>Grenzen für editor.stickyScrollMaxLines (#506).</summary>
    cMinStickyLines = 1;
    cMaxStickyLines = TAtlasStickyLimits.cMaxLines;
    /// <summary>Mindestwert für editor.stickyScrollBlockMinLines (#1230).</summary>
    cMinStickyBlockLines = 5;
    /// <summary>Höchstwert für highlight.pairGuideWidth.</summary>
    cMaxPairGuideWidth = 3;
    /// <summary>Mindestwert für highlight.pairGuideOpacity.</summary>
    cMinPairGuideOpacity = 10;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasStructureValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasStructureValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Höchstwert für editor.stickyScrollBlockMinLines.</summary>
  cMaxStickyBlockLines = 1000;
  /// <summary>Mindestwert für highlight.pairGuideWidth.</summary>
  cMinPairGuideWidth = 1;
  /// <summary>Höchstwert für highlight.pairGuideOpacity.</summary>
  cMaxPairGuideOpacity = 100;

{ TAtlasStructureSettings }

class procedure TAtlasStructureSettings.Exchange(var AValues: TAtlasStructureValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('StickyScroll', AValues.StickyScroll);
  AIo.Number('StickyScrollMaxLines', AValues.StickyScrollMaxLines);
  AIo.Number('StickyScrollBlockMinLines', AValues.StickyScrollBlockMinLines);
  AIo.Number('PairGuideWidth', AValues.PairGuideWidth);
  AIo.Number('PairGuideOpacity', AValues.PairGuideOpacity);
end;

class procedure TAtlasStructureSettings.Normalize(var AValues: TAtlasStructureValues);
begin
  AValues.StickyScrollMaxLines := EnsureRange(AValues.StickyScrollMaxLines, cMinStickyLines, cMaxStickyLines);
  AValues.StickyScrollBlockMinLines := EnsureRange(AValues.StickyScrollBlockMinLines, cMinStickyBlockLines,
    cMaxStickyBlockLines);
  AValues.PairGuideWidth := EnsureRange(AValues.PairGuideWidth, cMinPairGuideWidth, cMaxPairGuideWidth);
  AValues.PairGuideOpacity := EnsureRange(AValues.PairGuideOpacity, cMinPairGuideOpacity, cMaxPairGuideOpacity);
end;

end.
