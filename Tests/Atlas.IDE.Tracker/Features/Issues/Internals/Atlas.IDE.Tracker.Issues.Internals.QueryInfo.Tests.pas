/// <summary>Tests des Ladens gespeicherter Suchen und des Zählens je Abfrage (#2439, #2440).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.QueryInfo.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.QueryInfo,
  Atlas.IDE.Tracker.Issues.TestSupport;

type
  /// <summary>Reihenfolge, Grenzen und Fehler gegen einen Fake-Transport.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryInfoTests = class
  private
    /// <summary>Antworten des Servers.</summary>
    FFake: TFakeMethodTransport;
    /// <summary>Hält FFake.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Antwort auf APlan beim Anbieter von APlan.Target; AStopAfter > 0 bricht nach so vielen Aufrufen
    /// ab.</summary>
    function Ask(const APlan: TAtlasQueryInfoPlan; AStopAfter: Integer = 0): TAtlasQueryInfo;
  public
    /// <summary>Neue Antworten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Antworten frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erst die Suchen, dann die Zahl je Abfrage, eigene zuerst.</summary>
    [Test]
    procedure LoadsSavedThenCounts;
    /// <summary>Ohne LoadSaved gelten die gemerkten Suchen; ohne CountHits zählt niemand.</summary>
    [Test]
    procedure AsksOnlyForWhatIsDue;
    /// <summary>Eine Suche, die der Server ablehnt, bekommt keine Zahl; die anderen schon.</summary>
    [Test]
    procedure OneBadQueryDoesNotStop;
    /// <summary>Ohne Anmeldung hört es sofort auf.</summary>
    [Test]
    procedure LoginErrorStops;
    /// <summary>Nach drei Fehlern fragt niemand weiter.</summary>
    [Test]
    procedure RepeatedErrorsStop;
    /// <summary>Abbruch zwischen zwei Aufrufen.</summary>
    [Test]
    procedure StopsWhenAsked;
    /// <summary>GitHub hat keine gespeicherten Suchen und zählt höchstens acht Abfragen.</summary>
    [Test]
    procedure GitHubCountsFewer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  /// <summary>Server der Tests.</summary>
  cServer = 'https://beispiel.youtrack.cloud';
  /// <summary>Adresse zum Zählen.</summary>
  cCountUrl = cServer + '/api/issuesGetter/count';
  /// <summary>Adresse der gespeicherten Suchen.</summary>
  cSavedUrl = cServer + '/api/savedQueries';
  /// <summary>Adresse des angemeldeten Benutzers.</summary>
  cMeUrl = cServer + '/api/users/me';

/// <summary>Eigene Abfragen „A1“ … „A&lt;ACount>“ mit dem Text „q1“ …</summary>
function Own(ACount: Integer): TArray<TAtlasTrackerQuery>;
var
  mIndex: Integer;
begin
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := TAtlasTrackerQuery.Create('A' + IntToStr(mIndex + 1), 'q' + IntToStr(mIndex + 1), '', '');
  end;
end;

/// <summary>Plan für ATarget mit ACount eigenen Abfragen, der alles fragt.</summary>
function PlanFor(const ATarget: TAtlasTrackerTarget; ACount: Integer): TAtlasQueryInfoPlan;
begin
  Result := Default(TAtlasQueryInfoPlan);
  Result.Target := ATarget;
  Result.Own := Own(ACount);
  Result.LoadSaved := True;
  Result.CountHits := True;
end;

/// <summary>Zahlen durch Semikolon getrennt.</summary>
function Shown(const ACounts: TArray<Integer>): string;
var
  mCount: Integer;
begin
  Result := '';
  for mCount in ACounts do
  begin
    Result := Result + IntToStr(mCount) + ';';
  end;
end;

{ TAtlasQueryInfoTests }

procedure TAtlasQueryInfoTests.Setup;
begin
  FFake := TFakeMethodTransport.Create;
  FTransport := FFake;
end;

procedure TAtlasQueryInfoTests.TearDown;
begin
  FTransport := nil;
  FFake := nil;
end;

function TAtlasQueryInfoTests.Ask(const APlan: TAtlasQueryInfoPlan; AStopAfter: Integer): TAtlasQueryInfo;
var
  mProvider: IAtlasTrackerProvider;
  mFake: TFakeMethodTransport;
begin
  if APlan.Target.Provider = 'github' then
  begin
    mProvider := TAtlasGitHubTracker.Create;
  end
  else
  begin
    mProvider := TAtlasYouTrackTracker.Create;
  end;
  mFake := FFake;
  Result := TAtlasQueryInfoReader.Ask(mProvider, FTransport, APlan,
    function: Boolean
    begin
      Result := (AStopAfter > 0) and (Length(mFake.Calls) >= AStopAfter);
    end);
