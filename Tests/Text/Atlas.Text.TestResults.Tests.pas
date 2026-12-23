unit Atlas.Text.TestResults.Tests;

// Tests des Lesens von DUnitX-Berichten (#69): NUnit 2 (Logger der Vorlage
// von RAD Studio) mit Namensräumen, Fixtures, Testfällen, Fehlschlag, Fehler
// und Ignoriert; NUnit 3; JUnit; erwarteter und tatsächlicher Wert; Zeiten mit
// Komma; kein Bericht; Dauer als Text und die langsamsten Tests (#1772);
// Leckmeldungen des Leckmonitors (#1774); Namen relativ zur Fixture, wie
// der NUnit-Logger von DUnitX sie schreibt, mit [TestCase]-Fällen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestResultsTests = class
  public
    [Test]
    procedure ReadsNUnit2Report;
    [Test]
    procedure SplitsNamesWithDottedUnit;
    [Test]
    procedure ReadsDUnitXNamesRelativeToFixture;
    [Test]
    procedure ReadsExpectedAndActual;
    [Test]
    procedure ReadsNUnit3Report;
    [Test]
    procedure ReadsJUnitReport;
    /// <summary>Der JUnit-Logger von DUnitX nennt die Unit nur an der umgebenden testsuite.</summary>
    [Test]
    procedure TakesJUnitUnitFromTheSuite;
    /// <summary>Eine testsuite, deren Name keine Unit ist, ergibt keine.</summary>
    [Test]
    procedure IgnoresJUnitSuitesThatAreNoUnit;
    /// <summary>Ohne Unit im Bericht nennt der Fall die Namespace-Suiten um seine Fixture.</summary>
    [Test]
    procedure KeepsNamespacesWithoutUnit;
    [Test]
    procedure CommaSecondsAndInvalid;
    [Test]
    procedure NotAReport;
    [Test]
    procedure DurationTextInMsAndSeconds;
    [Test]
    procedure SlowestSortedAndLimited;
    [Test]
    procedure ReadsLeaksFromNUnitAndJUnit;
    [Test]
    procedure LeakBytesOnlyFromTheLeakMessage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults;

const
  cNUnit2 =
    '<?xml version="1.0" encoding="UTF-8"?>'#13#10 +
    '<test-results name="Rechner.Tests.exe" total="4" errors="1" failures="1" ignored="1" date="2026-10-16" ' +
      'time="10:00:00">'#13#10 +
    '  <environment nunit-version="DUnitX"/>'#13#10 +
    '  <test-suite type="Assembly" name="Rechner.Tests.exe" executed="true" result="Failure" time="1.250">'#13#10 +
    '    <results>'#13#10 +
    '      <test-suite type="Namespace" name="Rechner" executed="true" result="Failure" time="1.2">'#13#10 +
    '        <results>'#13#10 +
    '          <test-suite type="TestFixture" name="TRechnerTests" executed="true" result="Failure" time="1.2">'#13#10 +
    '            <results>'#13#10 +
    '              <test-case name="Rechner.Tests.TRechnerTests.Addiert" executed="True" result="Success" ' +
                     'success="True" time="0.010" asserts="1"/>'#13#10 +
    '              <test-case name="Rechner.Tests.TRechnerTests.Summe.Gross" executed="True" result="Failure" ' +
                     'success="False" time="0.020">'#13#10 +
    '                <failure>'#13#10 +
    '                  <message><![CDATA[Expected 30 but got 31 ]]></message>'#13#10 +
    '                  <stack-trace><![CDATA[Rechner.Tests.pas:35]]></stack-trace>'#13#10 +
    '                </failure>'#13#10 +
    '              </test-case>'#13#10 +
    '              <test-case name="Rechner.Tests.TRechnerTests.Teilt" executed="True" result="Error" ' +
                     'success="False" time="0.005">'#13#10 +
    '                <failure><message>EZeroDivide: Division durch &lt;0&gt;</message></failure>'#13#10 +
    '              </test-case>'#13#10 +
    '              <test-case name="Rechner.Tests.TRechnerTests.Spaeter" executed="False" result="Ignored">'#13#10 +
    '                <reason><message>später</message></reason>'#13#10 +
    '              </test-case>'#13#10 +
    '            </results>'#13#10 +
    '          </test-suite>'#13#10 +
    '        </results>'#13#10 +
    '      </test-suite>'#13#10 +
    '    </results>'#13#10 +
    '  </test-suite>'#13#10 +
    '</test-results>';

  // So schreibt TDUnitXXMLNUnitFileLogger: test-case name ist ITest.Name (relativ zur Fixture).
  cDUnitXNUnit =
    '<?xml version="1.0" encoding="UTF-8"?>'#13#10 +
    '<test-results name="Rechner.Tests.exe" total="5" errors="0" failures="0" ignored="0">'#13#10 +
    '  <test-suite type="Assembly" name="Rechner.Tests.exe" executed="true" result="Success" time="0.100">'#13#10 +
    '    <results>'#13#10 +
    '      <test-suite type="Namespace" name="Rechner" executed="true" result="Success" time="0.1">'#13#10 +
    '        <results>'#13#10 +
    '          <test-suite type="Namespace" name="Tests" executed="true" result="Success" time="0.1">'#13#10 +
    '            <results>'#13#10 +
    '              <test-suite type="Fixture" name="TRechnerTests" executed="True" result="Success" ' +
                     'time="0.1">'#13#10 +
    '                <results>'#13#10 +
    '                  <test-case name="Addiert" executed="True" result="Success" time="0.010"/>'#13#10 +
    '                  <test-case name="Summe.Gross" executed="True" result="Success" time="0.010"/>'#13#10 +
    '                  <test-case name="Summe.Klein" executed="True" result="Success" time="0.010"/>'#13#10 +
    '                  <test-case name="Teilt.Fall 1.5" executed="True" result="Success" time="0.010"/>'#13#10 +
    '                  <test-case name="Mal(1.5, 2)" executed="True" result="Success" time="0.010"/>'#13#10 +
    '                </results>'#13#10 +
    '              </test-suite>'#13#10 +
    '            </results>'#13#10 +
    '          </test-suite>'#13#10 +
    '        </results>'#13#10 +
    '      </test-suite>'#13#10 +
    '    </results>'#13#10 +
    '  </test-suite>'#13#10 +
    '</test-results>';

