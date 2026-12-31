/// <summary>Oberflächentexte zu Widersprüchen von Regeloptionen mit Einstellungen und zu den Regel-Aktionen am
/// Befund auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Widersprüche von Regeloptionen mit
/// Einstellungen (#2612) und Regel-Aktionen am Befund (#909). Die Sprache bestimmt Base (`TAtlasStrings.Language`);
/// jeder Aufruf liest sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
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

  TAtlasRuleActionTextId = (RuleDisabled);

  /// <summary>Texte der Regel-Aktionen am Befund (#909).</summary>
  TAtlasRuleActionStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRuleActionTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuleActionTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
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

  cActionTexts: array[TAtlasLanguage, TAtlasRuleActionTextId] of string = (
    ('Regel %s in %s abgeschaltet.'),
    ('Rule %s disabled in %s.'));

{ TAtlasRuleConflictStrings }

class function TAtlasRuleConflictStrings.Text(AId: TAtlasRuleConflictTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

{ TAtlasRuleActionStrings }

class function TAtlasRuleActionStrings.Text(AId: TAtlasRuleActionTextId): string;
begin
  Result := cActionTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuleActionStrings.Fmt(AId: TAtlasRuleActionTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
