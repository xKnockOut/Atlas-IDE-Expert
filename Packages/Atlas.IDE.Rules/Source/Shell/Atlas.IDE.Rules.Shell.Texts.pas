/// <summary>Oberflächentexte des Moduls Prüfregeln (Befehle, Abschnitte im Optionsdialog) auf Deutsch und Englisch
/// (#1455).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesShellTextId = (
    BaselineUpdateCommand, DfmRulesFormCommand, DfmRulesProjectCommand, DfmRulesGroupCommand,
    CompilerBaselineCommand, RulesGalleryCustomRule, RulesGalleryCustomRuleHint, ModuleName,
    BaselineViewCommand, BaselineViewMenu, RuleFromExampleCommand, RuleFromExampleHint);

  TAtlasRulesShellStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesShellTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesShellTextId] of string = (
    ('Baseline des Projekts aktualisieren',
     'Eigenschaftsregeln anwenden: Formular',
     'Eigenschaftsregeln anwenden: Projekt',
     'Eigenschaftsregeln anwenden: Projektgruppe',
     'Aktuelle Compilermeldungen in die Basislinie',
     'Eigene Prüfregel …',
     'Legt in der Projektdatei atlas.json eine neue Schichtregel an (Prüfregel forbidden-uses: welche Units ' +
       'welche anderen nicht verwenden dürfen) und öffnet den Regel-Editor dazu.',
     'Prüfregeln',
     'Baseline-Ansicht öffnen',
     'Atlas-Baseline',
     'Regel daraus …',
     'Macht aus dem Symbol oder der uses-Klausel unter dem Cursor einen Eintrag für forbidden-symbol bzw. ' +
       'forbidden-uses in atlas.json; der Dialog zeigt vorher, wie viele Treffer er im Projekt hätte.'),
    ('Update project baseline',
     'Apply property rules: form',
     'Apply property rules: project',
     'Apply property rules: project group',
     'Add current compiler messages to the baseline',
     'Custom rule…',
     'Creates a new layer rule in the project file atlas.json (rule forbidden-uses: which units must not use ' +
       'which others) and opens the rule editor for it.',
     'Check rules',
     'Open baseline view',
     'Atlas baseline',
     'Rule from code …',
     'Turns the symbol or uses clause under the cursor into an entry for forbidden-symbol or forbidden-uses in ' +
       'atlas.json; the dialog first shows how many findings it would have in the project.'));

{ TAtlasRulesShellStrings }

class function TAtlasRulesShellStrings.Text(AId: TAtlasRulesShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
