unit Atlas.IDE.Editor.Shell.Texts;

// Oberflächentexte der Editor-Funktionen (Modul Atlas.IDE.Editor) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte der Editor-Dienste, die in Base bleiben, stehen in
// Atlas.IDE.Base.Platform.EditorStrings, gemeinsame in `Atlas.Plugin.Localization.Strings`.

interface

{$SCOPEDENUMS ON}

type
  TAtlasEditorTextId = (
    EditorNoActions, EditorCopied, EditorTextCopied, EditorKindFix, EditorKindRefactor, EditorKindSource,
    EditorActionDisabled, EditorActionNote, UndoActionSlash, EditorMethodToggleNone, TestUnitNone, UsesActionMissing,
    ProblemNoneInFile, FormatCodeNothing, FormatCodeOff, UndoActionFormat, SlashNoAnswer, SettingsShiftWheelHScroll,
    SettingsSelectWhileWheel, SettingsUndoSingleStep, IndentUndoCommand, SettingsMultiCursorBox,
    SettingsMultiCursorBoxShortLines, SettingsBoxShortLinesEnd, SettingsBoxShortLinesSkip,
    SettingsTemplateScripts, SettingsTemplateBuiltins, TemplateInsertCommand, SettingsExpressionTypeRadix,
    SettingsParameterValues, SettingsUnitTab, UnitTabFindings,
    UnitTabMetrics, UnitTabTests, UnitTabDependencies, UnitTabDocs, ActivityOutline);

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
    ('Atlas: An dieser Stelle gibt es keine Code-Aktionen.',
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
     'Atlas: Schnellbefehl ohne Antwort des Servers (%s). Enter hinter dem Befehl versucht es erneut.',
     'Umschalt+Mausrad scrollt waagerecht',
     'Markierung wächst beim Mausrad (linke Maustaste gedrückt)',
     'Strg+Z nimmt nur Textänderungen zurück (überspringt Cursorsprünge)',
     'Einrückung beim Tippen rückgängig machen',
     'Mehrere Einfügemarken: Rahmen mit Alt+Ziehen setzt Marken',
     'Zeilen, die den Rahmen nicht erreichen',
     'Marke am Zeilenende',
     'keine Marke',
     'Code-Vorlagen mit Atlas-Platzhaltern (Skript-Engine „atlas“)',
     'Mitgelieferte Atlas-Vorlagen atodo, atest und afield',
     'Atlas-Vorlage einfügen …',
     'Typ des Ausdrucks: Ganzzahlen auch hexadezimal und binär',
     'Parameter-Hint: erlaubte Werte von Aufzählungen und Mengen zeigen',
     'Reiter „Atlas“ unter dem Editor (Steckbrief der Unit)',
     'Reiter „Atlas“: Befunde',
     'Reiter „Atlas“: Metriken',
     'Reiter „Atlas“: Tests',
     'Reiter „Atlas“: Abhängigkeiten',
     'Reiter „Atlas“: Doku',
     'Gliederung'),
    ('Atlas: No code actions here.',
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
     'Atlas: Quick command got no answer from the server (%s). Press Enter after the command to try again.',
     'Shift+mouse wheel scrolls horizontally',
     'Extend the selection with the mouse wheel (left button held)',
     'Ctrl+Z undoes text changes only (skips caret moves)',
     'Undo indent on typing',
     'Multiple cursors: Alt+drag a box to place cursors',
     'Lines that do not reach the box',
     'Cursor at the end of the line',
     'No cursor',
     'Code templates with Atlas placeholders (“atlas” script engine)',
     'Bundled Atlas templates atodo, atest and afield',
     'Insert Atlas template …',
     'Expression type: integers also in hexadecimal and binary',
     'Parameter hint: show allowed values of enumerations and sets',
     '“Atlas” tab below the editor (unit profile)',
     '“Atlas” tab: findings',
     '“Atlas” tab: metrics',
     '“Atlas” tab: tests',
     '“Atlas” tab: dependencies',
     '“Atlas” tab: documentation',
     'Outline'));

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
