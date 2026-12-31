unit Atlas.IDE.Rules.RulePreview.Hosting.Summary.Tests;

// Tests für den Text des Dialogs „Folgen prüfen“ (#2602): Zeilen je Stand des Probelaufs, die Texte in beiden
// Sprachen, Beschriftung einer Stelle und was sich wählen lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulePreviewSummaryTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunningShowsProgress;
    [Test]
    procedure RunningWithoutTotalShowsStart;
    [Test]
    procedure MoreFindingsAreNamed;
    [Test]
    procedure LoweredThresholdShowsAdditionalFindings;
    [Test]
    procedure FewerFindingsAreNamed;
    [Test]
    procedure NoFindingsSaysSo;
    [Test]
    procedure BaselineLineNamesNewlyReported;
    [Test]
    procedure NoProjectGivesHint;
    [Test]
    procedure FailedGivesReason;
    [Test]
    procedure CancelledGivesNothing;
    [Test]
    procedure SampleCaptionHasFileLineAndMessage;
    [Test]
    procedure EnableOnlyWhenNotRunning;
    [Test]
    procedure BaselineOnlyWithResult;
    [Test]
    procedure EnglishTextsExist;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Hosting.Texts,
  Atlas.IDE.Rules.RulePreview.Hosting.Summary;

function Done(ABefore, ABeforeFiles, AAfter, AAfterFiles: Integer): TAtlasRulePreviewResult;
begin
  Result := Default(TAtlasRulePreviewResult);
  Result.State := TAtlasRulePreviewState.Done;
  Result.Total := 40;
  Result.Checked := 40;
  Result.Before.Findings := ABefore;
  Result.Before.Files := ABeforeFiles;
  Result.After.Findings := AAfter;
  Result.After.Files := AAfterFiles;
end;

procedure TAtlasRulePreviewSummaryTests.Setup;
begin
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasRulePreviewSummaryTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasRulePreviewSummaryTests.RunningShowsProgress;
var
  mOutcome: TAtlasRulePreviewResult;
  mLines: TArray<string>;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  mOutcome.State := TAtlasRulePreviewState.Running;
  mOutcome.Total := 40;
  mOutcome.Checked := 12;
  mLines := TAtlasRulePreviewSummary.Lines(mOutcome);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Atlas prüft die Dateien des Projekts … (12 von 40)', mLines[0]);
end;

procedure TAtlasRulePreviewSummaryTests.RunningWithoutTotalShowsStart;
var
  mOutcome: TAtlasRulePreviewResult;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  mOutcome.State := TAtlasRulePreviewState.Running;
  Assert.AreEqual('Atlas prüft die Dateien des Projekts …', TAtlasRulePreviewSummary.Lines(mOutcome)[0]);
end;

procedure TAtlasRulePreviewSummaryTests.MoreFindingsAreNamed;
var
  mOutcome: TAtlasRulePreviewResult;
  mLines: TArray<string>;
begin
  mOutcome := Done(0, 0, 37, 9);
  mOutcome.Fixable := 10;
  mOutcome.InTests := 4;
  mLines := TAtlasRulePreviewSummary.Lines(mOutcome);
  Assert.AreEqual(4, Integer(Length(mLines)));
  Assert.AreEqual('Mit dieser Einstellung meldet die Regel 37 Treffer in 9 Dateien (bisher 0 in 0 Dateien).',
    mLines[0]);
  Assert.AreEqual('Das sind 37 Treffer mehr als bisher.', mLines[1]);
  Assert.AreEqual('Davon sicher korrigierbar: 10', mLines[2]);
  Assert.AreEqual('Davon in Testunits: 4', mLines[3]);
end;

procedure TAtlasRulePreviewSummaryTests.LoweredThresholdShowsAdditionalFindings;
var
  mLines: TArray<string>;
begin
  // Die Schwelle sinkt: Bisher 12 Treffer, mit der neuen Einstellung 37; die zusätzlichen stehen ausdrücklich da.
  mLines := TAtlasRulePreviewSummary.Lines(Done(12, 4, 37, 9));
  Assert.AreEqual('Das sind 25 Treffer mehr als bisher.', mLines[1]);
end;

procedure TAtlasRulePreviewSummaryTests.FewerFindingsAreNamed;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasRulePreviewSummary.Lines(Done(12, 4, 7, 2));
  Assert.AreEqual('Das sind 5 Treffer weniger als bisher.', mLines[1]);
  mLines := TAtlasRulePreviewSummary.Lines(Done(7, 2, 7, 2));
  Assert.AreEqual('Das sind so viele Treffer wie bisher.', mLines[1]);
