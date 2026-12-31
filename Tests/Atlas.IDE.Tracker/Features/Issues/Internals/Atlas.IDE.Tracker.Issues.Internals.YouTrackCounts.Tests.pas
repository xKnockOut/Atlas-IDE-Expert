/// <summary>Tests des Zählens bei YouTrack (#2440) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackCounts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Anfrage, Nachfragen bei -1, Nennungen und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackCountsTests = class
  public
    /// <summary>Fragt mit der ganzen Abfrage samt Projekt.</summary>
    [Test]
    procedure PostsTheFullQuery;
    /// <summary>-1 heißt „zählt noch“: Der Anbieter wartet und fragt nach.</summary>
    [Test]
    procedure AsksAgainWhileCounting;
    /// <summary>Nach drei Versuchen bleibt die Zahl unbekannt, ohne Fehler.</summary>
    [Test]
    procedure GivesUpAfterThreeTries;
    /// <summary>Der Suchtext steht in Anführungszeichen, damit Punkte keine Trenner sind.</summary>
    [Test]
    procedure MentionQueryQuotesTheText;
    /// <summary>Suchtext für IAtlasTrackerProvider.Search: ohne Projekt, das setzt die Suche selbst davor.</summary>
    [Test]
    procedure MentionTextLeavesTheProjectToTheSearch;
    /// <summary>Nennungen kommen mit den ersten Kennungen; ohne Treffer fragt niemand nach Kennungen.</summary>
    [Test]
    procedure MentionsBringKeys;
    /// <summary>Fehler des Servers und Antworten ohne Zahl.</summary>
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
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackCounts,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Adresse zum Zählen.</summary>
  cCountUrl = 'https://beispiel.youtrack.cloud/api/issuesGetter/count?fields=count';
  /// <summary>Anfang der Issue-Abfrage.</summary>
  cIssuesUrl = 'https://beispiel.youtrack.cloud/api/issues?query=';
  /// <summary>Zeit je Aufruf.</summary>
  cTimeoutMs = 5000;

/// <summary>Aufruf beim YouTrack-Ziel mit AQuery über ATransport.</summary>
function CallOf(const ATransport: IAtlasCiTransport; const AQuery: string): TAtlasTrackerCall;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := YouTrackTarget;
  mTarget.Query := AQuery;
  Result := TAtlasTrackerCall.Create(mTarget, ATransport, cTimeoutMs);
end;

/// <summary>Merkt sich die Wartezeiten, statt zu warten.</summary>
function Recorder(const ANote: TProc<string>): TAtlasCountWait;
begin
  Result :=
    procedure(AMs: Integer)
    begin
      ANote(IntToStr(AMs));
    end;
end;

{ TAtlasYouTrackCountsTests }

procedure TAtlasYouTrackCountsTests.PostsTheFullQuery;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cCountUrl, 200, '{"count":29,"$type":"IssueCountResponse"}');
  Assert.IsTrue(TAtlasYouTrackCounts.CountIssues(CallOf(mTransport, 'State: Offen'), nil, mCount, mError));
  Assert.AreEqual(29, mCount);
  Assert.AreEqual('POST ' + cCountUrl, string.Join('|', mFake.Calls));
  Assert.AreEqual('{"query":"project: ATL State: Offen"}', mFake.Bodies[0]);
end;

procedure TAtlasYouTrackCountsTests.AsksAgainWhileCounting;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mError: TAtlasCiFetchError;
  mWaits: string;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cCountUrl, 200, '{"count":-1}');
  mFake.AnswerOnce('POST', cCountUrl, 200, '{"count":-1}');
  mFake.Answer('POST', cCountUrl, 200, '{"count":7}');
  mWaits := '';
  Assert.IsTrue(TAtlasYouTrackCounts.CountIssues(CallOf(mTransport, 'x'), Recorder(
    procedure(AMs: string)
    begin
      mWaits := mWaits + AMs + ';';
    end), mCount, mError));
  Assert.AreEqual(7, mCount);
  Assert.AreEqual('300;900;', mWaits);
