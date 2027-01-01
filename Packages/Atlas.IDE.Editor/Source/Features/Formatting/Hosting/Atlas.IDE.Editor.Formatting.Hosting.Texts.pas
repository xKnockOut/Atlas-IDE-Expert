/// <summary>Meldungen und Rückgängig-Name des Formatierens auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Formatting.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasFormattingTextId = (FormatCodeNothing, FormatCodeOff, UndoActionFormat);

  TAtlasFormattingTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasFormattingTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFormattingTextId] of string = (
    ('Atlas: Nichts zu formatieren.',
     'Atlas: „Formatieren“ ist ausgeschaltet (Tools › Optionen › Atlas › Editor).',
     'Formatieren'),
    ('Atlas: Nothing to format.',
     'Atlas: “Format” is switched off (Tools › Options › Atlas › Editor).',
     'Format'));

{ TAtlasFormattingTexts }

class function TAtlasFormattingTexts.Text(AId: TAtlasFormattingTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
