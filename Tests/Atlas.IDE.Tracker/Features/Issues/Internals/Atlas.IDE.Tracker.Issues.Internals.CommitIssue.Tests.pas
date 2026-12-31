/// <summary>Aktives Issue mit Präfix für die Commit-Nachricht (#2587).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CommitIssue.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Kennung, Titel und Präfix aus dem aktiven Issue.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerCommitIssueTests = class
  public
    /// <summary>Der Präfix folgt dem Muster wie im Commit-Dialog und im Git-Hook.</summary>
    [Test]
    procedure PrefixFollowsPattern;
    /// <summary>Ohne Muster gibt es keinen Präfix, Kennung und Titel bleiben.</summary>
    [Test]
    procedure WithoutPatternNoPrefix;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.CommitIssue;

/// <summary>Issue ATL-12 „Belege drucken“.</summary>
function Issue: TAtlasIssueWorkIssue;
begin
  Result := Default(TAtlasIssueWorkIssue);
  Result.Key := 'ATL-12';
  Result.Title := 'Belege drucken';
end;

{ TAtlasTrackerCommitIssueTests }

procedure TAtlasTrackerCommitIssueTests.PrefixFollowsPattern;
var
  mIssue: TAtlasCommitIssue;
begin
  mIssue := TAtlasTrackerCommitIssue.Make(Issue, '{kennung}: ');
  Assert.AreEqual('ATL-12', mIssue.Key);
  Assert.AreEqual('Belege drucken', mIssue.Title);
  Assert.AreEqual('ATL-12: ', mIssue.Prefix);
end;

procedure TAtlasTrackerCommitIssueTests.WithoutPatternNoPrefix;
var
  mIssue: TAtlasCommitIssue;
begin
  mIssue := TAtlasTrackerCommitIssue.Make(Issue, '');
  Assert.AreEqual('ATL-12', mIssue.Key);
  Assert.AreEqual('Belege drucken', mIssue.Title);
  Assert.AreEqual('', mIssue.Prefix);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerCommitIssueTests);

end.