end;

procedure TAtlasYouTrackCountsTests.GivesUpAfterThreeTries;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('POST', cCountUrl, 200, '{"count":-1}');
  Assert.IsTrue(TAtlasYouTrackCounts.CountIssues(CallOf(mTransport, 'x'), Recorder(
    procedure(AMs: string)
    begin
      Assert.AreNotEqual('', AMs);
    end), mCount, mError));
  Assert.AreEqual(cAtlasCountUnknown, mCount);
  Assert.AreEqual(3, Integer(Length(mFake.Calls)));
end;

procedure TAtlasYouTrackCountsTests.MentionQueryQuotesTheText;
begin
  Assert.AreEqual('project: ATL #Unresolved "Atlas.Core.Tracker.TestFetch"',
    TAtlasYouTrackCounts.MentionQuery(YouTrackTarget, 'Atlas.Core.Tracker.TestFetch'));
  Assert.AreEqual('project: ATL #Unresolved "a b"', TAtlasYouTrackCounts.MentionQuery(YouTrackTarget, ' "a b" '));
  Assert.AreEqual('', TAtlasYouTrackCounts.MentionQuery(YouTrackTarget, ' "" '));
end;

procedure TAtlasYouTrackCountsTests.MentionTextLeavesTheProjectToTheSearch;
var
  mProvider: IAtlasTrackerProvider;
  mCounts: IAtlasTrackerIssueCounts;
begin
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerIssueCounts, mCounts));
  Assert.AreEqual('#Unresolved "Atlas.Core.Unit1"', mCounts.MentionText('Atlas.Core.Unit1'));
  Assert.AreEqual('#Unresolved "a b"', mCounts.MentionText(' "a b" '));
  Assert.AreEqual('', mCounts.MentionText(' "" '));
end;

procedure TAtlasYouTrackCountsTests.MentionsBringKeys;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: TAtlasMentionCount;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cCountUrl, 200, '{"count":3}');
  mFake.Answer('POST', cCountUrl, 200, '{"count":0}');
  mFake.Answer('GET', cIssuesUrl, 200, '[{"idReadable":"ATL-7"},{"idReadable":"../x"},{"idReadable":"ATL-9"}]');
  Assert.IsTrue(TAtlasYouTrackCounts.CountMentions(CallOf(mTransport, 'egal'), 'Unit1', 3, nil, mCount, mError));
  Assert.AreEqual('3:ATL-7,ATL-9', IntToStr(mCount.Count) + ':' + string.Join(',', mCount.Keys));
  Assert.IsTrue(mFake.Calls[1].Contains('&fields=idReadable&$top=3'), mFake.Calls[1]);
  Assert.IsTrue(TAtlasYouTrackCounts.CountMentions(CallOf(mTransport, 'egal'), 'Unit2', 3, nil, mCount, mError));
  Assert.AreEqual(0, mCount.Count);
  Assert.AreEqual(3, Integer(Length(mFake.Calls)));
end;

procedure TAtlasYouTrackCountsTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCount: Integer;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.AnswerOnce('POST', cCountUrl, 401, '');
  mFake.Answer('POST', cCountUrl, 200, '{"x":1}');
  Assert.IsFalse(TAtlasYouTrackCounts.CountIssues(CallOf(mTransport, 'x'), nil, mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackCounts.CountIssues(CallOf(mTransport, 'x'), nil, mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
  Assert.IsFalse(TAtlasYouTrackCounts.CountIssues(CallOf(nil, 'x'), nil, mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasYouTrackCountsTests.ProviderOffersCounts;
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
  mFake.Answer('POST', cCountUrl, 200, '{"count":0}');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerIssueCounts, mCounts));
  Assert.IsTrue(mCounts.CountIssues(CallOf(mTransport, 'x'), mCount, mError));
  Assert.IsTrue(mCounts.CountMentions(CallOf(mTransport, 'x'), 'Unit1', 3, mMentions, mError));
  Assert.AreEqual(0, mCount + mMentions.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackCountsTests);

end.
