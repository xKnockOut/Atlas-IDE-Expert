/// <summary>Bericht eines Selbsttests aus Satz und Ergebnissen (Datei für „Bericht speichern“, Lauf ohne Bedienung und
/// get_last_selftest).</summary>
/// <remarks>
/// Bericht eines Selbsttests (#3638): macht aus Satz und Ergebnissen die Datei, die „Bericht speichern“ und der Lauf
/// ohne Hand schreiben und das MCP-Werkzeug get_last_selftest liest (Atlas.Text.SelfTest.ResultFile). Ohne
/// VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Report;

interface

uses
  Atlas.Text.SelfTest.ResultFile,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasSelfTestReport = class
  public
    /// <summary>Bericht zu ASet mit AResults (gleicher Index wie die Szenarien; fehlende gelten als nicht gelaufen).
    /// Alle Szenarien des Satzes stehen drin, auch die nicht gelaufenen.</summary>
    class function Build(const ASet: TAtlasScenarioSet; const AResults: TArray<TAtlasScenarioResult>;
      const AAtlasVersion: string; AStartedUtc, AFinishedUtc: TDateTime): TSelfTestFile; static;
    /// <summary>Ergebnis als Text der Berichtsdatei: passed, failed, invalid, manual, notRun (ein laufendes
    /// Szenario gilt als nicht gelaufen).</summary>
    class function OutcomeText(AOutcome: TAtlasScenarioOutcome): string; static;
    /// <summary>Art des Fehlschlags als Text: mismatch, notReady, tooSlow, logException, stepFailed, aborted; '' ohne.
    /// </summary>
    class function FailureKindText(AKind: TAtlasScenarioFailureKind): string; static;
    /// <summary>Vergleich als Text: contains, same, hasItem, countIs, countAtLeast, isEmpty, notEmpty, below,
    /// atLeast.</summary>
    class function CompareText(ACompare: TAtlasScenarioCompare): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

const
  cOutcomes: array[TAtlasScenarioOutcome] of string = (TSelfTestFiles.cOutcomeNotRun, TSelfTestFiles.cOutcomeNotRun,
    TSelfTestFiles.cOutcomePassed, TSelfTestFiles.cOutcomeFailed, TSelfTestFiles.cOutcomeManual,
    TSelfTestFiles.cOutcomeInvalid);
  cKinds: array[TAtlasScenarioFailureKind] of string = ('', 'mismatch', 'notReady', 'tooSlow', 'logException',
    'stepFailed', 'aborted');
  cCompares: array[TAtlasScenarioCompare] of string = ('contains', 'same', 'hasItem', 'countIs', 'countAtLeast',
    'isEmpty', 'notEmpty', 'below', 'atLeast');

class function TAtlasSelfTestReport.OutcomeText(AOutcome: TAtlasScenarioOutcome): string;
begin
  Result := cOutcomes[AOutcome];
end;

class function TAtlasSelfTestReport.FailureKindText(AKind: TAtlasScenarioFailureKind): string;
begin
  Result := cKinds[AKind];
end;

class function TAtlasSelfTestReport.CompareText(ACompare: TAtlasScenarioCompare): string;
begin
  Result := cCompares[ACompare];
end;

function FailureOf(const AFailure: TAtlasScenarioFailure): TSelfTestFailure;
begin
  Result := Default(TSelfTestFailure);
  if AFailure.Kind = TAtlasScenarioFailureKind.None then
  begin
    Exit;
  end;
  Result.Kind := TAtlasSelfTestReport.FailureKindText(AFailure.Kind);
  Result.Probe := AFailure.Probe;
  if AFailure.Probe <> '' then
  begin
    Result.Compare := TAtlasSelfTestReport.CompareText(AFailure.Compare);
  end;
  Result.Expected := AFailure.ExpectedText;
  Result.Actual := AFailure.ActualText;
  Result.ElapsedMs := AFailure.ElapsedMs;
  Result.MaxMs := AFailure.MaxMs;
  Result.Message := AFailure.Message;
  Result.StepNumber := AFailure.StepNumber;
end;

function CaseOf(const AScenario: TAtlasScenario; const AResult: TAtlasScenarioResult): TSelfTestCase;
begin
  Result := Default(TSelfTestCase);
  Result.Id := AScenario.Id;
  Result.Title := AScenario.Title;
  Result.Area := AScenario.Area;
  Result.Outcome := TAtlasSelfTestReport.OutcomeText(AResult.Outcome);
  Result.DurationMs := AResult.DurationMs;
  Result.FileName := AScenario.SourceFile;
  Result.Line := AScenario.SourceLine;
  Result.StepNumber := AResult.StepNumber;
  Result.StepCount := AResult.StepCount;
  Result.StepText := AResult.StepText;
  Result.Failure := FailureOf(AResult.Failure);
  if AScenario.Invalid <> '' then
  begin
    Result.Failure.Kind := 'invalid';
    Result.Failure.Message := AScenario.Invalid;
  end;
  Result.Log := AResult.LogExcerpt;
end;

class function TAtlasSelfTestReport.Build(const ASet: TAtlasScenarioSet; const AResults: TArray<TAtlasScenarioResult>;
  const AAtlasVersion: string; AStartedUtc, AFinishedUtc: TDateTime): TSelfTestFile;
var
  mIndex: Integer;
  mResult: TAtlasScenarioResult;
begin
  Result := Default(TSelfTestFile);
  Result.SetId := ASet.Id;
  Result.SetTitle := ASet.Title;
  Result.AtlasVersion := AAtlasVersion;
  Result.StartedAtUtc := AStartedUtc;
  Result.FinishedAtUtc := AFinishedUtc;
  Result.DurationMs := MilliSecondsBetween(AFinishedUtc, AStartedUtc);
  SetLength(Result.Cases, Length(ASet.Scenarios));
  for mIndex := 0 to High(ASet.Scenarios) do
  begin
    mResult := Default(TAtlasScenarioResult);
    if mIndex <= High(AResults) then
    begin
      mResult := AResults[mIndex];
    end;
    Result.Cases[mIndex] := CaseOf(ASet.Scenarios[mIndex], mResult);
  end;
end;

end.
