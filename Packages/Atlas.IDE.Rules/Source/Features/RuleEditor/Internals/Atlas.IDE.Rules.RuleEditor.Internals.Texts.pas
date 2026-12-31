/// <summary>Oberflächentexte zu Widersprüchen von Regeloptionen mit Einstellungen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Widersprüche von Regeloptionen mit
/// Einstellungen (#2612). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte
/// bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuleConflictTextId = (
    MethodPlacementSetting, MethodPlacementConsequence, PlacementGrouped, PlacementDeclaration,
    PlacementAlphabetical);

  TAtlasRuleConflictStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRuleConflictTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuleConflictTextId] of string = (
    ('Editor › Methodenrümpfe ordnen',
     'Atlas würde die Methoden melden, die es selbst neu anlegt.',
     'gruppiert',
     'wie deklariert',
     'alphabetisch'),
    ('Editor › Order method bodies',
     'Atlas would report the methods it creates itself.',
     'grouped',
     'as declared',
     'alphabetical'));

{ TAtlasRuleConflictStrings }

class function TAtlasRuleConflictStrings.Text(AId: TAtlasRuleConflictTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
