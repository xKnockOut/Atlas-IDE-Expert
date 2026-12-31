unit Atlas.IDE.Tests.Testing.Internals.ResultBook.Tests;

// Tests des Ergebnisbuchs der Läufe einer Sitzung (#69, #2397): Ergebnisse über Läufe zusammenführen, hängende Tests
// je Testprojekt und die zuletzt fehlgeschlagenen Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.ResultBook;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestResultBookTests = class
  private
    FBook: TAtlasTestResultBook;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MergeKeepsResultsOfEarlierRuns;
    [Test]
    procedure MergeReplacesResultOfSameTest;
    /// <summary>Ohne Unit heißt der Test in zwei Fixtures gleich: Ein Lauf der einen lässt Ergebnis und Stand der
    /// anderen stehen.</summary>
    [Test]
    procedure MergeKeepsSameMethodOfOtherFixture;
    /// <summary>Lief die Methode ganz, verschwindet das rote Ergebnis eines umbenannten Falls.</summary>
    [Test]
    procedure WholeMethodDropsRenamedCase;
    /// <summary>Dasselbe für einen hängenden Fall.</summary>
    [Test]
    procedure WholeMethodEndsHangOfRenamedCase;
    /// <summary>Zu jedem Ergebnis gehört der Beginn seines Laufs; ohne Ergebnis 0 (#2053).</summary>
    [Test]
    procedure ResultKnowsTheCodeOfItsRun;
    [Test]
    procedure TallyCountsMergedResults;
    [Test]
    procedure HungOfIsEmptyForUnknownProject;
    [Test]
    procedure NoteHungIsFoundWithoutRegardToCase;
    [Test]
    procedure ResultEndsHang;
    [Test]
    procedure RunWithoutHungTestKeepsHang;
    [Test]
    procedure NewHangDropsAnsweredOnes;
    /// <summary>Hängt das TearDown der Fixture, haben ihre Tests schon ein Ergebnis: Sie hängt trotzdem.</summary>
    [Test]
    procedure HungFixtureStaysDespiteResultsBefore;
    [Test]
    procedure HangsOfProjectsAreSeparate;
    [Test]
    procedure FailedOfIsUnknownBeforeFirstRun;
    [Test]
    procedure NoteFailedIsFoundWithoutRegardToCase;
    [Test]
    procedure NoteFailedWithoutFailuresIsKnown;
    [Test]
    procedure TotalOfIsUnknownBeforeFirstWholeRun;
    [Test]
    procedure NoteTotalIsFoundWithoutRegardToCase;
    [Test]
    procedure NoteTotalReplacesEarlierDuration;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.Run;

const
  cProject = 'C:\Proj\Tests.dproj';
  cOther = 'C:\Proj\Other.dproj';
  cUnit = 'Kunden.Tests';
  cFixture = 'TKundenTests';
  /// <summary>Beginn eines Laufs.</summary>
  cRun = 46000.5;

function CaseOf(const AMethod: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := cUnit;
  Result.Fixture := cFixture;
  Result.Method := AMethod;
  Result.FullName := cUnit + '.' + cFixture + '.' + AMethod;
  Result.Outcome := AOutcome;
end;

function HungOf(const AMethod: string): TAtlasTestHung;
begin
  Result := Default(TAtlasTestHung);
  Result.Running.Kind := TAtlasTestRunningKind.Test;
  Result.Running.Name := cUnit + '.' + cFixture + '.' + AMethod;
  Result.Running.Fixture := cUnit + '.' + cFixture;
  Result.Seconds := 60;
end;

function KeyOf(const AMethod: string): TAtlasTestKey;
begin
  Result := Default(TAtlasTestKey);
  Result.Method := AMethod;
end;

procedure TAtlasTestResultBookTests.Setup;
begin
  FBook := TAtlasTestResultBook.Create;
end;

procedure TAtlasTestResultBookTests.TearDown;
begin
  FreeAndNil(FBook);
end;

procedure TAtlasTestResultBookTests.MergeKeepsResultsOfEarlierRuns;
begin
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], cRun);
  FBook.Merge(cProject, [CaseOf('Speichert', TTestOutcome.Failed)], cRun);
  Assert.AreEqual(2, Integer(Length(FBook.Cases)));
end;

procedure TAtlasTestResultBookTests.ResultKnowsTheCodeOfItsRun;
begin
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed), CaseOf('Speichert', TTestOutcome.Passed)], cRun);
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], cRun + 1);
  Assert.AreEqual(cRun + 1, Double(FBook.BuiltUtc(CaseOf('Laedt', TTestOutcome.Passed))), 0.0001);
  Assert.AreEqual(cRun, Double(FBook.BuiltUtc(CaseOf('Speichert', TTestOutcome.Passed))), 0.0001, 'nicht dabei');
  Assert.AreEqual(0.0, Double(FBook.BuiltUtc(CaseOf('Fremd', TTestOutcome.Passed))), 0.0001);
