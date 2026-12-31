/// <summary>Oberflächentexte von „Alle Kombinationen bauen“ auf Deutsch und Englisch (#553).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Matrix.Hosting.Texts;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.IDE.Build.Matrix.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasMatrixTextId = (
    Title, ColumnCombination, ColumnResult, ColumnDuration, ColumnErrors, ColumnWarnings, ColumnHints, ColumnOnlyHere,
    ColumnMark, ColumnSeverity, ColumnFile, ColumnLine, ColumnText, ResultOk, ResultFailed, ResultNotBuilt,
    ResultCancelled, ResultPending, ResultBuilding, MsgNoProject, MsgNothingSelected, MsgBusy, MsgRunning, MsgStarted,
    MsgCancelRequested, MsgDone, MsgDoneCancelled, StatusProgress, StatusTooltip, Note, NoteOnlyHere, Jump, Close,
    SeverityError, SeverityWarning, SeverityHint, MsgNoBuildRunner, ResultSkipped);

  TAtlasMatrixStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasMatrixTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMatrixTextId; const AArgs: array of const): string; static;
    /// <summary>Text der Meldung ANote des Ablaufs, mit Platzhaltern wie Format.</summary>
    class function NoteText(ANote: TAtlasMatrixNote): string; static;
    /// <summary>Ergebnis einer Zeile als Wort (Gebaut, Fehlgeschlagen, …).</summary>
    class function StateText(AState: TAtlasMatrixState): string; static;
    /// <summary>Art einer Meldung als Wort; '' für Info.</summary>
    class function SeverityText(ASeverity: TAtlasCompilerSeverity): string; static;
    /// <summary>Dauer in ganzen Sekunden, „12 s“ bzw. „1:05 min“; '' ohne Dauer.</summary>
    class function DurationText(ADurationMs: Int64): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMatrixTextId] of string = (
    ('Alle Kombinationen bauen',
     'Kombination',
     'Ergebnis',
     'Dauer',
     'Fehler',
     'Warnungen',
     'Hinweise',
     'Nur hier',
     '●',
     'Art',
     'Datei',
     'Zeile',
     'Meldung',
     'Gebaut',
     'Fehlgeschlagen',
     'Nicht gebaut',
     'Abgebrochen',
     'Wartet',
     'Läuft …',
     'Kein Projekt geöffnet, das sich bauen lässt',
     'Die Auswahl build.matrix nennt keine Kombination, die das Projekt kennt',
     'Es läuft schon ein Build; „Alle Kombinationen bauen“ wartet nicht darauf',
     'Alle Kombinationen bauen läuft schon',
     'Alle Kombinationen bauen: %d Kombinationen für %s',
     'Alle Kombinationen bauen: Abbruch nach dem laufenden Build',
     'Alle Kombinationen bauen: %d von %d ohne Fehler gebaut (%s)',
     'Alle Kombinationen bauen abgebrochen: %d von %d gebaut, %d ohne Fehler (%s)',
     'Alle bauen: %d/%d %s',
     'Alle Kombinationen bauen: %d von %d fertig, laufend %s. Klick bricht nach dem laufenden Build ab.',
     'Die Meldungen der gewählten Kombination; ● = kommt nur in dieser Kombination vor.',
     '%d Meldungen kommen nur in dieser Kombination vor.',
     'Zur Stelle',
     'Schließen',
     'Fehler',
     'Warnung',
     'Hinweis',
     'Es ist kein Modul Build-Pipeline da, das Builds ausführt',
     'Übersprungen'),
    ('Build all combinations',
     'Combination',
     'Result',
     'Duration',
     'Errors',
     'Warnings',
     'Hints',
     'Only here',
     '●',
     'Kind',
     'File',
     'Line',
     'Message',
     'Built',
     'Failed',
     'Not built',
     'Cancelled',
     'Waiting',
     'Running …',
     'No project that can be built is open',
     'The selection build.matrix names no combination the project knows',
     'A build is already running; "Build all combinations" does not wait for it',
     'Build all combinations is already running',
     'Build all combinations: %d combinations for %s',
     'Build all combinations: cancelling after the running build',
     'Build all combinations: %d of %d built without errors (%s)',
     'Build all combinations cancelled: %d of %d built, %d without errors (%s)',
     'Build all: %d/%d %s',
     'Build all combinations: %d of %d done, running %s. A click cancels after the running build.',
     'The messages of the selected combination; ● = occurs only in this combination.',
     '%d messages occur only in this combination.',
     'Go to place',
     'Close',
     'Error',
     'Warning',
     'Hint',
     'No Build pipeline module is available to run builds',
     'Skipped'));

