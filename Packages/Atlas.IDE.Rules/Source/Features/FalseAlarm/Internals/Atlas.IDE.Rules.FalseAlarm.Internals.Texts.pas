/// <summary>Oberflächentexte zu „Fehlalarm melden …“ (Meldungen und Text des Issues) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): „Fehlalarm melden …“ (#2604), Meldungen,
/// Zeile über dem Fall und der Text des Issues; die Texte des Dialogs stehen in
/// `Atlas.IDE.Rules.FalseAlarm.Hosting.Texts`. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.FalseAlarm.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesFalseAlarmTextId = (
    // Meldungsansicht.
    MessageBuilding, MessageNoRule, MessageNoFile, MessageFailed, MessageNoAnswer,
    // Zeile über dem Fall im Dialog.
    SummaryReduced, SummaryKept,
    // Text des Issues.
    IssueTitle, IssueIntro, IssueRule, IssueMessage, IssueLine, IssueRoutine, IssueVersion, IssueCase, IssueNoCase,
    IssueReduced, IssueNamesReplaced, IssueNamesKept, IssueReason, IssueNoReason, IssueUrlShort, IssuePattern);

  TAtlasRulesFalseAlarmStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesFalseAlarmTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesFalseAlarmTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesFalseAlarmTextId] of string = (
    ('Fehlalarm %s: Minimalfall wird gebaut …',
     'Fehlalarm: Für diesen Befund gibt es keine Regel.',
     'Fehlalarm: Der Befund gehört zu keiner Datei.',
     'Fehlalarm %s: kein Minimalfall (%s)',
     'der Server hat keinen Fall geliefert',
     'Regel %s · Fall: %d von %d Zeilen · %d Prüfungen',
     'Regel %s · Fall nicht verkleinert (%d Zeilen)',
     'Fehlalarm: %s',
     'Die Regel `%s` meldet an Code, der in Ordnung ist.',
     'Regel',
     'Meldung',
     'Zeile im Fall',
     'Routine',
     'Atlas-Version',
     'Minimalfall',
     'Kein Minimalfall möglich: Die Regel schlägt in einem kleineren Fall nicht mehr an.',
     'Der Fall wurde automatisch verkleinert (%d von %d Zeilen, %d Prüfungen).',
     'Namen des Projekts, Zeichenketten und Kommentare sind ersetzt.',
     'Namen, Zeichenketten und Kommentare stehen unverändert im Fall.',
     'Warum ist das ein Fehlalarm?',
     '(keine Angabe)',
     'Der Fall und alle Angaben liegen in der Zwischenablage; bitte hier einfügen.',
     'Gemeldet wird ein Muster in Unterdrückungen und Baseline, kein einzelner Fall; die Merkmale stehen unten.'),
    ('False alarm %s: building the minimal case …',
     'False alarm: this finding has no rule.',
     'False alarm: the finding does not belong to a file.',
     'False alarm %s: no minimal case (%s)',
     'the server returned no case',
     'Rule %s · case: %d of %d lines · %d checks',
     'Rule %s · case not reduced (%d lines)',
     'False alarm: %s',
     'Rule `%s` reports code that is fine.',
     'Rule',
     'Message',
     'Line in the case',
     'Routine',
     'Atlas version',
     'Minimal case',
     'No minimal case possible: the rule no longer fires in a smaller case.',
     'The case was reduced automatically (%d of %d lines, %d checks).',
     'Project names, strings and comments are replaced.',
     'Names, strings and comments are unchanged in the case.',
     'Why is this a false alarm?',
     '(no details)',
     'The case and all details are on the clipboard; please paste them here.',
     'A pattern in suppressions and baseline is reported, not a single case; the features are listed below.'));

{ TAtlasRulesFalseAlarmStrings }

class function TAtlasRulesFalseAlarmStrings.Text(AId: TAtlasRulesFalseAlarmTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesFalseAlarmStrings.Fmt(AId: TAtlasRulesFalseAlarmTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