{ TTestResultsTests }

procedure TTestResultsTests.ReadsNUnit2Report;
var
  mRun: TTestRunResult;
  mFailures: TArray<TTestCaseResult>;
begin
  mRun := TTestResults.Parse(cNUnit2);
  Assert.IsTrue(mRun.Valid);
  Assert.AreEqual('nunit2', mRun.Format);
  Assert.AreEqual(4, mRun.Total);
  Assert.AreEqual(1, mRun.Count(TTestOutcome.Passed));
  Assert.AreEqual(1, mRun.Count(TTestOutcome.Failed));
  Assert.AreEqual(1, mRun.Count(TTestOutcome.Error));
  Assert.AreEqual(1, mRun.Count(TTestOutcome.Skipped));
  Assert.AreEqual(Int64(1250), mRun.DurationMs, 'Dauer der äußersten Suite');
  Assert.IsFalse(mRun.AllPassed);
  mFailures := mRun.Failures;
  Assert.AreEqual(2, Integer(Length(mFailures)));
  Assert.AreEqual('Summe', mFailures[0].Method);
  Assert.AreEqual('Gross', mFailures[0].CaseName);
  Assert.AreEqual('Rechner.Tests.pas:35', mFailures[0].StackTrace);
  Assert.AreEqual(Int64(20), mFailures[0].DurationMs);
  Assert.AreEqual('EZeroDivide: Division durch <0>', mFailures[1].Message);
  Assert.IsFalse(mFailures[1].HasValues);
  Assert.AreEqual('später', mRun.Cases[3].Message, 'Grund des Ignorierens');
end;

procedure TTestResultsTests.SplitsNamesWithDottedUnit;
var
  mRun: TTestRunResult;
  mUnitName, mFixture, mMethod, mCaseName: string;
begin
  mRun := TTestResults.Parse(cNUnit2);
  Assert.AreEqual('Rechner.Tests', mRun.Cases[0].UnitName, 'Unit mit Punkt über die Fixture der Suite');
  Assert.AreEqual('TRechnerTests', mRun.Cases[0].Fixture);
  Assert.AreEqual('Addiert', mRun.Cases[0].Method);
  Assert.AreEqual('', mRun.Cases[0].CaseName);
  TTestResults.SplitName('A.B.TFix.M.Fall', 'tfix', mUnitName, mFixture, mMethod, mCaseName);
  Assert.AreEqual('A.B', mUnitName);
  Assert.AreEqual('TFix', mFixture, 'Schreibweise aus dem Namen');
  Assert.AreEqual('M', mMethod);
  Assert.AreEqual('Fall', mCaseName);
  TTestResults.SplitName('A.B.TFix.M', '', mUnitName, mFixture, mMethod, mCaseName);
  Assert.AreEqual('A.B', mUnitName, 'ohne Fixture: die letzten beiden Teile');
  Assert.AreEqual('TFix', mFixture);
  Assert.AreEqual('M', mMethod);
  TTestResults.SplitName('Einzeln', '', mUnitName, mFixture, mMethod, mCaseName);
  Assert.AreEqual('Einzeln', mMethod);
