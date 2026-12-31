/// <summary>Oberflächentexte der Sammelkorrektur auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Sammelkorrektur (#1352).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.BulkFix.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesBulkFixTextId = (
    ProblemsFixAllNoFiles, ProblemsFixAllNothing, ProblemsFixAllDone, ProblemsFixAllFailed, ProblemsFixAllAction);

  TAtlasRulesBulkFixStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesBulkFixTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesBulkFixTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesBulkFixTextId] of string = (
    ('Keine Treffer von %s in der Liste.',
     'Keine sicheren Korrekturen für %s. %s',
     'Sammelkorrektur %s: %d Korrekturen in %d Dateien (%s)',
     'Sammelkorrektur %s nicht angewendet: %s',
     'Sichere Korrekturen: %s'),
    ('No findings of %s in the list.',
     'No safe fixes for %s. %s',
     'Bulk fix %s: %d fixes in %d files (%s)',
     'Bulk fix %s not applied: %s',
     'Safe fixes: %s'));

{ TAtlasRulesBulkFixStrings }

class function TAtlasRulesBulkFixStrings.Text(AId: TAtlasRulesBulkFixTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesBulkFixStrings.Fmt(AId: TAtlasRulesBulkFixTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
