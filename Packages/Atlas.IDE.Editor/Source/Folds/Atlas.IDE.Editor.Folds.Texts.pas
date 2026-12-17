/// <summary>Texte zu „Regionen beim Öffnen“ und „Große Blöcke einklappen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte zu „Regionen beim Öffnen“ (#1814, editor.regionFolds): Befehle zum Zu- und Aufklappen aller Regionen,
/// deutsch und englisch. Dazu „Große Blöcke einklappen“ (#2795, editor.blockFolds): Befehle und Meldungen. Die Texte
/// der Optionsseite stehen in Atlas.IDE.Editor.Shell.Texts (Abschnitt des Moduls). Eigene Tabelle, weil
/// Atlas.Plugin.Localization.Strings über der Grenze der Unitlänge liegt.</remarks>
unit Atlas.IDE.Editor.Folds.Texts;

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
  cTexts: array[TAtlasLanguage, TAtlasRegionFoldsText] of string = (
    ('Alle Regionen zuklappen', 'Alle Regionen aufklappen', 'Block einklappen', 'Große Blöcke einklappen',
      'Blöcke aufklappen', 'Kein Block ab %d Zeilen an der Schreibmarke.', 'Keine Blöcke ab %d Zeilen in dieser Datei.',
      'Keine eingeklappten Blöcke in dieser Datei.'),
    ('Collapse all regions', 'Expand all regions', 'Collapse block', 'Collapse large blocks', 'Expand blocks',
      'No block of %d lines or more at the cursor.', 'No blocks of %d lines or more in this file.',
      'No collapsed blocks in this file.'));

{ TAtlasRegionFoldsTexts }

class function TAtlasRegionFoldsTexts.Text(AId: TAtlasRegionFoldsText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Folds.Texts', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
