unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions.Tests;

// Texte der Merge-Risiken (#3637) auf Deutsch: Leiste lang und kurz, Knöpfe, Meldungen und Liste für das
// Ergebnisfenster.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasMergeRisksCaptionsTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BarNamesPlaces;
    [Test]
    procedure BarNamesConflicts;
    [Test]
    procedure BarNamesConflictsAndPlaces;
    [Test]
    procedure BarOffersOnlyWhatIsPossible;
    [Test]
    procedure BarNamesWhyNothingWasChecked;
    [Test]
    procedure IncompleteCheckIsMentioned;
    [Test]
    procedure CleanBranchIsReported;
    [Test]
    procedure StaleStateIsMentioned;
    [Test]
    procedure MissingTargetIsExplained;
    [Test]
    procedure OutcomeIsReported;
    [Test]
    procedure ResultsAreGroupedByFile;
    [Test]
    procedure ConflictsComeFirst;
    [Test]
    procedure NoticeWarnsWithBothTexts;
    [Test]
    procedure NoticeHasOnlyOfferedButtons;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions;

function Target: TAtlasVcsMergeTarget;
begin
  Result := TAtlasVcsMergeTarget.Empty;
  Result.State := TAtlasVcsMergeState.Ready;
  Result.Branch := 'feature/x';
  Result.CheckedOut := True;
  Result.MainBranch := 'main';
  Result.Remote := 'origin';
end;

/// <summary>Stelle in Zeile ALine von AFile, gebrochen von ACommit ('' unbekannt).</summary>
function Finding(const AFile: string; ALine: Integer; const AMessage, ACommit: string): TAtlasMergeRiskFinding;
begin
  Result := Default(TAtlasMergeRiskFinding);
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Message := AMessage;
  Result.Commit := ACommit;
  Result.CommitTitle := 'Titel';
end;

/// <summary>Bericht mit AConflicts Textkonflikten und AFindings Stellen.</summary>
function Report(AConflicts, AFindings: Integer): TAtlasMergeRiskReport;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasMergeRiskReport);
  Result.State := TAtlasMergeRiskState.Checked;
  Result.CheckedUnits := 9;
  SetLength(Result.Conflicts, AConflicts);
  for mIndex := 0 to AConflicts - 1 do
  begin
    Result.Conflicts[mIndex] := Format('Konflikt%d.pas', [mIndex]);
  end;
  SetLength(Result.Findings, AFindings);
  for mIndex := 0 to AFindings - 1 do
  begin
    Result.Findings[mIndex] := Finding('Bon.pas', mIndex + 1, 'Meldung', '');
  end;
end;

/// <summary>Leiste zu Report(AConflicts, AFindings).</summary>
function BarOf(AConflicts, AFindings: Integer): TAtlasMergeRiskBarView;
begin
  Result := TAtlasMergeRisksCaptions.Bar(Target, Report(AConflicts, AFindings));
end;

/// <summary>Knöpfe der Hinweisleiste zu AView als „Ord:Beschriftung;“; jeder braucht einen Hinweis.</summary>
function ButtonsOf(const AView: TAtlasMergeRiskBarView): string;
var
  mButtons: TArray<TAtlasMergeRiskButton>;
  mNotice: TAtlasNoticeView;
  mIndex: Integer;
begin
  Result := '';
  mButtons := TAtlasMergeRisksCaptions.Buttons(AView);
  mNotice := TAtlasMergeRisksCaptions.Notice(AView);
  Assert.AreEqual(Integer(Length(mButtons)), Integer(Length(mNotice.Buttons)));
  for mIndex := 0 to High(mButtons) do
  begin
    Result := Result + Format('%d:%s;', [Ord(mButtons[mIndex]), mNotice.Buttons[mIndex].Caption]);
    Assert.AreNotEqual('', mNotice.Buttons[mIndex].Hint);
  end;
end;

{ TAtlasMergeRisksCaptionsTests }

procedure TAtlasMergeRisksCaptionsTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasMergeRisksCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasMergeRisksCaptionsTests.BarNamesPlaces;
begin
  Assert.AreEqual('Nach dem Zusammenführen mit main passen 2 Stellen nicht mehr.', BarOf(0, 2).Text);
  Assert.AreEqual('2 Stellen passen nicht mehr.', BarOf(0, 2).ShortText);
  Assert.AreEqual('Nach dem Zusammenführen mit main passt 1 Stelle nicht mehr.', BarOf(0, 1).Text);
  Assert.AreEqual('1 Stelle passt nicht mehr.', BarOf(0, 1).ShortText);
end;

procedure TAtlasMergeRisksCaptionsTests.BarNamesConflicts;
begin
  Assert.AreEqual('1 Datei hat Textkonflikte mit main.', BarOf(1, 0).Text);
  Assert.AreEqual('1 Datei mit Textkonflikt.', BarOf(1, 0).ShortText);
  Assert.AreEqual('3 Dateien haben Textkonflikte mit main.', BarOf(3, 0).Text);
  Assert.AreEqual('3 Dateien mit Textkonflikten.', BarOf(3, 0).ShortText);
end;

procedure TAtlasMergeRisksCaptionsTests.BarNamesConflictsAndPlaces;
begin
  Assert.AreEqual('1 Datei hat Textkonflikte mit main, 2 weitere Stellen passen nach dem Zusammenführen nicht mehr.',
    BarOf(1, 2).Text);
  Assert.AreEqual('1 Datei mit Textkonflikt, 2 Stellen passen nicht mehr.', BarOf(1, 2).ShortText);
  Assert.AreEqual('2 Dateien haben Textkonflikte mit main, 1 weitere Stelle passt nach dem Zusammenführen nicht mehr.',
    BarOf(2, 1).Text);
end;

procedure TAtlasMergeRisksCaptionsTests.BarOffersOnlyWhatIsPossible;
var
  mTarget: TAtlasVcsMergeTarget;
  mView: TAtlasMergeRiskBarView;
begin
  Assert.IsTrue(BarOf(0, 1).CanShow and BarOf(0, 1).CanMerge);
  Assert.IsTrue(BarOf(1, 1).CanShow);
  Assert.IsFalse(BarOf(1, 1).CanMerge, 'Textkonflikte: Git würde ablehnen');
  mTarget := Target;
  mTarget.CheckedOut := False;
  mView := TAtlasMergeRisksCaptions.Bar(mTarget, Report(0, 1));
  Assert.IsTrue(mView.CanShow);
  Assert.IsFalse(mView.CanMerge, 'anderer Branch');
end;

procedure TAtlasMergeRisksCaptionsTests.BarNamesWhyNothingWasChecked;
var
  mView: TAtlasMergeRiskBarView;
begin
  mView := TAtlasMergeRisksCaptions.Bar(Target, TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.OldGit, 'x'));
  Assert.AreEqual('Merge-Risiken mit main nicht geprüft: Dafür braucht Atlas Git ab 2.38.', mView.Text);
  Assert.AreEqual('Merge-Risiken nicht geprüft.', mView.ShortText);
  Assert.IsFalse(mView.CanShow);
  Assert.IsTrue(mView.CanMerge);
  mView := TAtlasMergeRisksCaptions.Bar(Target,
    TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, 'Index nicht fertig'));
  Assert.AreEqual('Merge-Risiken mit main nicht geprüft: Index nicht fertig.', mView.Text);
end;

procedure TAtlasMergeRisksCaptionsTests.IncompleteCheckIsMentioned;
const
  cNote = 'Zu viele Units sind betroffen, einen Teil hat Atlas ausgelassen.';
var
  mReport: TAtlasMergeRiskReport;
