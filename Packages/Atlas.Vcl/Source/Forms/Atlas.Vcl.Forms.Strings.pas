/// <summary>Allgemeine Knopf- und Feldtexte der Dialog-Bausteine von Atlas.Vcl auf Deutsch und Englisch.</summary>
/// <remarks>
/// Allgemeine Knopf- und Feldtexte der Dialog-Bausteine von Atlas.Vcl (Auswahl, Unterschied) auf Deutsch und
/// Englisch. Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Texte eines Features
/// bleiben in dessen Strings-Unit.</remarks>
unit Atlas.Vcl.Forms.Strings;

interface

{$SCOPEDENUMS ON}

type
  TAtlasFormsTextId = (Search, Ok, Cancel, Close);

  TAtlasFormsStrings = class
  public
    /// <summary>Text AId in der Sprache aus TAtlasStrings.Language, bei jedem Aufruf neu gelesen.</summary>
    class function Text(AId: TAtlasFormsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFormsTextId] of string = (
    ('Suchen', 'OK', 'Abbrechen', 'Schließen'),
    ('Search', 'OK', 'Cancel', 'Close'));

{ TAtlasFormsStrings }

class function TAtlasFormsStrings.Text(AId: TAtlasFormsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
