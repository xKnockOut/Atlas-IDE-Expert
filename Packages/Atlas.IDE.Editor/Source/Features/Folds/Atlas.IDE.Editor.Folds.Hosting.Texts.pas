/// <summary>Texte zu „Regionen beim Öffnen“ und „Große Blöcke einklappen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte zu „Regionen beim Öffnen“ (#1814, editor.regionFolds): Befehle zum Zu- und Aufklappen aller Regionen,
/// deutsch und englisch. Dazu „Große Blöcke einklappen“ (#2795, editor.blockFolds): Befehle und Meldungen. Die Texte
/// der Optionsseite stehen in Atlas.IDE.Editor.Shell.Texts (Abschnitt des Moduls). Eigene Tabelle, weil
/// Atlas.Plugin.Localization.Strings über der Grenze der Unitlänge liegt.</remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Texts;

interface

uses
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TAtlasRegionFoldsText = (CollapseCommand, ExpandCommand, FoldBlockCommand, FoldLargeBlocksCommand,
    UnfoldBlocksCommand, NoBlockAtCursor, NoLargeBlocks, NoFoldedBlocks);
{$SCOPEDENUMS OFF}

  TAtlasRegionFoldsTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRegionFoldsText): string; static;
  end;

implementation

const
  cTexts: array[TAtlasRegionFoldsText] of TAtlasUiText = (
    (De: 'Alle Regionen zuklappen'; En: 'Collapse all regions'),
    (De: 'Alle Regionen aufklappen'; En: 'Expand all regions'),
    (De: 'Block einklappen'; En: 'Collapse block'),
    (De: 'Große Blöcke einklappen'; En: 'Collapse large blocks'),
    (De: 'Blöcke aufklappen'; En: 'Expand blocks'),
    (De: 'Kein Block ab %d Zeilen an der Schreibmarke.'; En: 'No block of %d lines or more at the cursor.'),
    (De: 'Keine Blöcke ab %d Zeilen in dieser Datei.'; En: 'No blocks of %d lines or more in this file.'),
    (De: 'Keine eingeklappten Blöcke in dieser Datei.'; En: 'No collapsed blocks in this file.'));

{ TAtlasRegionFoldsTexts }

class function TAtlasRegionFoldsTexts.Text(AId: TAtlasRegionFoldsText): string;
begin
  Result := cTexts[AId].Text;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Folds.Hosting.Texts', cTexts);

end.
