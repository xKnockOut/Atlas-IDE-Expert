unit Atlas.UI.Editor.Strings;

// Oberflächentexte der Editor-Funktionen (Modul Atlas.IDE.Editor) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte der Editor-Dienste, die in Base bleiben, stehen in
// Atlas.UI.EditorServices.Strings, gemeinsame in `Atlas.Plugin.Localization.Strings`.

interface

{$SCOPEDENUMS ON}

type
  TAtlasEditorTextId = (
    MoveLinesNoNeighbour, MultiCursorStatus, MultiCursorStatusHint, LinkedEditingCount, LinkedEditingReserved,
    LinkedEditingVisible, LinkedEditingRestoreHint, SmartPasteName, SmartPasteNone, SmartPasteOne, SmartPasteTitle,
    SmartPasteNoUnit, SmartPasteAccept, SmartPasteCancel, SelectionMatchesOne, SelectionMatchesCount,
    SelectionMatchesMore, SelectionMatchesVisible, ToggleBlockCommentRefused, UnwrapNothing, UnwrapFailed,
    UnwrapDone, UnwrapChanged, UnwrapAccept, UnwrapCancel, UnwrapLine, UnwrapIfElse, UnwrapKeepFinally,
    UnwrapDropFinally, UnwrapKeepBranch, UnwrapRaiseNote, UnwrapLoopNote, UnwrapWithNote, ExpressionTypeValue,
    ExpressionTypeWiden, ExpressionTypeConvert, ExpressionTypeOverload, ExpressionTypeNoExpression,
    ExpressionTypeUnknownName, ExpressionTypeOperator, ExpressionTypeOperatorUnary, ExpressionTypeNoResult,
    ExpressionTypeUnknown, ExpressionTypeExpand, ExpressionTypeFailed, UnwrapBeginEnd, UnwrapTryFinally,
    UnwrapTryExcept, UnwrapIfThen, UnwrapWith, UnwrapFor, UnwrapWhile, UnwrapRepeat, UnwrapIfDef, UnwrapRegion,
    UnwrapKeepThen, UnwrapKeepElse, UnwrapKeepFirst, UnwrapKeepIfDefElse, EditorNoActions, EditorCopied,
    EditorTextCopied, EditorKindFix, EditorKindRefactor, EditorKindSource, EditorActionDisabled, EditorActionNote,
    UndoActionSlash, EditorMethodToggleNone, TestUnitNone, UsesActionMissing, ProblemNoneInFile, FormatCodeNothing,
    FormatCodeOff, UndoActionFormat, SlashNoAnswer);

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
    ('Keine Nachbarmethode, an der die Methode vorbei kann',
     '%d Einfügemarken',
     'Mehrere Einfügemarken aktiv; Esc oder ein Klick beendet sie',
     '%d Vorkommen',
     '„%s“ ist ein reserviertes Wort',
     'Konflikt mit %s',
     'Esc stellt den alten Namen wieder her',
     'Einfügen mit uses-Ergänzung',
     'Keine Unit ergänzen',
     'Unit ergänzen: %s',
     '%d Units ergänzen: %s',
     'keine',
     'Übernehmen (Enter)',
     'Verwerfen (Esc)',
     '1 Treffer',
     '%d Treffer',
     'mehr als %d Treffer',
     '%d Treffer im sichtbaren Bereich',
     'Blockkommentar: Die Markierung enthält } und *), nichts geändert.',
     'Umschließung entfernen: Am Cursor steht kein Konstrukt, das sich entfernen lässt.',
     'Umschließung entfernen fehlgeschlagen: %s',
     'Umschließung entfernt: %s',
     'Umschließung entfernen: Der Text hat sich geändert, nichts übernommen.',
     'Entfernen (Enter)',
     'Abbrechen (Esc)',
     'Zeile %d',
     'if … then … else',
     'finally-Teil behalten',
     'finally-Teil verwerfen',
     '%d. Zweig behalten',
     'Achtung: Der except-Teil enthält %s raise.',
     'Bezüge auf die Schleifenvariable %s bleiben stehen.',
     'with lässt sich nicht auflösen: %s',
     '= %s',
     '%s: %s wird zu %s erweitert',
     '%s: %s wird zu %s umgewandelt',
     'Überladung: %s',
     'Kein Ausdruck an dieser Stelle',
     'Kein Typ: unbekannter Name %s',
     'Kein Typ: %s passt nicht zu %s und %s',
     'Kein Typ: %s passt nicht zu %s',
     'Kein Typ: %s liefert keinen Wert',
     'Kein Typ: %s nicht auflösbar',
     '%s erneut: umschließender Ausdruck',
     'Typ des Ausdrucks: %s',
     'begin … end',
     'try … finally … end',
     'try … except … end',
     'if … then',
     'with … do',
     'for … do',
     'while … do',
     'repeat … until',
     '{$IFDEF} … {$ENDIF}',
     '{$REGION} … {$ENDREGION}',
     'then-Zweig behalten',
     'else-Zweig behalten',
     'ersten Zweig behalten',
     '{$ELSE}-Zweig behalten',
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
    ('No neighbouring method to move past',
     '%d cursors',
     'Multiple cursors active; Esc or a click ends them',
     '%d occurrences',
     '“%s” is a reserved word',
     'Conflicts with %s',
     'Esc restores the old name',
     'Paste with uses completion',
     'Add no unit',
     'Add unit: %s',
     'Add %d units: %s',
     'none',
     'Accept (Enter)',
     'Discard (Esc)',
     '1 match',
     '%d matches',
     'more than %d matches',
     '%d matches in the visible area',
     'Block comment: the selection contains } and *), nothing changed.',
     'Remove surrounding construct: nothing removable at the cursor.',
     'Remove surrounding construct failed: %s',
     'Removed surrounding construct: %s',
     'Remove surrounding construct: the text changed, nothing applied.',
     'Remove (Enter)',
     'Cancel (Esc)',
     'line %d',
     'if … then … else',
     'keep the finally part',
     'drop the finally part',
     'keep branch %d',
     'Caution: the except part contains %s raise statements.',
     'References to the loop variable %s stay.',
     'with cannot be resolved: %s',
     '= %s',
     '%s: %s is widened to %s',
     '%s: %s is converted to %s',
     'Overload: %s',
     'No expression here',
     'No type: unknown name %s',
     'No type: %s does not fit %s and %s',
     'No type: %s does not fit %s',
     'No type: %s returns no value',
     'No type: cannot resolve %s',
     '%s again: enclosing expression',
     'Expression type: %s',
     'begin … end',
     'try … finally … end',
     'try … except … end',
     'if … then',
     'with … do',
     'for … do',
     'while … do',
     'repeat … until',
     '{$IFDEF} … {$ENDIF}',
     '{$REGION} … {$ENDREGION}',
     'keep the then branch',
     'keep the else branch',
     'keep the first branch',
     'keep the {$ELSE} branch',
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
