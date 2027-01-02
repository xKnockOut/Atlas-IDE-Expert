unit Atlas.IDE.Tracker.Issues.Internals.SearchRun.Tests;

// Tests der Issue-Suche beim Tracker ohne Server (#3805): eine oder zwei Anfragen je Suche, Zusammenführen ohne
// Doppelte, Fehler der ersten und der zweiten Anfrage, Kennung nachschlagen, Minutengrenze mit festen Zeiten und die
// Grenzen der beiden Benutzer.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.SearchRun,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueSearchRunTests = class
  private
    FFake: TFakeTransport;
    FTransport: IAtlasCiTransport;
    FProvider: IAtlasTrackerProvider;
    FIssues: TArray<TAtlasTrackerIssue>;
    FError: TAtlasCiFetchError;
    /// <summary>Stand der Testuhr in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Antwort AStatus mit den Issues ANumbers auf genau den Suchtext AText (schon kodiert).</summary>
    procedure Answer(const AText: string; AStatus: Integer; const ANumbers: TArray<Integer>);
    /// <summary>Sucht AText und danach AWider mit den Grenzen des Dialogs „Issue anlegen“.</summary>
    function Fetch(const AText, AWider: string): Boolean;
    /// <summary>Kennungen von FIssues mit Leerzeichen.</summary>
    function Keys: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnoughHitsAskOnce;
    [Test]
    procedure FewHitsAskAgainWithoutDuplicates;
    [Test]
    procedure WithoutWiderNoSecondRequest;
    [Test]
    procedure FirstErrorFails;
    [Test]
    procedure SecondErrorKeepsFirstHits;
    [Test]
    procedure KeyIsLookedUp;
    [Test]
    procedure BudgetFreesAfterAMinute;
    [Test]
    procedure BudgetZeroIsUnlimited;
    /// <summary>Alle Zählungen bei einem GitHub-Server teilen sich die Minute, ein anderer hat seine eigene.</summary>
    [Test]
    procedure CountsShareTheMinute;
    /// <summary>YouTrack hat keine solche Grenze.</summary>
    [Test]
    procedure OtherTrackersCountFreely;
    /// <summary>Die Palette sucht wie bisher (#1270).</summary>
    [Test]
    procedure PaletteLimits;
    [Test]
    procedure NewIssueLimitsStayBelowTheTrackerLimit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  cSearchPrefix = 'https://beispiel.youtrack.cloud/api/issues?query=project%3A%20ATL%20';

procedure TAtlasIssueSearchRunTests.SetUp;
begin
  FFake := TFakeTransport.Create;
  FTransport := FFake;
  FProvider := TAtlasYouTrackTracker.Create;
  FIssues := nil;
  FError := TAtlasCiFetchError.None;
end;

procedure TAtlasIssueSearchRunTests.TearDown;
begin
  FIssues := nil;
  FProvider := nil;
  FFake := nil;
  FTransport := nil;
end;

procedure TAtlasIssueSearchRunTests.Answer(const AText: string; AStatus: Integer; const ANumbers: TArray<Integer>);
var
  mJson: string;
  mNumber: Integer;
begin
  mJson := '';
  for mNumber in ANumbers do
  begin
    if mJson <> '' then
    begin
      mJson := mJson + ',';
    end;
    mJson := mJson + Format('{"idReadable":"ATL-%d","numberInProject":%d,"summary":"Treffer %d"}',
      [mNumber, mNumber, mNumber]);
  end;
  FFake.Answer(cSearchPrefix + AText + '&', AStatus, '[' + mJson + ']');
end;

function TAtlasIssueSearchRunTests.Fetch(const AText, AWider: string): Boolean;
var
  mQuery: TAtlasIssueSearchQuery;
begin
  mQuery := TAtlasIssueSearchQuery.None;
  mQuery.Kind := TAtlasIssueSearchKind.Text;
  mQuery.Text := AText;
  mQuery.Wider := AWider;
  Result := TAtlasIssueSearchRun.Fetch(FProvider, TAtlasTrackerCall.Create(YouTrackTarget, FTransport, 5000), mQuery,
    TAtlasIssueSearchLimits.NewIssue, FIssues, FError);
end;

