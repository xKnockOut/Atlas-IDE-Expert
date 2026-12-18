/// <summary>Oberflächentexte des Reiters „Atlas“ unter dem Editor auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Reiters „Atlas“ unter dem Editor (#2654) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Die Texte der Abschnitte liefern die Module.</remarks>
unit Atlas.IDE.Base.UnitProfile.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitProfileTextId = (Caption, Loading, NoSections, Refresh, NothingFor);

  TAtlasUnitProfileStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasUnitProfileTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitProfileTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitProfileTextId] of string = (
    ('Atlas',
     'Lädt …',
     'Keine Abschnitte: Analyse, Prüfregeln, Tests und Hilfe sind aus oder abgewählt.',
     'Aktualisieren',
     'Zu %s liegt nichts vor.'),
    ('Atlas',
     'Loading …',
     'No sections: analysis, rules, tests and help are off or deselected.',
     'Refresh',
     'Nothing known about %s.'));

{ TAtlasUnitProfileStrings }

class function TAtlasUnitProfileStrings.Text(AId: TAtlasUnitProfileTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitProfileStrings.Fmt(AId: TAtlasUnitProfileTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
