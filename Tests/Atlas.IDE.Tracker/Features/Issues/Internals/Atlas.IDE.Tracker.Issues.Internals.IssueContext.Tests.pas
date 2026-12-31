/// <summary>Tests zum gemeinsamen Stand des Fensters „Atlas-Issue“ (Atlas.IDE.Tracker.Issues.Internals.IssueContext):
/// was von
/// einem gelesenen Issue in den Zwischenspeicher kommt.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IssueContext.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext;

type
  /// <summary>Tests von TAtlasIdeIssueContext.Stored.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueContextTests = class
  private
    /// <summary>Kontext mit Zwischenspeicher nur im Speicher.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Stand von ATL-1 mit ACount Stimmen; ohne AComments weiß der Tracker nicht, ob die eigene dabei ist.
    /// </summary>
    function Read(ACount: Integer; AComments: Boolean): TAtlasTrackerDetails;
  public
    /// <summary>Kontext mit dem gelesenen ATL-1: 6 Stimmen mit der eigenen, ein Kommentar.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Kontext frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der abgelegte Stand trägt die Zeit des Lesens und steht im Zwischenspeicher.</summary>
    [Test]
    procedure StoredIssueCarriesItsTime;
    /// <summary>Ohne Kommentare gefragt: Die eigene Stimme bleibt bekannt, die neue Zahl gilt; Kommentare bleiben nur
    /// auf Wunsch.</summary>
    [TestCase('mit Kommentaren', 'True,1')]
    [TestCase('ohne', 'False,0')]
    procedure LessAskedKeepsTheOwnVote(AKeepComments: Boolean; AComments: Integer);
    /// <summary>Ganz gelesen gilt nur der neue Stand.</summary>
    [Test]
    procedure FullReadReplacesAll;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TAtlasIdeIssueContextTests }

function TAtlasIdeIssueContextTests.Read(ACount: Integer; AComments: Boolean): TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := 'ATL-1';
  Result.Votes.Known := True;
  Result.Votes.Count := ACount;
  Result.Votes.OwnKnown := AComments;
  Result.CommentsLoaded := AComments;
end;

procedure TAtlasIdeIssueContextTests.Setup;
var
  mDetails: TAtlasTrackerDetails;
begin
  FContext := TAtlasIdeIssueContext.Create(nil, nil, nil, '', TTrackerTestEnvironment.Current);
  mDetails := Read(6, True);
  mDetails.Votes.Own := True;
  SetLength(mDetails.Comments, 1);
  FContext.Stored(YouTrackTarget, mDetails, False);
end;

procedure TAtlasIdeIssueContextTests.TearDown;
begin
  FreeAndNil(FContext);
end;

procedure TAtlasIdeIssueContextTests.StoredIssueCarriesItsTime;
var
  mStored, mCached: TAtlasTrackerDetails;
begin
  mStored := FContext.Stored(YouTrackTarget, Read(7, True), False);
  Assert.IsTrue(Abs(TAtlasIdeIssueContext.NowUtc - mStored.Fetched) < 1 / HoursPerDay);
  Assert.IsTrue(FContext.Cache.Get(YouTrackTarget, 'ATL-1', mStored.Fetched, mCached));
  Assert.AreEqual(7, mCached.Votes.Count);
end;

procedure TAtlasIdeIssueContextTests.LessAskedKeepsTheOwnVote(AKeepComments: Boolean; AComments: Integer);
var
  mStored, mCached: TAtlasTrackerDetails;
begin
  mStored := FContext.Stored(YouTrackTarget, Read(7, False), AKeepComments);
  Assert.IsTrue(FContext.Cache.Get(YouTrackTarget, 'ATL-1', mStored.Fetched, mCached));
  Assert.IsTrue(mCached.Votes.Own, 'eigene Stimme');
  Assert.AreEqual(7, mCached.Votes.Count);
  Assert.AreEqual(AComments, Integer(Length(mCached.Comments)));
  Assert.AreEqual(AComments, Integer(Length(mStored.Comments)), 'Ergebnis wie abgelegt');
  Assert.AreEqual(AKeepComments, mCached.CommentsLoaded);
end;

procedure TAtlasIdeIssueContextTests.FullReadReplacesAll;
var
  mStored: TAtlasTrackerDetails;
begin
  mStored := FContext.Stored(YouTrackTarget, Read(5, True), True);
  Assert.IsFalse(mStored.Votes.Own);
  Assert.AreEqual(0, Integer(Length(mStored.Comments)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueContextTests);

end.
