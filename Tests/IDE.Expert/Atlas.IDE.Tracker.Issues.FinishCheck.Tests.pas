unit Atlas.IDE.Tracker.Issues.FinishCheck.Tests;

// Abschlussprüfung beim Beenden (#2053, Teil 1): offene Checklistenpunkte im
// Wortlaut, Bewertung der Abschnitte (grün, Warnung, nicht geprüft,
// abgeschaltet), Gesamturteil und Text des Dialogs auf Deutsch und Englisch.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Language;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerFinishCheckTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OpenItemsKeepWording;
    [Test]
    procedure OpenChecklistWarns;
    [Test]
    procedure MissingChecklistIsGreen;
    [Test]
    procedure AllGreenPasses;
    [Test]
    procedure FailedTestsWarn;
    [Test]
    procedure TimedOutSectionIsNotChecked;
    [Test]
    procedure SwitchedOffSectionDoesNotWarn;
    [Test]
    procedure DisabledCheckHasNoText;
    [Test]
    procedure FindingsListLocations;
    [Test]
    procedure ReportListsSections;
    [Test]
    procedure CaptionMarksNumbers;
    [Test]
    procedure TimeoutIsClamped;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.FinishCheck;

const
  cDescription = '## Akzeptanzkriterien'#13#10 +
    '- [x] Spalte Arbeitskopien'#13#10 +
    '- [ ] Handtest mit'#13#10 +
    '  zwei Arbeitskopien'#13#10 +
    '- [X] Beginnen legt Branch an'#13#10 +
    '* [x] Texte'#13#10 +
    '1. [ ] Delphi-Build 0/0/0'#13#10;

function GreenInput(const ADescription: string): TAtlasFinishInput;
begin
  Result := TAtlasFinishInput.Create('1926', ADescription,
    TAtlasFinishTests.Create(14, 0, 0, TArray<string>.Create('Atlas.Core.Tracker.Projects.Tests')),
    TAtlasFinishFindings.Create(nil));
end;

function Check(const AInput: TAtlasFinishInput): TAtlasFinishResult;
begin
  Result := TAtlasFinishCheck.Evaluate(AInput, TAtlasFinishOptions.Defaults);
end;

{ TAtlasTrackerFinishCheckTests }

procedure TAtlasTrackerFinishCheckTests.SetUp;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

procedure TAtlasTrackerFinishCheckTests.TearDown;
begin
  TAtlasTextLanguage.Current := FLanguage;
end;

procedure TAtlasTrackerFinishCheckTests.OpenItemsKeepWording;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasFinishCheck.OpenItems(cDescription);
  Assert.AreEqual(Integer(2), Integer(Length(mItems)));
  Assert.AreEqual('Handtest mit zwei Arbeitskopien', mItems[0], 'Fortsetzungszeile als Leerzeichen');
  Assert.AreEqual('Delphi-Build 0/0/0', mItems[1]);
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasFinishCheck.OpenItems('Kein Punkt'))));
end;

procedure TAtlasTrackerFinishCheckTests.OpenChecklistWarns;
var
  mResult: TAtlasFinishResult;
begin
  mResult := Check(GreenInput(cDescription));
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Checklist.State)));
  Assert.AreEqual('Checkliste 3/5', mResult.Checklist.Title);
  Assert.AreEqual('2 offen: Handtest mit zwei Arbeitskopien · Delphi-Build 0/0/0', mResult.Checklist.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(mResult.Verdict)));
end;

procedure TAtlasTrackerFinishCheckTests.MissingChecklistIsGreen;
var
  mResult: TAtlasFinishResult;
begin
  mResult := Check(GreenInput('Nur Text'));
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(mResult.Checklist.State)));
  Assert.AreEqual('Checkliste', mResult.Checklist.Title);
  Assert.AreEqual('keine Punkte', mResult.Checklist.Detail);
  mResult := Check(GreenInput('- [x] a'#10'- [x] b'));
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(mResult.Checklist.State)));
  Assert.AreEqual('Checkliste 2/2', mResult.Checklist.Title);
  Assert.AreEqual('alle erledigt', mResult.Checklist.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.AllGreenPasses;
var
  mResult: TAtlasFinishResult;
begin
  mResult := Check(GreenInput('- [x] a'));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(mResult.Verdict)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(mResult.Tests.State)));
  Assert.AreEqual('14 von 14 grün · Atlas.Core.Tracker.Projects.Tests', mResult.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual('keine neuen', mResult.Findings.Detail);
  Assert.AreEqual('#1926 beenden'#13#10 + 'Alles grün: Checkliste erledigt, Tests grün, keine neuen Befunde.',
    mResult.Text);
end;

procedure TAtlasTrackerFinishCheckTests.FailedTestsWarn;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Tests := TAtlasFinishTests.Create(12, 1, 1, nil);
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Tests.State)));
  Assert.AreEqual('12 von 14 grün', mResult.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(mResult.Verdict)));
  mInput.Tests := TAtlasFinishTests.Create(0, 0, 0, nil);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(Check(mInput).Tests.State)),
    'keine betroffenen Tests');
  Assert.AreEqual('keine betroffenen Tests', Check(mInput).Tests.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.TimedOutSectionIsNotChecked;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Tests := TAtlasFinishTests.Unchecked;
  mInput.Findings := TAtlasFinishFindings.Unchecked;
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(mResult.Tests.State)));
  Assert.AreEqual('nicht geprüft', mResult.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(mResult.Verdict)),
    'Beenden bleibt möglich, aber nicht grün');
