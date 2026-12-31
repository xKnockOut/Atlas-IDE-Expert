unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls.Tests;

// Pull Requests zu einem Commit (#2588) gegen eine Attrappe des Transports: Adresse nur mit gültigem Hash, kein, ein
// und mehrere Pull Requests mit Zustand, ganzer Text, von Hand verknüpfte Issues, unbekannter Commit und Fehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Transport, der beim Senden ohne Antwort bleibt; der Fehler ist wählbar, sonst fehlt das Netz.</summary>
  TOfflinePostTransport = class(TFakeTransport, IAtlasCiSend)
  private
    FError: TAtlasCiFetchError;
  public
    /// <summary>Transport mit dem Fehler AError beim Senden.</summary>
    constructor CreateWith(AError: TAtlasCiFetchError);
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
  end;

  /// <summary>Tests der Abfrage bei GitHub.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubCommitPullsTests = class
  public
    /// <summary>Adresse mit Repository und Hash.</summary>
    [Test]
    procedure UrlNamesRepositoryAndCommit;
    /// <summary>Ohne gültigen Hash gibt es keine Adresse.</summary>
    [Test]
    procedure UrlNeedsRealCommit;
    /// <summary>Leere Liste: kein Pull Request, kein Fehler.</summary>
    [Test]
    procedure NoPullIsAnAnswer;
    /// <summary>Mehrere Pull Requests mit Nummer, Titel, Text und Zustand.</summary>
    [Test]
    procedure ReadsPullsWithState;
    /// <summary>„Closes #N“ am Ende einer langen Beschreibung geht nicht verloren.</summary>
    [Test]
    procedure KeepsWholeBody;
    /// <summary>Verknüpfte Issues kommen über GraphQL, je Pull Request die eigenen.</summary>
    [Test]
    procedure ReadsLinkedIssues;
    /// <summary>Kein Pull Request: keine zweite Anfrage.</summary>
    [Test]
    procedure WithoutPullNoLinkedQuery;
    /// <summary>Scheitert die zweite Anfrage beim Server oder am Token, bleibt der Pull Request; seine verknüpften
    /// Issues gelten als unbekannt.</summary>
    [Test]
    [TestCase('Status', '403,{}')]
    [TestCase('Kein GraphQL', '404,Not Found')]
    [TestCase('Kein JSON', '200,<html>')]
    [TestCase('Serverfehler', '502,Bad Gateway')]
    [TestCase('Kontingent', '200,{"errors":[{"type":"RATE_LIMITED"}]}')]
    procedure RefusedLinkedQueryKeepsPull(AStatus: Integer; const AText: string);
    /// <summary>Zeitgrenze der zweiten Anfrage: Der Pull Request bleibt, seine verknüpften Issues sind unbekannt.
    /// </summary>
    [Test]
    procedure LinkedQueryTimeoutKeepsPull;
    /// <summary>Bricht das Netz vor der zweiten Anfrage ab, gilt die ganze Abfrage als gescheitert.</summary>
    [Test]
    procedure LostNetworkFailsAll;
    /// <summary>422: GitHub kennt den Commit nicht.</summary>
    [Test]
    procedure UnknownCommitIsInvalid;
    /// <summary>403 (Grenze der API) bleibt ein Fehler.</summary>
    [Test]
    procedure RateLimitFails;
    /// <summary>Ungültiger Hash: keine Anfrage.</summary>
    [Test]
    procedure WithoutCommitNoRequest;
    /// <summary>Der Anbieter GitHub bietet die Abfrage an und reicht sie durch.</summary>
    [Test]
    procedure ProviderOffersCommitPulls;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls;

const
  cSha = '8d10d40464e2ad3f1e0e3d6a5f5c1e8a7b9c0d11';
  cUrl = 'https://api.github.com/repos/beispiel/atlas/commits/' + cSha + '/pulls';
  cTimeout = 5000;
  cGraphQl = 'https://api.github.com/graphql';
  cTwoPulls = '[{"number":418,"title":"Belege","state":"closed","merged_at":"2026-12-20T10:00:00Z"},' +
    '{"number":420,"title":"Entwurf","state":"open"}]';

function GitHubTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

/// <summary>Abfrage zu ACommit über ATransport.</summary>
function Fetch(const ATransport: IAtlasCiTransport; const ACommit: string; out APulls: TArray<TAtlasCommitPull>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCommitPulls.Fetch(TAtlasTrackerCall.Create(GitHubTarget, ATransport, cTimeout), ACommit,
    APulls, AError);
end;

{ TOfflinePostTransport }

constructor TOfflinePostTransport.CreateWith(AError: TAtlasCiFetchError);
begin
  inherited Create;
  FError := AError;
end;

function TOfflinePostTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  AResponse := TAtlasCiResponse.Failed(FError);
  Result := False;
end;

{ TAtlasGitHubCommitPullsTests }

procedure TAtlasGitHubCommitPullsTests.UrlNamesRepositoryAndCommit;
begin
  Assert.AreEqual(cUrl, TAtlasGitHubCommitPulls.Url(GitHubTarget, cSha));
end;

procedure TAtlasGitHubCommitPullsTests.UrlNeedsRealCommit;
begin
  Assert.AreEqual('', TAtlasGitHubCommitPulls.Url(GitHubTarget, ''));
  Assert.AreEqual('', TAtlasGitHubCommitPulls.Url(GitHubTarget, 'r48302'));
  Assert.AreEqual('', TAtlasGitHubCommitPulls.Url(GitHubTarget, '1048302'), 'Revision aus Subversion');
  Assert.AreEqual('', TAtlasGitHubCommitPulls.Url(GitHubTarget, StringOfChar(Char('0'), 40)), 'nicht übernommen');
  Assert.AreEqual('', TAtlasGitHubCommitPulls.Url(TAtlasTrackerTarget.Create('github', '', '', ''), cSha));
end;

procedure TAtlasGitHubCommitPullsTests.NoPullIsAnAnswer;
var
  mTransport: TFixedTransport;
  mHold: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(200, '[]');
  mHold := mTransport;
  Assert.IsTrue(Fetch(mHold, cSha, mPulls, mError));
  Assert.AreEqual(0, Integer(Length(mPulls)));
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(cUrl, mTransport.Calls[0]);
end;

procedure TAtlasGitHubCommitPullsTests.ReadsPullsWithState;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(200, '[{"number":418,"title":"Belege erneut drucken","state":"closed",' +
    '"merged_at":"2026-12-20T10:00:00Z","body":"Closes #412"},' +
    '{"number":420,"title":"Entwurf","state":"open","draft":true,"body":null}]');
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual(2, Integer(Length(mPulls)));
  Assert.AreEqual(418, mPulls[0].Number);
  Assert.AreEqual('Belege erneut drucken', mPulls[0].Title);
  Assert.AreEqual('Closes #412', mPulls[0].Body);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, mPulls[0].State);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Draft, mPulls[1].State);
end;

procedure TAtlasGitHubCommitPullsTests.KeepsWholeBody;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(200, '[{"number":418,"title":"T","state":"open","body":"' +
    StringOfChar(Char('x'), TAtlasTrackerTextLimits.cBody) + ' Closes #412"}]');
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.IsTrue(mPulls[0].Body.EndsWith(' Closes #412'));
end;

