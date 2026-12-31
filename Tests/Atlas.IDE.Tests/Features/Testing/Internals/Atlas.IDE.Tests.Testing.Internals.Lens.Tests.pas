unit Atlas.IDE.Tests.Testing.Internals.Lens.Tests;

// Tests der Code Lens „Test ausführen“ (#69, #585) und der Marke „getestet von“
// (#1778) ohne IDE: Marken einer Testunit, Art und Beschriftung, Farbe nach dem
// Stand.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestLensTests = class
  public
    [Test]
    procedure MarksForFixtureTestsAndCases;
    [Test]
    procedure SeriesStatusMixesToPartial;
    [Test]
    procedure CaptionSwitches;
    [Test]
    procedure ToneFollowsStatusWarnAndStale;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Lens;

function Sample: TArray<string>;
begin
  Result := [
    'unit Rechner.Tests;',                                      // 0
    'interface',                                                // 1
    'uses DUnitX.TestFramework;',                               // 2
    'type',                                                     // 3
    '  [TestFixture]',                                          // 4
    '  TRechnerTests = class',                                  // 5
    '  public',                                                 // 6
    '    [Test]',                                               // 7
    '    procedure Addiert;',                                   // 8
    '    [TestCase(''Klein'', ''1,2,3'')]',                     // 9
    '    [TestCase(''Gross'', ''10,20,30'')]',                  // 10
    '    procedure Summe(A, B, C: Integer);',                   // 11
    '  end;',                                                   // 12
    'implementation',                                           // 13
    'procedure TRechnerTests.Addiert;',                         // 14
    'begin',                                                    // 15
    'end;',                                                     // 16
    'procedure TRechnerTests.Summe(A, B, C: Integer);',         // 17
    'begin',                                                    // 18
    'end;',                                                     // 19
    'end.'];                                                    // 20
end;

function Series(ARunning, APassed, AFailed: Boolean): TAtlasTestSeriesMark;
begin
  Result := Default(TAtlasTestSeriesMark);
  Result.Running := ARunning;
  Result.AnyPassed := APassed;
  Result.AnyFailed := AFailed;
end;

{ TAtlasTestLensTests }

procedure TAtlasTestLensTests.MarksForFixtureTestsAndCases;
var
  mMarks: TArray<TAtlasTestLensMark>;
begin
  mMarks := TAtlasTestLens.Marks(TDUnitXSource.Scan(Sample));
  // Fixture, Addiert, Summe (alle Fälle), Klein, Gross.
  Assert.AreEqual(5, Integer(Length(mMarks)));
  Assert.AreEqual<TAtlasTestLensKind>(TAtlasTestLensKind.Fixture,
    TAtlasTestLens.KindOf(mMarks[0].Selection));
  Assert.AreEqual(3, Integer(Length(mMarks[0].Expected)), 'die Fixture ergibt alle Tests');
  Assert.AreEqual<TAtlasTestLensKind>(TAtlasTestLensKind.Test,
    TAtlasTestLens.KindOf(mMarks[1].Selection));
  Assert.AreEqual('Addiert', mMarks[1].Selection.Method);
  Assert.AreEqual<TAtlasTestLensKind>(TAtlasTestLensKind.Test,
    TAtlasTestLens.KindOf(mMarks[2].Selection));
  Assert.AreEqual('Summe', mMarks[2].Selection.Method);
  Assert.AreEqual(2, TAtlasTestLens.CaseCount(mMarks[2].Selection, mMarks[2].Expected));
  Assert.AreEqual<TAtlasTestLensKind>(TAtlasTestLensKind.TestCase,
    TAtlasTestLens.KindOf(mMarks[3].Selection));
  Assert.AreEqual(9, mMarks[3].Line);
  Assert.AreEqual('Klein', mMarks[3].Selection.CaseName);
  Assert.AreEqual(0, TAtlasTestLens.CaseCount(mMarks[3].Selection, mMarks[3].Expected), 'ein Fall zählt nicht');
  Assert.AreEqual(10, mMarks[4].Line);
  Assert.AreEqual(1, Integer(Length(mMarks[4].Expected)));
  Assert.AreEqual(0, TAtlasTestLens.CaseCount(mMarks[0].Selection, mMarks[0].Expected), 'Fixture ohne Fälle');
