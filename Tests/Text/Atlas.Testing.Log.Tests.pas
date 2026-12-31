unit Atlas.Testing.Log.Tests;

// Test der mitgelieferten Unit Atlas.Testing.Log (#2168): Zeilen der
// Seitendatei, wie sie der Logger schreibt, liest Atlas.IDE.Tests.Testing.Internals.Log genau so
// zurück; Seitendatei und Konsolenmarken stimmen auf beiden Seiten überein.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasTestingLogTests = class
  public
    [Test]
    procedure MultilineMessageBecomesSeveralLines;
    [Test]
    procedure LevelsAsKinds;
    [Test]
    procedure SameNamesAsAtlas;
    [Test]
    procedure WrittenLinesReadBackPerTest;
    [Test]
    procedure ResultLinesWithMessageAndStack;
    [Test]
    procedure ResultWithoutMessageIsOneLine;
    [Test]
    procedure ResultCodesMatchAtlas;
    [Test]
    procedure WrittenResultsReadBackAsPartialReport;
    [Test]
    procedure PhaseMarksMatchAtlas;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Testing.Log,
  Atlas.IDE.Tests.Testing.Internals.Log,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.Text.TestResults,
  Atlas.Tests.SourceText;

{ TAtlasTestingLogTests }

procedure TAtlasTestingLogTests.MultilineMessageBecomesSeveralLines;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasTestLogger.Lines(42, 'I', 'erste' + #13#10 + 'zweite' + #9 + 'Spalte');
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('42' + #9 + 'I' + #9 + 'erste', mLines[0]);
  Assert.AreEqual('42' + #9 + 'I' + #9 + 'zweite Spalte', mLines[1], 'Tabulator im Text als Leerzeichen');
  Assert.AreEqual(1, Integer(Length(TAtlasTestLogger.Lines(0, 'T-', ''))), 'leerer Text gibt eine Zeile');
end;

procedure TAtlasTestingLogTests.LevelsAsKinds;
begin
  Assert.AreEqual('I', TAtlasTestLogger.KindOf(TLogLevel.Information));
  Assert.AreEqual('W', TAtlasTestLogger.KindOf(TLogLevel.Warning));
  Assert.AreEqual('E', TAtlasTestLogger.KindOf(TLogLevel.Error));
end;

procedure TAtlasTestingLogTests.SameNamesAsAtlas;
begin
  Assert.AreEqual(TAtlasTestLog.SideFileOf('C:\Temp\bericht.xml'), TAtlasTestLogger.SideFileOf('C:\Temp\bericht.xml'));
  Assert.AreEqual(TAtlasTestLog.cFormat, TAtlasTestLogger.cFormat);
  Assert.AreEqual(TAtlasTestLog.cConsoleBegin, TAtlasTestLogger.cConsoleBegin);
  Assert.AreEqual(TAtlasTestLog.cConsoleEnd, TAtlasTestLogger.cConsoleEnd);
  Assert.AreEqual(TAtlasTestLog.cConsoleLog, TAtlasTestLogger.cConsoleLog);
end;

procedure TAtlasTestingLogTests.WrittenLinesReadBackPerTest;
const
  cTest = 'Kunden.Tests.TKundenTests.Laedt';
var
  mSide: string;
  mRun: TAtlasTestLogRun;
begin
  mSide := TTestSource.Lines(TAtlasTestLogger.Lines(0, 'A', TAtlasTestLogger.cFormat)) +
    TTestSource.Lines(TAtlasTestLogger.Lines(1, 'F+', 'Kunden.Tests.TKundenTests')) +
    TTestSource.Lines(TAtlasTestLogger.Lines(2, 'T+', cTest)) +
    TTestSource.Lines(TAtlasTestLogger.Lines(3, TAtlasTestLogger.KindOf(TLogLevel.Warning), 'Zeile 1' + #10 + 'Zeile 2')) +
    TTestSource.Lines(TAtlasTestLogger.Lines(4, 'T-', '')) + TTestSource.Lines(TAtlasTestLogger.Lines(5, 'F-', ''));
  mRun := TAtlasTestLog.Parse(mSide, '', 2000);
  Assert.IsTrue(mRun.HasLogger);
  Assert.AreEqual(2, TAtlasTestLog.CountOf(mRun, cTest));
  Assert.AreEqual<TAtlasTestLogLevel>(TAtlasTestLogLevel.Warning, mRun.Entries[mRun.IndexOf(cTest)].Lines[1].Level);
end;

procedure TAtlasTestingLogTests.ResultLinesWithMessageAndStack;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasTestLogger.ResultLines(7, 'F', 'erste' + #10 + 'zweite', 'Kunden.pas(42)');
  Assert.AreEqual(4, Integer(Length(mLines)));
  Assert.AreEqual('7' + #9 + 'R' + #9 + 'F', mLines[0]);
  Assert.AreEqual('7' + #9 + 'RM' + #9 + 'erste', mLines[1]);
  Assert.AreEqual('7' + #9 + 'RM' + #9 + 'zweite', mLines[2]);
  Assert.AreEqual('7' + #9 + 'RS' + #9 + 'Kunden.pas(42)', mLines[3]);
end;

procedure TAtlasTestingLogTests.ResultWithoutMessageIsOneLine;
begin
  Assert.AreEqual(1, Integer(Length(TAtlasTestLogger.ResultLines(7, 'P', '', ''))));
  Assert.AreEqual(0, Integer(Length(TAtlasTestLogger.ResultLines(7, '', 'ohne Ergebnis', ''))),
    'ohne Ergebnis schreibt der Logger nichts');
end;

procedure TAtlasTestingLogTests.ResultCodesMatchAtlas;
begin
  Assert.AreEqual(TAtlasTestLog.cResultPassed, TAtlasTestLogger.cResultPassed);
  Assert.AreEqual(TAtlasTestLog.cResultFailed, TAtlasTestLogger.cResultFailed);
  Assert.AreEqual(TAtlasTestLog.cResultError, TAtlasTestLogger.cResultError);
  Assert.AreEqual(TAtlasTestLog.cResultIgnored, TAtlasTestLogger.cResultIgnored);
  Assert.AreEqual(TAtlasTestLog.cResultLeak, TAtlasTestLogger.cResultLeak);
end;

procedure TAtlasTestingLogTests.PhaseMarksMatchAtlas;
begin
  // Ab Format 3 (#2619): Setup und TearDown getrennt, je Test und je Fixture.
  Assert.AreEqual(TAtlasTestLog.cKindSetupBegin, TAtlasTestLogger.cKindSetupFixtureBegin);
  Assert.AreEqual(TAtlasTestLog.cKindSetupEnd, TAtlasTestLogger.cKindSetupFixtureEnd);
  Assert.AreEqual(TAtlasTestLog.cKindTearDownFixtureBegin, TAtlasTestLogger.cKindTearDownFixtureBegin);
  Assert.AreEqual(TAtlasTestLog.cKindTearDownFixtureEnd, TAtlasTestLogger.cKindTearDownFixtureEnd);
  Assert.AreEqual(TAtlasTestLog.cKindTestSetupBegin, TAtlasTestLogger.cKindTestSetupBegin);
  Assert.AreEqual(TAtlasTestLog.cKindTestSetupEnd, TAtlasTestLogger.cKindTestSetupEnd);
  Assert.AreEqual(TAtlasTestLog.cKindTestTearDownBegin, TAtlasTestLogger.cKindTestTearDownBegin);
  Assert.AreEqual(TAtlasTestLog.cKindTestTearDownEnd, TAtlasTestLogger.cKindTestTearDownEnd);
end;

procedure TAtlasTestingLogTests.WrittenResultsReadBackAsPartialReport;
const
  cTest = 'Kunden.Tests.TKundenTests.Laedt';
var
  mSide: string;
  mPartial: TAtlasTestPartial;
begin
  mSide := TTestSource.Lines(TAtlasTestLogger.Lines(0, 'A', TAtlasTestLogger.cFormat)) +
    TTestSource.Lines(TAtlasTestLogger.Lines(1, 'F+', 'Kunden.Tests.TKundenTests')) +
    TTestSource.Lines(TAtlasTestLogger.Lines(2, 'T+', cTest)) +
    TTestSource.Lines(TAtlasTestLogger.ResultLines(30, TAtlasTestLogger.cResultFailed, 'Expected 3 but got 4', '')) +
    TTestSource.Lines(TAtlasTestLogger.Lines(31, 'T-', ''));
  mPartial := TAtlasTestHangs.Partial(mSide);
  Assert.IsTrue(mPartial.HasResults);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Failed, mPartial.Run.Cases[0].Outcome);
  Assert.AreEqual('3', mPartial.Run.Cases[0].Expected);
  Assert.AreEqual('4', mPartial.Run.Cases[0].Actual);
end;

end.
