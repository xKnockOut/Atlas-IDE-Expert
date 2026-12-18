/// <summary>Texte des Mutationslaufs mit ausgewählten Tests auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Mutationslaufs mit ausgewählten Tests (#2399) auf Deutsch und Englisch: Zeilen der Meldungsansicht je
/// Mutant (mit der Zahl der gelaufenen Tests), „ohne Abdeckung“, die Schlusszeilen mit der gesparten Zeit und die
/// Beschriftungen der Einstellung tests.mutation.tests. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder
/// Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tests.Testing.MutationReachTexts;

interface

uses
  Atlas.IDE.Tests.Testing.MutationPlan,
  Atlas.IDE.Tests.Testing.MutationFlow;

{$SCOPEDENUMS ON}

type
  TAtlasMutationReachTextId = (
    // Mutant ohne Abdeckung; Zeile je Mutant mit ausgewählten Tests, mit allen Tests, ohne Abdeckung; Dauer in
    // Sekunden und in Minuten.
    StatusNoCoverage, OutcomeTests, OutcomeAll, OutcomeUncovered, DurationSeconds, DurationMinutes,
    // Schlusszeile mit Mutanten ohne Abdeckung; Dauer und gesparte Zeit; kein Test erreicht einen der Mutanten.
    FinishedUncovered, Saving, NothingToBuild,
    // Zuordnung der Tests: läuft, keine Antwort (alle Tests laufen).
    Mapping, MappingFailed,
    // Tooltip der Rinne mit Mutanten ohne Abdeckung.
    TipTitleUncovered,
    // Beschriftungen der Einstellung tests.mutation.tests (Feld und Werte).
    SettingTests, SettingReaching, SettingAll);

  TAtlasMutationReachStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasMutationReachTextId): string; static;
    /// <summary>Text AId in der aktuellen Sprache, mit AArgs formatiert.</summary>
    class function Fmt(AId: TAtlasMutationReachTextId; const AArgs: array of const): string; static;
    /// <summary>Dauer als „48 s“ bzw. „2:12 min“.</summary>
    class function Duration(AMilliseconds: Integer): string; static;
    /// <summary>Zeile eines Ausgangs: Mutant AJob mit AStatusText; je nach Meldung ANote mit ausgewählten Tests, allen
    /// (Zahl aus dem Bericht) oder ohne Abdeckung. Ohne Zahl der Tests: leer (die bisherige Zeile gilt).</summary>
    class function OutcomeLine(const ANote: TAtlasMutationNote; const AJob: TAtlasMutationJob;
      const AStatusText: string): string; static;
    /// <summary>Schlusszeile „fertig“ mit Mutanten ohne Abdeckung; AUnit ist der Name der Unit, AScore der Score als
    /// Text.</summary>
    class function FinishedLine(const ANote: TAtlasMutationNote; const AUnit, AScore: string): string; static;
    /// <summary>Zeile mit Dauer und gesparter Zeit; leer, wenn nichts gespart wurde (kein Mutant ohne Abdeckung, kein
    /// Test ausgewählt).</summary>
    class function SavingLine(const ANote: TAtlasMutationNote): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.MutationReach,
  Atlas.IDE.Tests.Testing.MutationResults;