end;

procedure TTestResultsTests.ReadsDUnitXNamesRelativeToFixture;
var
  mRun: TTestRunResult;
  mCase: TTestCaseResult;
begin
  mRun := TTestResults.Parse(cDUnitXNUnit);
  Assert.AreEqual(5, mRun.Total);
  for mCase in mRun.Cases do
  begin
    Assert.AreEqual('TRechnerTests', mCase.Fixture, 'Fixture aus der Suite: ' + mCase.FullName);
  end;
  Assert.AreEqual('Addiert', mRun.Cases[0].Method);
  Assert.AreEqual('', mRun.Cases[0].CaseName);
  Assert.AreEqual('Summe', mRun.Cases[1].Method);
  Assert.AreEqual('Gross', mRun.Cases[1].CaseName);
  Assert.AreEqual('Summe', mRun.Cases[2].Method);
  Assert.AreEqual('Klein', mRun.Cases[2].CaseName);
  Assert.AreEqual('Teilt', mRun.Cases[3].Method);
  Assert.AreEqual('Fall 1.5', mRun.Cases[3].CaseName, 'Punkt im Fallnamen');
  Assert.AreEqual('Mal', mRun.Cases[4].Method);
  Assert.AreEqual('(1.5, 2)', mRun.Cases[4].CaseName, 'Fall aus Werten');
end;

procedure TTestResultsTests.ReadsExpectedAndActual;
var
  mRun: TTestRunResult;
  mExpected, mActual: string;
begin
  mRun := TTestResults.Parse(cNUnit2);
  Assert.IsTrue(mRun.Cases[1].HasValues);
  Assert.AreEqual('30', mRun.Cases[1].Expected);
  Assert.AreEqual('31', mRun.Cases[1].Actual);
  Assert.IsTrue(TTestResults.SplitValues('Expected "abc" but got "abd"', mExpected, mActual));
  Assert.AreEqual('abc', mExpected);
  Assert.AreEqual('abd', mActual);
  Assert.IsTrue(TTestResults.SplitValues('  Expected: 3'#13#10'  But was:  4'#13#10'at x', mExpected, mActual));
  Assert.AreEqual('3', mExpected);
  Assert.AreEqual('4', mActual);
  Assert.IsTrue(TTestResults.SplitValues('Expected <1> but got <2>', mExpected, mActual));
  Assert.AreEqual('1', mExpected);
  Assert.AreEqual('2', mActual);
  Assert.IsFalse(TTestResults.SplitValues('Condition is not True', mExpected, mActual));
  Assert.AreEqual('', mExpected);
end;

procedure TTestResultsTests.ReadsNUnit3Report;
var
  mRun: TTestRunResult;
begin
  mRun := TTestResults.Parse(
    '<test-run total="3" duration="0.5">' +
    '<test-suite type="TestFixture" name="TT" fullname="U.TT">' +
    '<test-case fullname="U.TT.A" name="A" result="Passed" duration="0.1"/>' +
    '<test-case fullname="U.TT.B" name="B" result="Failed" label="Error" duration="0.2">' +
      '<failure><message>Zugriffsverletzung</message></failure></test-case>' +
    '<test-case fullname="U.TT.C" name="C" result="Skipped"/>' +
    '</test-suite></test-run>');
  Assert.IsTrue(mRun.Valid);
  Assert.AreEqual('nunit3', mRun.Format);
  Assert.AreEqual(Int64(500), mRun.DurationMs);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Passed, mRun.Cases[0].Outcome);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Error, mRun.Cases[1].Outcome);
  Assert.AreEqual('Zugriffsverletzung', mRun.Cases[1].Message);
  Assert.AreEqual('U', mRun.Cases[1].UnitName);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Skipped, mRun.Cases[2].Outcome);
