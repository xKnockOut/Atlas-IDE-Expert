/// <summary>Tests zu den eigenen Zeitbuchungen von YouTrack (#2441): Adresse, Antwort und Seiten gegen einen
/// Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackWorkItems.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Tests von TAtlasYouTrackWorkItems.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasYouTrackWorkItemsTests = class
  private
    FRead: TAtlasTrackerTimeRead;
    /// <summary>FRead := die Woche der Tests, wenn die erste Seite mit AJson antwortet.</summary>
    procedure ReadPage(const AJson: string);
    /// <summary>FRead ist mit AError gescheitert und hält keine Buchung.</summary>
    procedure ExpectFailed(AError: TAtlasCiFetchError);
  public
    /// <summary>Buchungen leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Adresse nennt den eigenen Benutzer, beide Grenztage, die Felder und die Seite.</summary>
    [Test]
    procedure UrlNamesAuthorDaysAndPage;
    /// <summary>Ohne Server oder Transport geht keine Anfrage hinaus.</summary>
    [Test]
    procedure WithoutServerNothingIsAsked;
    /// <summary>Tag, Dauer, Arbeitstyp und Issue aus der Antwort; ohne Arbeitstyp ''.</summary>
    [Test]
    procedure ReadsItems;
    /// <summary>Mitternacht UTC (YouTrack) und 12 Uhr UTC (Atlas) sind derselbe Tag, gleich in welcher Zeitzone.
    /// </summary>
    [Test]
    procedure MidnightAndNoonAreTheSameDay;
    /// <summary>Ohne Issue, Datum oder Dauer ist ein Eintrag keine Buchung.</summary>
    [Test]
    procedure IncompleteItemsAreSkipped;
    /// <summary>Tage außerhalb des Bereichs zählen nicht, die Grenztage schon.</summary>
    [Test]
    procedure DaysOutsideAreSkipped;
    /// <summary>Eine volle Seite: Die nächste kommt dazu.</summary>
    [Test]
    procedure ReadsTheSecondPage;
    /// <summary>Nach fünf vollen Seiten ist Schluss, und das Ergebnis sagt es; eine kurze fünfte ist die letzte.
    /// </summary>
    [Test]
    procedure FiveFullPagesAreTruncated;
    /// <summary>Token abgelehnt, keine Liste oder zweite Seite fehlt: nichts, auch kein Teil.</summary>
    [Test]
    procedure FailureReturnsNoPart;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackWorkItems,
  Atlas.Tests.Files,
  Atlas.Tests.TrackerPages;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://tracker.example';
  /// <summary>Eine Minute am Montag der Woche; „%d“ ist die Nummer des Issues.</summary>
  cItem = '{"date":1797811200000,"duration":{"minutes":1},"type":null,"issue":{"idReadable":"ATL-%d","summary":"A"}}';

/// <summary>Tag ADay im Dezember 2026; Montag ist der 21.</summary>
function December(ADay: Word): Integer;
begin
  Result := Trunc(EncodeDate(2026, 12, ADay));
end;

/// <summary>Aufruf über APages.</summary>
function CallOf(const APages: IAtlasCiTransport): TAtlasTrackerCall;
begin
  Result := TTrackerPages.CallOf(APages, TAtlasTrackerTarget.cYouTrack, cServer, 'ATL');
end;

/// <summary>Adresse der Seite APage der Woche 21. bis 27.12.2026.</summary>
function PageUrl(APage: Integer): string;
begin
  Result := TAtlasYouTrackWorkItems.PageUrl(CallOf(nil).Target, December(21), December(27), APage * 100);
end;

/// <summary>Woche 21. bis 27.12.2026 über APages lesen.</summary>
function LoadWeek(const APages: IAtlasCiTransport): TAtlasTrackerTimeRead;
begin
  Result := TAtlasYouTrackWorkItems.Load(CallOf(APages), December(21), December(27));
end;

{ TAtlasYouTrackWorkItemsTests }

procedure TAtlasYouTrackWorkItemsTests.TearDown;
begin
  FRead := Default(TAtlasTrackerTimeRead);
end;

procedure TAtlasYouTrackWorkItemsTests.ReadPage(const AJson: string);
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0), AJson);
  FRead := LoadWeek(mTransport);
end;

procedure TAtlasYouTrackWorkItemsTests.ExpectFailed(AError: TAtlasCiFetchError);
begin
  Assert.IsFalse(FRead.Succeeded);
  Assert.AreEqual(Ord(AError), Ord(FRead.Error));
  Assert.AreEqual(0, Integer(Length(FRead.Items)), 'kein Teil');
end;

procedure TAtlasYouTrackWorkItemsTests.UrlNamesAuthorDaysAndPage;
begin
  Assert.AreEqual(cServer + '/api/workItems?author=me&startDate=2026-12-21&endDate=2026-12-27&fields=' +
    'id%2Cdate%2Cduration%28minutes%29%2Ctype%28name%29%2Cissue%28idReadable%2Csummary%29&$skip=200&$top=100',
    PageUrl(2));
end;

procedure TAtlasYouTrackWorkItemsTests.WithoutServerNothingIsAsked;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  FRead := TAtlasYouTrackWorkItems.Load(TTrackerPages.CallOf(mTransport, TAtlasTrackerTarget.cYouTrack, '', ''),
    December(21), December(27));
  ExpectFailed(TAtlasCiFetchError.NotConfigured);
  Assert.AreEqual('', mPages.Calls);
  FRead := LoadWeek(nil);
  ExpectFailed(TAtlasCiFetchError.NotConfigured);
end;