const
  cNoteTexts: array[TAtlasMatrixNote] of TAtlasMatrixTextId = (TAtlasMatrixTextId.MsgRunning,
    TAtlasMatrixTextId.MsgNoProject, TAtlasMatrixTextId.MsgNothingSelected, TAtlasMatrixTextId.MsgBusy,
    TAtlasMatrixTextId.MsgStarted, TAtlasMatrixTextId.MsgCancelRequested, TAtlasMatrixTextId.MsgDone,
    TAtlasMatrixTextId.MsgDoneCancelled);
  cSecondMs = 1000;
  cMinuteMs = 60000;
  cSecondsPerMinute = 60;

{ TAtlasMatrixStrings }

class function TAtlasMatrixStrings.Text(AId: TAtlasMatrixTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMatrixStrings.Fmt(AId: TAtlasMatrixTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasMatrixStrings.NoteText(ANote: TAtlasMatrixNote): string;
begin
  Result := Text(cNoteTexts[ANote]);
end;

class function TAtlasMatrixStrings.StateText(AState: TAtlasMatrixState): string;
begin
  case AState of
    TAtlasMatrixState.Pending:
      Result := Text(TAtlasMatrixTextId.ResultPending);
    TAtlasMatrixState.Building:
      Result := Text(TAtlasMatrixTextId.ResultBuilding);
    TAtlasMatrixState.Succeeded:
      Result := Text(TAtlasMatrixTextId.ResultOk);
    TAtlasMatrixState.Failed:
      Result := Text(TAtlasMatrixTextId.ResultFailed);
    TAtlasMatrixState.NotBuilt:
      Result := Text(TAtlasMatrixTextId.ResultNotBuilt);
    TAtlasMatrixState.Cancelled:
      Result := Text(TAtlasMatrixTextId.ResultCancelled);
    TAtlasMatrixState.Skipped:
      Result := Text(TAtlasMatrixTextId.ResultSkipped);
  else
    Result := '';
  end;
end;

class function TAtlasMatrixStrings.SeverityText(ASeverity: TAtlasCompilerSeverity): string;
begin
  Result := '';
  case ASeverity of
    TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal:
      Result := Text(TAtlasMatrixTextId.SeverityError);
    TAtlasCompilerSeverity.Warning:
      Result := Text(TAtlasMatrixTextId.SeverityWarning);
    TAtlasCompilerSeverity.Hint:
      Result := Text(TAtlasMatrixTextId.SeverityHint);
  else
    Result := '';
  end;
end;

class function TAtlasMatrixStrings.DurationText(ADurationMs: Int64): string;
var
  mSeconds: Integer;
begin
  Result := '';
  if ADurationMs <= 0 then
  begin
    Exit;
  end;
  if ADurationMs < cMinuteMs then
  begin
    Result := IntToStr(Round(ADurationMs / cSecondMs)) + ' s';
    Exit;
  end;
  mSeconds := Integer((ADurationMs div cSecondMs) mod cSecondsPerMinute);
  Result := IntToStr(ADurationMs div cMinuteMs) + ':' + Format('%.2d', [mSeconds]) + ' min';
end;

end.
