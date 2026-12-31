/// <summary>Oberflächentexte der Regel-Vorschau außerhalb des Dialogs (Fehler des Laufs, Baseline) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Regel-Vorschau „Folgen prüfen“ (#2602),
/// soweit sie nicht im Dialog stehen (Atlas.IDE.Rules.RulePreview.Hosting.Texts): Fehler des Laufs und Meldungen zur
/// Baseline einer Regel. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Rules.RulePreview.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesPreviewTextId = (
    AnswerUnreadable, NoProgress, BaselineDone, BaselineFailed);

  TAtlasRulesPreviewStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesPreviewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesPreviewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesPreviewTextId] of string = (
    ('Die Antwort des Servers auf „Folgen prüfen“ ist nicht lesbar.',
     'Der Server kommt bei „Folgen prüfen“ nicht voran (Datei %d).',
     'Baseline für %s angelegt: %d Treffer der Regel aufgenommen, %d Einträge insgesamt.',
     'Baseline für %s nicht angelegt: %s'),
    ('The server''s answer to "Check consequences" cannot be read.',
     'The server makes no progress on "Check consequences" (file %d).',
     'Baseline for %s created: %d findings of the rule recorded, %d entries in total.',
     'Baseline for %s not created: %s'));

{ TAtlasRulesPreviewStrings }

class function TAtlasRulesPreviewStrings.Text(AId: TAtlasRulesPreviewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesPreviewStrings.Fmt(AId: TAtlasRulesPreviewTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