function TAtlasIssueSearchRunTests.Keys: string;
var
  mIssue: TAtlasTrackerIssue;
begin
  Result := '';
  for mIssue in FIssues do
  begin
    Result := Trim(Result + ' ' + mIssue.Key);
  end;
end;

procedure TAtlasIssueSearchRunTests.EnoughHitsAskOnce;
begin
  Answer('leck%20dialog', 200, TArray<Integer>.Create(1, 2, 3, 4, 5));
  Assert.IsTrue(Fetch('leck dialog', 'leck'));
  Assert.AreEqual('ATL-1 ATL-2 ATL-3 ATL-4 ATL-5', Keys);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)));
  Assert.IsTrue(FFake.Calls[0].EndsWith('$top=10'), FFake.Calls[0]);
end;

procedure TAtlasIssueSearchRunTests.FewHitsAskAgainWithoutDuplicates;
begin
  Answer('leck%20dialog', 200, TArray<Integer>.Create(7, 2));
  Answer('leck', 200, TArray<Integer>.Create(2, 9, 7, 3));
  Assert.IsTrue(Fetch('leck dialog', 'leck'));
  Assert.AreEqual('ATL-7 ATL-2 ATL-9 ATL-3', Keys, 'erste Suche zuerst');
  Assert.AreEqual(2, Integer(Length(FFake.Calls)));
end;

procedure TAtlasIssueSearchRunTests.WithoutWiderNoSecondRequest;
begin
  Answer('leck', 200, nil);
  Assert.IsTrue(Fetch('leck', ''));
  Assert.AreEqual('', Keys);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)));
end;

procedure TAtlasIssueSearchRunTests.FirstErrorFails;
begin
  FFake.FailWith(TAtlasCiFetchError.Network);
  Assert.IsFalse(Fetch('leck dialog', 'leck'));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, FError);
  Assert.AreEqual('', Keys);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)), 'nach einem Fehler keine zweite Anfrage');
end;

procedure TAtlasIssueSearchRunTests.SecondErrorKeepsFirstHits;
begin
  Answer('leck%20dialog', 200, TArray<Integer>.Create(7));
  Answer('leck', 500, nil);
  Assert.IsTrue(Fetch('leck dialog', 'leck'));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, FError);
  Assert.AreEqual('ATL-7', Keys);
  Assert.AreEqual(2, Integer(Length(FFake.Calls)));
end;

procedure TAtlasIssueSearchRunTests.KeyIsLookedUp;
var
  mQuery: TAtlasIssueSearchQuery;
