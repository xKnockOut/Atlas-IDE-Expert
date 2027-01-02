unit Atlas.IDE.Tracker.Issues.Internals.FinishCheck.Tests;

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
    /// <summary>Grenzen und Vorgabe des Zeitlimits stimmen mit denen der Einstellung überein.</summary>
    [Test]
    procedure TimeoutLimitsMatchTheSetting;
    [Test]
    procedure EnglishTexts;
    /// <summary>Zu Beginn laufen alle Abschnitte; das Urteil steht erst, wenn keiner mehr läuft.</summary>
    [Test]
    procedure RunningUntilEverySectionIsKnown;
    /// <summary>Ohne Beschreibung ist die Checkliste nicht geprüft, nicht leer.</summary>
    [Test]
    procedure MissingDescriptionIsNotChecked;
    /// <summary>Befunde bis zum Zeitlimit zählen, mit dem Zusatz „nicht vollständig geprüft“.</summary>
    [Test]
    procedure PartialFindingsWarn;
    /// <summary>Geänderte Include-Dateien prüft Atlas nicht für sich: Ohne Befunde ist der Abschnitt dann nicht grün
    /// (#4307).</summary>
    [Test]
    procedure ChangedIncludesAreNamed;
    /// <summary>SVN: Tests und Befunde nennen, dass nur nicht Übertragenes verglichen wurde; „alles grün“ ist das
    /// nicht.</summary>
    [Test]
    procedure UncommittedOnlyIsNamed;
    /// <summary>Weitere Arbeitskopien prüft niemand: Tests und Befunde nennen sie, „alles grün“ ist das nicht.
    /// </summary>
    [Test]
    procedure OtherCopiesAreNamed;
    /// <summary>Der Ordnername genügt, bei gleichen Namen steht der ganze Pfad da.</summary>
    [Test]
    procedure OtherCopiesByFolderName;
    /// <summary>Ungespeicherte Dateien: Grünes gilt als nicht geprüft, Warnungen bleiben, nicht Geprüftes bleibt
    /// unverändert.</summary>
    [Test]
    procedure UnsavedFilesAreNamed;
    /// <summary>Alle Tests nötig, aber keiner bekannt: nicht geprüft.</summary>
    [Test]
    procedure AllTestsNeededButNoneKnown;
    /// <summary>Alle Tests nötig: Die Zahlen gelten allen Tests, der Grund steht dabei.</summary>
    [Test]
    procedure AllTestsNeeded;
    /// <summary>Ergebnisse älter als der Code: eine Warnung mit ihrer Zahl.</summary>
    [Test]
    procedure OutdatedResultsWarn;
    /// <summary>Quellen außerhalb der Projekte: Grünes gilt als nicht geprüft, Rotes bleibt eine Warnung.</summary>
    [Test]
    procedure SourcesOutsideAreNotGreen;
    /// <summary>Viele Testunits werden gekürzt.</summary>
    [Test]
    procedure ManyUnitsAreShortened;
    /// <summary>Kurzer Stand und Punkte getrennt, die Befunde in derselben Reihenfolge.</summary>
    [Test]
    procedure SectionsKeepLinesApart;
    /// <summary>Ohne Anbieter oder ohne Punkte gibt es keine Einschätzung.</summary>
    [Test]
    procedure NoGuessUnlessWanted;
    /// <summary>Je Punkt die vermutete Stelle mit Grund oder „nicht erkennbar“; lange Punkte gekürzt.</summary>
    [Test]
    procedure GuessNamesPlaces;
    /// <summary>Die Vermutung ändert kein Urteil und keine Zusammenfassung; auch bei „alles grün“ steht sie da.
    /// </summary>
    [Test]
    procedure GuessCountsForNothing;
    /// <summary>Während der Anfrage steht der Anbieter da, danach gegebenenfalls, warum es keine Antwort gibt.
    /// </summary>
    [Test]
    procedure GuessNamesProviderAndReason;
    /// <summary>Nicht gesendete und ungespeicherte Dateien nennt auch die Einschätzung.</summary>
    [Test]
    procedure GuessNamesItsLimits;
    /// <summary>Alle Punkte oder nur die offenen, im Wortlaut.</summary>
    [Test]
    procedure ItemTextsWithAndWithoutDone;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck;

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

