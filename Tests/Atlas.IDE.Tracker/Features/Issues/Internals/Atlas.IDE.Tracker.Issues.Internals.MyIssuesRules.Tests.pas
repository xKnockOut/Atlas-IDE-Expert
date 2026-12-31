unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesRules.Tests;

// Tests der Regeln für die Ansicht „Meine Issues“ (#3093): „Prüfen …“ nur im
// Prüfzustand mit Git oder SVN, Felder einer Zeile wie TAtlasMyIssues.Fields und
// mit issues.tags (#3803) ohne Labels,
// Branch für „Beginnen“ nach Muster, leer beim bloßen Merken oder ohne
// Versionsverwaltung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMyIssuesRulesTests = class
  public
    [Test]
    procedure ReviewsOnlyInReviewState;
    [Test]
    procedure FieldsFollowTracker;
    [Test]
    procedure StartBranchFollowsPattern;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesRules;

function SampleIssue: TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := '#753';
  Result.Number := 753;
  Result.Title := 'Atlas-Bereiche und Layout der Willkommensseite';
  Result.State := 'in review';
  Result.Labels := TArray<string>.Create('plugin', 'welcome');
end;

procedure TAtlasMyIssuesRulesTests.ReviewsOnlyInReviewState;
var
  mRules: IAtlasMyIssuesRules;
  mView: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
begin
  mRules := TAtlasMyIssuesRules.Create;
  mView := Default(TAtlasIssuesView);
  mView.VcsKind := TAtlasVcsKind.Git;
  mView.ReviewStates := TArray<string>.Create('In Review');
  mIssue := SampleIssue;
  Assert.IsTrue(mRules.Reviews(mView, mIssue));
  mView.VcsKind := TAtlasVcsKind.None;
  Assert.IsFalse(mRules.Reviews(mView, mIssue), 'ohne Git oder SVN');
  mView.VcsKind := TAtlasVcsKind.Git;
  mIssue.State := 'Offen';
  Assert.IsFalse(mRules.Reviews(mView, mIssue), 'außerhalb der Prüfzustände');
end;

procedure TAtlasMyIssuesRulesTests.FieldsFollowTracker;
var
  mRules: IAtlasMyIssuesRules;
  mView: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
  mExpected, mFields: TArray<string>;
begin
  mRules := TAtlasMyIssuesRules.Create;
  mIssue := SampleIssue;
  mIssue.Tags := TArray<TAtlasIssueTag>.Create(TAtlasIssueTag.Create('plugin', 'plugin', 'e30000', ''));
  mView := Default(TAtlasIssuesView);
  mExpected := TAtlasMyIssues.Fields(mIssue, False);
  mFields := mRules.Fields(mView, mIssue);
  Assert.AreEqual(string.Join('|', mExpected), string.Join('|', mFields));
  Assert.IsTrue(Length(mFields) > 0, 'Labels als Felder');
  mView.Options.Tags := True;
  Assert.AreEqual(0, Integer(Length(mRules.Fields(mView, mIssue))), 'Labels stehen als Tags da');
end;

procedure TAtlasMyIssuesRulesTests.StartBranchFollowsPattern;
var
  mRules: IAtlasMyIssuesRules;
  mView: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
begin
  mRules := TAtlasMyIssuesRules.Create;
  mView := Default(TAtlasIssuesView);
  mView.Options := TAtlasIssuesOptions.Create(TAtlasIssueStart.Branch, '', '', '{kennung} ');
  mView.VcsKind := TAtlasVcsKind.Git;
  mIssue := SampleIssue;
  Assert.AreEqual(TAtlasMyIssues.PlanStart(mView.VcsKind, mView.Options, mIssue).Branch,
    mRules.StartBranch(mView, mIssue));
  Assert.AreNotEqual('', mRules.StartBranch(mView, mIssue));
  mView.Options.Start := TAtlasIssueStart.Remember;
  Assert.AreEqual('', mRules.StartBranch(mView, mIssue), 'nur merken');
  mView.Options.Start := TAtlasIssueStart.Branch;
  mView.VcsKind := TAtlasVcsKind.None;
  Assert.AreEqual('', mRules.StartBranch(mView, mIssue), 'ohne Versionsverwaltung');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMyIssuesRulesTests);

end.
