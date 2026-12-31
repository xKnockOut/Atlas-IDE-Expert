/// <summary>Tests der offenen Issues mit Beschreibung von GitHub (#2139) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubOpenIssues.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Seiten, Pull Requests, Fehler, Obergrenze und Kommentare.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubOpenIssuesTests = class
  public
    /// <summary>Kennung, Titel und Beschreibung; eine kurze Seite beendet das Lesen.</summary>
    [Test]
    procedure ShortPageEndsReading;
    /// <summary>Nach einer vollen Seite folgt die nächste.</summary>
    [Test]
    procedure FullPageIsFollowedByNext;
    /// <summary>Pull Requests stehen in derselben Liste und zählen nicht als Issue, wohl aber für die Seite.</summary>
    [Test]
    procedure PullRequestsAreSkipped;
    /// <summary>Fehler auf Seite 2: keine halbe Liste.</summary>
    [Test]
    procedure ErrorOnLaterPageFails;
    /// <summary>Kein JSON-Array: ungültige Antwort.</summary>
    [Test]
    procedure InvalidAnswerFails;
    /// <summary>Mehr als AMax Issues werden nicht gelesen.</summary>
    [Test]
    procedure StopsAtMaximum;
    /// <summary>Kommentare landen beim Issue ihrer Nummer; die geschlossener Issues entfallen.</summary>
    [Test]
    procedure CommentsJoinTheirIssue;
    /// <summary>Ohne Projekt geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutProjectIsNotConfigured;
    /// <summary>Keine Seite darf die Zeit der ganzen Abfrage allein verbrauchen
    /// (Atlas.IDE.Tracker.Issues.Internals.IssuePages).</summary>
    [Test]
    procedure EveryPageHasItsOwnLimit;
    /// <summary>Beendeter Hintergrund-Thread (Atlas wird entladen): keine weitere Seite.</summary>
    [Test]
    procedure TerminatedThreadStopsReading;
    /// <summary>Der Anbieter bietet die Schnittstelle an.</summary>
    [Test]
    procedure ProviderOffersOpenIssues;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages,
  Atlas.IDE.Tracker.Issues.Internals.GitHubOpenIssues,
  Atlas.Tests.TrackerPages;

const
  /// <summary>Adresse des Repositorys der Tests.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Adresse der Issues ohne Seite.</summary>
  cIssues = cRepo + '/issues?state=open&per_page=100&page=';
  /// <summary>Adresse der Kommentare ohne Seite.</summary>
  cComments = cRepo + '/issues/comments?sort=updated&direction=desc&per_page=100&page=';
  /// <summary>Ein Issue; „%d“ ist die Nummer.</summary>
  cIssue = '{"number":%d,"title":"Titel %d","body":"Text %d"}';

/// <summary>Issues als „Kennung:Titel:Text[:Kommentar…]|“.</summary>
function Describe(const AIssues: TArray<TAtlasIssueText>): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mParts, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    mParts[mIndex] := string.Join(':', TArray<string>.Create(AIssues[mIndex].Key, AIssues[mIndex].Title,
      AIssues[mIndex].Body) + AIssues[mIndex].Comments);
  end;
  Result := string.Join('|', mParts);
end;

/// <summary>Abfrage über APages mit höchstens AMax Issues; Ergebnis von Describe bzw. „Fehler &lt;Art&gt;“.</summary>
function Load(const APages: IAtlasCiTransport; AMax: Integer; AComments: Boolean): string;
var
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  if TAtlasGitHubOpenIssues.Load(TTrackerPages.CallOf(APages, 'github', '', 'beispiel/atlas'), AMax, AComments,
    mIssues, mError) then
  begin
    Exit(Describe(mIssues));
  end;
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Result := 'Fehler ' + IntToStr(Ord(mError));
end;

{ TAtlasGitHubOpenIssuesTests }

procedure TAtlasGitHubOpenIssuesTests.ShortPageEndsReading;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', '[{"number":7,"title":"Statusfeld","body":"Siehe TFoo.Bar"},' +
    '{"number":9,"title":"Ohne Text","body":null}]');
  Assert.AreEqual('#7:Statusfeld:Siehe TFoo.Bar|#9:Ohne Text:', Load(mTransport, 1000, False));
  Assert.AreEqual(cIssues + '1', mPages.Calls);
end;