procedure TAtlasGitHubCommitPullsTests.ReadsLinkedIssues;
var
  mFake: TFakePostTransport;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakePostTransport.Create;
  mTransport := mFake;
  mFake.Answer(cUrl, 200, cTwoPulls);
  mFake.AnswerPost(cGraphQl, 200, '{"data":{"repository":{"p0":{"closingIssuesReferences":{"nodes":[' +
    '{"number":412,"repository":{"nameWithOwner":"beispiel/atlas"}},' +
    '{"number":7,"repository":{"nameWithOwner":"beispiel/issues"}},{"number":8}]}},' +
    '"p1":{"closingIssuesReferences":{"nodes":[]}}}}}');
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual(2, Integer(Length(mPulls)));
  Assert.AreEqual('beispiel/atlas#412 beispiel/issues#7', string.Join(' ', mPulls[0].Linked));
  Assert.AreEqual(0, Integer(Length(mPulls[1].Linked)));
  Assert.IsFalse(mPulls[0].LinkedUnknown or mPulls[1].LinkedUnknown, 'beantwortet');
  Assert.AreEqual(1, Integer(Length(mFake.Posts)), 'eine Anfrage für alle');
  Assert.Contains(mFake.Bodies[0], 'p0:pullRequest(number:418)');
  Assert.Contains(mFake.Bodies[0], 'p1:pullRequest(number:420)');
  Assert.Contains(mFake.Bodies[0], '"owner":"beispiel","name":"atlas"');
end;

procedure TAtlasGitHubCommitPullsTests.WithoutPullNoLinkedQuery;
var
  mFake: TFakePostTransport;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakePostTransport.Create;
  mTransport := mFake;
  mFake.Answer(cUrl, 200, '[]');
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual(0, Integer(Length(mFake.Posts)));
end;

procedure TAtlasGitHubCommitPullsTests.RefusedLinkedQueryKeepsPull(AStatus: Integer; const AText: string);
var
  mFake: TFakePostTransport;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakePostTransport.Create;
  mTransport := mFake;
  mFake.Answer(cUrl, 200, cTwoPulls);
  mFake.AnswerPost(cGraphQl, AStatus, AText);
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual(2, Integer(Length(mPulls)));
  Assert.AreEqual(0, Integer(Length(mPulls[0].Linked)));
  Assert.IsTrue(mPulls[0].LinkedUnknown and mPulls[1].LinkedUnknown, 'nicht „keine verknüpft“');
end;

procedure TAtlasGitHubCommitPullsTests.LinkedQueryTimeoutKeepsPull;
var
  mFake: TOfflinePostTransport;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mFake := TOfflinePostTransport.CreateWith(TAtlasCiFetchError.Timeout);
  mTransport := mFake;
  mFake.Answer(cUrl, 200, cTwoPulls);
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual(2, Integer(Length(mPulls)));
  Assert.IsTrue(mPulls[0].LinkedUnknown and mPulls[1].LinkedUnknown);
end;

procedure TAtlasGitHubCommitPullsTests.LostNetworkFailsAll;
var
  mFake: TOfflinePostTransport;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mFake := TOfflinePostTransport.CreateWith(TAtlasCiFetchError.Network);
  mTransport := mFake;
  mFake.Answer(cUrl, 200, cTwoPulls);
  Assert.IsFalse(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, mError);
  Assert.AreEqual(0, Integer(Length(mPulls)), 'nichts Halbes merken');
end;

procedure TAtlasGitHubCommitPullsTests.UnknownCommitIsInvalid;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(422, '{"message":"No commit found for SHA"}');
  Assert.IsFalse(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
end;

procedure TAtlasGitHubCommitPullsTests.RateLimitFails;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(403, '{"message":"API rate limit exceeded"}');
  Assert.IsFalse(Fetch(mTransport, cSha, mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
end;

procedure TAtlasGitHubCommitPullsTests.WithoutCommitNoRequest;
var
  mTransport: TFixedTransport;
  mHold: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFixedTransport.Create(200, '[]');
  mHold := mTransport;
  Assert.IsFalse(Fetch(mHold, 'r12', mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasGitHubCommitPullsTests.ProviderOffersCommitPulls;
var
  mProvider: IAtlasTrackerProvider;
  mSource: IAtlasTrackerCommitPulls;
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerCommitPulls, mSource));
  mTransport := TFixedTransport.Create(200, '[{"number":418,"title":"T","state":"open"}]');
  Assert.IsTrue(mSource.CommitPulls(TAtlasTrackerCall.Create(GitHubTarget, mTransport, cTimeout), cSha, mPulls,
    mError));
  Assert.AreEqual(1, Integer(Length(mPulls)));
end;

end.
