/// <summary>Texte von „Zeilen verschieben und duplizieren“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte von „Zeilen verschieben und duplizieren“ (#634) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.LineMove.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasLineMoveTextId = (NoNeighbour);

  TAtlasLineMoveTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasLineMoveTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasLineMoveTextId] of string = (
    ('Keine Nachbarmethode, an der die Methode vorbei kann'),
    ('No neighbouring method to move past'));

{ TAtlasLineMoveTexts }

class function TAtlasLineMoveTexts.Text(AId: TAtlasLineMoveTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
