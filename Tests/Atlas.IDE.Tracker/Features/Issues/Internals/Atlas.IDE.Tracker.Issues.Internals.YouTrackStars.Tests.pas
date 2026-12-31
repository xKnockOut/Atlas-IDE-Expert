/// <summary>Tests für den Stern an Issues in YouTrack (#2435).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackStars.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stern lesen und umschalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackStarsTests = class
  public
    /// <summary>Die Einzelheiten nennen den Stern; ohne Angabe ist er unbekannt.</summary>
    [Test]
    procedure DetailsReadStar;
    /// <summary>Auch „Meine Issues“ kennt den Stern; aus den Einzelheiten wird dieselbe Zeile.</summary>
    [Test]
    procedure ListReadsStar;
    /// <summary>Die Abfrage der Einzelheiten verlangt den Stern.</summary>
    [Test]
    procedure DetailsAskForStar;
    /// <summary>„star“ und „unstar“ als Befehl.</summary>
    [Test]
    procedure WritesCommand;
    /// <summary>Ein Fehler des Servers kommt mit Status zurück, eine ungültige Kennung geht nicht hinaus.</summary>
    [Test]
    procedure ReportsFailure;
    /// <summary>GitHub hat keinen Stern.</summary>
    [Test]
    procedure GitHubHasNoStar;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.TestSupport;

/// <summary>Stern von YouTrack für ATransport und AKey umschalten.</summary>
function SetStar(ATransport: TFakePostTransport; const AKey: string; AStarred: Boolean): TAtlasTrackerWriteResult;
var
  mProvider: IAtlasTrackerProvider;
  mStars: IAtlasTrackerStars;
  mTransport: IAtlasCiTransport;
begin
  mTransport := ATransport;
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerStars, mStars));
  Result := mStars.SetStar(TAtlasTrackerCall.Create(YouTrackTarget, mTransport, 5000), AKey, AStarred);
end;

{ TAtlasYouTrackStarsTests }

procedure TAtlasYouTrackStarsTests.DetailsReadStar;

  function StarIn(const AWatchers: string): TAtlasTrackerStar;
  var
    mDetails: TAtlasTrackerDetails;
  begin
    Assert.IsTrue(TAtlasYouTrackParse.ParseDetails('{"idReadable":"ATL-1","summary":"Titel"' + AWatchers + '}',
      YouTrackTarget, False, mDetails));
    Result := mDetails.Star;
  end;

begin
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Starred, StarIn(',"watchers":{"hasStar":true}'));
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Off, StarIn(',"watchers":{"hasStar":false}'));
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Unknown, StarIn(',"watchers":{}'));
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Unknown, StarIn(',"watchers":null'));
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Unknown, StarIn(''));
end;

procedure TAtlasYouTrackStarsTests.ListReadsStar;
var
  mIssues: TArray<TAtlasTrackerIssue>;
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(TAtlasYouTrackParse.ParseIssues('[{"idReadable":"ATL-1","watchers":{"hasStar":true}},' +
    '{"idReadable":"ATL-2","watchers":{"hasStar":false}},{"idReadable":"ATL-3"}]', '', 10, mIssues));
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Starred, mIssues[0].Star);
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Off, mIssues[1].Star);
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Unknown, mIssues[2].Star);
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Star := TAtlasTrackerStar.Off;
  Assert.AreEqual<TAtlasTrackerStar>(TAtlasTrackerStar.Off, mDetails.Issue.Star);
end;

procedure TAtlasYouTrackStarsTests.DetailsAskForStar;
var
  mUrl: string;
begin
  mUrl := TAtlasYouTrackApi.DetailsUrl(YouTrackTarget, 'ATL-1', False);
  Assert.IsTrue(mUrl.Contains(TTextUris.PercentEncode('watchers(hasStar)')), mUrl);
end;

procedure TAtlasYouTrackStarsTests.WritesCommand;
var
  mTransport: TFakePostTransport;
  mKeep: IAtlasCiTransport;
begin
  mTransport := TFakePostTransport.Create;
  mKeep := mTransport;
  mTransport.AnswerPost('https://beispiel.youtrack.cloud/api/commands', 200, '{}');
  Assert.IsTrue(SetStar(mTransport, 'ATL-1', True).Succeeded);
  Assert.AreEqual('{"query":"star","issues":[{"idReadable":"ATL-1"}]}', mTransport.Bodies[0]);
  Assert.IsTrue(SetStar(mTransport, 'ATL-1', False).Succeeded);
  Assert.AreEqual('{"query":"unstar","issues":[{"idReadable":"ATL-1"}]}', mTransport.Bodies[1]);
end;

procedure TAtlasYouTrackStarsTests.ReportsFailure;
var
  mTransport: TFakePostTransport;
  mKeep: IAtlasCiTransport;
  mResult: TAtlasTrackerWriteResult;
begin
  mTransport := TFakePostTransport.Create;
  mKeep := mTransport;
  mTransport.AnswerPost('https://beispiel.youtrack.cloud/api/commands', 403,
    '{"error":"Forbidden","error_description":"Kein Zugriff"}');
  mResult := SetStar(mTransport, 'ATL-1', True);
  Assert.IsFalse(mResult.Succeeded);
  Assert.AreEqual(Integer(403), mResult.Status);
  Assert.AreEqual('Kein Zugriff', mResult.Message);
  mResult := SetStar(mTransport, 'ATL-1/../x', True);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mResult.Error);
  Assert.AreEqual(Integer(1), Integer(Length(mTransport.Bodies)), 'ungültige Kennung');
end;

procedure TAtlasYouTrackStarsTests.GitHubHasNoStar;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsFalse(Supports(mProvider, IAtlasTrackerStars));
end;

end.