end;

procedure TAtlasRulePreviewSummaryTests.NoFindingsSaysSo;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasRulePreviewSummary.Lines(Done(0, 0, 0, 0));
  Assert.AreEqual('Mit dieser Einstellung hat die Regel keine Treffer (bisher 0 in 0 Dateien).', mLines[0]);
  Assert.AreEqual(2, Integer(Length(mLines)), 'ohne Treffer keine Zeilen zu Korrekturen und Testunits');
end;

procedure TAtlasRulePreviewSummaryTests.BaselineLineNamesNewlyReported;
var
  mOutcome: TAtlasRulePreviewResult;
  mLines: TArray<string>;
begin
  mOutcome := Done(0, 0, 10, 3);
  mOutcome.InBaseline := 4;
  mLines := TAtlasRulePreviewSummary.Lines(mOutcome);
  Assert.AreEqual('Davon in der Baseline: 4 (die Prüfung meldet sie nicht, neu gemeldet werden 6)',
    mLines[High(mLines)]);
end;

procedure TAtlasRulePreviewSummaryTests.NoProjectGivesHint;
var
  mOutcome: TAtlasRulePreviewResult;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  mOutcome.State := TAtlasRulePreviewState.NoProject;
  Assert.AreEqual('Es ist kein Projekt geöffnet, Atlas kann die Folgen nicht prüfen. ' +
    'Die Regel lässt sich trotzdem einschalten.', TAtlasRulePreviewSummary.Lines(mOutcome)[0]);
end;

procedure TAtlasRulePreviewSummaryTests.FailedGivesReason;
var
  mOutcome: TAtlasRulePreviewResult;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  mOutcome.State := TAtlasRulePreviewState.Failed;
  mOutcome.Error := 'Kein Server';
  Assert.AreEqual('Atlas kann die Folgen nicht prüfen: Kein Server', TAtlasRulePreviewSummary.Lines(mOutcome)[0]);
end;

procedure TAtlasRulePreviewSummaryTests.CancelledGivesNothing;
var
  mOutcome: TAtlasRulePreviewResult;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  mOutcome.State := TAtlasRulePreviewState.Cancelled;
  Assert.AreEqual(0, Integer(Length(TAtlasRulePreviewSummary.Lines(mOutcome))));
end;

procedure TAtlasRulePreviewSummaryTests.SampleCaptionHasFileLineAndMessage;
var
  mSample: TAtlasRulePreviewSample;
begin
  mSample := Default(TAtlasRulePreviewSample);
  mSample.FileName := 'C:\P\Src\Kunden.pas';
  mSample.Line := 11;
  mSample.Message := 'Methode zu lang';
  Assert.AreEqual('Kunden.pas (12): Methode zu lang', TAtlasRulePreviewSummary.SampleCaption(mSample));
end;

procedure TAtlasRulePreviewSummaryTests.EnableOnlyWhenNotRunning;
var
  mOutcome: TAtlasRulePreviewResult;
  mState: TAtlasRulePreviewState;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  for mState := Low(TAtlasRulePreviewState) to High(TAtlasRulePreviewState) do
  begin
    mOutcome.State := mState;
    Assert.AreEqual(mState in [TAtlasRulePreviewState.Done, TAtlasRulePreviewState.Failed,
      TAtlasRulePreviewState.NoProject], TAtlasRulePreviewSummary.CanEnable(mOutcome));
  end;
end;

procedure TAtlasRulePreviewSummaryTests.BaselineOnlyWithResult;
var
  mOutcome: TAtlasRulePreviewResult;
  mState: TAtlasRulePreviewState;
begin
  mOutcome := Default(TAtlasRulePreviewResult);
  for mState := Low(TAtlasRulePreviewState) to High(TAtlasRulePreviewState) do
  begin
    mOutcome.State := mState;
    Assert.AreEqual(mState = TAtlasRulePreviewState.Done, TAtlasRulePreviewSummary.CanBaseline(mOutcome));
  end;
end;

procedure TAtlasRulePreviewSummaryTests.EnglishTextsExist;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('That is 25 findings more than before.',
    TAtlasRulePreviewSummary.Lines(Done(12, 4, 37, 9))[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulePreviewSummaryTests);

end.