/// <summary>Grüne Eingabe mit zwei erledigten Punkten und der Einschätzung dazu: der erste belegt, der zweite nicht.
/// </summary>
function GuessedInput: TAtlasFinishInput;
begin
  Result := GreenInput('- [x] Licht'#10'- [x] Handtest');
  Result.Guess.Wanted := True;
  Result.Guess.Provider := 'Anbieter X';
  SetLength(Result.Guess.Items, 2);
  Result.Guess.Items[0] := TAtlasFinishGuess.Create('Licht');
  Result.Guess.Items[0].FileName := 'C:\Src/Laden.pas';
  Result.Guess.Items[0].Line := 212;
  Result.Guess.Items[0].Why := 'schaltet ein';
  Result.Guess.Items[1] := TAtlasFinishGuess.Create('Handtest');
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
  Assert.IsFalse(mResult.Complete, 'nicht „alles grün“: zwei Abschnitte sind aus');
  Assert.Contains(mResult.Text, 'Betroffene Tests: abgeschaltet');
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
  Assert.AreEqual('2 neu: metric-method-length TAtlasIdeIssueStart.Branch (IssueStart.pas:212) · ' +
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

procedure TAtlasTrackerFinishCheckTests.TimeoutLimitsMatchTheSetting;
begin
  Assert.AreEqual(Integer(TAtlasTrackerIssuesSettings.cMinIssuesFinishCheckSeconds),
    Integer(TAtlasFinishOptions.cMinTimeout));
  Assert.AreEqual(Integer(TAtlasTrackerIssuesSettings.cMaxIssuesFinishCheckSeconds),
    Integer(TAtlasFinishOptions.cMaxTimeout));
  Assert.AreEqual(Integer(TAtlasTrackerIssuesSettings.Defaults.IssuesFinishCheckTimeoutSeconds),
    Integer(TAtlasFinishOptions.cDefaultTimeout));
end;

procedure TAtlasTrackerFinishCheckTests.EnglishTexts;
var
  mResult: TAtlasFinishResult;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  mResult := Check(GreenInput(cDescription));
  Assert.AreEqual('End #1926', mResult.Caption);
  Assert.AreEqual('Checklist 3/5', mResult.Checklist.Title);
  Assert.AreEqual('2 open: Handtest mit zwei Arbeitskopien · Delphi-Build 0/0/0', mResult.Checklist.Detail);
  Assert.AreEqual('14 of 14 passed · Atlas.Core.Tracker.Projects.Tests', mResult.Tests.Detail);
  Assert.AreEqual('Atlas findings in changed lines', mResult.Findings.Title);
end;

procedure TAtlasTrackerFinishCheckTests.RunningUntilEverySectionIsKnown;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := TAtlasFinishInput.Started('1926');
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Running)), Integer(Ord(mResult.Verdict)));
  Assert.AreEqual('wird geprüft …', mResult.Summary);
  Assert.AreEqual('wird geprüft …', mResult.Checklist.Detail);
  Assert.AreEqual('wird geprüft …', mResult.Tests.Detail);
  Assert.AreEqual('wird geprüft …', mResult.Findings.Detail);
  mInput.Described := TAtlasFinishProgress.Done;
  mInput.Tests := TAtlasFinishTests.Create(0, 1, 0, nil);
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Running)), Integer(Ord(mResult.Verdict)), 'Befunde laufen noch');
  Assert.AreEqual('0 von 1 grün', mResult.Tests.Brief, 'Vorläufiges steht schon da');
  mInput.Findings := TAtlasFinishFindings.Create(nil);
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(mResult.Verdict)));
  Assert.AreEqual('', mResult.Summary);
end;

procedure TAtlasTrackerFinishCheckTests.MissingDescriptionIsNotChecked;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Described := TAtlasFinishProgress.Missed;
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(mResult.Checklist.State)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(mResult.Verdict)));
end;

