unit Atlas.Common.History.CommitLinks.Tests;

// Tests der Verweise einer Commit-Nachricht (#2588): Pull Request aus Merge-Commit und Squash-Titel, Issues ohne
// den Pull Request, mit Schlüsselwort geschlossene Issues. Ohne Netz: nur die Nachricht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCommitLinksTests = class
  public
    [Test]
    procedure MergeCommitNamesPullRequest;
    [Test]
    procedure SquashTitleNamesPullRequest;
    [Test]
    procedure NumberInsideTitleIsIssue;
    [Test]
    procedure OtherHostsNamePullRequest;
    [Test]
    procedure ClosingKeywordsCloseIssues;
    /// <summary>Schlüsselwort in Klammern, mit Doppelpunkt oder in Markdown hervorgehoben.</summary>
    [Test]
    procedure ClosingKeywordInBrackets;
    [Test]
    procedure WithoutReferences;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.CommitLinks;

function Issues(const ALinks: TCommitLinks): string;
begin
  Result := string.Join(',', ALinks.Issues);
end;

procedure TCommitLinksTests.MergeCommitNamesPullRequest;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('Merge pull request #418 from anna/belege'#10#10'Belege erneut drucken (#412)');
  Assert.AreEqual(418, mLinks.PullRequest);
  Assert.AreEqual('#412', Issues(mLinks));
end;

procedure TCommitLinksTests.SquashTitleNamesPullRequest;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('Belege drucken (Teil von #412) (#418)'#13#10#13#10'Siehe #418 und #9');
  Assert.AreEqual(418, mLinks.PullRequest);
  Assert.AreEqual('#412,#9', Issues(mLinks), 'der Pull Request ist kein Issue');
  Assert.AreEqual(12, TCommitLinks.Parse('Summe schneller (#12)  ').PullRequest);
end;

procedure TCommitLinksTests.NumberInsideTitleIsIssue;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('Summe (#12) schneller');
  Assert.AreEqual(0, mLinks.PullRequest);
  Assert.AreEqual('#12', Issues(mLinks));
  Assert.AreEqual(0, TCommitLinks.Parse('Summe (owner/repo#12)').PullRequest, 'fremdes Repository');
  Assert.AreEqual(0, TCommitLinks.Parse('Merge branch ''main'' into feature').PullRequest);
end;

procedure TCommitLinksTests.OtherHostsNamePullRequest;
begin
  Assert.AreEqual(418, TCommitLinks.Parse('Merged PR 418: Belege drucken').PullRequest, 'Azure DevOps');
  Assert.AreEqual(12, TCommitLinks.Parse('Merged in feature/x (pull request #12)').PullRequest, 'Bitbucket');
end;

procedure TCommitLinksTests.ClosingKeywordsCloseIssues;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('Fix (#12)'#10#10'Closes #7, fixes owner/repo#9'#10'RESOLVED: #5'#10'Siehe #3');
  Assert.AreEqual(12, mLinks.PullRequest);
  Assert.AreEqual('#7,owner/repo#9,#5,#3', Issues(mLinks));
  Assert.AreEqual('#7,owner/repo#9,#5', string.Join(',', mLinks.Closes));
end;

procedure TCommitLinksTests.ClosingKeywordInBrackets;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('Belege drucken (#12)'#10#10'(fixes #13)'#10'Rest (fixes: #14, closes #15)'#10 +
    '**Closes** #16'#10'(siehe #17)');
  Assert.AreEqual('#13,#14,#15,#16', string.Join(',', mLinks.Closes));
end;

procedure TCommitLinksTests.WithoutReferences;
var
  mLinks: TCommitLinks;
begin
  mLinks := TCommitLinks.Parse('');
  Assert.AreEqual(0, mLinks.PullRequest);
  Assert.AreEqual(0, Integer(Length(mLinks.Issues)));
  Assert.AreEqual(0, Integer(Length(mLinks.Closes)));
  mLinks := TCommitLinks.Parse('ATL-97 Speicher');
  Assert.AreEqual(0, mLinks.PullRequest);
  Assert.AreEqual('ATL-97', Issues(mLinks));
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitLinksTests);

end.
