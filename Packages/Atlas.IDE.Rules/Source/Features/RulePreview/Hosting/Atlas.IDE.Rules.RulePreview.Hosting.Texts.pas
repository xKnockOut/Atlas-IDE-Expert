/// <summary>Oberflächentexte des Dialogs „Folgen prüfen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Dialog „Folgen prüfen“ der Regel-
/// Vorschau (#2602). Der Knopf im Regel-Editor steht in dessen Texten. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.RulePreview.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesPreviewDialogTextId = (
    Title, Running, RunningFirst, Summary, SummaryNone, MoreFindings, FewerFindings, SameFindings, Fixable, InTests,
    InBaseline, SamplesTitle, SampleLine, NoProject, Failed, Enable, EnableWithBaseline, Cancel);

  TAtlasRulesPreviewDialogStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesPreviewDialogTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesPreviewDialogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesPreviewDialogTextId] of string = (
    ('Folgen prüfen: %s',
     'Atlas prüft die Dateien des Projekts … (%d von %d)',
     'Atlas prüft die Dateien des Projekts …',
     'Mit dieser Einstellung meldet die Regel %d Treffer in %d Dateien (bisher %d in %d Dateien).',
     'Mit dieser Einstellung hat die Regel keine Treffer (bisher %d in %d Dateien).',
     'Das sind %d Treffer mehr als bisher.',
     'Das sind %d Treffer weniger als bisher.',
     'Das sind so viele Treffer wie bisher.',
     'Davon sicher korrigierbar: %d',
     'Davon in Testunits: %d',
     'Davon in der Baseline: %d (die Prüfung meldet sie nicht, neu gemeldet werden %d)',
     'Die ersten Stellen (Doppelklick springt hin):',
     '%s (%d): %s',
     'Es ist kein Projekt geöffnet, Atlas kann die Folgen nicht prüfen. Die Regel lässt sich trotzdem einschalten.',
     'Atlas kann die Folgen nicht prüfen: %s',
     'Einschalten',
     'Einschalten und Baseline anlegen',
     'Abbrechen'),
    ('Check consequences: %s',
     'Atlas is checking the files of the project … (%d of %d)',
     'Atlas is checking the files of the project …',
     'With this setting the rule reports %d findings in %d files (so far %d in %d files).',
     'With this setting the rule has no findings (so far %d in %d files).',
     'That is %d findings more than before.',
     'That is %d findings fewer than before.',
     'That is as many findings as before.',
     'Of these safely fixable: %d',
     'Of these in test units: %d',
     'Of these in the baseline: %d (the check does not report them, newly reported will be %d)',
     'The first places (double-click jumps there):',
     '%s (%d): %s',
     'No project is open, so Atlas cannot check the consequences. You can still enable the rule.',
     'Atlas cannot check the consequences: %s',
     'Enable',
     'Enable and create baseline',
     'Cancel'));

{ TAtlasRulesPreviewDialogStrings }

class function TAtlasRulesPreviewDialogStrings.Text(AId: TAtlasRulesPreviewDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesPreviewDialogStrings.Fmt(AId: TAtlasRulesPreviewDialogTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
