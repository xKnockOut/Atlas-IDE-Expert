unit Atlas.IDE.SelfTest.Scenarios.Hosting.Report.Tests;

// Tests zu TAtlasSelfTestReport (#3638): Der Bericht nennt jedes Szenario des Satzes, auch ohne Ergebnis, übernimmt
// Schritt und Fehlschlag und nennt bei einem ungültigen Szenario den Grund.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestReportTests = class
  public
    [Test]
    procedure ScenarioWithoutResultIsNotRun;
    [Test]
    procedure FailureIsTakenOver;
    [Test]
    procedure CompareOnlyWithProbe;
    [Test]
    procedure InvalidScenarioNamesTheReason;
    [Test]
    procedure RunningCountsAsNotRun;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Report;

/// <summary>Bericht zu einem Satz aus den Szenarien „a“ und „b“; AInvalid ist der Grund am zweiten.</summary>
function ReportOf(const AResults: TArray<TAtlasScenarioResult>; const AInvalid: string = ''): TSelfTestFile;
var
  mSet: TAtlasScenarioSet;
  mStarted: TDateTime;
begin
  mSet := Default(TAtlasScenarioSet);
  mSet.Id := 'satz';
  SetLength(mSet.Scenarios, 2);
  mSet.Scenarios[0].Id := 'a';
  mSet.Scenarios[1].Id := 'b';
  mSet.Scenarios[1].Invalid := AInvalid;
  mStarted := EncodeDate(2026, 12, 31);
  Result := TAtlasSelfTestReport.Build(mSet, AResults, '2.6.0', mStarted, IncMilliSecond(mStarted, 1500));
end;

/// <summary>Ein fehlgeschlagenes Ergebnis in Schritt 2 mit der Probe AProbe.</summary>
function Failed(const AProbe: string): TArray<TAtlasScenarioResult>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TAtlasScenarioResult);
  Result[0].Outcome := TAtlasScenarioOutcome.Failed;
  Result[0].StepNumber := 2;
  Result[0].Failure.Kind := TAtlasScenarioFailureKind.Mismatch;
  Result[0].Failure.Compare := TAtlasScenarioCompare.CountIs;
  Result[0].Failure.Probe := AProbe;
  Result[0].Failure.ExpectedText := '3';
  Result[0].Failure.ActualText := '4';
end;

{ TAtlasSelfTestReportTests }

procedure TAtlasSelfTestReportTests.ScenarioWithoutResultIsNotRun;
var
  mFile: TSelfTestFile;
begin
  mFile := ReportOf(nil);
  Assert.AreEqual('satz', mFile.SetId);
  Assert.AreEqual(2, Integer(Length(mFile.Cases)));
  Assert.AreEqual('b', mFile.Cases[1].Id);
  Assert.AreEqual(TSelfTestFiles.cOutcomeNotRun, mFile.Cases[1].Outcome);
  Assert.AreEqual(1500, Integer(mFile.DurationMs));
end;

procedure TAtlasSelfTestReportTests.FailureIsTakenOver;
var
  mFile: TSelfTestFile;
begin
  mFile := ReportOf(Failed('editor.text'));
  Assert.AreEqual(TSelfTestFiles.cOutcomeFailed, mFile.Cases[0].Outcome);
  Assert.AreEqual(2, Integer(mFile.Cases[0].StepNumber));
  Assert.AreEqual('mismatch', mFile.Cases[0].Failure.Kind);
  Assert.AreEqual('countIs', mFile.Cases[0].Failure.Compare);
  Assert.AreEqual('3', mFile.Cases[0].Failure.Expected);
  Assert.AreEqual('4', mFile.Cases[0].Failure.Actual);
end;

procedure TAtlasSelfTestReportTests.CompareOnlyWithProbe;
begin
  Assert.AreEqual('', ReportOf(Failed('')).Cases[0].Failure.Compare);
end;

procedure TAtlasSelfTestReportTests.InvalidScenarioNamesTheReason;
var
  mFile: TSelfTestFile;
begin
  mFile := ReportOf(nil, 'Befehl fehlt');
  Assert.AreEqual('', mFile.Cases[0].Failure.Kind);
  Assert.AreEqual('invalid', mFile.Cases[1].Failure.Kind);
  Assert.AreEqual('Befehl fehlt', mFile.Cases[1].Failure.Message);
end;

procedure TAtlasSelfTestReportTests.RunningCountsAsNotRun;
begin
  Assert.AreEqual(TSelfTestFiles.cOutcomeNotRun, TAtlasSelfTestReport.OutcomeText(TAtlasScenarioOutcome.Running));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestReportTests);

end.
