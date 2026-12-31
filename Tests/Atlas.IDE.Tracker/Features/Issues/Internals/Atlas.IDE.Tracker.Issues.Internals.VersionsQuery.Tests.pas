unit Atlas.IDE.Tracker.Issues.Internals.VersionsQuery.Tests;

// Wann die Versionen einer Ansicht im Hintergrund gefragt werden: nur gezeigt, eingeschaltet und sichtbar, mit
// Abstand nach Erfolg und Fehler; Projektwechsel, eigenes Schreiben und Stop verwerfen laufende Antworten.

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Internals.VersionsQuery,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeVersionQueryTests = class
  private
    FFolder: string;
    FBench: TVersionBench;
    FWorker: TAtlasBackgroundJobs;
    FQuery: TAtlasIdeVersionQuery;
    FQueryRef: IInterface;
    /// <summary>Hält die Antwort im Hintergrund auf, bis der Test sie freigibt.</summary>
    FGate: TEvent;
    /// <summary>Die Abfrage hat begonnen.</summary>
    FStarted: TEvent;
    /// <summary>Wartet, bis ALoads Abfragen beantwortet sind und keine läuft.</summary>
    procedure Settle(ALoads: Integer);
    /// <summary>Ab jetzt wartet jede Abfrage auf FGate.</summary>
    procedure HoldAnswers;
    /// <summary>Zeigen und auf den Beginn der angehaltenen Abfrage warten.</summary>
    procedure ShowAndHold;
    /// <summary>Namen der Versionen im Stand, durch Komma getrennt.</summary>
    function Names: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AsksOnlyAfterShown;
    [Test]
    procedure RequestCarriesFieldAndCount;
    /// <summary>Gezählt wird über den Anbieter des Trackers, das Projekt steht genau einmal in der Abfrage.</summary>
    [Test]
    procedure CountsThroughTheProvider;
    [Test]
    procedure SwitchedOffAsksNothing;
    [Test]
    procedure HiddenAsksNothing;
    [Test]
    procedure WithoutTrackerAsksNothing;
    [Test]
    procedure ForcedAtMostOncePerMinute;
    /// <summary>Nach einem Fehler wartet die nächste Abfrage zehn Minuten; der letzte Stand bleibt.</summary>
    [Test]
    procedure FailureKeepsStateAndWaits;
    [Test]
    procedure MissingTokenDoesNotBlockTheNextWish;
    [Test]
    procedure FreshFileIsEnough;
    [Test]
    procedure ProjectSwitchDropsTheAnswer;
    [Test]
    procedure OtherQueryOfMyIssuesChangesNothing;
    [Test]
    procedure OtherFieldAsksAgain;
    [Test]
    procedure InvalidateDropsAndAsksAtOnce;
    [Test]
    procedure InvalidatedTakesTheNewerFile;
    [Test]
    procedure RemoveChecksTheProject;
    [Test]
    procedure StopDropsTheAnswer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.SprintLoad,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cWaitMs = 5000;

{ TAtlasIdeVersionQueryTests }

procedure TAtlasIdeVersionQueryTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerTestFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-versions-' + TGUID.NewGuid.ToString);
  FGate := TEvent.Create(nil, True, False, '');
  FStarted := TEvent.Create(nil, True, False, '');
  FBench := TVersionBench.Create;
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FQuery := TAtlasIdeVersionQuery.Create(FBench.Hooks, FFolder, FWorker, TTrackerTestEnvironment.Files);
  FQueryRef := FQuery;
end;

procedure TAtlasIdeVersionQueryTests.TearDown;
begin
  FGate.SetEvent;
  FQuery.Stop;
  FWorker.Stop(cWaitMs);
  FQuery := nil;
  FQueryRef := nil;
  FreeAndNil(FWorker);
  FreeAndNil(FBench);
  FreeAndNil(FStarted);
  FreeAndNil(FGate);
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  TTrackerTestEnvironment.Uninstall;
end;

procedure TAtlasIdeVersionQueryTests.Settle(ALoads: Integer);
var
  mQuery: TAtlasIdeVersionQuery;