begin
  FFake.Answer('https://beispiel.youtrack.cloud/api/issues/ATL-12?', 200, Fixture('YouTrack', 'issue-lookup.json'));
  mQuery := TAtlasIssueSearchQuery.None;
  mQuery.Kind := TAtlasIssueSearchKind.Key;
  mQuery.Key := 'ATL-12';
  Assert.IsTrue(TAtlasIssueSearchRun.Fetch(FProvider, TAtlasTrackerCall.Create(YouTrackTarget, FTransport, 5000),
    mQuery, TAtlasIssueSearchLimits.Palette, FIssues, FError));
  Assert.AreEqual('ATL-12', Keys);
  Assert.AreEqual(1, Integer(Length(FFake.Calls)));
  mQuery.Key := 'ATL-99';
  Assert.IsFalse(TAtlasIssueSearchRun.Fetch(FProvider, TAtlasTrackerCall.Create(YouTrackTarget, FTransport, 5000),
    mQuery, TAtlasIssueSearchLimits.Palette, FIssues, FError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, FError);
  Assert.AreEqual('', Keys);
end;

procedure TAtlasIssueSearchRunTests.BudgetFreesAfterAMinute;
var
  mBudget: TAtlasIssueSearchBudget;
  mIndex: Integer;
begin
  mBudget := TAtlasIssueSearchBudget.Create(10);
  try
    for mIndex := 0 to 9 do
    begin
      Assert.IsTrue(mBudget.HasRoom(1000 + mIndex * 1000, 1));
      mBudget.Use(1000 + mIndex * 1000, 1);
    end;
    Assert.IsFalse(mBudget.HasRoom(10000, 1), 'die elfte wartet');
    Assert.IsFalse(mBudget.HasRoom(60999, 1));
    Assert.IsTrue(mBudget.HasRoom(61000, 1), '60 s nach der ersten');
    mBudget.Use(61000, 1);
    Assert.IsFalse(mBudget.HasRoom(61500, 1), 'nur eine wurde frei');
    Assert.IsTrue(mBudget.HasRoom(62000, 1));
  finally
    mBudget.Free;
  end;
end;

procedure TAtlasIssueSearchRunTests.BudgetZeroIsUnlimited;
var
  mBudget: TAtlasIssueSearchBudget;
  mIndex: Integer;
begin
  mBudget := TAtlasIssueSearchBudget.Create(0);
  try
    for mIndex := 1 to 50 do
    begin
      mBudget.Use(7, 1);
    end;
    Assert.IsTrue(mBudget.HasRoom(7, 1));
  finally
    mBudget.Free;
  end;
end;

procedure TAtlasIssueSearchRunTests.CountsShareTheMinute;
var
  mBudget: TAtlasCountBudget;
  mTarget, mOther: TAtlasTrackerTarget;
begin
  mTarget := TAtlasTrackerTarget.Create('GitHub', 'https://github.com', 'a/eins', 'is:open');
  mOther := TAtlasTrackerTarget.Create('github', 'https://github.beispiel.de', 'a/eins', '');
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  mBudget := TAtlasCountBudget.Create;
  try
    FNow := 60000;
    Assert.IsTrue(mBudget.Take(mTarget, 8));
    Inc(FNow, 1000);
    mTarget.Project := 'a/zwei';
    Assert.IsTrue(mBudget.Take(mTarget, 7));
    Assert.IsFalse(mBudget.HasRoom(mTarget, 2), 'nur eine ist frei');
    Assert.IsFalse(mBudget.Take(mTarget, 2));
    Assert.IsTrue(mBudget.Take(mTarget, 1), 'die abgelehnten haben nichts verbraucht');
    Assert.IsFalse(mBudget.Take(mTarget, 1));
    Assert.IsTrue(mBudget.Take(mOther, 8), 'anderer Server');
    FNow := 120000;
    Assert.IsTrue(mBudget.HasRoom(mTarget, 8), 'die ersten acht sind 60 s her');
    Assert.IsFalse(mBudget.HasRoom(mTarget, 9));
  finally
    mBudget.Free;
    TAtlasTicks.SetClock(nil);
  end;
end;

procedure TAtlasIssueSearchRunTests.OtherTrackersCountFreely;
var
  mBudget: TAtlasCountBudget;
begin
  mBudget := TAtlasCountBudget.Create;
  try
    Assert.IsTrue(mBudget.Take(YouTrackTarget, 30));
    Assert.IsTrue(mBudget.Take(YouTrackTarget, 30));
  finally
    mBudget.Free;
  end;
end;

procedure TAtlasIssueSearchRunTests.PaletteLimits;
var
  mLimits: TAtlasIssueSearchLimits;
begin
  mLimits := TAtlasIssueSearchLimits.Palette;
  Assert.AreEqual(TAtlasIssuePaletteSearch.cDelayMs, mLimits.DelayMs);
  Assert.AreEqual(TAtlasIssuePaletteSearch.cMaxResults, mLimits.MaxResults);
  Assert.AreEqual(TAtlasIssuePaletteSearch.cTimeoutMs, mLimits.TimeoutMs);
  Assert.AreEqual(0, mLimits.MaxPerMinute, 'ohne Grenze');
end;

procedure TAtlasIssueSearchRunTests.NewIssueLimitsStayBelowTheTrackerLimit;
var
  mLimits: TAtlasIssueSearchLimits;
begin
  mLimits := TAtlasIssueSearchLimits.NewIssue;
  Assert.AreEqual(600, mLimits.DelayMs);
  Assert.AreEqual(10, mLimits.MaxResults);
  Assert.AreEqual(5, mLimits.Enough);
  Assert.AreEqual(5000, mLimits.TimeoutMs);
  // GitHub erlaubt 30 Suchen je Minute; je Suche gehen höchstens zwei Anfragen hinaus.
  Assert.AreEqual(10, mLimits.MaxPerMinute);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueSearchRunTests);

end.
