/// <summary>Einstellungen der Faltung von Blöcken, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Faltung von Blöcken.</summary>
  TAtlasBlockFoldsValues = record
    /// <summary>Große Anweisungsblöcke einklappen (#2795, editor.blockFolds): Befehle „Block einklappen“, „Große
    /// Blöcke einklappen“ und „Blöcke aufklappen“.</summary>
    BlockFolds: Boolean;
    /// <summary>Mindestlänge eines Blocks in Zeilen (#2795, editor.blockFolds.minLines).</summary>
    BlockFoldsMinLines: Integer;
  end;

  /// <summary>Zugang zu TAtlasBlockFoldsValues.</summary>
  TAtlasBlockFoldsSettings = class(TAtlasModuleSettings<TAtlasBlockFoldsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBlockFoldsValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasBlockFoldsValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Grenzen der Mindestlänge für „Große Blöcke einklappen“ (#2795).</summary>
  cMinBlockFoldLines = 3;
  cMaxBlockFoldLines = 1000;

{ TAtlasBlockFoldsSettings }

class procedure TAtlasBlockFoldsSettings.Exchange(
  var AValues: TAtlasBlockFoldsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BlockFolds', AValues.BlockFolds);
  AIo.Number('BlockFoldsMinLines', AValues.BlockFoldsMinLines);
end;

class procedure TAtlasBlockFoldsSettings.Normalize(var AValues: TAtlasBlockFoldsValues);
begin
  AValues.BlockFoldsMinLines := EnsureRange(AValues.BlockFoldsMinLines, cMinBlockFoldLines, cMaxBlockFoldLines);
end;

end.