begin
  mQuery := FQuery;
  Assert.IsTrue(FBench.Settled(ALoads,
    function: Boolean
    begin
      Result := not mQuery.Loading;
    end), Format('%d statt %d Abfragen', [FBench.Access.Loads, ALoads]));
end;

procedure TAtlasIdeVersionQueryTests.HoldAnswers;
var
  mGate, mStarted: TEvent;
begin
  mGate := FGate;
  mStarted := FStarted;
  FBench.Access.OnLoad :=
    procedure
    begin
      mStarted.SetEvent;
      mGate.WaitFor(cWaitMs);
    end;
end;

procedure TAtlasIdeVersionQueryTests.ShowAndHold;
begin
  HoldAnswers;
  FQuery.Shown;
  Assert.AreEqual<TWaitResult>(wrSignaled, FStarted.WaitFor(cWaitMs), 'Abfrage läuft');
  Assert.IsTrue(FQuery.Loading);
end;

function TAtlasIdeVersionQueryTests.Names: string;
var
  mVersion: TAtlasTrackerVersion;
begin
  Result := '';
  for mVersion in FQuery.State.Snapshot.Versions do
  begin
    Result := Result + mVersion.Name + ',';
  end;
end;

procedure TAtlasIdeVersionQueryTests.AsksOnlyAfterShown;
begin
  FQuery.IssuesFetched(True);
  FQuery.IssuesFetched(False);
  FQuery.Refresh;
  Settle(0);
  FQuery.Shown;
  Assert.IsTrue(FQuery.Loading);
  Settle(1);
  Assert.AreEqual('v2,v3,', Names);
  Assert.IsTrue(MinutesBetween(TAtlasSprintLoad.NowUtc, FQuery.State.Snapshot.Fetched) < 2);
  Assert.IsTrue(FBench.Changes > 0);
  FQuery.Shown;
  FQuery.Refresh;
  FQuery.IssuesFetched(False);
  Settle(1);
end;

procedure TAtlasIdeVersionQueryTests.RequestCarriesFieldAndCount;
begin
  FBench.VersionField := 'Beheben in';
  FQuery.Shown;
  Settle(1);
  Assert.AreEqual('Beheben in', FBench.Access.Request.Setting);
  Assert.AreEqual('', FBench.Access.Request.KnownQuery);
  Assert.AreEqual('', FBench.Access.Request.Call.Target.Query);
  Assert.AreEqual('ATL', FBench.Access.Request.Call.Target.Project);
  Assert.AreEqual(30000, FBench.Access.Request.Call.TimeoutMs);
  Assert.IsTrue(Assigned(FBench.Access.Request.Count));
  FBench.Advance(1);
  FQuery.IssuesFetched(True);
  Settle(2);
  Assert.AreEqual('Fix versions', FBench.Access.Request.KnownQuery);
end;

procedure TAtlasIdeVersionQueryTests.CountsThroughTheProvider;
const
  cQuery = 'project: ATL {Fix versions}: v2 #Unresolved';
var
  mFake: TFakeMethodTransport;
  mCall: TAtlasTrackerCall;
  mCount: Integer;
  mError: TAtlasCiFetchError;
begin
  FQuery.Shown;
  Settle(1);
  mFake := TFakeMethodTransport.Create;
  mCall := FBench.Access.Request.Call;
  mCall.Transport := mFake;
  mFake.AnswerOnce('POST', TVersionBench.cServer + '/api/issuesGetter/count', 200, '{"count":3}');
  mFake.Answer('POST', TVersionBench.cServer + '/api/issuesGetter/count', 400, '{"error":"invalid_query"}');
  Assert.IsTrue(FBench.Access.Request.Count(mCall, cQuery, mCount, mError));
  Assert.AreEqual(3, mCount);
  Assert.AreEqual('{"query":"' + cQuery + '"}', mFake.Bodies[0]);
  Assert.IsFalse(FBench.Access.Request.Count(mCall, cQuery, mCount, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Invalid), Ord(mError), 'abgelehnt: der nächste Feldname ist dran');