end;

procedure TTestResultsTests.ReadsJUnitReport;
var
  mRun: TTestRunResult;
begin
  mRun := TTestResults.Parse(
    '<?xml version="1.0"?>' +
    '<testsuites time="0,75">' +
    '<testsuite name="Rechner.Tests.TRechnerTests" tests="4">' +
    '<testcase classname="Rechner.Tests.TRechnerTests" name="Addiert" time="0.25"/>' +
    '<testcase classname="Rechner.Tests.TRechnerTests" name="Summe.Klein" time="0.25">' +
      '<failure message="Expected 3 but got 4" type="ETestFailure">Aufrufliste</failure></testcase>' +
    '<testcase classname="Rechner.Tests.TRechnerTests" name="Teilt"><error>EZeroDivide' + #10 +
      'bei Zeile 7</error></testcase>' +
    '<testcase classname="Rechner.Tests.TRechnerTests" name="Spaeter"><skipped message="später"/></testcase>' +
    '</testsuite></testsuites>');
  Assert.IsTrue(mRun.Valid);
  Assert.AreEqual('junit', mRun.Format);
  Assert.AreEqual(4, mRun.Total);
  Assert.AreEqual(Int64(750), mRun.DurationMs);
  Assert.AreEqual('Rechner.Tests', mRun.Cases[1].UnitName);
  Assert.AreEqual('TRechnerTests', mRun.Cases[1].Fixture);
  Assert.AreEqual('Summe', mRun.Cases[1].Method);
  Assert.AreEqual('Klein', mRun.Cases[1].CaseName);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Failed, mRun.Cases[1].Outcome);
  Assert.AreEqual('3', mRun.Cases[1].Expected);
  Assert.AreEqual('4', mRun.Cases[1].Actual);
  Assert.AreEqual('Aufrufliste', mRun.Cases[1].StackTrace);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Error, mRun.Cases[2].Outcome);
  Assert.AreEqual('EZeroDivide', mRun.Cases[2].Message, 'erste Zeile ohne Attribut');
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Skipped, mRun.Cases[3].Outcome);
  Assert.AreEqual('später', mRun.Cases[3].Message);
end;

procedure TTestResultsTests.TakesJUnitUnitFromTheSuite;
var
  mRun: TTestRunResult;
begin
  // So schreibt TDUnitXXMLJUnitFileLogger: classname ist nur die Klasse, der Name der Suite die Unit.
  mRun := TTestResults.Parse('<testsuites name="C:\P\Rechner.Tests.exe" tests="4" time="0.100">' +
    '<testsuite name="Rechner.Tests" tests="2"><testcase classname="TRechnerTests" name="Addiert" time="0.010">' +
    '</testcase><testcase classname="TRechnerTests" name="Mal(1.5, 2)" time="0.010"></testcase></testsuite>' +
    '<testsuite name="Kasse.Tests" tests="1"><testcase classname="TKasseTests" name="Summe.Gross"/></testsuite>' +
    '<testsuite name="Lager.Tests.TLagerTests"><testcase classname="TLagerTests" name="Leert"/></testsuite>' +
    '</testsuites>');
  Assert.AreEqual(4, mRun.Total);
  Assert.AreEqual('Rechner.Tests', mRun.Cases[0].UnitName);
  Assert.AreEqual('TRechnerTests', mRun.Cases[0].Fixture);
  Assert.AreEqual('Addiert', mRun.Cases[0].Method);
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Addiert', mRun.Cases[0].FullName);
  Assert.AreEqual('Rechner.Tests', mRun.Cases[1].UnitName);
  Assert.AreEqual('(1.5, 2)', mRun.Cases[1].CaseName);
  Assert.AreEqual('Kasse.Tests', mRun.Cases[2].UnitName, 'die nächste Suite');
  Assert.AreEqual('Kasse.Tests.TKasseTests.Summe.Gross', mRun.Cases[2].FullName);
  Assert.AreEqual('Lager.Tests', mRun.Cases[3].UnitName, 'Suite mit Unit und Klasse');
end;

procedure TTestResultsTests.IgnoresJUnitSuitesThatAreNoUnit;
var
  mRun: TTestRunResult;
