/// <summary>Tests des Zählens bei GitHub (#2440) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCounts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>total_count, Kennungen und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubCountsTests = class
  public
    /// <summary>Die Zahl steht in total_count; geholt wird höchstens ein Eintrag.</summary>
    [Test]
    procedure CountComesFromTotalCount;
    /// <summary>Nennungen: wörtliche Suche nach offenen Issues, Kennungen aus derselben Antwort.</summary>
    [Test]
    procedure MentionsComeWithKeys;
    /// <summary>Suchtext für IAtlasTrackerProvider.Search: ohne Repository, das setzt die Suche selbst
    /// davor.</summary>
    [Test]
    procedure MentionTextLeavesTheRepositoryToTheSearch;
    /// <summary>Zu viele Anfragen, Antworten ohne Zahl und fehlender Suchtext.</summary>
    [Test]
    procedure ErrorsAreReported;
    /// <summary>Der Anbieter bietet das Zählen an.</summary>
    [Test]
    procedure ProviderOffersCounts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCounts,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Anfang der Suche.</summary>
  cSearchUrl = 'https://api.github.com/search/issues?q=';
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf beim GitHub-Ziel mit AQuery über ATransport.</summary>
function CallOf(const ATransport: IAtlasCiTransport; const AQuery: string): TAtlasTrackerCall;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := GitHubTarget;
  mTarget.Query := AQuery;
  Result := TAtlasTrackerCall.Create(mTarget, ATransport, cTimeoutMs);
end;

{ TAtlasGitHubCountsTests }

procedure TAtlasGitHubCountsTests.CountComesFromTotalCount;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cSearchUrl, 200, '{"total_count":412,"items":[{"number":7}]}');
  Assert.IsTrue(TAtlasGitHubCounts.CountIssues(CallOf(mTransport, 'label:bug'), mCount, mError));
  Assert.AreEqual(412, mCount);
  Assert.IsTrue(mFake.Calls[0].Contains('label%3Abug') and mFake.Calls[0].Contains('per_page=1&'), mFake.Calls[0]);
end;

procedure TAtlasGitHubCountsTests.MentionsComeWithKeys;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: TAtlasMentionCount;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cSearchUrl, 200, '{"total_count":3,"items":[{"number":7},{"number":0},{"number":9},' +
    '{"number":11}]}');
  Assert.IsTrue(TAtlasGitHubCounts.CountMentions(CallOf(mTransport, 'egal'), 'A.B', 2, mCount, mError));
  Assert.AreEqual('3:#7,#9', IntToStr(mCount.Count) + ':' + string.Join(',', mCount.Keys));
  Assert.IsTrue(mFake.Calls[0].Contains('state%3Aopen%20%22A.B%22&per_page=2'), mFake.Calls[0]);
end;

procedure TAtlasGitHubCountsTests.MentionTextLeavesTheRepositoryToTheSearch;
var
  mProvider: IAtlasTrackerProvider;
  mCounts: IAtlasTrackerIssueCounts;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerIssueCounts, mCounts));
  Assert.AreEqual('state:open "Atlas.Core.Unit1"', mCounts.MentionText('Atlas.Core.Unit1'));
  Assert.AreEqual('state:open "a b"', mCounts.MentionText(' "a b" '));
  Assert.AreEqual('', mCounts.MentionText(' "" '));
end;

procedure TAtlasGitHubCountsTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mMentions: TAtlasMentionCount;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('GET', cSearchUrl, 403, '');
  mFake.Answer('GET', cSearchUrl, 200, '{"items":[]}');
  Assert.IsFalse(TAtlasGitHubCounts.CountIssues(CallOf(mTransport, 'x'), mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.IsFalse(TAtlasGitHubCounts.CountIssues(CallOf(mTransport, 'x'), mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  Assert.IsFalse(TAtlasGitHubCounts.CountMentions(CallOf(mTransport, 'x'), ' " ', 3, mMentions, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasGitHubCountsTests.ProviderOffersCounts;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mCounts: IAtlasTrackerIssueCounts;
  mCount: Integer;
  mMentions: TAtlasMentionCount;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cSearchUrl, 200, '{"total_count":1,"items":[{"number":7}]}');
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerIssueCounts, mCounts));
  Assert.IsTrue(mCounts.CountIssues(CallOf(mTransport, 'x'), mCount, mError));
  Assert.IsTrue(mCounts.CountMentions(CallOf(mTransport, 'x'), 'Unit1', 3, mMentions, mError));
  Assert.AreEqual(2, mCount + mMentions.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubCountsTests);

end.
