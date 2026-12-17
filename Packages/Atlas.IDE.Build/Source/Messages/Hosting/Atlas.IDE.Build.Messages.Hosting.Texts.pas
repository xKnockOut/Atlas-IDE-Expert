/// <summary>Oberflächentexte des Fensters „Compilermeldungen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Compilermeldungen“ (#518) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.IDE.Build.Messages.Contract;

type
  TAtlasMessagesTextId = (
    Title, ProjectLabel, GroupLabel, GroupByUnit, GroupByCode, GroupBySeverity, SearchLabel, ShowErrors,
    ShowWarnings, ShowHints, OnlyChanges, ColumnMessage, ColumnCode, ColumnPlace, ColumnTargets, ColumnState,
    HistoryLabel, ColumnTime, ColumnTarget, ColumnDuration, ColumnResult, ColumnErrors, ColumnWarnings, ColumnHints,
    Jump, Close, NoBuild, NoUnit, NoCode, SeverityFatal, SeverityError, SeverityWarning, SeverityHint, FixedGroup,
    GroupCaption, StateNew, StateFixed, ResultOk, ResultFailed, SummaryFirst, SummaryCompared, Place, HoverFixed,
    HoverNew, DimFollowUps, StateFollowUp, HoverFollowUp, HoverFollowUpIn, SummaryFollowUps, DecimalMark, ChartHint);

  TAtlasMessagesStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasMessagesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMessagesTextId; const AArgs: array of const): string; static;
    /// <summary>Die Texte, die der Kern in die Zeilen setzt.</summary>
    class function Labels: TAtlasMessagesLabels; static;
    /// <summary>Dezimalzeichen der Dauer: Komma auf Deutsch, Punkt auf Englisch (Text DecimalMark).</summary>
    class function Decimal: Char; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMessagesTextId] of string = (
    ('Compilermeldungen: %s',
     'Projekt',
     'Gruppieren nach',
     'Unit',
     'Nummer',
     'Schweregrad',
     'Suchen',
     'Fehler',
     'Warnungen',
     'Hinweise',
     'Nur Änderungen',
     'Meldung',
     'Nr.',
     'Stelle',
     'Plattformen',
     'Status',
     'Verlauf der letzten %d Builds',
     'Zeit',
     'Ziel',
     'Dauer',
     'Ergebnis',
     'Fehler',
     'Warnungen',
     'Hinweise',
     'Zur Stelle',
     'Schließen',
     'Compilermeldungen: Seit dem Start der IDE gab es noch keinen Build.',
     '(ohne Datei)',
     '(ohne Nummer)',
     'Fatale Fehler',
     'Fehler',
     'Warnungen',
     'Hinweise',
     'Behoben seit dem vorigen Build',
     '%s (%d)',
     'neu',
     'behoben',
     'erfolgreich',
     'fehlgeschlagen',
     '%d von %d Meldungen. Noch kein Vergleich: Es gibt erst einen Build dieses Ziels.',
     '%d von %d Meldungen, %d neu, %d behoben seit dem Build von %s.',
     '%s (%d)',
     'Behoben: Im vorigen Build stand die Meldung noch da.',
     'Neu seit dem vorigen Build.',
     'Folgefehler abschwächen',
     'Folgefehler',
     'Wahrscheinlich Folgefehler von Zeile %d (%s).',
     'Wahrscheinlich Folgefehler von %s, Zeile %d (%s).',
     'Davon %d wahrscheinliche Folgefehler.',
     ',',
     'Dauer der Builds, der älteste links (Linie: Median %s s)'),
    ('Compiler messages: %s',
     'Project',
     'Group by',
     'Unit',
     'Number',
     'Severity',
     'Search',
     'Errors',
     'Warnings',
     'Hints',
     'Only changes',
     'Message',
     'No.',
     'Place',
     'Platforms',
     'State',
     'History of the last %d builds',
     'Time',
     'Target',
     'Duration',
     'Result',
     'Errors',
     'Warnings',
     'Hints',
     'Go to place',
     'Close',
     'Compiler messages: There has been no build since the IDE started.',
     '(no file)',
     '(no number)',
     'Fatal errors',
     'Errors',
     'Warnings',
     'Hints',
     'Fixed since the previous build',
     '%s (%d)',
     'new',
     'fixed',
     'succeeded',
     'failed',
     '%d of %d messages. No comparison yet: this target has only one build.',
     '%d of %d messages, %d new, %d fixed since the build of %s.',
     '%s (%d)',
     'Fixed: the previous build still had this message.',
     'New since the previous build.',
     'Dim follow-up errors',
     'follow-up',
     'Probably a follow-up error of line %d (%s).',
     'Probably a follow-up error of %s, line %d (%s).',
     '%d of them probable follow-up errors.',
     '.',
     'Build durations, oldest on the left (line: median %s s)'));

class function TAtlasMessagesStrings.Text(AId: TAtlasMessagesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMessagesStrings.Fmt(AId: TAtlasMessagesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasMessagesStrings.Labels: TAtlasMessagesLabels;
begin
  Result := Default(TAtlasMessagesLabels);
  Result.NoUnit := Text(TAtlasMessagesTextId.NoUnit);
  Result.NoCode := Text(TAtlasMessagesTextId.NoCode);
  Result.Fatal := Text(TAtlasMessagesTextId.SeverityFatal);
  Result.Error := Text(TAtlasMessagesTextId.SeverityError);
  Result.Warning := Text(TAtlasMessagesTextId.SeverityWarning);
  Result.Hint := Text(TAtlasMessagesTextId.SeverityHint);
  Result.FixedGroup := Text(TAtlasMessagesTextId.FixedGroup);
  Result.GroupCaption := Text(TAtlasMessagesTextId.GroupCaption);
  Result.StateNew := Text(TAtlasMessagesTextId.StateNew);
  Result.StateFixed := Text(TAtlasMessagesTextId.StateFixed);
  Result.ResultOk := Text(TAtlasMessagesTextId.ResultOk);
  Result.ResultFailed := Text(TAtlasMessagesTextId.ResultFailed);
  Result.SummaryFirst := Text(TAtlasMessagesTextId.SummaryFirst);
  Result.SummaryCompared := Text(TAtlasMessagesTextId.SummaryCompared);
  Result.Place := Text(TAtlasMessagesTextId.Place);
  Result.HoverFixed := Text(TAtlasMessagesTextId.HoverFixed);
  Result.HoverNew := Text(TAtlasMessagesTextId.HoverNew);
  Result.StateFollowUp := Text(TAtlasMessagesTextId.StateFollowUp);
  Result.HoverFollowUp := Text(TAtlasMessagesTextId.HoverFollowUp);
  Result.HoverFollowUpIn := Text(TAtlasMessagesTextId.HoverFollowUpIn);
  Result.SummaryFollowUps := Text(TAtlasMessagesTextId.SummaryFollowUps);
end;

class function TAtlasMessagesStrings.Decimal: Char;
begin
  Result := Text(TAtlasMessagesTextId.DecimalMark)[1];
end;

end.
