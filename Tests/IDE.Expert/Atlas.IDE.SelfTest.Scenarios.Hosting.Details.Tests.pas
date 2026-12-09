unit Atlas.IDE.SelfTest.Scenarios.Hosting.Details.Tests;

// Tests für die Texte des Fensters „Atlas-Selbsttest“ aus den Daten der Szenarien (#3638): Einzelheiten je Stand,
// Zusammenfassung der Statuszeile, Dauer, Zeile während des Laufs. Englisch fest eingestellt, die Sprache von
// Base wird danach zurückgesetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestDetailsTests = class
  public
    [Setup]
    procedure UseEnglish;
    [TearDown]
    procedure RestoreLanguage;
    /// <summary>Kopf mit Kennung, Titel, Datei und Zeile; ohne Lauf „Not run yet.“</summary>
    [Test]
    procedure HeadAndNotRun;
    /// <summary>Bestanden mit Zeit, laufend mit Schritt, Handschritt mit Text, ungültig mit Grund.</summary>
    [Test]
    procedure StatesWithoutFailure;
    /// <summary>Fehlschlag mit Erwartetem und Erhaltenem, Schritt und Auszug aus dem Protokoll.</summary>
    [Test]
    procedure MismatchShowsExpectedActualAndLog;
    /// <summary>Zu langsam nennt gemessene und erlaubte Zeit; jede Art hat einen Text.</summary>
    [Test]
    procedure FailureKindsHaveText;
    /// <summary>Dauer: Millisekunden, Sekunden, Minuten.</summary>
    [Test]
    procedure DurationUnits;
    /// <summary>Statuszeile: Zählungen, Dauer, heute oder Datum, Version; ohne Lauf der Hinweis.</summary>
    [Test]
    procedure StatusLine;
    /// <summary>Zeile während des Laufs.</summary>
    [Test]
    procedure RunningLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Details;

var
  GSavedLanguage: TAtlasLanguage;

function Scenario: TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Id := 'RT4.1';
  Result.Title := 'Hover over TWarenkorb';
  Result.Area := 'Hover';
  Result.SourceFile := 'smoke.json';
  Result.SourceLine := 12;
end;

function Joined(const ALines: TArray<string>): string;
begin
  Result := string.Join('|', ALines);
end;

{ TAtlasSelfTestDetailsTests }

procedure TAtlasSelfTestDetailsTests.UseEnglish;
begin
  GSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasSelfTestDetailsTests.RestoreLanguage;
begin
  TAtlasStrings.Language := GSavedLanguage;
end;

procedure TAtlasSelfTestDetailsTests.HeadAndNotRun;
var
  mResult: TAtlasScenarioResult;
  mScenario: TAtlasScenario;
begin
  mResult := Default(TAtlasScenarioResult);
  Assert.AreEqual('RT4.1 Hover over TWarenkorb|File: smoke.json:12|Not run yet.', Joined(
    TAtlasSelfTestDetails.Lines(Scenario, mResult)));
  mScenario := Scenario;
  mScenario.SourceLine := 0;
  Assert.AreEqual('RT4.1 Hover over TWarenkorb|File: smoke.json|Not run yet.', Joined(
    TAtlasSelfTestDetails.Lines(mScenario, mResult)));
  mScenario.SourceFile := '';
  Assert.AreEqual('RT4.1 Hover over TWarenkorb|Not run yet.', Joined(
    TAtlasSelfTestDetails.Lines(mScenario, mResult)));
end;

procedure TAtlasSelfTestDetailsTests.StatesWithoutFailure;
var
  mResult: TAtlasScenarioResult;
  mScenario: TAtlasScenario;
begin
  mResult := Default(TAtlasScenarioResult);
  mResult.Outcome := TAtlasScenarioOutcome.Passed;
  mResult.DurationMs := 312;
  Assert.IsTrue(Pos('Passed in 312 ms.', Joined(TAtlasSelfTestDetails.Lines(Scenario, mResult))) > 0);
  mResult.Outcome := TAtlasScenarioOutcome.Running;
  Assert.IsTrue(Pos('Running …', Joined(TAtlasSelfTestDetails.Lines(Scenario, mResult))) > 0);
  mResult.StepNumber := 2;
  mResult.StepCount := 3;
  mResult.StepText := 'atlas.hover.show';
  Assert.IsTrue(Pos('Running step 2 of 3: atlas.hover.show …', Joined(TAtlasSelfTestDetails.Lines(Scenario,
    mResult))) > 0);
  mResult.Outcome := TAtlasScenarioOutcome.Manual;
  mScenario := Scenario;
  mScenario.ManualText := 'Check the popup';
  Assert.IsTrue(Pos('Manual step: Check the popup', Joined(TAtlasSelfTestDetails.Lines(mScenario, mResult))) > 0);
  mScenario.ManualText := '';
  Assert.IsTrue(Pos('checked by hand', Joined(TAtlasSelfTestDetails.Lines(mScenario, mResult))) > 0);
  mResult.Outcome := TAtlasScenarioOutcome.Invalid;
  mResult.Failure.Message := 'Unknown key';
  Assert.IsTrue(Pos('Invalid scenario: Unknown key', Joined(TAtlasSelfTestDetails.Lines(Scenario, mResult))) > 0);
