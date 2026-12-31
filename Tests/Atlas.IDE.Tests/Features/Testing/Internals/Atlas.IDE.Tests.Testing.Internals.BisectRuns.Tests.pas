unit Atlas.IDE.Tests.Testing.Internals.BisectRuns.Tests;

// Tests des Speichers für die Suche nach dem Verursacher (#2400) ohne IDE: die Reihenfolge der letzten Läufe je
// Testprojekt, Vorgänger und Nachfolger des roten Zieltests, übersprungene Tests, die Grenze der gemerkten Läufe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestBisectRunsTests = class
  public
    [Test]
    procedure FindsPredecessorsAndSuccessorsInReportOrder;
    [Test]
    procedure SkippedTestsAreNotCandidates;
    [Test]
    procedure PrefersTheRunWithTheMostPredecessors;
    [Test]
    procedure NewestRunWinsAmongEquals;
    [Test]
    procedure GreenRunsOfTheTargetAreSkipped;
    [Test]
    procedure ProjectsAreNotMixed;
    [Test]
    procedure KeepsOnlyTheLastRuns;
    [Test]
    procedure RunsWithoutReportAreNotRemembered;
    [Test]
    procedure FirstFailedPicksTheFirstRedName;
    /// <summary>Gewählte Unit, Fixture oder Methode mit Fällen: der erste rote Test darunter, mit vollem Namen.
    /// </summary>
    [Test]
    [TestCase('Unit', 'U,U.B.B1')]
    [TestCase('Fixture', 'U.B,U.B.B1')]
    [TestCase('Methode', 'U.C.C1,U.C.C1.Gross')]
    [TestCase('FaelleInKlammern', 'U.D.D1;U.D.D1(1,2)', ';')]
    [TestCase('NurGanzeNamen', 'U.B.B,')]
    procedure FirstFailedFindsRedTestBelow(const AName, AExpected: string);
    [Test]
    procedure UnknownTargetIsNotFound;
    [Test]
    procedure VerdictTellsRedGreenAndMissing;
    [Test]
    procedure VerdictOfAnInvalidRunIsMissing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.BisectRuns;

const
  cProject = 'C:\Demo\Tests.dproj';

/// <summary>Lauf aus Einträgen „Name=ok“, „Name=rot“ bzw. „Name=skip“ in dieser Reihenfolge.</summary>
function Run(const AEntries: array of string): TTestRunResult;
var
  mEntry, mState: string;
  mCase: TTestCaseResult;
  mAt: Integer;
begin
  Result := Default(TTestRunResult);
  Result.Valid := True;
  for mEntry in AEntries do
  begin
    mAt := Pos('=', mEntry);
    mState := Copy(mEntry, mAt + 1, MaxInt);
    mCase := Default(TTestCaseResult);
    mCase.FullName := Copy(mEntry, 1, mAt - 1);
    mCase.Outcome := TTestOutcome.Passed;
    if mState = 'rot' then
    begin
      mCase.Outcome := TTestOutcome.Failed;
    end;
    if mState = 'skip' then
    begin
      mCase.Outcome := TTestOutcome.Skipped;
    end;
    Result.Cases := Result.Cases + [mCase];
  end;
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := string.Join(',', ANames);
end;

