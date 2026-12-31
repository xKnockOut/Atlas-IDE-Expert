/// <summary>Oberflächentexte zu „Eigenschaftsregeln anwenden“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Eigenschaftsregeln anwenden (#309).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.DfmRules.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesDfmTextId = (
    DfmRulesNoForm, DfmRulesNoProject, DfmRulesNothing, DfmRulesFailed, DfmRulesPreviewTitle, DfmRulesPreviewHint,
    DfmRulesPreviewApply, DfmRulesDone);

  TAtlasRulesDfmStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesDfmTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesDfmTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesDfmTextId] of string = (
    ('Im Editor ist keine Unit mit Formular offen.',
     'Kein aktives Projekt.',
     'Eigenschaftsregeln: nichts zu ändern.',
     'Eigenschaftsregeln anwenden fehlgeschlagen: %s',
     'Eigenschaftsregeln anwenden',
     '%d Änderungen in %d Formulardateien',
     'Anwenden',
     'Eigenschaftsregeln: %d Änderungen in %d Dateien übernommen.'),
    ('No unit with a form is open in the editor.',
     'No active project.',
     'Property rules: nothing to change.',
     'Applying property rules failed: %s',
     'Apply property rules',
     '%d changes in %d form files',
     'Apply',
     'Property rules: %d changes in %d files applied.'));

{ TAtlasRulesDfmStrings }

class function TAtlasRulesDfmStrings.Text(AId: TAtlasRulesDfmTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesDfmStrings.Fmt(AId: TAtlasRulesDfmTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
