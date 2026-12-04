unit Atlas.Vcl.Forms.Strings;

// Allgemeine Knopf- und Feldtexte der Bausteine von Atlas.Vcl (Auswahl, Unterschied, Leiste anpassen) auf Deutsch und
// Englisch. Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte eines Features
// bleiben in dessen Strings-Unit.

interface

{$SCOPEDENUMS ON}

type
  TAtlasFormsTextId = (Search, Ok, Cancel, Close, CustomizeBar, ShowAll, BarStatusLine, BarKeyLine, BarSearch);

  TAtlasFormsStrings = class
  public
    class function Text(AId: TAtlasFormsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFormsTextId] of string = (
    ('Suchen', 'OK', 'Abbrechen', 'Schließen', 'Leiste anpassen', 'Alle zeigen', 'Statuszeile', 'Tastenzeile',
      'Suchfeld'),
    ('Search', 'OK', 'Cancel', 'Close', 'Customize bar', 'Show all', 'Status line', 'Key line', 'Search field'));

{ TAtlasFormsStrings }

class function TAtlasFormsStrings.Text(AId: TAtlasFormsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