begin
  mReport := Report(0, 0);
  mReport.State := TAtlasMergeRiskState.Partial;
  Assert.AreEqual('Merge-Risiken mit main nicht vollständig geprüft: ' + cNote,
    TAtlasMergeRisksCaptions.Report(Target, mReport));
  Assert.AreEqual('Merge-Risiken mit main nicht vollständig geprüft: ' + cNote,
    TAtlasMergeRisksCaptions.Bar(Target, mReport).Text);
  Assert.AreEqual('Merge-Risiken nicht vollständig geprüft.', TAtlasMergeRisksCaptions.Bar(Target, mReport).ShortText);
  mReport := Report(0, 1);
  mReport.State := TAtlasMergeRiskState.Partial;
  Assert.AreEqual('Nach dem Zusammenführen mit main passt 1 Stelle nicht mehr. ' + cNote,
    TAtlasMergeRisksCaptions.Bar(Target, mReport).Text);
  mReport := Report(1, 0);
  mReport.State := TAtlasMergeRiskState.NamesUnchecked;
  Assert.AreEqual('1 Datei hat Textkonflikte mit main. Der Symbolindex kennt die RTL nicht, geprüft sind nur ' +
    'Textkonflikte.', TAtlasMergeRisksCaptions.Bar(Target, mReport).Text);
end;

procedure TAtlasMergeRisksCaptionsTests.CleanBranchIsReported;
var
  mReport: TAtlasMergeRiskReport;
begin
  mReport := Report(0, 0);
  Assert.AreEqual('feature/x passt zu main (9 Units geprüft).', TAtlasMergeRisksCaptions.Report(Target, mReport));
  mReport.CheckedUnits := 1;
  Assert.AreEqual('feature/x passt zu main (1 Unit geprüft).', TAtlasMergeRisksCaptions.Report(Target, mReport));
  mReport := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, '');
  Assert.AreEqual('Merge-Risiken mit main nicht geprüft: Der Server hat keinen Bericht geliefert.',
    TAtlasMergeRisksCaptions.Report(Target, mReport));
end;

procedure TAtlasMergeRisksCaptionsTests.StaleStateIsMentioned;
const
  cNote = 'Der Abruf vom Server ist gescheitert, es gilt der letzte Stand.';
var
  mTarget: TAtlasVcsMergeTarget;
begin
  mTarget := Target;
  mTarget.Stale := True;
  Assert.EndsWith(' ' + cNote, TAtlasMergeRisksCaptions.Report(mTarget, Report(0, 0)));
  Assert.EndsWith(' ' + cNote, TAtlasMergeRisksCaptions.Bar(mTarget, Report(0, 1)).Text);
  Assert.AreEqual('1 Stelle passt nicht mehr.', TAtlasMergeRisksCaptions.Bar(mTarget, Report(0, 1)).ShortText);
  Assert.EndsWith(' ' + cNote, TAtlasMergeRisksCaptions.Outcome(mTarget, TAtlasVcsMergeOutcome.Merged));
  Assert.EndsWith(' ' + cNote, TAtlasMergeRisksCaptions.Outcome(mTarget, TAtlasVcsMergeOutcome.UpToDate));
  Assert.DoesNotContain(TAtlasMergeRisksCaptions.Outcome(mTarget, TAtlasVcsMergeOutcome.Rejected), cNote,
    'nichts zusammengeführt: Der Stand des Hauptbranches spielt keine Rolle');
end;

procedure TAtlasMergeRisksCaptionsTests.MissingTargetIsExplained;
var
  mTarget: TAtlasVcsMergeTarget;
  mState: TAtlasVcsMergeState;
begin
  mTarget := Target;
  for mState := Low(TAtlasVcsMergeState) to High(TAtlasVcsMergeState) do
  begin
    mTarget.State := mState;
    Assert.StartsWith('Merge-Risiken: ', TAtlasMergeRisksCaptions.NoTarget(mTarget));
  end;
  mTarget.State := TAtlasVcsMergeState.OnMainBranch;
  mTarget.Branch := 'main';
  Assert.AreEqual('Merge-Risiken: main ist selbst der Hauptbranch, es gibt nichts zusammenzuführen.',
    TAtlasMergeRisksCaptions.NoTarget(mTarget));