begin
  mRun := TTestResults.Parse('<testsuites><testsuite name="Alle Tests"><testcase classname="TFoo" name="A"/>' +
    '</testsuite><testsuite name="TBar"><testcase classname="TBar" name="B"/></testsuite>' +
    '<testcase classname="TBaz" name="C"/></testsuites>');
  Assert.AreEqual(3, mRun.Total);
  Assert.AreEqual('', mRun.Cases[0].UnitName, 'kein Name einer Unit');
  Assert.AreEqual('TFoo.A', mRun.Cases[0].FullName);
  Assert.AreEqual('', mRun.Cases[1].UnitName, 'die Suite heißt wie die Klasse');
  Assert.AreEqual('TBar.B', mRun.Cases[1].FullName);
  Assert.AreEqual('', mRun.Cases[2].UnitName, 'ohne Suite');
end;

procedure TTestResultsTests.KeepsNamespacesWithoutUnit;
var
  mRun: TTestRunResult;
begin
  Assert.AreEqual('Rechner.Tests', TTestResults.Parse(cDUnitXNUnit).Cases[0].UnitScope);
  Assert.AreEqual('', TTestResults.Parse(cNUnit2).Cases[0].UnitScope, 'der Name nennt die Unit');
  // DUnitX lässt Ebenen mit nur einem Kind weg: Rechner.Tests steht als „Rechner“, danach folgt die nächste Unit.
  mRun := TTestResults.Parse('<test-results><test-suite type="Assembly" name="T.exe"><results>' +
    '<test-suite type="Namespace" name="Rechner"><results>' +
    '<test-suite type="Fixture" name="TRechnerTests"><results><test-case name="Addiert" result="Success"/></results>' +
    '</test-suite></results></test-suite>' +
    '<test-suite type="Namespace" name="Kasse"><results>' +
    '<test-suite type="Fixture" name="TKasseTests"><results><test-case name="Summe" result="Success"/></results>' +
    '</test-suite></results></test-suite></results></test-suite></test-results>');
  Assert.AreEqual(2, mRun.Total);
  Assert.AreEqual('', mRun.Cases[0].UnitName);
  Assert.AreEqual('Rechner', mRun.Cases[0].UnitScope);
  Assert.AreEqual('Kasse', mRun.Cases[1].UnitScope);
end;

procedure TTestResultsTests.CommaSecondsAndInvalid;
begin
  Assert.AreEqual(Int64(12), TTestResults.SecondsToMs('0,012'));
  Assert.AreEqual(Int64(1500), TTestResults.SecondsToMs(' 1.5 '));
  Assert.AreEqual(Int64(0), TTestResults.SecondsToMs('x'));
  Assert.AreEqual(Int64(0), TTestResults.SecondsToMs('-1'));
end;

procedure TTestResultsTests.NotAReport;
var
  mRun: TTestRunResult;
begin
  mRun := TTestResults.Parse('<html><body>kein Bericht</body></html>');
  Assert.IsFalse(mRun.Valid);
  Assert.IsTrue(mRun.NoReport);
  mRun := TTestResults.Parse('');
  Assert.IsFalse(mRun.Valid);
  Assert.IsTrue(mRun.NoReport);
  mRun := TTestResults.Parse('<test-results total="0"></test-results>');
  Assert.IsTrue(mRun.Valid, 'leerer Lauf ist ein Bericht');
  Assert.AreEqual(0, mRun.Total);
  Assert.IsFalse(mRun.AllPassed, 'ohne Tests nicht grün');
end;