end;

procedure TAtlasTestLensTests.SeriesStatusMixesToPartial;
begin
  Assert.AreEqual<TAtlasTestStatus>(TAtlasTestStatus.Unknown,
    TAtlasTestLens.SeriesStatus(Series(True, True, True)), 'läuft');
  Assert.AreEqual<TAtlasTestStatus>(TAtlasTestStatus.Partial,
    TAtlasTestLens.SeriesStatus(Series(False, True, True)), 'gemischt');
  Assert.AreEqual<TAtlasTestStatus>(TAtlasTestStatus.Failed,
    TAtlasTestLens.SeriesStatus(Series(False, False, True)));
  Assert.AreEqual<TAtlasTestStatus>(TAtlasTestStatus.Passed,
    TAtlasTestLens.SeriesStatus(Series(False, True, False)));
end;

procedure TAtlasTestLensTests.CaptionSwitches;
begin
  Assert.AreEqual(500, TAtlasTestLens.SlowLimit(TAtlasTestStatus.Passed, False, 500));
  Assert.AreEqual(0, TAtlasTestLens.SlowLimit(TAtlasTestStatus.Failed, False, 500), 'rot ist nie langsam');
  Assert.AreEqual(0, TAtlasTestLens.SlowLimit(TAtlasTestStatus.Passed, True, 500), 'veraltet ist nie langsam');
  Assert.IsTrue(TAtlasTestLens.ShowsLeak(1, TAtlasTestStatus.Passed));
  Assert.IsFalse(TAtlasTestLens.ShowsLeak(0, TAtlasTestStatus.Passed));
  Assert.IsFalse(TAtlasTestLens.ShowsLeak(2, TAtlasTestStatus.Failed));
  Assert.IsTrue(TAtlasTestLens.Comparable(TAtlasTestStatus.Failed, False));
  Assert.IsFalse(TAtlasTestLens.Comparable(TAtlasTestStatus.Failed, True));
  Assert.IsFalse(TAtlasTestLens.Comparable(TAtlasTestStatus.Passed, False));
end;

procedure TAtlasTestLensTests.ToneFollowsStatusWarnAndStale;
const
  cDefault = TAtlasTestLensTone.Accent;
begin
  Assert.AreEqual<TAtlasTestLensTone>(cDefault, TAtlasTestLens.Tone(cDefault, TAtlasTestStatus.Unknown, False,
    False));
  Assert.AreEqual<TAtlasTestLensTone>(TAtlasTestLensTone.Failed, TAtlasTestLens.Tone(cDefault,
    TAtlasTestStatus.Failed, False, False));
  Assert.AreEqual<TAtlasTestLensTone>(TAtlasTestLensTone.Passed, TAtlasTestLens.Tone(cDefault,
    TAtlasTestStatus.Passed, False, False));
  Assert.AreEqual<TAtlasTestLensTone>(TAtlasTestLensTone.Warn, TAtlasTestLens.Tone(cDefault,
    TAtlasTestStatus.Partial, False, False));
  Assert.AreEqual<TAtlasTestLensTone>(TAtlasTestLensTone.Warn, TAtlasTestLens.Tone(cDefault,
    TAtlasTestStatus.Passed, True, False), 'langsam, Leck oder wackelt');
  Assert.AreEqual<TAtlasTestLensTone>(TAtlasTestLensTone.Muted, TAtlasTestLens.Tone(cDefault,
    TAtlasTestStatus.Failed, True, True), 'veraltet gewinnt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestLensTests);

end.