procedure TAtlasTrackerFinishCheckTests.ChangedIncludesAreNamed;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('- [x] Licht');
  mInput.Findings.Includes := 2;
  mResult := Check(mInput);
  Assert.AreEqual('Include-Dateien nicht geprüft: 2 · keine neuen', mResult.Findings.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(mResult.Findings.State)));
  Assert.IsFalse(mResult.Complete, 'nicht „Alles grün“');
  mInput.Findings.Items := TArray<TAtlasFinishFinding>.Create(TAtlasFinishFinding.Create('unused-uses', '',
    '/src/Other.pas', 3));
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual('Include-Dateien nicht geprüft: 2 · 1 neu: unused-uses (Other.pas:3)', mResult.Findings.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.PartialFindingsWarn;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Findings := TAtlasFinishFindings.Unchecked;
  mInput.Findings.Items := TArray<TAtlasFinishFinding>.Create(TAtlasFinishFinding.Create('unused-uses', '',
    '/src/Other.pas', 3));
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Findings.State)));
  Assert.AreEqual('1 neu · nicht vollständig geprüft: unused-uses (Other.pas:3)', mResult.Findings.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.UncommittedOnlyIsNamed;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.OnlyUncommitted := True;
  Assert.AreEqual('nur nicht Übertragenes · keine neuen', Check(mInput).Findings.Detail);
  Assert.AreEqual('nur nicht Übertragenes · 14 von 14 grün · Atlas.Core.Tracker.Projects.Tests',
    Check(mInput).Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(Check(mInput).Verdict)));
  Assert.IsFalse(Check(mInput).Complete);
  Assert.AreEqual('Alles Geprüfte ist grün.', Check(mInput).Summary);
end;

procedure TAtlasTrackerFinishCheckTests.OtherCopiesAreNamed;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.OtherCopies := TArray<string>.Create('Basis', 'Druck');
  Assert.AreEqual('weitere Arbeitskopien nicht geprüft: Basis, Druck · keine neuen', Check(mInput).Findings.Detail);
  Assert.AreEqual('weitere Arbeitskopien nicht geprüft: Basis, Druck · 14 von 14 grün · ' +
    'Atlas.Core.Tracker.Projects.Tests', Check(mInput).Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(Check(mInput).Verdict)));
  Assert.IsFalse(Check(mInput).Complete);
  Assert.AreEqual('Alles Geprüfte ist grün.', Check(mInput).Summary);
  mInput.OtherCopies := TArray<string>.Create('A', 'B', 'C', 'D');
  Assert.AreEqual('weitere Arbeitskopien nicht geprüft: A, B, C (+1) · keine neuen', Check(mInput).Findings.Detail);
end;

/// <summary>Namen der weiteren Arbeitskopien aus AFolders, mit Komma getrennt.</summary>
function OtherCopies(const AFolders: array of string): string;
var
  mFolders: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mFolders, Length(AFolders));
  for mIndex := 0 to High(AFolders) do
  begin
    mFolders[mIndex] := AFolders[mIndex];
  end;
  Result := string.Join(', ', TAtlasFinishInput.OtherCopiesOf(mFolders));
end;

procedure TAtlasTrackerFinishCheckTests.OtherCopiesByFolderName;
begin
  Assert.AreEqual('Basis, Druck', OtherCopies(['D:\Kasse', 'D:\Basis', 'E:/Druck']));
  Assert.AreEqual('', OtherCopies(['D:\Kasse']), 'nur eine');
  Assert.AreEqual('', OtherCopies([]), 'keine');
  Assert.AreEqual('Basis', OtherCopies(['D:\Kasse', 'd:\kasse', 'D:\Basis', 'D:\BASIS']), 'mehrfach genannt');
  Assert.AreEqual('D:\Basis\trunk, Druck', OtherCopies(['D:\Kasse\trunk', 'D:\Basis\trunk', 'D:\Druck']),
    'gleicher Name wie die geprüfte');
end;

procedure TAtlasTrackerFinishCheckTests.UnsavedFilesAreNamed;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput('');
  mInput.Unsaved := 2;
  mInput.Tests := TAtlasFinishTests.Create(0, 1, 0, nil);
  mResult := Check(mInput);
  Assert.AreEqual('Dateien nicht gespeichert: 2 · 0 von 1 grün', mResult.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(mResult.Tests.State)));
  Assert.AreEqual('Dateien nicht gespeichert: 2 · keine neuen', mResult.Findings.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(mResult.Findings.State)));
  mInput.Tests := TAtlasFinishTests.Unchecked;
  Assert.AreEqual('nicht geprüft', Check(mInput).Tests.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.AllTestsNeededButNoneKnown;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.Tests := TAtlasFinishTests.Create(0, 0, 0, nil);
  mInput.Tests.All := True;
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(Check(mInput).Tests.State)));
  Assert.AreEqual('nicht geprüft', Check(mInput).Tests.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.AllTestsNeeded;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.Tests.All := True;
  Assert.AreEqual('14 von 14 grün · alle Tests nötig', Check(mInput).Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(Check(mInput).Verdict)));
