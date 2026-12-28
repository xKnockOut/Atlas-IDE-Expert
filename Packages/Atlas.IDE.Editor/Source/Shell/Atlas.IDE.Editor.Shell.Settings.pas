/// <summary>Einstellungen der Faltung von Blöcken, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Faltung von Blöcken.</summary>
  TAtlasEditorShellValues = record
    /// <summary>Große Anweisungsblöcke einklappen (#2795, editor.blockFolds): Befehle „Block einklappen“, „Große
    /// Blöcke einklappen“ und „Blöcke aufklappen“.</summary>
    BlockFolds: Boolean;
    /// <summary>Mindestlänge eines Blocks in Zeilen (#2795, editor.blockFolds.minLines).</summary>
    BlockFoldsMinLines: Integer;
  end;

  /// <summary>Zugang zu TAtlasEditorShellValues.</summary>
  TAtlasEditorShellSettings = class(TAtlasModuleSettings<TAtlasEditorShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasEditorShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasEditorShellValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Grenzen der Mindestlänge für „Große Blöcke einklappen“ (#2795).</summary>
  cMinBlockFoldLines = 3;
  cMaxBlockFoldLines = 1000;

{ TAtlasEditorShellSettings }

class procedure TAtlasEditorShellSettings.Exchange(
  var AValues: TAtlasEditorShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BlockFolds', AValues.BlockFolds);
  AIo.Number('BlockFoldsMinLines', AValues.BlockFoldsMinLines);
end;

class procedure TAtlasEditorShellSettings.Normalize(var AValues: TAtlasEditorShellValues);
begin
  AValues.BlockFoldsMinLines := EnsureRange(AValues.BlockFoldsMinLines, cMinBlockFoldLines, cMaxBlockFoldLines);
end;

end.
