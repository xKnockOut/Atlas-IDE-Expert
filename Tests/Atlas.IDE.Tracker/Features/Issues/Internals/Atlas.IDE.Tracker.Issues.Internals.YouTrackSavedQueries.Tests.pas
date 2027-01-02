/// <summary>Tests der gespeicherten Suchen von YouTrack (#2439) gegen einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackSavedQueries.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Adresse, Besitz, Reihenfolge und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackSavedQueriesTests = class
  public
    /// <summary>Die Abfrage nennt Felder und Höchstzahl.</summary>
    [Test]
    procedure UrlNamesFieldsAndLimit;
    /// <summary>Eigene Suchen stehen vorn, je nach Name geordnet.</summary>
    [Test]
    procedure OwnComeFirst;
    /// <summary>Ohne Besitzer oder ohne eigenen Anmeldenamen gilt eine Suche als geteilt.</summary>
    [Test]
    procedure UnknownOwnerIsShared;
    /// <summary>Einträge ohne Kennung, Name oder Suchtext entfallen.</summary>
    [Test]
    procedure IncompleteEntriesAreSkipped;
    /// <summary>Ein Fehler der Liste kommt durch; ohne Anmeldenamen gibt es die Liste trotzdem.</summary>
    [Test]
    procedure ErrorsOfListAndLogin;
    /// <summary>Mehr Suchen als eine Seite: Eigene von der zweiten Seite stehen vorn, doppelte zählen einmal.
    /// </summary>
    [Test]
    procedure LaterPagesAreRead;
    /// <summary>Scheitert eine Folgeseite, gibt es keine halbe Liste.</summary>
    [Test]
    procedure FailedLaterPageFails;
    /// <summary>Alle Seiten zusammen haben die Zeitgrenze einer Anfrage.</summary>
    [Test]
    procedure PagesShareTheTime;
    /// <summary>Nach der fünften Seite ist Schluss.</summary>
    [Test]
    procedure PagesAreLimited;
    /// <summary>Der Anbieter YouTrack bietet die Suchen an, GitHub nicht.</summary>
    [Test]
    procedure OnlyYouTrackOffersThem;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackSavedQueries,
  Atlas.Tests.TrackerPages;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>So lange braucht eine langsame Antwort.</summary>
  cSlowMs = 200;
  /// <summary>Eine fremde Suche; „%d“ wird zur Nummer.</summary>
  cShared = '{"id":"20-%d","name":"Fremd %d","query":"x","owner":{"login":"anna"}}';
  /// <summary>Suchen in der Reihenfolge des Servers.</summary>
  cQueries = '[{"id":"10-3","name":"Team","query":"for: team","owner":{"login":"anna"}},' +
    '{"id":"10-2","name":"zuletzt","query":"sort by: updated","owner":{"login":"Marco"}},' +
    '{"id":"10-1","name":"Offene","query":" State: Offen ","owner":{"login":"marco"}},' +
    '{"id":"10-4","name":"Alt","query":"#Alt","owner":null}]';

/// <summary>Aufruf beim Projekt ATL über APages.</summary>
function CallOf(const APages: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(APages, 'youtrack', cServer, 'ATL');
end;

/// <summary>Adresse der Seite ab der Suche ASkip.</summary>
function PageUrl(ASkip: Integer): string;
begin
  Result := TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target) + '&$skip=' + IntToStr(ASkip);
end;

/// <summary>Suchen als „Name(m)“ bzw. „Name(g)“ für eigene und geteilte, mit Semikolon.</summary>
function Shown(const AQueries: TArray<TAtlasSavedQuery>): string;
const
  cMarks: array[Boolean] of string = ('(g);', '(m);');
var
  mQuery: TAtlasSavedQuery;
begin
  Result := '';
  for mQuery in AQueries do
  begin
    Result := Result + mQuery.Name + cMarks[mQuery.Mine];
  end;
end;

{ TAtlasYouTrackSavedQueriesTests }

procedure TAtlasYouTrackSavedQueriesTests.UrlNamesFieldsAndLimit;
begin
  Assert.AreEqual(cServer + '/api/savedQueries?fields=id%2Cname%2Cquery%2Cowner%28login%29&$top=100',
    TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target));
end;

procedure TAtlasYouTrackSavedQueriesTests.OwnComeFirst;
var
  mQueries: TArray<TAtlasSavedQuery>;
begin
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Parse(cQueries, 'marco', mQueries));
  Assert.AreEqual('Offene(m);zuletzt(m);Alt(g);Team(g);', Shown(mQueries));
  Assert.AreEqual('10-1|State: Offen|marco', mQueries[0].Id + '|' + mQueries[0].Query + '|' + mQueries[0].Owner);
