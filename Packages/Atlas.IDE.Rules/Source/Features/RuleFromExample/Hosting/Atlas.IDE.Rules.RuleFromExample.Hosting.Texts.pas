/// <summary>Oberflächentexte des Dialogs „Regel aus Beispiel“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Dialog „Regel aus Beispiel“ von „Regel
/// daraus …“ (#2609). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte
/// bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuleFromExampleDialogTextId = (
    Title, Marked, SymbolLabel, KindLabel, KindAny, KindRoutine, KindType, KindConstant, KindField,
    KindProperty, KindEnumValue, OnlyWithArgument, UnitsLabel, UnitsHint, UsesHint, MessageLabel,
    ReplacementLabel,
    SeverityLabel, SeverityError, SeverityWarning, SeverityHint, UsesDenyLabel, UsesFromLabel, OverloadsNote,
    TargetProject, TargetGlobal, Running, RunningFirst, HitsNone, Hits, HitsInBaseline, NoProject, Failed,
    SamplesTitle, SampleLine, Write, OpenAfter, Cancel);

  TAtlasRuleFromExampleDialogStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRuleFromExampleDialogTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuleFromExampleDialogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuleFromExampleDialogTextId] of string = (
    ('Regel aus Beispiel',
     'Markiert:',
     'Symbol:',
     'Art:',
     'jede Art',
     'Routine',
     'Typ',
     'Konstante',
     'Feld',
     'Property',
     'Aufzählungswert',
     'Nur mit erstem Argument',
     'Units:',
     'Unit-Muster mit ; getrennt, z. B. Demo.UI.*; !Demo.Core.MainThread (! schließt aus); leer = überall',
     'Genau ein Unit-Muster, z. B. Demo.UI.*; ohne ; und ohne !',
     'Meldung:',
     'Ersatz:',
     'Schweregrad:',
     'Fehler',
     'Warnung',
     'Hinweis',
     'Verbotene Unit:',
     'Gilt in Units:',
     '„%s“ hat %d Überladungen; die Regel trifft alle, nicht nur die markierte.',
     'Der Eintrag geht in %s.',
     'Es ist kein Projekt geöffnet: Der Eintrag geht in die globale Datei %s und gilt für alle Projekte.',
     'Atlas zählt die Treffer … (%d von %d Dateien)',
     'Atlas zählt die Treffer …',
     'Treffer jetzt: keine',
     'Treffer jetzt: %d in %d Dateien',
     'Davon in der Baseline: %d (die Prüfung meldet sie nicht, neu gemeldet werden %d).',
     'Es ist kein Projekt geöffnet, Atlas kann die Treffer nicht zählen. Eintragen geht trotzdem.',
     'Atlas kann die Treffer nicht zählen: %s',
     'Die ersten Stellen (Doppelklick springt hin):',
     '%s (%d): %s',
     'In atlas.json eintragen',
     'Danach den Regel-Editor öffnen',
     'Abbrechen'),
    ('Rule from example',
     'Marked:',
     'Symbol:',
     'Kind:',
     'any kind',
     'Routine',
     'Type',
     'Constant',
     'Field',
     'Property',
     'Enumeration value',
     'Only with first argument',
     'Units:',
     'Unit patterns separated by ;, e.g. Demo.UI.*; !Demo.Core.MainThread (! excludes); empty = everywhere',
     'Exactly one unit pattern, e.g. Demo.UI.*; without ; and without !',
     'Message:',
     'Replacement:',
     'Severity:',
     'Error',
     'Warning',
     'Hint',
     'Forbidden unit:',
     'Applies in units:',
     '"%s" has %d overloads; the rule hits all of them, not only the marked one.',
     'The entry goes to %s.',
     'No project is open: The entry goes to the global file %s and applies to all projects.',
     'Atlas is counting the findings … (%d of %d files)',
     'Atlas is counting the findings …',
     'Findings now: none',
     'Findings now: %d in %d files',
     'Of these in the baseline: %d (the check does not report them, newly reported will be %d).',
     'No project is open, so Atlas cannot count the findings. You can still add the entry.',
     'Atlas cannot count the findings: %s',
     'The first places (double-click jumps there):',
     '%s (%d): %s',
     'Add to atlas.json',
     'Then open the rule editor',
     'Cancel'));

{ TAtlasRuleFromExampleDialogStrings }

class function TAtlasRuleFromExampleDialogStrings.Text(AId: TAtlasRuleFromExampleDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuleFromExampleDialogStrings.Fmt(AId: TAtlasRuleFromExampleDialogTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
