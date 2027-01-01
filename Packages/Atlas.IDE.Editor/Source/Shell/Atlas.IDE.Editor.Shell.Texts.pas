/// <summary>Oberflächentexte der Editor-Funktionen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Editor-Funktionen (Modul Atlas.IDE.Editor) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte der Editor-Dienste, die in Base bleiben, stehen in
/// Atlas.Plugin.Editor.EditorStrings, gemeinsame in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Editor.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasEditorTextId = (
    IndentUndoCommand, TemplateInsertCommand, ActivityOutline);

  TAtlasEditorStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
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
    ('Einrückung beim Tippen rückgängig machen',
     'Atlas-Vorlage einfügen …',
     'Gliederung'),
    ('Undo indent on typing',
     'Insert Atlas template …',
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
