unit Atlas.IDE.Tracker.Issues.GitHubCommitPulls.Tests;

// Pull Requests zu einem Commit (#2588) gegen eine Attrappe des Transports: Adresse nur mit gültigem Hash, kein, ein
// und mehrere Pull Requests mit Zustand, unbekannter Commit und Fehler.

interface

uses
  DUnitX.TestFramework;

type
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
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.GitHubCommitPulls;

const
  cSha = '8d10d40464e2ad3f1e0e3d6a5f5c1e8a7b9c0d11';
  cUrl = 'https://api.github.com/repos/beispiel/atlas/commits/' + cSha + '/pulls';
  cTimeout = 5000;

type
  /// <summary>Transport mit einer festen Antwort; zählt die Anfragen.</summary>
  TFakeCommitTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FStatus: Integer;
    FText: string;
  public
    /// <summary>Gefragte Adressen.</summary>
    Calls: TArray<string>;
    /// <summary>Antwortet immer mit AStatus und AText.</summary>
    constructor Create(AStatus: Integer; const AText: string);
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

{ TFakeCommitTransport }

constructor TFakeCommitTransport.Create(AStatus: Integer; const AText: string);
begin
  inherited Create;
  FStatus := AStatus;
  FText := AText;
end;

function TFakeCommitTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Calls := Calls + [AUrl];
  AStatus := FStatus;
  AText := FText;
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function GitHubTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

/// <summary>Abfrage zu ACommit über ATransport.</summary>
function Fetch(ATransport: TFakeCommitTransport; const ACommit: string; out APulls: TArray<TAtlasCommitPull>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCommitPulls.Fetch(TAtlasTrackerCall.Create(GitHubTarget, ATransport, cTimeout), ACommit,
    APulls, AError);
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
  mTransport: TFakeCommitTransport;
  mHold: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeCommitTransport.Create(200, '[]');
  mHold := mTransport;
  Assert.IsTrue(Fetch(mTransport, cSha, mPulls, mError));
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
  mTransport := TFakeCommitTransport.Create(200, '[{"number":418,"title":"Belege erneut drucken","state":"closed",' +
    '"merged_at":"2026-12-20T10:00:00Z","body":"Closes #412"},' +
    '{"number":420,"title":"Entwurf","state":"open","draft":true,"body":null}]');
  Assert.IsTrue(Fetch(TFakeCommitTransport(mTransport as TObject), cSha, mPulls, mError));
  Assert.AreEqual(2, Integer(Length(mPulls)));
  Assert.AreEqual(418, mPulls[0].Number);
  Assert.AreEqual('Belege erneut drucken', mPulls[0].Title);
  Assert.AreEqual('Closes #412', mPulls[0].Body);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Merged, mPulls[0].State);
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Draft, mPulls[1].State);
end;

procedure TAtlasGitHubCommitPullsTests.UnknownCommitIsInvalid;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeCommitTransport.Create(422, '{"message":"No commit found for SHA"}');
  Assert.IsFalse(Fetch(TFakeCommitTransport(mTransport as TObject), cSha, mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
end;

procedure TAtlasGitHubCommitPullsTests.RateLimitFails;
var
  mTransport: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeCommitTransport.Create(403, '{"message":"API rate limit exceeded"}');
  Assert.IsFalse(Fetch(TFakeCommitTransport(mTransport as TObject), cSha, mPulls, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
end;

procedure TAtlasGitHubCommitPullsTests.WithoutCommitNoRequest;
var
  mTransport: TFakeCommitTransport;
  mHold: IAtlasCiTransport;
  mPulls: TArray<TAtlasCommitPull>;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeCommitTransport.Create(200, '[]');
  mHold := mTransport;
  Assert.IsFalse(Fetch(mTransport, 'r12', mPulls, mError));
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
  mTransport := TFakeCommitTransport.Create(200, '[{"number":418,"title":"T","state":"open"}]');
  Assert.IsTrue(mSource.CommitPulls(TAtlasTrackerCall.Create(GitHubTarget, mTransport, cTimeout), cSha, mPulls,
    mError));
  Assert.AreEqual(1, Integer(Length(mPulls)));
end;

end.