end;

/// <summary>Ergebnis des Falls ACase der Methode AMethod.</summary>
function TestCaseOf(const AMethod, ACase: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := CaseOf(AMethod, AOutcome);
  Result.CaseName := ACase;
  Result.FullName := Result.FullName + '.' + ACase;
end;

procedure TAtlasTestResultBookTests.MergeKeepsSameMethodOfOtherFixture;
var
  mCash, mBill: TTestCaseResult;
begin
  mCash := Default(TTestCaseResult);
  mCash.Fixture := 'TKasseTests';
  mCash.Method := 'Summe';
  mCash.FullName := 'Summe';
  mBill := mCash;
  mBill.Fixture := 'TRechnungTests';
  FBook.Merge(cProject, [mCash, mBill], cRun);
  FBook.Merge(cProject, [mBill], cRun + 1);
  Assert.AreEqual(2, Integer(Length(FBook.Cases)));
  Assert.AreEqual(cRun, Double(FBook.BuiltUtc(mCash)), 0.0001, 'lief nicht mit');
  Assert.AreEqual(cRun + 1, Double(FBook.BuiltUtc(mBill)), 0.0001);
end;

procedure TAtlasTestResultBookTests.WholeMethodDropsRenamedCase;
begin
  FBook.Merge(cProject, [TestCaseOf('Summe', 'Eins', TTestOutcome.Passed),
    TestCaseOf('Summe', 'Zwei', TTestOutcome.Failed), CaseOf('Laedt', TTestOutcome.Failed)], cRun);
  FBook.Merge(cProject, [TestCaseOf('Summe', 'Eins', TTestOutcome.Passed),
    TestCaseOf('Summe', 'Drei', TTestOutcome.Passed)], cRun + 1,
    TArray<string>.Create(cUnit + '.' + cFixture + '.Summe'));
  Assert.AreEqual(3, Integer(Length(FBook.Cases)));
  Assert.AreEqual('Laedt', FBook.Cases[0].Method, 'lief nicht mit');
  Assert.AreEqual('Eins', FBook.Cases[1].CaseName);
  Assert.AreEqual('Drei', FBook.Cases[2].CaseName);
end;

procedure TAtlasTestResultBookTests.WholeMethodEndsHangOfRenamedCase;
begin
  FBook.NoteHung(cProject, nil, HungOf('Summe.Zwei'));
  FBook.Merge(cProject, [TestCaseOf('Summe', 'Eins', TTestOutcome.Passed)], cRun);
  Assert.AreEqual(1, Integer(Length(FBook.HungOf(cProject))), 'ein anderer Fall lief');
  FBook.Merge(cProject, [TestCaseOf('Summe', 'Eins', TTestOutcome.Passed)], cRun,
    TArray<string>.Create(cUnit + '.' + cFixture + '.Summe'));
  Assert.AreEqual(0, Integer(Length(FBook.HungOf(cProject))));
end;

procedure TAtlasTestResultBookTests.MergeReplacesResultOfSameTest;
begin
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Failed)], cRun);
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], cRun);
  Assert.AreEqual(1, Integer(Length(FBook.Cases)));
  Assert.AreEqual(Ord(TTestOutcome.Passed), Ord(FBook.Cases[0].Outcome));
end;

procedure TAtlasTestResultBookTests.TallyCountsMergedResults;
var
  mTally: TAtlasTestTally;
begin
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed), CaseOf('Speichert', TTestOutcome.Failed)], cRun);
  mTally := FBook.TallyOf(cUnit, cFixture, [KeyOf('Laedt'), KeyOf('Speichert'), KeyOf('Loescht')], nil);
  Assert.AreEqual(3, mTally.Total);
  Assert.AreEqual(2, mTally.Ran);
  Assert.AreEqual(1, mTally.Passed);
  Assert.AreEqual(1, mTally.Failed);
end;

procedure TAtlasTestResultBookTests.HungOfIsEmptyForUnknownProject;
begin
  Assert.AreEqual(0, Integer(Length(FBook.HungOf(cProject))));
end;

procedure TAtlasTestResultBookTests.NoteHungIsFoundWithoutRegardToCase;
var
  mHung: TArray<TAtlasTestHung>;
begin
  FBook.NoteHung(cProject, nil, HungOf('Laedt'));
  mHung := FBook.HungOf(AnsiUpperCase(cProject));
  Assert.AreEqual(1, Integer(Length(mHung)));
  Assert.AreEqual(cUnit + '.' + cFixture + '.Laedt', mHung[0].Running.Name);
end;

procedure TAtlasTestResultBookTests.ResultEndsHang;
begin
  FBook.NoteHung(cProject, nil, HungOf('Laedt'));
  FBook.Merge(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], cRun);
  Assert.AreEqual(0, Integer(Length(FBook.HungOf(cProject))));