procedure TAtlasYouTrackWorkItemsTests.ReadsItems;
begin
  ReadPage(TTestData.Fixture('YouTrack', 'work-items-week.json'));
  Assert.IsTrue(FRead.Succeeded);
  Assert.IsFalse(FRead.Truncated);
  Assert.AreEqual(4, Integer(Length(FRead.Items)));
  Assert.AreEqual(December(23), FRead.Items[2].Day);
  Assert.AreEqual(480, FRead.Items[2].Minutes);
  Assert.AreEqual('Test', FRead.Items[2].WorkType);
  Assert.AreEqual('ATL-10', FRead.Items[2].Key);
  Assert.AreEqual('Import für große Dateien', FRead.Items[2].Summary);
  Assert.AreEqual('', FRead.Items[3].WorkType, 'ohne Arbeitstyp');
  Assert.AreEqual('WRK-3', FRead.Items[3].Key, 'auch andere Projekte');
end;

procedure TAtlasYouTrackWorkItemsTests.MidnightAndNoonAreTheSameDay;
begin
  ReadPage(TTestData.Fixture('YouTrack', 'work-items-week.json'));
  Assert.AreEqual(December(21), FRead.Items[0].Day, 'Mitternacht UTC');
  Assert.AreEqual(December(21), FRead.Items[1].Day, '12 Uhr UTC');
end;

procedure TAtlasYouTrackWorkItemsTests.IncompleteItemsAreSkipped;
begin
  ReadPage('[' +
    '{"date":1797811200000,"duration":{"minutes":10},"issue":null},' +
    '{"date":1797811200000,"duration":{"minutes":11},"issue":{"summary":"ohne Kennung"}},' +
    '{"date":1797811200000,"duration":null,"issue":{"idReadable":"ATL-1"}},' +
    '{"date":1797811200000,"duration":{"minutes":0},"issue":{"idReadable":"ATL-1"}},' +
    '{"duration":{"minutes":12},"issue":{"idReadable":"ATL-1"}},' +
    '{"date":"2026-12-21","duration":{"minutes":13},"issue":{"idReadable":"ATL-1"}},' +
    '7,' +
    '{"date":1797811200000,"duration":{"minutes":14},"issue":{"idReadable":"ATL-1"}}]');
  Assert.IsTrue(FRead.Succeeded);
  Assert.AreEqual(1, Integer(Length(FRead.Items)));
  Assert.AreEqual(14, FRead.Items[0].Minutes);
end;

procedure TAtlasYouTrackWorkItemsTests.DaysOutsideAreSkipped;
const
  // Sonntag davor, Montag, Sonntag der Woche, Montag danach.
  cDays = '[{"date":1797768000000,"duration":{"minutes":1},"issue":{"idReadable":"ATL-1"}},' +
    '{"date":1797811200000,"duration":{"minutes":2},"issue":{"idReadable":"ATL-1"}},' +
    '{"date":1798372800000,"duration":{"minutes":3},"issue":{"idReadable":"ATL-1"}},' +
    '{"date":1798416000000,"duration":{"minutes":4},"issue":{"idReadable":"ATL-1"}}]';
begin
  ReadPage(cDays);
  Assert.AreEqual(2, Integer(Length(FRead.Items)));
  Assert.AreEqual(December(21), FRead.Items[0].Day);
  Assert.AreEqual(December(27), FRead.Items[1].Day);
end;

procedure TAtlasYouTrackWorkItemsTests.ReadsTheSecondPage;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0), TTrackerPages.Items(cItem, 1, 100));
  mPages.Answer(PageUrl(1), TTrackerPages.Items(cItem, 101, 2));
  FRead := LoadWeek(mTransport);
  Assert.IsTrue(FRead.Succeeded);
  Assert.AreEqual(102, Integer(Length(FRead.Items)));
  Assert.AreEqual('ATL-102', FRead.Items[101].Key);
  Assert.IsFalse(FRead.Truncated);
  Assert.AreEqual(PageUrl(0) + ' | ' + PageUrl(1), mPages.Calls);
end;

procedure TAtlasYouTrackWorkItemsTests.FiveFullPagesAreTruncated;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
  mPage: Integer;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  for mPage := 0 to 5 do
  begin
    mPages.Answer(PageUrl(mPage), TTrackerPages.Items(cItem, mPage * 100 + 1, 100));
  end;
  FRead := LoadWeek(mTransport);
  Assert.IsTrue(FRead.Succeeded);
  Assert.AreEqual(500, Integer(Length(FRead.Items)));
  Assert.IsTrue(FRead.Truncated, 'fünf volle Seiten');
  Assert.IsFalse(mPages.Calls.Contains(PageUrl(5)), 'keine sechste Seite');
  mPages.Answer(PageUrl(4), TTrackerPages.Items(cItem, 401, 99));
  FRead := LoadWeek(mTransport);
  Assert.AreEqual(499, Integer(Length(FRead.Items)));
  Assert.IsFalse(FRead.Truncated, 'kurze fünfte Seite');
end;

procedure TAtlasYouTrackWorkItemsTests.FailureReturnsNoPart;
var
  mPages: TTrackerPages;
  mTransport: IAtlasCiTransport;
begin
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Reject(PageUrl(0), 401);
  FRead := LoadWeek(mTransport);
  ExpectFailed(TAtlasCiFetchError.Unauthorized);
  ReadPage('{"error":"x"}');
  ExpectFailed(TAtlasCiFetchError.Invalid);
  mPages := TTrackerPages.Create;
  mTransport := mPages;
  mPages.Answer(PageUrl(0), TTrackerPages.Items(cItem, 1, 100));
  FRead := LoadWeek(mTransport);
  ExpectFailed(TAtlasCiFetchError.NotFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasYouTrackWorkItemsTests);

end.