function CaseOf(const AName: string; ADurationMs: Int64; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.FullName := AName;
  Result.DurationMs := ADurationMs;
  Result.Outcome := AOutcome;
end;

procedure TTestResultsTests.DurationTextInMsAndSeconds;
begin
  Assert.AreEqual('0 ms', TTestResults.DurationText(0, ','));
  Assert.AreEqual('12 ms', TTestResults.DurationText(12, ','));
  Assert.AreEqual('999 ms', TTestResults.DurationText(999, ','));
  Assert.AreEqual('1,0 s', TTestResults.DurationText(1000, ','));
  Assert.AreEqual('1.3 s', TTestResults.DurationText(1250, '.'), 'auf Zehntel gerundet');
  Assert.AreEqual('61,5 s', TTestResults.DurationText(61500, ','));
  Assert.AreEqual('0 ms', TTestResults.DurationText(-5, ','), 'negative Dauer gilt als 0');
end;

procedure TTestResultsTests.SlowestSortedAndLimited;
var
  mCases, mSlowest: TArray<TTestCaseResult>;
begin
  mCases := [CaseOf('U.T.Schnell', 5, TTestOutcome.Passed), CaseOf('U.T.Lahm', 900, TTestOutcome.Passed),
    CaseOf('U.T.Kaputt', 300, TTestOutcome.Failed), CaseOf('U.T.Ohne', 0, TTestOutcome.Passed),
    CaseOf('U.T.Weg', 5000, TTestOutcome.Skipped), CaseOf('U.T.Bgleich', 300, TTestOutcome.Passed)];
  mSlowest := TTestResults.Slowest(mCases, 3);
  Assert.AreEqual(3, Integer(Length(mSlowest)));
  Assert.AreEqual('U.T.Lahm', mSlowest[0].FullName);
  Assert.AreEqual('U.T.Bgleich', mSlowest[1].FullName, 'gleiche Dauer: nach Namen');
  Assert.AreEqual('U.T.Kaputt', mSlowest[2].FullName, 'Fehlschläge zählen mit');
  mSlowest := TTestResults.Slowest(mCases, 10);
  Assert.AreEqual(4, Integer(Length(mSlowest)), 'ohne Dauer und übersprungene nicht');
  Assert.AreEqual(0, Integer(Length(TTestResults.Slowest(mCases, 0))));
end;

procedure TTestResultsTests.ReadsLeaksFromNUnitAndJUnit;
var
  mRun: TTestRunResult;
begin
  // NUnit 2, wie TDUnitXXMLNUnitFileLogger ein Leck schreibt: result="Failure", Meldung mit Leerzeichen im CDATA.
  mRun := TTestResults.Parse(
    '<test-results total="3" failures="2">' +
    '<test-suite type="TestFixture" name="TKontoTests"><results>' +
    '<test-case name="Konto.Tests.TKontoTests.Bucht" executed="True" result="Failure" success="False" ' +
      'time="0.001"><failure><message><![CDATA[ 40 bytes were leaked in the test method ]]></message>' +
      '</failure></test-case>' +
    '<test-case name="Konto.Tests.TKontoTests.Leert" executed="True" result="Failure" success="False" ' +
      'time="0.001"><failure><message><![CDATA[ 16 bytes were leaked in the setup/teardown methods' + #13#10 +
      'TStringList x 1 ]]></message></failure></test-case>' +
    '<test-case name="Konto.Tests.TKontoTests.Rechnet" executed="True" result="Failure" success="False" ' +
      'time="0.001"><failure><message><![CDATA[Expected 3 but got 4]]></message></failure></test-case>' +
    '</results></test-suite></test-results>');
  Assert.IsTrue(mRun.Valid);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Failed,
    mRun.Cases[0].Outcome, 'das Ergebnis bleibt, wie der Bericht es nennt');
  Assert.AreEqual(Int64(40), mRun.Cases[0].LeakBytes);
  Assert.IsTrue(mRun.Cases[0].IsLeak);
  Assert.AreEqual(Int64(16), mRun.Cases[1].LeakBytes, 'Leck in Setup oder TearDown');
  Assert.IsFalse(mRun.Cases[2].IsLeak, 'gewöhnlicher Fehlschlag');
  // JUnit: Leck als <error>.
  mRun := TTestResults.Parse('<testsuites><testsuite name="Konto.Tests.TKontoTests">' +
    '<testcase classname="Konto.Tests.TKontoTests" name="Bucht"><error message="' +
    '24 bytes were leaked in the setup/test/teardown methods"/></testcase></testsuite></testsuites>');
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Error, mRun.Cases[0].Outcome);
  Assert.AreEqual(Int64(24), mRun.Cases[0].LeakBytes);
end;

procedure TTestResultsTests.LeakBytesOnlyFromTheLeakMessage;
begin
  Assert.AreEqual(Int64(40), TTestResults.LeakBytesOf('40 bytes were leaked in the test method'));
  Assert.AreEqual(Int64(7), TTestResults.LeakBytesOf('  7 Bytes Were Leaked In The test method'));
  Assert.AreEqual(Int64(0), TTestResults.LeakBytesOf('Expected 40 bytes were leaked in the test method'),
    'Zahl nicht allein vor dem Text');
  Assert.AreEqual(Int64(0), TTestResults.LeakBytesOf('bytes were leaked in the test method'));
  Assert.AreEqual(Int64(0), TTestResults.LeakBytesOf('-5 bytes were leaked in the test method'));
  Assert.AreEqual(Int64(0), TTestResults.LeakBytesOf(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestResultsTests);

end.