end;

procedure TAtlasTestResultBookTests.RunWithoutHungTestKeepsHang;
begin
  // Der Rest-Lauf (#2397) lässt den Hänger aus: Ohne sein Ergebnis hängt er weiter.
  FBook.NoteHung(cProject, nil, HungOf('Laedt'));
  FBook.Merge(cProject, [CaseOf('Speichert', TTestOutcome.Passed)], cRun);
  Assert.AreEqual(1, Integer(Length(FBook.HungOf(cProject))));
end;

procedure TAtlasTestResultBookTests.NewHangDropsAnsweredOnes;
var
  mHung: TArray<TAtlasTestHung>;
begin
  FBook.NoteHung(cProject, nil, HungOf('Laedt'));
  // Der nächste Lauf hat für den ersten Hänger ein Ergebnis, bevor der zweite Test hängt.
  FBook.NoteHung(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], HungOf('Speichert'));
  mHung := FBook.HungOf(cProject);
  Assert.AreEqual(1, Integer(Length(mHung)));
  Assert.AreEqual(cUnit + '.' + cFixture + '.Speichert', mHung[0].Running.Name);
end;

procedure TAtlasTestResultBookTests.HungFixtureStaysDespiteResultsBefore;
var
  mHung: TAtlasTestHung;
begin
  mHung := HungOf('Laedt');
  mHung.Running.Kind := TAtlasTestRunningKind.FixtureSetup;
  mHung.Running.Name := cUnit + '.' + cFixture;
  mHung.BuiltUtc := cRun;
  FBook.NoteHung(cProject, [CaseOf('Laedt', TTestOutcome.Passed)], mHung);
  Assert.AreEqual(1, Integer(Length(FBook.HungOf(cProject))));
  Assert.AreEqual(1, Integer(Length(FBook.Cases)), 'das Ergebnis davor zählt');
  Assert.AreEqual(cRun, Double(FBook.BuiltUtc(CaseOf('Laedt', TTestOutcome.Passed))), 0.0001);
end;

procedure TAtlasTestResultBookTests.HangsOfProjectsAreSeparate;
begin
  FBook.NoteHung(cProject, nil, HungOf('Laedt'));
  Assert.AreEqual(0, Integer(Length(FBook.HungOf(cOther))));
  FBook.Merge(cOther, [CaseOf('Laedt', TTestOutcome.Passed)], cRun);
  Assert.AreEqual(1, Integer(Length(FBook.HungOf(cProject))), 'das Ergebnis eines anderen Testprojekts zählt nicht');
end;

procedure TAtlasTestResultBookTests.FailedOfIsUnknownBeforeFirstRun;
var
  mNames: TArray<string>;
begin
  Assert.IsFalse(FBook.FailedOf(cProject, mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

procedure TAtlasTestResultBookTests.NoteFailedIsFoundWithoutRegardToCase;
var
  mNames: TArray<string>;
begin
  FBook.NoteFailed(cProject, ['Kunden.Tests.TKundenTests.Laedt']);
  Assert.IsTrue(FBook.FailedOf(AnsiLowerCase(cProject), mNames));
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('Kunden.Tests.TKundenTests.Laedt', mNames[0]);
  Assert.IsFalse(FBook.FailedOf(cOther, mNames), 'ein anderes Testprojekt');
end;

procedure TAtlasTestResultBookTests.NoteFailedWithoutFailuresIsKnown;
var
  mNames: TArray<string>;
begin
  // Ein grüner Lauf ist ein bekannter Stand: Er ersetzt die roten Tests, die Atlas vom letzten Start kennt.
  FBook.NoteFailed(cProject, ['Kunden.Tests.TKundenTests.Laedt']);
  FBook.NoteFailed(cProject, nil);
  Assert.IsTrue(FBook.FailedOf(cProject, mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
end;

procedure TAtlasTestResultBookTests.TotalOfIsUnknownBeforeFirstWholeRun;
begin
  Assert.AreEqual(Int64(0), FBook.TotalOf(cProject));
end;

procedure TAtlasTestResultBookTests.NoteTotalIsFoundWithoutRegardToCase;
begin
  FBook.NoteTotal(cProject, 41500);
  Assert.AreEqual(Int64(41500), FBook.TotalOf(AnsiUpperCase(cProject)));
  Assert.AreEqual(Int64(0), FBook.TotalOf(cOther), 'ein anderes Testprojekt');
end;

procedure TAtlasTestResultBookTests.NoteTotalReplacesEarlierDuration;
begin
  FBook.NoteTotal(cProject, 41500);
  FBook.NoteTotal(cProject, 900);
  Assert.AreEqual(Int64(900), FBook.TotalOf(cProject));
end;

end.