end;

procedure TAtlasQueryInfoTests.LoadsSavedThenCounts;
var
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('GET', cMeUrl, 200, '{"login":"marie"}');
  FFake.Answer('GET', cSavedUrl, 200, '[{"id":"7-1","name":"Sprint","query":"#Sprint","owner":{"login":"marie"}}]');
  FFake.AnswerOnce('POST', cCountUrl, 200, '{"count":4}');
  FFake.AnswerOnce('POST', cCountUrl, 200, '{"count":29}');
  mInfo := Ask(PlanFor(YouTrackTarget, 1));
  Assert.IsTrue(mInfo.SavedLoaded);
  Assert.AreEqual('7-1', mInfo.Saved[0].Id);
  Assert.AreEqual('A1|saved:7-1@youtrack|' + YouTrackTarget.Server, mInfo.Queries[0].Key + '|' + mInfo.Queries[1].Key);
  Assert.AreEqual('4;29;', Shown(mInfo.Counts));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mInfo.Error));
end;

procedure TAtlasQueryInfoTests.AsksOnlyForWhatIsDue;
var
  mPlan: TAtlasQueryInfoPlan;
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('POST', cCountUrl, 200, '{"count":4}');
  mPlan := PlanFor(YouTrackTarget, 1);
  mPlan.LoadSaved := False;
  mPlan.Saved := TArray<TAtlasSavedQuery>.Create(TAtlasSavedQuery.Create('7-1', 'Sprint', '#Sprint', '', False));
  mInfo := Ask(mPlan);
  Assert.IsFalse(mInfo.SavedLoaded);
  Assert.AreEqual('4;4;', Shown(mInfo.Counts), 'die gemerkte zählt mit');
  mPlan.CountHits := False;
  mInfo := Ask(mPlan);
  Assert.AreEqual('', Shown(mInfo.Counts));
  Assert.AreEqual(2, Integer(Length(FFake.Calls)), 'kein weiterer Aufruf');
end;

procedure TAtlasQueryInfoTests.OneBadQueryDoesNotStop;
var
  mPlan: TAtlasQueryInfoPlan;
  mInfo: TAtlasQueryInfo;
begin
  FFake.AnswerOnce('POST', cCountUrl, 400, '{"error":"invalid_query"}');
  FFake.Answer('POST', cCountUrl, 200, '{"count":3}');
  mPlan := PlanFor(YouTrackTarget, 3);
  mPlan.LoadSaved := False;
  mInfo := Ask(mPlan);
  Assert.AreEqual('-1;3;3;', Shown(mInfo.Counts));
end;

procedure TAtlasQueryInfoTests.LoginErrorStops;
var
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('GET', cSavedUrl, 401, '{}');
  FFake.Answer('POST', cCountUrl, 401, '{}');
  mInfo := Ask(PlanFor(YouTrackTarget, 3));
  Assert.IsFalse(mInfo.SavedLoaded);
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mInfo.Error));
  Assert.IsFalse(string.Join('|', FFake.Calls).Contains(cCountUrl), 'zählt nicht mehr');
  Assert.AreEqual('-1;-1;-1;', Shown(mInfo.Counts));
end;

procedure TAtlasQueryInfoTests.RepeatedErrorsStop;
var
  mPlan: TAtlasQueryInfoPlan;
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('POST', cCountUrl, 500, '');
  mPlan := PlanFor(YouTrackTarget, 6);
  mPlan.LoadSaved := False;
  mInfo := Ask(mPlan);
  Assert.AreEqual('-1;-1;-1;-1;-1;-1;', Shown(mInfo.Counts));
  Assert.AreEqual(TAtlasQueryInfoReader.cMaxErrors, Integer(Length(FFake.Calls)));
end;

procedure TAtlasQueryInfoTests.StopsWhenAsked;
var
  mPlan: TAtlasQueryInfoPlan;
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('POST', cCountUrl, 200, '{"count":1}');
  mPlan := PlanFor(YouTrackTarget, 5);
  mPlan.LoadSaved := False;
  mInfo := Ask(mPlan, 2);
  Assert.AreEqual('1;1;-1;-1;-1;', Shown(mInfo.Counts));
end;

procedure TAtlasQueryInfoTests.GitHubCountsFewer;
var
  mInfo: TAtlasQueryInfo;
begin
  FFake.Answer('GET', 'https://api.github.com/search/issues', 200, '{"total_count":2,"items":[]}');
  mInfo := Ask(PlanFor(GitHubTarget, 10));
  Assert.IsFalse(mInfo.SavedLoaded);
  Assert.AreEqual('2;2;2;2;2;2;2;2;-1;-1;', Shown(mInfo.Counts));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryInfoTests);

end.