end;

procedure TAtlasSelfTestDetailsTests.MismatchShowsExpectedActualAndLog;
var
  mResult: TAtlasScenarioResult;
  mText: string;
begin
  mResult := Default(TAtlasScenarioResult);
  mResult.Outcome := TAtlasScenarioOutcome.Failed;
  mResult.StepNumber := 3;
  mResult.StepCount := 3;
  mResult.StepText := 'atlas.hover.show';
  mResult.Failure.Kind := TAtlasScenarioFailureKind.Mismatch;
  mResult.Failure.Probe := 'hover.text';
  mResult.Failure.ExpectedText := 'TWarenkorb';
  mResult.Failure.ActualText := 'TKunde';
  mResult.LogExcerpt := TArray<string>.Create('line one', 'line two');
  mText := Joined(TAtlasSelfTestDetails.Lines(Scenario, mResult));
  Assert.IsTrue(Pos('The probe returned a different value.', mText) > 0, mText);
  Assert.IsTrue(Pos('Step 3 of 3: atlas.hover.show', mText) > 0, mText);
  Assert.IsTrue(Pos('Probe: hover.text|Expected: TWarenkorb|Actual: TKunde', mText) > 0, mText);
  Assert.IsTrue(Pos('Log excerpt:|line one|line two', mText) > 0, mText);
end;

procedure TAtlasSelfTestDetailsTests.FailureKindsHaveText;
var
  mFailure: TAtlasScenarioFailure;
  mKind: TAtlasScenarioFailureKind;
begin
  mFailure := Default(TAtlasScenarioFailure);
  mFailure.ElapsedMs := 700;
  mFailure.MaxMs := 500;
  mFailure.Kind := TAtlasScenarioFailureKind.TooSlow;
  Assert.AreEqual('Too slow: 700 ms, 500 ms allowed.', TAtlasSelfTestDetails.FailureText(mFailure));
  for mKind := Low(TAtlasScenarioFailureKind) to High(TAtlasScenarioFailureKind) do
  begin
    mFailure.Kind := mKind;
    Assert.IsTrue(TAtlasSelfTestDetails.FailureText(mFailure) <> '');
  end;
end;

procedure TAtlasSelfTestDetailsTests.DurationUnits;
begin
  Assert.AreEqual('0 ms', TAtlasSelfTestDetails.Duration(0));
  Assert.AreEqual('999 ms', TAtlasSelfTestDetails.Duration(999));
  Assert.AreEqual('1 s', TAtlasSelfTestDetails.Duration(1000));
  Assert.AreEqual('38 s', TAtlasSelfTestDetails.Duration(37600));
  Assert.AreEqual('2 min 5 s', TAtlasSelfTestDetails.Duration(125000));
end;

procedure TAtlasSelfTestDetailsTests.StatusLine;
var
  mSummary: TAtlasSelfTestSummary;
  mRun, mNow: TDateTime;
begin
  mSummary := Default(TAtlasSelfTestSummary);
  mSummary.Total := 8;
  mSummary.Passed := 6;
  mSummary.Failed := 1;
  mSummary.Manual := 1;
  mSummary.TotalMs := 38000;
  mRun := EncodeDate(2026, 12, 8) + EncodeTime(15, 42, 0, 0);
  mNow := EncodeDate(2026, 12, 8) + EncodeTime(18, 0, 0, 0);
  Assert.AreEqual('6 passed · 1 failed · 1 manual · 38 s · today 15:42 · Atlas 2.4.0',
    TAtlasSelfTestDetails.Status(mSummary, mRun, mNow, '2.4.0'));
  Assert.AreEqual('6 passed · 1 failed · 1 manual · 38 s · 2026-12-08 15:42',
    TAtlasSelfTestDetails.Status(mSummary, mRun, mNow + 1, ''));
  mSummary.Invalid := 1;
  mSummary.NotRun := 2;
  Assert.AreEqual('6 passed · 1 failed · 1 invalid · 1 manual · 2 not run · 38 s',
    TAtlasSelfTestDetails.Status(mSummary, 0, mNow, ''));
  mSummary := Default(TAtlasSelfTestSummary);
  mSummary.Total := 8;
  mSummary.NotRun := 8;
  Assert.AreEqual('Nothing run yet', TAtlasSelfTestDetails.Status(mSummary, mRun, mNow, '2.4.0'));
end;

procedure TAtlasSelfTestDetailsTests.RunningLine;
begin
  Assert.AreEqual('Running 4 of 8 · RT4.1 Hover over TWarenkorb', TAtlasSelfTestDetails.RunningStatus(4, 8,
    Scenario));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestDetailsTests);

end.
