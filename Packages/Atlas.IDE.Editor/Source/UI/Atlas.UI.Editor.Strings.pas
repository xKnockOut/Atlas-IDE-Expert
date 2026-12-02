unit Atlas.UI.Editor.Strings;

// Oberflächentexte der Editor-Funktionen (Modul Atlas.IDE.Editor) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte der Editor-Dienste, die in Base bleiben, stehen in
// Atlas.UI.EditorServices.Strings, gemeinsame in `Atlas.Plugin.Localization.Strings`.

interface

{$SCOPEDENUMS ON}

type
  TAtlasEditorTextId = (
    OverviewLine, OverviewBreakpoint, OverviewBookmark, OverviewSearch, OverviewModified, OverviewDeleted,
    OverviewCursor, MoveLinesNoNeighbour, MinimapNoticeText, MinimapHideIde, MinimapTurnOff, EditorNoActions,
    EditorCopied, EditorTextCopied, EditorKindFix, EditorKindRefactor, EditorKindSource, EditorActionDisabled,
    EditorActionNote, UndoActionSlash, EditorMethodToggleNone, TestUnitNone, UsesActionMissing, ProblemNoneInFile,
    FormatCodeNothing, FormatCodeOff, UndoActionFormat, SlashNoAnswer);

  TAtlasEditorStrings = class
  public
    class function Text(AId: TAtlasEditorTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasEditorTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasEditorTextId] of string = (
    ('Zeile %d',
     'Haltepunkt',
     'Lesezeichen %d',
     'Treffer: %s',
     'Geändert seit dem letzten Commit',
     'Gelöscht seit dem letzten Commit',
     'Cursor',
     'Keine Nachbarmethode, an der die Methode vorbei kann',
     'Die IDE zeigt ihre eigene Minimap neben der von Atlas.',
     'IDE-Minimap ausblenden',
     'Atlas-Minimap aus',
     'Atlas: An dieser Stelle gibt es keine Code-Aktionen.',
     'Atlas: In die Zwischenablage kopiert: %s',
     'Atlas: Text in die Zwischenablage kopiert.',
     'Korrektur',
     'Umbau',
     'Quelltext',
     'Atlas: %s geht hier nicht: %s',
     'Hinweis',
     'Schnellbefehl',
     'Atlas: Am Cursor steht keine Methode mit Deklaration und Implementierung.',
     'Keine Testunit: %s',
     'Atlas: Das geht hier nicht sicher (Direktive oder Kommentar in der uses-Liste).',
     'Atlas: Keine Befunde in dieser Datei.',
     'Atlas: Nichts zu formatieren.',
     'Atlas: „Formatieren“ ist ausgeschaltet (Tools › Optionen › Atlas › Editor).',
     'Formatieren',
     'Atlas: Schnellbefehl ohne Antwort des Servers (%s). Enter hinter dem Befehl versucht es erneut.'),
    ('Line %d',
     'Breakpoint',
     'Bookmark %d',
     'Match: %s',
     'Changed since the last commit',
     'Deleted since the last commit',
     'Cursor',
     'No neighbouring method to move past',
     'The IDE shows its own minimap next to the Atlas one.',
     'Hide IDE minimap',
     'Turn Atlas minimap off',
     'Atlas: No code actions here.',
     'Atlas: Copied to the clipboard: %s',
     'Atlas: Text copied to the clipboard.',
     'Quick fix',
     'Refactoring',
     'Source',
     'Atlas: %s is not possible here: %s',
     'Note',
     'Quick command',
     'Atlas: There is no method with declaration and implementation at the cursor.',
     'No test unit: %s',
     'Atlas: This cannot be done safely here (directive or comment in the uses list).',
     'Atlas: No findings in this file.',
     'Atlas: Nothing to format.',
     'Atlas: “Format” is switched off (Tools › Options › Atlas › Editor).',
     'Format',
     'Atlas: Quick command got no answer from the server (%s). Press Enter after the command to try again.'));

{ TAtlasEditorStrings }

class function TAtlasEditorStrings.Text(AId: TAtlasEditorTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasEditorStrings.Fmt(AId: TAtlasEditorTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
