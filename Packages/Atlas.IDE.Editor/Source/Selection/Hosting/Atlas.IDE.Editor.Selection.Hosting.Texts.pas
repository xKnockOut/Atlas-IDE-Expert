/// <summary>Texte von „Gleiche Markierungen“ im Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Gleiche Markierungen“ im Editor (#3093) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Selection.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSelectionUiTextId = (
    SelectionMatchesOne, SelectionMatchesCount, SelectionMatchesMore, SelectionMatchesVisible);

  TAtlasSelectionUiTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasSelectionUiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSelectionUiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSelectionUiTextId] of string = (
    ('1 Treffer',
     '%d Treffer',
     'mehr als %d Treffer',
     '%d Treffer im sichtbaren Bereich'),
    ('1 match',
     '%d matches',
     'more than %d matches',
     '%d matches in the visible area'));

{ TAtlasSelectionUiTexts }

class function TAtlasSelectionUiTexts.Text(AId: TAtlasSelectionUiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSelectionUiTexts.Fmt(AId: TAtlasSelectionUiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