end;

procedure TAtlasTrackerFinishCheckTests.SwitchedOffSectionDoesNotWarn;
var
  mInput: TAtlasFinishInput;
  mOptions: TAtlasFinishOptions;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Tests := TAtlasFinishTests.Create(0, 3, 0, nil);
  mInput.Findings := TAtlasFinishFindings.Unchecked;
  mOptions := TAtlasFinishOptions.Defaults;
  mOptions.Tests := False;
  mOptions.Findings := False;
  mResult := TAtlasFinishCheck.Evaluate(mInput, mOptions);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Off)), Integer(Ord(mResult.Tests.State)));
  Assert.AreEqual('abgeschaltet', mResult.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Off)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(mResult.Verdict)));
end;

procedure TAtlasTrackerFinishCheckTests.DisabledCheckHasNoText;
var
  mOptions: TAtlasFinishOptions;
  mResult: TAtlasFinishResult;
begin
  mOptions := TAtlasFinishOptions.Defaults;
  mOptions.Enabled := False;
  mResult := TAtlasFinishCheck.Evaluate(GreenInput(cDescription), mOptions);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Disabled)), Integer(Ord(mResult.Verdict)));
  Assert.AreEqual('', mResult.Text);
end;

procedure TAtlasTrackerFinishCheckTests.FindingsListLocations;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Findings := TAtlasFinishFindings.Create(TArray<TAtlasFinishFinding>.Create(
    TAtlasFinishFinding.Create('metric-method-length', 'TAtlasIdeIssueStart.Branch',
    'C:\Atlas\Source\IssueStart.pas', 212), TAtlasFinishFinding.Create('unused-uses', '', 'Other.pas', 3)));
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual('Atlas-Befunde in geänderten Zeilen', mResult.Findings.Title);
  Assert.AreEqual('2 neu · metric-method-length TAtlasIdeIssueStart.Branch (IssueStart.pas:212) · ' +
    'unused-uses (Other.pas:3)', mResult.Findings.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.ReportListsSections;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput(cDescription);
  mInput.Findings := TAtlasFinishFindings.Unchecked;
  Assert.AreEqual('#1926 beenden'#13#10 +
    'Checkliste 3/5: 2 offen: Handtest mit zwei Arbeitskopien · Delphi-Build 0/0/0'#13#10 +
    'Betroffene Tests: 14 von 14 grün · Atlas.Core.Tracker.Projects.Tests'#13#10 +
    'Atlas-Befunde in geänderten Zeilen: nicht geprüft', Check(mInput).Text);
end;

procedure TAtlasTrackerFinishCheckTests.CaptionMarksNumbers;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  Assert.AreEqual('#1926 beenden', Check(mInput).Caption);
  mInput.Key := 'ATL-5';
  Assert.AreEqual('ATL-5 beenden', Check(mInput).Caption);
  mInput.Key := '#7';
  Assert.AreEqual('#7 beenden', Check(mInput).Caption);
end;

procedure TAtlasTrackerFinishCheckTests.TimeoutIsClamped;
var
  mOptions: TAtlasFinishOptions;
begin
  mOptions := TAtlasFinishOptions.Defaults;
  Assert.AreEqual(Integer(20), mOptions.Timeout);
  mOptions.TimeoutSeconds := 1;
  Assert.AreEqual(Integer(5), mOptions.Timeout);
  mOptions.TimeoutSeconds := 500;
  Assert.AreEqual(Integer(120), mOptions.Timeout);
end;

procedure TAtlasTrackerFinishCheckTests.EnglishTexts;
var
  mResult: TAtlasFinishResult;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  mResult := Check(GreenInput(cDescription));
  Assert.AreEqual('Finish #1926', mResult.Caption);
  Assert.AreEqual('Checklist 3/5', mResult.Checklist.Title);
  Assert.AreEqual('2 open: Handtest mit zwei Arbeitskopien · Delphi-Build 0/0/0', mResult.Checklist.Detail);
  Assert.AreEqual('14 of 14 passed · Atlas.Core.Tracker.Projects.Tests', mResult.Tests.Detail);
  Assert.AreEqual('Atlas findings in changed lines', mResult.Findings.Title);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerFinishCheckTests);

end.