end;

procedure TAtlasMergeRisksCaptionsTests.OutcomeIsReported;
begin
  Assert.AreEqual('origin/main in feature/x zusammengeführt.',
    TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Merged));
  Assert.AreEqual('feature/x enthält origin/main schon.',
    TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.UpToDate));
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.LocalChanges), 'geänderte Dateien');
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Moved), 'andere Commits');
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Rejected), 'wie vorher');
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Unfinished), 'git status');
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Unfinished), 'vollständig');
  Assert.Contains(TAtlasMergeRisksCaptions.Outcome(Target, TAtlasVcsMergeOutcome.Failed), 'nicht lesbar');
end;

procedure TAtlasMergeRisksCaptionsTests.ResultsAreGroupedByFile;
var
  mReport: TAtlasMergeRiskReport;
  mList: TAtlasResultsItemList;
begin
  mReport := Report(0, 0);
  mReport.Findings := TArray<TAtlasMergeRiskFinding>.Create(Finding('Bon.pas', 42, 'Erste', '1a2b3c4'),
    Finding('Kasse.pas', 7, 'Zweite', ''), Finding('Bon.pas', 50, 'Dritte', ''));
  mList := TAtlasMergeRisksCaptions.Results(Target, mReport);
  Assert.AreEqual(TAtlasMergeRisksCaptions.cResultsOwner, mList.Owner);
  Assert.AreEqual('Merge-Risiken mit main', mList.Title);
  Assert.AreEqual(2, Integer(Length(mList.Groups)));
  Assert.AreEqual('Bon.pas (2)', mList.Groups[0].Caption);
  Assert.AreEqual('42: Erste · Commit 1a2b3c4 „Titel“', mList.Groups[0].Items[0].Caption);
  Assert.AreEqual('Bon.pas', mList.Groups[0].Items[0].FileName);
  Assert.AreEqual(41, mList.Groups[0].Items[0].Line, 'Sprungziele zählen ab 0');
  Assert.AreEqual('50: Dritte', mList.Groups[0].Items[1].Caption);
  Assert.AreEqual('Kasse.pas (1)', mList.Groups[1].Caption);
end;

procedure TAtlasMergeRisksCaptionsTests.ConflictsComeFirst;
var
  mList: TAtlasResultsItemList;
begin
  mList := TAtlasMergeRisksCaptions.Results(Target, Report(2, 1));
  Assert.AreEqual(2, Integer(Length(mList.Groups)));
  Assert.AreEqual('Textkonflikte (2)', mList.Groups[0].Caption);
  Assert.AreEqual('Konflikt1.pas', mList.Groups[0].Items[1].FileName);
  Assert.AreEqual('Bon.pas (1)', mList.Groups[1].Caption);
end;

procedure TAtlasMergeRisksCaptionsTests.NoticeWarnsWithBothTexts;
var
  mView: TAtlasMergeRiskBarView;
  mNotice: TAtlasNoticeView;
begin
  mView := TAtlasMergeRisksCaptions.Bar(Target, Report(0, 2));
  mNotice := TAtlasMergeRisksCaptions.Notice(mView);
  Assert.AreEqual(mView.Text, mNotice.Text);
  Assert.AreEqual(mView.ShortText, mNotice.ShortText);
  Assert.IsTrue(mNotice.Warning);
end;

procedure TAtlasMergeRisksCaptionsTests.NoticeHasOnlyOfferedButtons;
var
  mView: TAtlasMergeRiskBarView;
begin
  mView := Default(TAtlasMergeRiskBarView);
  Assert.AreEqual('2:✕;', ButtonsOf(mView), 'schließen geht immer');
  mView.CanShow := True;
  Assert.AreEqual('0:Anzeigen;2:✕;', ButtonsOf(mView));
  mView.CanMerge := True;
  Assert.AreEqual('0:Anzeigen;1:Trotzdem zusammenführen;2:✕;', ButtonsOf(mView));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMergeRisksCaptionsTests);

end.