end;

procedure TAtlasYouTrackSavedQueriesTests.UnknownOwnerIsShared;
var
  mQueries: TArray<TAtlasSavedQuery>;
begin
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Parse(cQueries, '', mQueries));
  Assert.AreEqual('Alt(g);Offene(g);Team(g);zuletzt(g);', Shown(mQueries));
end;

procedure TAtlasYouTrackSavedQueriesTests.IncompleteEntriesAreSkipped;
var
  mQueries: TArray<TAtlasSavedQuery>;
begin
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Parse('[{"name":"ohne Kennung","query":"x"},{"id":"1-1","query":"x"},' +
    '{"id":"1-2","name":"leer","query":" "},7,{"id":"1-3","name":"gut","query":"x"}]', '', mQueries));
  Assert.AreEqual('gut(g);', Shown(mQueries));
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Parse('{"error":"x"}', '', mQueries));
end;

procedure TAtlasYouTrackSavedQueriesTests.ErrorsOfListAndLogin;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Reject(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TAtlasHttpStatus.cUnauthorized);
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), cQueries);
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(4, Integer(Length(mQueries)));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError), 'gelesen, aber ohne Anmeldename');
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Load(CallOf(nil), mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
end;

procedure TAtlasYouTrackSavedQueriesTests.LaterPagesAreRead;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TTrackerPages.Items(cShared, 1, 100));
  mPages.Answer(PageUrl(100), '[{"id":"20-100","name":"Fremd 100","query":"x"},' +
    '{"id":"10-1","name":"Meine","query":"for: me","owner":{"login":"marco"}}]');
  mPages.Answer(TAtlasYouTrackApi.MeUrl(CallOf(nil).Target), '{"login":"marco"}');
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mError));
  Assert.AreEqual(101, Integer(Length(mQueries)));
  Assert.AreEqual('Meine', mQueries[0].Name);
  Assert.IsTrue(mQueries[0].Mine);
end;

procedure TAtlasYouTrackSavedQueriesTests.FailedLaterPageFails;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TTrackerPages.Items(cShared, 1, 100));
  mPages.Reject(PageUrl(100), TAtlasHttpStatus.cUnauthorized);
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mError));
  Assert.AreEqual(0, Integer(Length(mQueries)));
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TTrackerPages.Items(cShared, 1, 100));
  mPages.Answer(PageUrl(100), '<html>');
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError));
end;

procedure TAtlasYouTrackSavedQueriesTests.PagesShareTheTime;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TTrackerPages.Items(cShared, 1, 100));
  mPages.Answer(PageUrl(100), '[]');
  mPages.OnGet :=
    procedure
    begin
      Sleep(cSlowMs);
    end;
  mCall := CallOf(mTransport);
  mCall.TimeoutMs := cSlowMs div 2;
  Assert.IsFalse(TAtlasYouTrackSavedQueries.Load(mCall, mQueries, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Timeout), Ord(mError));
  Assert.AreEqual(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), mPages.Calls, 'keine Anfrage ohne Zeit');
end;

procedure TAtlasYouTrackSavedQueriesTests.PagesAreLimited;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
  mPage: Integer;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), TTrackerPages.Items(cShared, 1, 100));
  for mPage := 1 to 5 do
  begin
    mPages.Answer(PageUrl(mPage * 100), TTrackerPages.Items(cShared, mPage * 100 + 1, 100));
  end;
  Assert.IsTrue(TAtlasYouTrackSavedQueries.Load(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual(500, Integer(Length(mQueries)));
end;

procedure TAtlasYouTrackSavedQueriesTests.OnlyYouTrackOffersThem;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mSaved: IAtlasTrackerSavedQueries;
  mQueries: TArray<TAtlasSavedQuery>;
  mError: TAtlasCiFetchError;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(TAtlasYouTrackSavedQueries.ListUrl(CallOf(nil).Target), cQueries);
  mPages.Answer(TAtlasYouTrackApi.MeUrl(CallOf(nil).Target), '{"login":"marco"}');
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.IsTrue(Supports(mProvider, IAtlasTrackerSavedQueries, mSaved));
  Assert.IsTrue(mSaved.SavedQueries(CallOf(mTransport), mQueries, mError));
  Assert.AreEqual('Offene(m);zuletzt(m);Alt(g);Team(g);', Shown(mQueries));
  mProvider := TAtlasGitHubTracker.Create;
  Assert.IsFalse(Supports(mProvider, IAtlasTrackerSavedQueries, mSaved));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackSavedQueriesTests);

end.
