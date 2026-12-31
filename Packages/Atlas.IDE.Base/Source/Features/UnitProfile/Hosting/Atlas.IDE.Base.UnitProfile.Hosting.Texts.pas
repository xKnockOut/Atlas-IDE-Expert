/// <summary>Oberflächentexte des Reiters „Atlas“ unter dem Editor (#2654) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Die Texte der Abschnitte liefern die
/// Module.</remarks>
unit Atlas.IDE.Base.UnitProfile.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitProfileTextId = (Caption, Loading, NoSections, Refresh);

  TAtlasUnitProfileStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasUnitProfileTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitProfileTextId] of string = (
    ('Atlas',
     'Lädt …',
     'Keine Abschnitte: Analyse, Prüfregeln, Tests und Hilfe sind aus oder abgewählt.',
     'Aktualisieren'),
    ('Atlas',
     'Loading …',
     'No sections: analysis, rules, tests and help are off or deselected.',
     'Refresh'));

{ TAtlasUnitProfileStrings }

class function TAtlasUnitProfileStrings.Text(AId: TAtlasUnitProfileTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