end;

procedure TAtlasTrackerFinishCheckTests.OutdatedResultsWarn;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.Tests.Outdated := 6;
  Assert.AreEqual('14 von 20 grün · Ergebnis älter als der Code: 6 · Atlas.Core.Tracker.Projects.Tests',
    Check(mInput).Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(Check(mInput).Tests.State)));
end;

procedure TAtlasTrackerFinishCheckTests.SourcesOutsideAreNotGreen;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.Tests := TAtlasFinishTests.Create(0, 0, 0, nil);
  mInput.Tests.Outside := 2;
  Assert.AreEqual('Dateien außerhalb der Projekte: 2 · keine betroffenen Tests', Check(mInput).Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(Check(mInput).Tests.State)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(Check(mInput).Verdict)));
  mInput.Tests.Failed := 1;
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(Check(mInput).Tests.State)));
end;

procedure TAtlasTrackerFinishCheckTests.ManyUnitsAreShortened;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GreenInput('');
  mInput.Tests.Units := TArray<string>.Create('A.Tests', 'B.Tests', 'C.Tests');
  Assert.AreEqual('14 von 14 grün · A.Tests, B.Tests, C.Tests', Check(mInput).Tests.Detail);
  mInput.Tests.Units := TArray<string>.Create('A.Tests', 'B.Tests', 'C.Tests', 'D.Tests', 'E.Tests');
  Assert.AreEqual('14 von 14 grün · A.Tests, B.Tests, C.Tests (+2)', Check(mInput).Tests.Detail);
end;

procedure TAtlasTrackerFinishCheckTests.SectionsKeepLinesApart;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GreenInput(cDescription);
  mInput.Findings := TAtlasFinishFindings.Create(TArray<TAtlasFinishFinding>.Create(
    TAtlasFinishFinding.Create('unused-uses', 'Unit X wird nicht gebraucht', 'C:\Src\Other.pas', 3)));
  mResult := Check(mInput);
  Assert.AreEqual('2 offen', mResult.Checklist.Brief);
  Assert.AreEqual(Integer(2), Integer(Length(mResult.Checklist.Lines)));
  Assert.AreEqual('Delphi-Build 0/0/0', mResult.Checklist.Lines[1]);
  Assert.AreEqual('1 neu', mResult.Findings.Brief);
  Assert.AreEqual('unused-uses Unit X wird nicht gebraucht (Other.pas:3)', mResult.Findings.Lines[0]);
  Assert.AreEqual(Integer(1), Integer(Length(mResult.Found)));
  Assert.AreEqual('C:\Src\Other.pas', mResult.Found[0].FileName);
end;

procedure TAtlasTrackerFinishCheckTests.NoGuessUnlessWanted;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GuessedInput;
  mInput.Guess.Wanted := False;
  mInput.Guess.Withheld := 3;
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Off)), Integer(Ord(mResult.Guess.State)));
  Assert.IsFalse(mResult.Text.Contains('KI-Anbieter'), mResult.Text);
end;

procedure TAtlasTrackerFinishCheckTests.GuessNamesPlaces;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GuessedInput;
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Guess)), Integer(Ord(mResult.Guess.State)));
  Assert.AreEqual('Einschätzung KI-Anbieter (Vermutung)', mResult.Guess.Title);
  Assert.AreEqual('1 von 2 Punkten vermutlich belegt', mResult.Guess.Brief);
  Assert.AreEqual('„Licht“ → belegt durch Laden.pas:212 (schaltet ein)', mResult.Guess.Lines[0]);
  Assert.AreEqual('„Handtest“ → nicht erkennbar', mResult.Guess.Lines[1]);
  Assert.AreEqual(Integer(212), mResult.Guesses[0].Line, 'Vermutungen in derselben Reihenfolge');
  mInput.Guess.Items[0].Why := '';
  mInput.Guess.Items[1].Item := StringOfChar('p', 200);
  mResult := Check(mInput);
  Assert.AreEqual('„Licht“ → belegt durch Laden.pas:212', mResult.Guess.Lines[0]);
  Assert.AreEqual('„' + StringOfChar('p', TAtlasFinishCheck.cMaxGuessItem - 1) + '…“ → nicht erkennbar',
    mResult.Guess.Lines[1]);
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.AreEqual('"Licht" → covered by Laden.pas:212', Check(mInput).Guess.Lines[0]);
end;