end;

procedure TAtlasIdeVersionQueryTests.SwitchedOffAsksNothing;
begin
  FBench.Inactive := True;
  FQuery.Shown;
  FQuery.IssuesFetched(True);
  FQuery.Refresh;
  Settle(0);
  FBench.Inactive := False;
  FQuery.Refresh;
  Settle(1);
end;

procedure TAtlasIdeVersionQueryTests.HiddenAsksNothing;
begin
  FBench.Hidden := True;
  FQuery.Shown;
  FQuery.IssuesFetched(True);
  FQuery.Refresh;
  Settle(0);
  FBench.Hidden := False;
  FQuery.IssuesFetched(False);
  Settle(1);
end;

procedure TAtlasIdeVersionQueryTests.WithoutTrackerAsksNothing;
begin
  FBench.NoProject := True;
  FQuery.Shown;
  FBench.NoProject := False;
  FBench.Target := TAtlasTrackerTarget.Create('', '', '', '');
  FQuery.Refresh;
  FBench.Target := TAtlasTrackerTarget.Create('jira', TVersionBench.cServer, 'ATL', '');
  FQuery.Refresh;
  Settle(0);
  Assert.IsFalse(FQuery.State.HasSnapshot);
end;

procedure TAtlasIdeVersionQueryTests.ForcedAtMostOncePerMinute;
begin
  FQuery.Shown;
  Settle(1);
  FQuery.IssuesFetched(True);
  Settle(1);
  FBench.Advance(1);
  FQuery.IssuesFetched(True);
  Settle(2);
end;

procedure TAtlasIdeVersionQueryTests.FailureKeepsStateAndWaits;
begin
  FQuery.Shown;
  Settle(1);
  FBench.Access.Error := TAtlasCiFetchError.Timeout;
  FBench.Advance(1);
  FQuery.IssuesFetched(True);
  Settle(2);
  Assert.IsTrue(FQuery.State.Stale);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, FQuery.State.Error);
  Assert.AreEqual('v2,v3,', Names);
  FBench.Switch('NEU');
  FQuery.Refresh;
  Settle(3);
  Assert.IsFalse(FQuery.State.HasSnapshot);
  FBench.Advance(9);
  FQuery.IssuesFetched(False);
  Settle(3);
  FBench.Advance(1);
  FQuery.IssuesFetched(False);
  Settle(4);
end;

procedure TAtlasIdeVersionQueryTests.MissingTokenDoesNotBlockTheNextWish;
begin
  FBench.NoToken := True;
  FQuery.Shown;
  Settle(0);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, FQuery.State.Error);
  // Zugang hinterlegt: „Jetzt abfragen“ folgt sofort.
  FBench.NoToken := False;
  FQuery.IssuesFetched(True);
  Settle(1);
  Assert.IsFalse(FQuery.State.Stale);
end;

procedure TAtlasIdeVersionQueryTests.FreshFileIsEnough;
var
  mFile: TAtlasTrackerVersionSnapshot;
begin
  mFile := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-9', 'v9', 1, 1, 0)]);
  mFile.Fetched := IncMinute(TAtlasSprintLoad.NowUtc, -3);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FBench.Target, mFile);
  FQuery.Shown;
  Settle(0);
  Assert.AreEqual('v9,', Names);
  mFile.Fetched := IncMinute(TAtlasSprintLoad.NowUtc, -11);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FBench.Target, mFile);
  FBench.Switch('NEU');
  FQuery.Refresh;
  Settle(1);
  FBench.Switch('ATL');
  FQuery.Refresh;
  Settle(2);
end;

procedure TAtlasIdeVersionQueryTests.ProjectSwitchDropsTheAnswer;
var
  mOld: TAtlasTrackerVersionSnapshot;