procedure TAtlasTestBisectRunsTests.FindsPredecessorsAndSuccessorsInReportOrder;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.A.A2=ok', 'U.B.B1=rot', 'U.B.B2=ok', 'U.C.C1=ok']));
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.AreEqual('U.A.A1,U.A.A2', Joined(mFound.Before));
    Assert.AreEqual('U.B.B2,U.C.C1', Joined(mFound.After));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.SkippedTestsAreNotCandidates;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=skip', 'U.A.A2=ok', 'U.B.B1=rot', 'U.B.B2=skip']));
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.AreEqual('U.A.A2', Joined(mFound.Before), 'Ignore läuft nicht');
    Assert.AreEqual('', Joined(mFound.After));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.PrefersTheRunWithTheMostPredecessors;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.A.A2=ok', 'U.B.B1=rot']));
    // „Fehlgeschlagene erneut ausführen“ ist der jüngere Lauf, aber kurz: Die Vorgänger stehen im längeren.
    mRuns.Remember(cProject, Run(['U.B.B0=rot', 'U.B.B1=rot']));
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.AreEqual('U.A.A1,U.A.A2', Joined(mFound.Before));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.NewestRunWinsAmongEquals;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.B.B1=rot']));
    mRuns.Remember(cProject, Run(['U.A.A9=ok', 'U.B.B1=rot']));
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.AreEqual('U.A.A9', Joined(mFound.Before));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.GreenRunsOfTheTargetAreSkipped;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.A.A2=ok', 'U.B.B1=rot']));
    // Der neuere Lauf (nur der Zieltest, grün) taugt nicht: Der Fehlschlag steht im älteren.
    mRuns.Remember(cProject, Run(['U.B.B1=ok']));
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.AreEqual('U.A.A1,U.A.A2', Joined(mFound.Before));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.ProjectsAreNotMixed;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember('C:\Other\Tests.dproj', Run(['U.A.A1=ok', 'U.B.B1=rot']));
    Assert.IsFalse(mRuns.Find(cProject, 'U.B.B1', mFound));
    Assert.IsTrue(mRuns.Find('c:\other\tests.dproj', 'U.B.B1', mFound), 'ohne Groß- und Kleinschreibung');
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.KeepsOnlyTheLastRuns;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
  mIndex: Integer;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.Old.O1=rot']));
    for mIndex := 1 to TAtlasTestBisectRuns.cMaxRuns do
    begin
      mRuns.Remember(cProject, Run(['U.A.A1=ok', Format('U.B.B%d=rot', [mIndex])]));
    end;
    Assert.IsFalse(mRuns.Find(cProject, 'U.Old.O1', mFound), 'der älteste Lauf ist vergessen');
    Assert.IsTrue(mRuns.Find(cProject, 'U.B.B1', mFound), 'der älteste der gemerkten bleibt');
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.RunsWithoutReportAreNotRemembered;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
  mRun: TTestRunResult;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRun := Run(['U.A.A1=ok', 'U.B.B1=rot']);
    mRun.Valid := False;
    mRuns.Remember(cProject, mRun);
    mRuns.Remember(cProject, Run([]));
    Assert.IsFalse(mRuns.Find(cProject, 'U.B.B1', mFound));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.FirstFailedPicksTheFirstRedName;
var
  mRuns: TAtlasTestBisectRuns;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.B.B1.Klein=ok', 'U.B.B1.Gross=rot']));
    Assert.AreEqual('U.B.B1.Gross', mRuns.FirstFailed(cProject, TArray<string>.Create('U.B.B1.Klein', 'U.B.B1.Gross')));
    Assert.AreEqual('', mRuns.FirstFailed(cProject, TArray<string>.Create('U.A.A1')), 'grün');
    Assert.AreEqual('', mRuns.FirstFailed(cProject, nil));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.FirstFailedFindsRedTestBelow(const AName, AExpected: string);
var
  mRuns: TAtlasTestBisectRuns;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.B.B1=rot', 'U.B.B2=rot', 'U.C.C1.Klein=ok', 'U.C.C1.Gross=rot',
      'U.D.D1(1,2)=rot']));
    Assert.AreEqual(AExpected, mRuns.FirstFailed(cProject, TArray<string>.Create(AName)));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.UnknownTargetIsNotFound;
var
  mRuns: TAtlasTestBisectRuns;
  mFound: TAtlasBisectCandidates;
begin
  mRuns := TAtlasTestBisectRuns.Create;
  try
    mRuns.Remember(cProject, Run(['U.A.A1=ok', 'U.B.B1=rot']));
    Assert.IsFalse(mRuns.Find(cProject, 'U.X.Nope', mFound));
    Assert.AreEqual(0, Integer(Length(mFound.Before)));
  finally
    mRuns.Free;
  end;
end;

procedure TAtlasTestBisectRunsTests.VerdictTellsRedGreenAndMissing;
var
  mRun: TTestRunResult;
begin
  mRun := Run(['U.A.A1=ok', 'U.B.B1=rot', 'U.C.C1=skip']);
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.B.B1') = TAtlasBisectVerdict.Red, 'rot');
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.A.A1') = TAtlasBisectVerdict.Green, 'grün');
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.C.C1') = TAtlasBisectVerdict.Missing, 'übersprungen');
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.D.D1') = TAtlasBisectVerdict.Missing, 'nicht im Bericht');
  mRun.Cases[0].Outcome := TTestOutcome.Error;
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.A.A1') = TAtlasBisectVerdict.Red, 'Fehler zählt als rot');
end;

procedure TAtlasTestBisectRunsTests.VerdictOfAnInvalidRunIsMissing;
var
  mRun: TTestRunResult;
begin
  mRun := Run(['U.B.B1=rot']);
  mRun.Valid := False;
  Assert.IsTrue(TAtlasTestBisectRuns.VerdictOf(mRun, 'U.B.B1') = TAtlasBisectVerdict.Missing);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestBisectRunsTests);

end.