procedure TAtlasTrackerFinishCheckTests.GuessCountsForNothing;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GuessedInput;
  mResult := Check(mInput);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(mResult.Verdict)));
  Assert.IsTrue(mResult.Complete);
  Assert.AreEqual('#1926 beenden'#13#10'Alles grün: Checkliste erledigt, Tests grün, keine neuen Befunde.'#13#10 +
    'Einschätzung KI-Anbieter (Vermutung): 1 von 2 Punkten vermutlich belegt: ' +
    '„Licht“ → belegt durch Laden.pas:212 (schaltet ein) · „Handtest“ → nicht erkennbar', mResult.Text);
  mInput.Guess.Progress := TAtlasFinishProgress.Running;
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(Check(mInput).Verdict)), 'wartet nicht');
  mInput.Guess.Progress := TAtlasFinishProgress.Missed;
  Assert.IsTrue(Check(mInput).Complete, 'ohne Antwort');
end;

procedure TAtlasTrackerFinishCheckTests.GuessNamesProviderAndReason;
var
  mInput: TAtlasFinishInput;
begin
  mInput := GuessedInput;
  mInput.Guess.Items := nil;
  mInput.Guess.Progress := TAtlasFinishProgress.Running;
  Assert.AreEqual('wird gefragt: Anbieter X', Check(mInput).Guess.Detail);
  mInput.Guess.Provider := '';
  Assert.AreEqual('wird geprüft …', Check(mInput).Guess.Detail);
  mInput.Guess.Progress := TAtlasFinishProgress.Missed;
  Assert.AreEqual('nicht geprüft', Check(mInput).Guess.Detail);
  mInput.Guess.Reason := 'Tagesgrenze erreicht';
  Assert.AreEqual('nicht geprüft · Tagesgrenze erreicht', Check(mInput).Guess.Detail);
  mInput.Guess.Reason := 'Zeile 1'#13#10'Zeile 2 ' + StringOfChar('x', 500);
  Assert.IsTrue(Check(mInput).Guess.Detail.StartsWith('nicht geprüft · Zeile 1 Zeile 2 xx'), 'eine Zeile');
  Assert.IsTrue(Length(Check(mInput).Guess.Detail) < 230, 'gekürzt');
end;

procedure TAtlasTrackerFinishCheckTests.GuessNamesItsLimits;
var
  mInput: TAtlasFinishInput;
  mResult: TAtlasFinishResult;
begin
  mInput := GuessedInput;
  mInput.Guess.Withheld := 2;
  mInput.Guess.Left := 15;
  mInput.Unsaved := 1;
  mInput.OnlyUncommitted := True;
  mResult := Check(mInput);
  Assert.AreEqual('Dateien nicht gespeichert: 1 · nur nicht Übertragenes · 1 von 2 Punkten vermutlich belegt · ' +
    'weitere Punkte nicht gefragt: 15 · nicht gesendete Dateien: 2', mResult.Guess.Brief);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Guess)), Integer(Ord(mResult.Guess.State)), 'bleibt eine Vermutung');
end;

procedure TAtlasTrackerFinishCheckTests.ItemTextsWithAndWithoutDone;
begin
  Assert.AreEqual('Spalte Arbeitskopien|Handtest mit zwei Arbeitskopien|Beginnen legt Branch an|Texte|' +
    'Delphi-Build 0/0/0', string.Join('|', TAtlasFinishCheck.ItemTexts(cDescription, False)));
  Assert.AreEqual('Handtest mit zwei Arbeitskopien|Delphi-Build 0/0/0',
    string.Join('|', TAtlasFinishCheck.ItemTexts(cDescription, True)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerFinishCheckTests);

end.