begin
  ShowAndHold;
  FBench.Switch('NEU');
  // Niemand zeichnet nach dem Wechsel: Erst die Antwort bemerkt ihn und fragt für das neue Projekt.
  FGate.SetEvent;
  Settle(2);
  Assert.AreEqual('NEU', FBench.Access.Request.Call.Target.Project);
  Assert.AreEqual('v2,v3,', Names);
  FBench.Switch('ATL');
  Assert.IsFalse(TAtlasTrackerVersionLoad.Load(TTrackerTestEnvironment.Files, FFolder, FBench.Target, mOld),
    'verworfene Antwort in der Datei');
end;

procedure TAtlasIdeVersionQueryTests.OtherQueryOfMyIssuesChangesNothing;
var
  mTarget: TAtlasTrackerTarget;
begin
  ShowAndHold;
  mTarget := FBench.Target;
  mTarget.Query := '#Unresolved';
  FBench.Target := mTarget;
  FQuery.Refresh;
  Assert.IsTrue(FQuery.Loading);
  FGate.SetEvent;
  Settle(1);
  Assert.AreEqual('v2,v3,', Names);
end;

procedure TAtlasIdeVersionQueryTests.OtherFieldAsksAgain;
begin
  FQuery.Shown;
  Settle(1);
  FBench.VersionField := 'Geplant für';
  FQuery.Refresh;
  Assert.IsFalse(FQuery.State.HasSnapshot);
  Settle(2);
  Assert.AreEqual('Geplant für', FQuery.State.Snapshot.Setting);
end;

procedure TAtlasIdeVersionQueryTests.InvalidateDropsAndAsksAtOnce;
begin
  ShowAndHold;
  FQuery.Invalidate;
  Assert.IsFalse(FQuery.Loading);
  FBench.Access.Snapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-2', 'v3', 3, 4, 0)]);
  FQuery.IssuesFetched(True);
  FGate.SetEvent;
  Settle(2);
  Assert.AreEqual('v3,', Names);
end;

procedure TAtlasIdeVersionQueryTests.InvalidatedTakesTheNewerFile;
var
  mFile: TAtlasTrackerVersionSnapshot;
begin
  FQuery.Shown;
  Settle(1);
  FQuery.Invalidate;
  mFile := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-2', 'v3', 3, 4, 0)]);
  mFile.Fetched := IncSecond(TAtlasSprintLoad.NowUtc, 5);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FBench.Target, mFile);
  FQuery.Shown;
  Settle(1);
  Assert.AreEqual('v3,', Names);
  // Ohne neuere Datei fragt sie selbst, obwohl der Stand frisch ist.
  FQuery.Invalidate;
  FQuery.Shown;
  Settle(2);
end;

procedure TAtlasIdeVersionQueryTests.RemoveChecksTheProject;
var
  mFile: TAtlasTrackerVersionSnapshot;
  mOther: TAtlasTrackerTarget;
begin
  FQuery.Shown;
  Settle(1);
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, TVersionBench.cServer, 'NEU', '');
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, mOther, FQuery.State.Snapshot);
  FQuery.Remove(mOther, '75-1');
  Assert.AreEqual('v2,v3,', Names);
  Assert.IsTrue(TAtlasTrackerVersionLoad.Load(TTrackerTestEnvironment.Files, FFolder, mOther, mFile));
  Assert.AreEqual(1, Integer(Length(mFile.Versions)));
  mOther.Project := 'ATL';
  FQuery.Remove(mOther, '75-1');
  Assert.AreEqual('v3,', Names);
end;

procedure TAtlasIdeVersionQueryTests.StopDropsTheAnswer;
var
  mChanges: Integer;
begin
  ShowAndHold;
  mChanges := FBench.Changes;
  FQuery.Stop;
  FGate.SetEvent;
  Settle(1);
  CheckSynchronize(50);
  FQuery.Shown;
  FQuery.IssuesFetched(True);
  FQuery.Refresh;
  FQuery.Remove(FBench.Target, '75-1');
  Settle(1);
  Assert.AreEqual(mChanges, FBench.Changes);
  Assert.IsFalse(FQuery.State.HasSnapshot);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeVersionQueryTests);

end.