procedure TAtlasGitHubOpenIssuesTests.FullPageIsFollowedByNext;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mText: string;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 100));
  mPages.Answer(cIssues + '2', TTrackerPages.Items(cIssue, 101, 1));
  mText := Load(mTransport, 1000, False);
  Assert.AreEqual(101, Integer(Length(mText.Split(['|']))));
  Assert.IsTrue(mText.EndsWith('|#101:Titel 101:Text 101'), mText);
  Assert.AreEqual(cIssues + '1 | ' + cIssues + '2', mPages.Calls);
end;

procedure TAtlasGitHubOpenIssuesTests.PullRequestsAreSkipped;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(
    '{"number":%d,"title":"PR","body":"","pull_request":{"url":"x"}}', 1, 100));
  mPages.Answer(cIssues + '2', TTrackerPages.Items(cIssue, 5, 1));
  Assert.AreEqual('#5:Titel 5:Text 5', Load(mTransport, 1000, False));
end;

procedure TAtlasGitHubOpenIssuesTests.ErrorOnLaterPageFails;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 100));
  mPages.Reject(cIssues + '2', 401);
  Assert.AreEqual('Fehler ' + IntToStr(Ord(TAtlasCiFetchError.Unauthorized)), Load(mTransport, 1000, False));
end;

procedure TAtlasGitHubOpenIssuesTests.InvalidAnswerFails;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', '<html>');
  Assert.AreEqual('Fehler ' + IntToStr(Ord(TAtlasCiFetchError.Invalid)), Load(mTransport, 1000, False));
end;

procedure TAtlasGitHubOpenIssuesTests.StopsAtMaximum;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 100));
  Assert.AreEqual('#1:Titel 1:Text 1|#2:Titel 2:Text 2', Load(mTransport, 2, False));
  Assert.AreEqual(cIssues + '1', mPages.Calls);
end;

procedure TAtlasGitHubOpenIssuesTests.CommentsJoinTheirIssue;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 2));
  mPages.Answer(cComments + '1', '[{"issue_url":"' + cRepo + '/issues/2","body":"neu"},' +
    '{"issue_url":"' + cRepo + '/issues/99","body":"fremd"},' +
    '{"issue_url":"' + cRepo + '/issues/2","body":"alt"}]');
  Assert.AreEqual('#1:Titel 1:Text 1|#2:Titel 2:Text 2:neu:alt', Load(mTransport, 1000, True));
  Assert.AreEqual(cIssues + '1 | ' + cComments + '1', mPages.Calls);
end;

procedure TAtlasGitHubOpenIssuesTests.WithoutProjectIsNotConfigured;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  Assert.IsFalse(TAtlasGitHubOpenIssues.Load(TTrackerPages.CallOf(mTransport, 'github', '', ''), 10, False, mIssues,
    mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.AreEqual('', mPages.Calls);
end;

procedure TAtlasGitHubOpenIssuesTests.EveryPageHasItsOwnLimit;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 1));
  mCall := TTrackerPages.CallOf(mTransport, 'github', '', 'beispiel/atlas');
  mCall.TimeoutMs := 10 * TAtlasIssuePages.cPageTimeoutMs;
  Assert.IsTrue(TAtlasGitHubOpenIssues.Load(mCall, 1000, False, mIssues, mError));
  Assert.AreEqual(TAtlasIssuePages.cPageTimeoutMs, mPages.Longest);
end;

procedure TAtlasGitHubOpenIssuesTests.TerminatedThreadStopsReading;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mThread: TThread;
  mResult: string;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 1, 100));
  mPages.Answer(cIssues + '2', TTrackerPages.Items(cIssue, 101, 1));
  mPages.OnGet :=
    procedure
    begin
      TThread.CurrentThread.Terminate;
    end;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      mResult := Load(mTransport, 1000, False);
    end);
  try
    mThread.FreeOnTerminate := False;
    mThread.Start;
    mThread.WaitFor;
  finally
    mThread.Free;
  end;
  mPages.OnGet := nil;
  Assert.AreEqual(cIssues + '1', mPages.Calls);
  Assert.AreEqual('Fehler ' + IntToStr(Ord(TAtlasCiFetchError.Timeout)), mResult);
end;

procedure TAtlasGitHubOpenIssuesTests.ProviderOffersOpenIssues;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mOpen: IAtlasTrackerOpenIssues;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(cIssues + '1', TTrackerPages.Items(cIssue, 3, 1));
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerOpenIssues, mOpen));
  Assert.IsTrue(mOpen.OpenIssues(TTrackerPages.CallOf(mTransport, 'github', '', 'beispiel/atlas'), 10, False,
    mIssues, mError));
  Assert.AreEqual('#3:Titel 3:Text 3', Describe(mIssues));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubOpenIssuesTests);

end.
