/// <summary>Tests der offenen Issues mit Beschreibung von YouTrack (#2139) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackOpenIssues.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Abfrage, Seiten, Kommentare und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackOpenIssuesTests = class
  public
    /// <summary>Fragt nur nicht erledigte Issues des Projekts samt Beschreibung.</summary>
    [Test]
    procedure QueryNamesProjectAndUnresolved;
    /// <summary>Seiten über $skip, bis eine kurze Seite kommt.</summary>
    [Test]
    procedure ReadsPagesUntilShortOne;
    /// <summary>Kommentare nur auf Wunsch; gelöschte entfallen.</summary>
    [Test]
    procedure CommentsOnDemandWithoutDeleted;
    /// <summary>Ein Eintrag ohne lesbare Kennung zählt nicht.</summary>
    [Test]
    procedure EntryWithoutKeyIsSkipped;
    /// <summary>Kein JSON-Array: ungültige Antwort.</summary>
    [Test]
    procedure InvalidAnswerFails;
    /// <summary>Ohne Projekt geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutProjectIsNotConfigured;
    /// <summary>Der Anbieter bietet die Schnittstelle an.</summary>
    [Test]
    procedure ProviderOffersOpenIssues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackOpenIssues,
  Atlas.Tests.TrackerPages;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>Ein Issue; „%d“ ist die Nummer.</summary>
  cIssue = '{"idReadable":"ATL-%d","summary":"Titel %d","description":"Text %d"}';

/// <summary>Aufruf beim Projekt ATL über APages.</summary>
function CallOf(const APages: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(APages, 'youtrack', cServer, 'ATL');
end;

/// <summary>Adresse der Seite ab ASkip wie im Programm.</summary>
function PageUrl(ASkip: Integer; AComments: Boolean): string;
begin
  Result := TAtlasYouTrackOpenIssues.PageUrl(CallOf(nil).Target, ASkip, AComments);
end;

{ TAtlasYouTrackOpenIssuesTests }

procedure TAtlasYouTrackOpenIssuesTests.QueryNamesProjectAndUnresolved;
begin
  Assert.AreEqual(cServer + '/api/issues?query=project%3A%20ATL%20%23Unresolved&fields=' +
    'idReadable%2Csummary%2Cdescription&$skip=100&$top=100', PageUrl(100, False));
  Assert.IsTrue(PageUrl(0, True).Contains('comments%28text%2Cdeleted%29'), PageUrl(0, True));
end;

procedure TAtlasYouTrackOpenIssuesTests.ReadsPagesUntilShortOne;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0, False), TTrackerPages.Items(cIssue, 1, 100));
  mPages.Answer(PageUrl(100, False), TTrackerPages.Items(cIssue, 101, 2));
  Assert.IsTrue(TAtlasYouTrackOpenIssues.Load(CallOf(mTransport), 1000, False, mIssues, mError));
  Assert.AreEqual(102, Integer(Length(mIssues)));
  Assert.AreEqual('ATL-102 Titel 102 Text 102', mIssues[101].Key + ' ' + mIssues[101].Title + ' ' +
    mIssues[101].Body);
  Assert.AreEqual(PageUrl(0, False) + ' | ' + PageUrl(100, False), mPages.Calls);
end;

procedure TAtlasYouTrackOpenIssuesTests.CommentsOnDemandWithoutDeleted;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0, True), '[{"idReadable":"ATL-1","summary":"A","description":null,"comments":[' +
    '{"text":"eins","deleted":false},{"text":"weg","deleted":true},{"text":"zwei"}]}]');
  Assert.IsTrue(TAtlasYouTrackOpenIssues.Load(CallOf(mTransport), 1000, True, mIssues, mError));
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('', mIssues[0].Body);
  Assert.AreEqual('eins,zwei', string.Join(',', mIssues[0].Comments));
end;

procedure TAtlasYouTrackOpenIssuesTests.EntryWithoutKeyIsSkipped;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0, False), '[{"summary":"ohne"},{"idReadable":"ATL-2","summary":"B"}]');
  Assert.IsTrue(TAtlasYouTrackOpenIssues.Load(CallOf(mTransport), 1000, False, mIssues, mError));
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('ATL-2', mIssues[0].Key);
end;

procedure TAtlasYouTrackOpenIssuesTests.InvalidAnswerFails;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0, False), '{"error":"x"}');
  Assert.IsFalse(TAtlasYouTrackOpenIssues.Load(CallOf(mTransport), 1000, False, mIssues, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
end;

procedure TAtlasYouTrackOpenIssuesTests.WithoutProjectIsNotConfigured;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mIssues: TArray<TAtlasIssueText>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  Assert.IsFalse(TAtlasYouTrackOpenIssues.Load(TTrackerPages.CallOf(mTransport, 'youtrack', cServer, ''), 10, False,
    mIssues, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.AreEqual('', mPages.Calls);
end;

procedure TAtlasYouTrackOpenIssuesTests.ProviderOffersOpenIssues;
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
  mPages.Answer(PageUrl(0, False), TTrackerPages.Items(cIssue, 3, 1));
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerOpenIssues, mOpen));
  Assert.IsTrue(mOpen.OpenIssues(CallOf(mTransport), 10, False, mIssues, mError));
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackOpenIssuesTests);

end.
