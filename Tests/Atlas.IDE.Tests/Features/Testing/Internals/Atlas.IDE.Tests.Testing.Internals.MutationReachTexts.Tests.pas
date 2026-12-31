unit Atlas.IDE.Tests.Testing.Internals.MutationReachTexts.Tests;

// Texte des Mutationslaufs mit ausgewählten Tests (#2399): jede Id in beiden Sprachen mit gleichen Platzhaltern,
// Dauer, Zeile je Ausgang (ausgewählte Tests, alle Tests, ohne Abdeckung, ohne Zahl), Schlusszeilen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasMutationReachStringsTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure DurationInSecondsOrMinutes;
    [Test]
    procedure OutcomeNamesTheTests;
    [Test]
    procedure OutcomeWithoutCountIsLeftToTheOldLine;
    [Test]
    procedure UncoveredOutcomeSaysSo;
    [Test]
    procedure FinishedLineCountsUncovered;
    [Test]
    procedure SavingLineOnlyWhenSomethingWasSaved;
    [Test]
    procedure EnglishLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.MutationFlow,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.IDE.Tests.Testing.Internals.MutationReach,
  Atlas.IDE.Tests.Testing.Internals.MutationReachTexts,
  Atlas.IDE.Tests.Testing.Internals.MutationResults;

/// <summary>Mutant „&lt; → &lt;=“ in Zeile 14 der Routine Slowest.</summary>
function SampleJob: TAtlasMutationJob;
begin
  Result := Default(TAtlasMutationJob);
  Result.Mutant.Line := 14;
  Result.Mutant.Original := '<';
  Result.Mutant.Replacement := '<=';
  Result.Routine.Name := 'Slowest';
end;

/// <summary>Ausgang des ersten von 38 Mutanten mit ATests gelaufenen Tests in AFixtures Fixtures.</summary>
function SampleNote(AFilter: TAtlasMutationReachKind; ATests, AFixtures: Integer): TAtlasMutationNote;
begin
  Result := Default(TAtlasMutationNote);
  Result.Kind := TAtlasMutationNoteKind.Outcome;
  Result.Position := 0;
  Result.Total := 38;
  Result.Filter := AFilter;
  Result.Tests := ATests;
  Result.Fixtures := AFixtures;
  Result.Status := TAtlasMutationStatus.Killed;
end;

{ TAtlasMutationReachStringsTests }

procedure TAtlasMutationReachStringsTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasMutationReachStringsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasMutationReachStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMutationReachTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasMutationReachTextId) to High(TAtlasMutationReachTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasMutationReachStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasMutationReachStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasMutationReachStringsTests.DurationInSecondsOrMinutes;
begin
  Assert.AreEqual('0 s', TAtlasMutationReachStrings.Duration(0));
  Assert.AreEqual('3 s', TAtlasMutationReachStrings.Duration(2600), 'gerundet');
  Assert.AreEqual('59 s', TAtlasMutationReachStrings.Duration(59000));
  Assert.AreEqual('1:00 min', TAtlasMutationReachStrings.Duration(60000));
  Assert.AreEqual('2:12 min', TAtlasMutationReachStrings.Duration(132000));
  Assert.AreEqual('62:05 min', TAtlasMutationReachStrings.Duration(3725000));
end;

procedure TAtlasMutationReachStringsTests.OutcomeNamesTheTests;
begin
  Assert.AreEqual('Mutation 1/38: Slowest, Zeile 14: < → <= – 14 Tests (2 Fixtures) – erkannt',
    TAtlasMutationReachStrings.OutcomeLine(SampleNote(TAtlasMutationReachKind.Tests, 14, 2), SampleJob, 'erkannt'));
  Assert.AreEqual('Mutation 1/38: Slowest, Zeile 14: < → <= – 120 Tests – erkannt',
    TAtlasMutationReachStrings.OutcomeLine(SampleNote(TAtlasMutationReachKind.All, 120, 0), SampleJob, 'erkannt'));
end;

procedure TAtlasMutationReachStringsTests.OutcomeWithoutCountIsLeftToTheOldLine;
begin
  // Bau gescheitert oder Bericht unlesbar: keine Zahl, die Zeile der Meldung bleibt die bisherige.
  Assert.AreEqual('', TAtlasMutationReachStrings.OutcomeLine(SampleNote(TAtlasMutationReachKind.Tests, -1, 2),
    SampleJob, 'nicht übersetzbar'));
end;

procedure TAtlasMutationReachStringsTests.UncoveredOutcomeSaysSo;
var
  mNote: TAtlasMutationNote;
begin
  mNote := SampleNote(TAtlasMutationReachKind.None, -1, 0);
  mNote.Status := TAtlasMutationStatus.NoCoverage;
  mNote.Position := 30;
  Assert.AreEqual('Mutation 31/38: Slowest, Zeile 14: < → <= – kein Test erreicht die Routine – ohne Abdeckung',
    TAtlasMutationReachStrings.OutcomeLine(mNote, SampleJob, 'ohne Abdeckung'));
end;

procedure TAtlasMutationReachStringsTests.FinishedLineCountsUncovered;
var
  mNote: TAtlasMutationNote;
begin
  mNote := Default(TAtlasMutationNote);
  mNote.Totals.Killed := 30;
  mNote.Totals.TimedOut := 1;
  mNote.Totals.Survived := 3;
  mNote.Totals.NoCoverage := 4;
  mNote.Totals.Invalid := 1;
  Assert.AreEqual('Mutation: Durations.pas fertig: 31 erkannt, 3 überlebt, 4 ohne Abdeckung, 1 nicht bewertet, ' +
    'Mutation-Score 81 %.', TAtlasMutationReachStrings.FinishedLine(mNote, 'Durations.pas', '81 %'));
end;

procedure TAtlasMutationReachStringsTests.SavingLineOnlyWhenSomethingWasSaved;
var
  mNote: TAtlasMutationNote;
begin
  mNote := Default(TAtlasMutationNote);
  mNote.ElapsedMs := 132000;
  mNote.SavedMs := 72000;
  Assert.AreEqual('', TAtlasMutationReachStrings.SavingLine(mNote), 'alle Tests, nichts ausgelassen');
  mNote.Totals.NoCoverage := 4;
  mNote.Filtered := 31;
  Assert.AreEqual('Mutation: Dauer 2:12 min; ohne Abdeckung nicht gebaut: 4, nur mit den erreichenden Tests ' +
    'geprüft: 31; gespart etwa 1:12 min.', TAtlasMutationReachStrings.SavingLine(mNote));
  mNote.Totals.NoCoverage := 0;
  Assert.AreNotEqual('', TAtlasMutationReachStrings.SavingLine(mNote), 'ausgewählte Tests allein genügen');
end;

procedure TAtlasMutationReachStringsTests.EnglishLines;
var
  mNote: TAtlasMutationNote;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Mutation 1/38: Slowest, line 14: < → <= – 14 tests (2 fixtures) – killed',
    TAtlasMutationReachStrings.OutcomeLine(SampleNote(TAtlasMutationReachKind.Tests, 14, 2), SampleJob, 'killed'));
  mNote := SampleNote(TAtlasMutationReachKind.None, -1, 0);
  mNote.Status := TAtlasMutationStatus.NoCoverage;
  Assert.AreEqual('Mutation 1/38: Slowest, line 14: < → <= – no test reaches the routine – no coverage',
    TAtlasMutationReachStrings.OutcomeLine(mNote, SampleJob, 'no coverage'));
end;

end.