const
  cMsPerSecond = 1000;
  cSecondsPerMinute = 60;

  cTexts: array[TAtlasLanguage, TAtlasMutationReachTextId] of string = (
    ('ohne Abdeckung',
     'Mutation %d/%d: %s, Zeile %d: %s → %s – %d Tests (%d Fixtures) – %s',
     'Mutation %d/%d: %s, Zeile %d: %s → %s – %d Tests – %s',
     'Mutation %d/%d: %s, Zeile %d: %s → %s – kein Test erreicht die Routine – %s',
     '%d s',
     '%d:%.2d min',
     'Mutation: %s fertig: %d erkannt, %d überlebt, %d ohne Abdeckung, %d nicht bewertet, Mutation-Score %s.',
     'Mutation: Dauer %s; ohne Abdeckung nicht gebaut: %d, nur mit den erreichenden Tests geprüft: %d; gespart ' +
       'etwa %s.',
     'Mutation: Kein Test erreicht diese Mutanten, es wird nichts gebaut.',
     'Mutation: Tests den Routinen zuordnen …',
     'Mutation: Die Zuordnung der Tests zu den Routinen ist nicht möglich (keine Antwort des Servers); es laufen ' +
       'alle Tests.',
     'Mutationslauf: %d erkannt, %d überlebt, %d ohne Abdeckung',
     'Tests je Mutant',
     'Nur die erreichenden Tests',
     'Alle Tests'),
    ('no coverage',
     'Mutation %d/%d: %s, line %d: %s → %s – %d tests (%d fixtures) – %s',
     'Mutation %d/%d: %s, line %d: %s → %s – %d tests – %s',
     'Mutation %d/%d: %s, line %d: %s → %s – no test reaches the routine – %s',
     '%d s',
     '%d:%.2d min',
     'Mutation: %s done: %d killed, %d survived, %d without coverage, %d not rated, mutation score %s.',
     'Mutation: duration %s; not built for lack of coverage: %d, checked with the reaching tests only: %d; saved ' +
       'about %s.',
     'Mutation: No test reaches these mutants, nothing is built.',
     'Mutation: assigning tests to the routines …',
     'Mutation: The tests cannot be assigned to the routines (no answer from the server); all tests run.',
     'Mutation run: %d killed, %d survived, %d without coverage',
     'Tests per mutant',
     'Only the reaching tests',
     'All tests'));

{ TAtlasMutationReachStrings }

class function TAtlasMutationReachStrings.Text(AId: TAtlasMutationReachTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMutationReachStrings.Fmt(AId: TAtlasMutationReachTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasMutationReachStrings.Duration(AMilliseconds: Integer): string;
var
  mSeconds: Integer;
begin
  mSeconds := (AMilliseconds + cMsPerSecond div 2) div cMsPerSecond;
  if mSeconds < cSecondsPerMinute then
  begin
    Result := Fmt(TAtlasMutationReachTextId.DurationSeconds, [mSeconds]);
  end
  else
  begin
    Result := Fmt(TAtlasMutationReachTextId.DurationMinutes, [mSeconds div cSecondsPerMinute,
      mSeconds mod cSecondsPerMinute]);
  end;
end;

class function TAtlasMutationReachStrings.OutcomeLine(const ANote: TAtlasMutationNote; const AJob: TAtlasMutationJob;
  const AStatusText: string): string;
begin
  Result := '';
  if ANote.Status = TAtlasMutationStatus.NoCoverage then
  begin
    Result := Fmt(TAtlasMutationReachTextId.OutcomeUncovered, [ANote.Position + 1, ANote.Total, AJob.Routine.Name,
      AJob.Mutant.Line, AJob.Mutant.Original, AJob.Mutant.Replacement, AStatusText]);
  end
  else if ANote.Tests < 0 then
  begin
    Exit;
  end
  else if ANote.Filter = TAtlasMutationReachKind.Tests then
  begin
    Result := Fmt(TAtlasMutationReachTextId.OutcomeTests, [ANote.Position + 1, ANote.Total, AJob.Routine.Name,
      AJob.Mutant.Line, AJob.Mutant.Original, AJob.Mutant.Replacement, ANote.Tests, ANote.Fixtures, AStatusText]);
  end
  else
  begin
    Result := Fmt(TAtlasMutationReachTextId.OutcomeAll, [ANote.Position + 1, ANote.Total, AJob.Routine.Name,
      AJob.Mutant.Line, AJob.Mutant.Original, AJob.Mutant.Replacement, ANote.Tests, AStatusText]);
  end;
end;

class function TAtlasMutationReachStrings.FinishedLine(const ANote: TAtlasMutationNote;
  const AUnit, AScore: string): string;
begin
  Result := Fmt(TAtlasMutationReachTextId.FinishedUncovered, [AUnit, ANote.Totals.Killed + ANote.Totals.TimedOut,
    ANote.Totals.Survived, ANote.Totals.NoCoverage, ANote.Totals.BuildFailed + ANote.Totals.Invalid, AScore]);
end;

class function TAtlasMutationReachStrings.SavingLine(const ANote: TAtlasMutationNote): string;
begin
  Result := '';
  if (ANote.Totals.NoCoverage = 0) and (ANote.Filtered = 0) then
  begin
    Exit;
  end;
  Result := Fmt(TAtlasMutationReachTextId.Saving, [Duration(ANote.ElapsedMs), ANote.Totals.NoCoverage,
    ANote.Filtered, Duration(ANote.SavedMs)]);
end;

end.
