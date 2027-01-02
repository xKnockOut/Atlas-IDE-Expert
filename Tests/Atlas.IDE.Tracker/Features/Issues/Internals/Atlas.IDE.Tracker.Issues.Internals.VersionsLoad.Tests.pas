unit Atlas.IDE.Tracker.Issues.Internals.VersionsLoad.Tests;

// Abfrage der Versionen ohne IDE und Netz: Zwischenspeicher als JSON, Stand nach Antwort und Fehler, wann neu gefragt
// wird, und was nach dem eigenen Schreiben aus der Datei verschwindet.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionsLoadTests = class
  private
    FFolder: string;
    FTarget: TAtlasTrackerTarget;
    /// <summary>Stand mit allen Feldern.</summary>
    function FullSnapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Text der Datei des Zwischenspeichers; '' ohne.</summary>
    function CacheText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure JsonKeepsEveryField;
    [Test]
    procedure JsonNamesOnlyVersions;
    [Test]
    procedure ForeignJsonIsRejected;
    /// <summary>Fehlende oder unsinnige Zahlen sind unbekannt, nie 0; Einträge ohne Kennung fallen weg.</summary>
    [Test]
    procedure MissingCountsAreUnknown;
    [Test]
    procedure RestoreReadsTheTrackersFile;
    [Test]
    procedure ChangedFieldDropsTheFile;
    [Test]
    procedure FailKeepsTheSnapshot;
    /// <summary>Der Anbieter setzt den Zeitpunkt nicht; der Stand tut es.</summary>
    [Test]
    procedure TakeSetsTheTime;
    [Test]
    procedure RemoveTakesOneVersion;
    /// <summary>Zwei Ansichten teilen sich die Datei: Der neuere Stand gilt, der ältere nicht.</summary>
    [Test]
    procedure RenewTakesOnlyNewerFiles;
    /// <summary>Nach eigenem Schreiben ist die Datei alt und ohne die veröffentlichte Version.</summary>
    [Test]
    procedure OutdateForgetsTheVersion;
    [Test]
    procedure DueAfterTriesAndAge;
    [Test]
    procedure ExecuteTakesTheAnswer;
    [Test]
    procedure ExceptionIsANetworkError;
    [Test]
    procedure AccessKnowsBothTrackers;
    [Test]
    procedure PageNamesTheProject;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad.TestSupport,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cMinuteMs = 60000;

/// <summary>Fester Zeitpunkt der Tests (UTC).</summary>
function TestNow: TDateTime;
begin
  Result := EncodeDateTime(2026, 11, 2, 9, 30, 0, 0);
end;

{ TAtlasTrackerVersionsLoadTests }

procedure TAtlasTrackerVersionsLoadTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerTestFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-versions-' + TGUID.NewGuid.ToString);
  FTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.youtrack.cloud', 'ATL',
    'for: me');
end;

procedure TAtlasTrackerVersionsLoadTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  TTrackerTestEnvironment.Uninstall;
  FFolder := '';
  FTarget := Default(TAtlasTrackerTarget);
end;

function TAtlasTrackerVersionsLoadTests.FullSnapshot: TAtlasTrackerVersionSnapshot;
begin
  Result := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-1', 'v2.2.0 "Größe"', 3, 7, 1),
    TTrackerVersions.Version('75-2', 'v2.3.0', 0, 0, 0)]);
  Result.Setting := 'Beheben in';
  Result.Later := TArray<TAtlasTrackerVersion>.Create(TTrackerVersions.Version('75-9', 'v4.0.0', 0, 0, 0),
    TTrackerVersions.Version('75-10', 'v5.0.0', 0, 0, 0));
  Result.CountsError := TAtlasCiFetchError.Timeout;
  Result.Fetched := TestNow;
  Result.Versions[0].ReleaseDate := EncodeDate(2026, 12, 24);
  Result.Versions[0].Ordinal := 5;
  Result.Versions[0].Counts.BlockedAtLeast := True;
  Result.Versions[1].Released := True;
  Result.Versions[1].Archived := True;
  Result.Versions[1].Counts := TAtlasTrackerVersionCounts.Unknown;
end;

function TAtlasTrackerVersionsLoadTests.CacheText: string;
var
  mFiles: TArray<string>;
begin
  Result := '';
  if TDirectory.Exists(FFolder) then
  begin
    mFiles := TDirectory.GetFiles(FFolder, '*-versions.json');
    Assert.AreEqual(1, Integer(Length(mFiles)));
    Result := TFile.ReadAllText(mFiles[0], TEncoding.UTF8);
  end;
end;

procedure TAtlasTrackerVersionsLoadTests.JsonKeepsEveryField;
var
  mBefore, mAfter: TAtlasTrackerVersionSnapshot;
begin
  mBefore := FullSnapshot;
  mBefore.Kind := TAtlasTrackerVersionKind.Milestone;
  Assert.IsTrue(TAtlasTrackerVersionLoad.FromJson(TAtlasTrackerVersionLoad.ToJson(mBefore), mAfter));
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Milestone, mAfter.Kind);
  Assert.AreEqual('Beheben in', mAfter.Setting);
  Assert.AreEqual(2, mAfter.More);
  Assert.AreEqual('v5.0.0', mAfter.Later[1].Name);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mAfter.CountsError);
  Assert.IsTrue(SameDateTime(TestNow, mAfter.Fetched));
  Assert.AreEqual('92-7', mAfter.Field.Id);
  Assert.AreEqual('Fix versions', mAfter.Field.Name);
  Assert.AreEqual('Beheben in', mAfter.Field.LocalName);
  Assert.AreEqual('75-3', mAfter.Field.BundleId);
  Assert.IsTrue(mAfter.Field.Multi);
  Assert.AreEqual('Fix versions', mAfter.Field.Query);
  Assert.AreEqual(2, Integer(Length(mAfter.Versions)));
  Assert.AreEqual('75-1', mAfter.Versions[0].Id);
  Assert.AreEqual('v2.2.0 "Größe"', mAfter.Versions[0].Name);
  Assert.IsTrue(SameDate(EncodeDate(2026, 12, 24), mAfter.Versions[0].ReleaseDate));
  Assert.AreEqual(5, mAfter.Versions[0].Ordinal);
  Assert.AreEqual(mBefore.Versions[0].Page, mAfter.Versions[0].Page);
  Assert.AreEqual(3, mAfter.Versions[0].Counts.Open);
  Assert.AreEqual(7, mAfter.Versions[0].Counts.Done);
  Assert.AreEqual(1, mAfter.Versions[0].Counts.Blocked);
  Assert.IsTrue(mAfter.Versions[0].Counts.BlockedAtLeast);
  Assert.IsFalse(mAfter.Versions[0].Released or mAfter.Versions[0].Archived);
  Assert.IsTrue(mAfter.Versions[1].Released and mAfter.Versions[1].Archived);
  Assert.AreEqual(0, Integer(Trunc(mAfter.Versions[1].ReleaseDate)));
  Assert.IsFalse(mAfter.Versions[1].Counts.Known);
end;

procedure TAtlasTrackerVersionsLoadTests.JsonNamesOnlyVersions;
begin
  // Genau diese Namen: Token, Personen, Issues und Abfragen des Benutzers haben in der Datei keinen Platz.
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget,
    TTrackerVersions.YouTrack([TTrackerVersions.Version('75-1',
    'v2', 1, 2, 0)]));
  Assert.AreEqual('{"format":1,"kind":"version","setting":"","fetched":"","countsError":"",' +
    '"field":{"id":"92-7","name":"Fix versions","localName":"Beheben in","bundle":"75-3","multi":true,' +
    '"query":"Fix versions"},"versions":[{"id":"75-1","name":"v2","date":"","released":false,"archived":false,' +
    '"ordinal":0,"page":"https:\/\/firma.youtrack.cloud\/issues?q=v2","open":1,"done":2,"blocked":0,' +
    '"blockedAtLeast":false}],"later":[]}', CacheText.Replace('"https://firma.youtrack.cloud/',
    '"https:\/\/firma.youtrack.cloud\/'));
end;

procedure TAtlasTrackerVersionsLoadTests.ForeignJsonIsRejected;
const
  cTexts: array[0..5] of string = ('', '[]', '{"format":99,"versions":[]}', '{"versions":[]}', '{"format":1',
    '{"format":1}');
var
  mText: string;
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  for mText in cTexts do
  begin
    Assert.IsFalse(TAtlasTrackerVersionLoad.FromJson(mText, mSnapshot), mText);
    Assert.AreEqual(0, Integer(Length(mSnapshot.Versions)), mText);
  end;
end;

procedure TAtlasTrackerVersionsLoadTests.MissingCountsAreUnknown;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  Assert.IsTrue(TAtlasTrackerVersionLoad.FromJson('{"format":1,"versions":[{"id":"a","name":"v1","open":-7},' +
    '{"name":"ohne Kennung","open":1,"done":1},{"id":"b","name":"v2","open":2,"done":"x","blocked":0}]}', mSnapshot));
  Assert.AreEqual(2, Integer(Length(mSnapshot.Versions)));
  Assert.AreEqual(TAtlasTrackerVersionCounts.cUnknown, mSnapshot.Versions[0].Counts.Open);
  Assert.AreEqual(TAtlasTrackerVersionCounts.cUnknown, mSnapshot.Versions[0].Counts.Blocked);
  Assert.AreEqual(2, mSnapshot.Versions[1].Counts.Open);
  Assert.AreEqual(TAtlasTrackerVersionCounts.cUnknown, mSnapshot.Versions[1].Counts.Done);
  Assert.AreEqual(0, mSnapshot.Versions[1].Counts.Blocked);
end;

procedure TAtlasTrackerVersionsLoadTests.RestoreReadsTheTrackersFile;
var
  mState: TAtlasTrackerVersionState;
  mOther: TAtlasTrackerTarget;
begin
  mState := Default(TAtlasTrackerVersionState);
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, FTarget, '');
  Assert.IsFalse(mState.HasSnapshot);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, FullSnapshot);
  mState.Fail(TAtlasCiFetchError.Network);
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, FTarget, 'beheben in');
  Assert.IsTrue(mState.HasSnapshot);
  Assert.AreEqual('v2.3.0', mState.Snapshot.Versions[1].Name);
  Assert.IsFalse(mState.Stale);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mState.Error);
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://firma.youtrack.cloud', 'NEU', '');
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, mOther, 'Beheben in');
  Assert.IsFalse(mState.HasSnapshot);
  Assert.AreEqual(0, Integer(Length(mState.Snapshot.Versions)));
  mState.Restore(TTrackerTestEnvironment.Files, '', FTarget, 'Beheben in');
  Assert.IsFalse(mState.HasSnapshot);
end;

procedure TAtlasTrackerVersionsLoadTests.ChangedFieldDropsTheFile;
var
  mState: TAtlasTrackerVersionState;
begin
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, FullSnapshot);
  mState := Default(TAtlasTrackerVersionState);
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Geplant für');
  Assert.IsFalse(mState.HasSnapshot);
  Assert.IsFalse(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Geplant für'));
end;

procedure TAtlasTrackerVersionsLoadTests.FailKeepsTheSnapshot;
var
  mState: TAtlasTrackerVersionState;
  mResult: TAtlasTrackerVersionResult;
begin
  mState := Default(TAtlasTrackerVersionState);
  mResult := Default(TAtlasTrackerVersionResult);
  mResult.Succeeded := True;
  mResult.Snapshot := FullSnapshot;
  mState.Take(mResult, TestNow);
  mState.Fail(TAtlasCiFetchError.Unauthorized);
  Assert.IsTrue(mState.HasSnapshot);
  Assert.IsTrue(mState.Stale);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mState.Error);
  Assert.AreEqual(2, Integer(Length(mState.Snapshot.Versions)));
  mState.Take(mResult, TestNow);
  Assert.IsFalse(mState.Stale);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mState.Error);
end;

procedure TAtlasTrackerVersionsLoadTests.TakeSetsTheTime;
var
  mState: TAtlasTrackerVersionState;
  mResult: TAtlasTrackerVersionResult;
begin
  mState := Default(TAtlasTrackerVersionState);
  mResult := Default(TAtlasTrackerVersionResult);
  mResult.Succeeded := True;
  mState.Take(mResult, TestNow);
  Assert.IsTrue(mState.HasSnapshot);
  Assert.IsTrue(SameDateTime(TestNow, mState.Snapshot.Fetched));
end;

procedure TAtlasTrackerVersionsLoadTests.RemoveTakesOneVersion;
var
  mState: TAtlasTrackerVersionState;
  mBefore: TAtlasTrackerVersionSnapshot;
begin
  mState := Default(TAtlasTrackerVersionState);
  mBefore := FullSnapshot;
  mState.Snapshot := mBefore;
  mState.HasSnapshot := True;
  mState.Remove('unbekannt');
  Assert.AreEqual(2, Integer(Length(mState.Snapshot.Versions)));
  mState.Remove('75-1');
  Assert.AreEqual(1, Integer(Length(mState.Snapshot.Versions)));
  Assert.AreEqual('75-2', mState.Snapshot.Versions[0].Id);
  // Ein Auftrag hält den alten Stand fest: Der darf sich nicht mitändern.
  Assert.AreEqual('75-1', mBefore.Versions[0].Id);
end;

procedure TAtlasTrackerVersionsLoadTests.RenewTakesOnlyNewerFiles;
var
  mState: TAtlasTrackerVersionState;
  mFile: TAtlasTrackerVersionSnapshot;
begin
  mState := Default(TAtlasTrackerVersionState);
  mFile := FullSnapshot;
  Assert.IsFalse(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in'), 'ohne Datei');
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, mFile);
  Assert.IsTrue(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in'), 'noch ohne Stand');
  Assert.IsFalse(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in'), 'derselbe Stand');
  mState.Fail(TAtlasCiFetchError.Timeout);
  mFile.Fetched := IncMinute(TestNow, 5);
  mFile.Versions := Copy(mFile.Versions, 0, 1);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, mFile);
  Assert.IsTrue(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in'), 'neuere Datei');
  Assert.AreEqual(1, Integer(Length(mState.Snapshot.Versions)));
  Assert.IsFalse(mState.Stale);
  mFile.Fetched := TestNow;
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, mFile);
  Assert.IsFalse(mState.Renew(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in'), 'ältere Datei');
end;

procedure TAtlasTrackerVersionsLoadTests.OutdateForgetsTheVersion;
var
  mState: TAtlasTrackerVersionState;
begin
  // Ohne Datei entsteht auch keine.
  TAtlasTrackerVersionLoad.Outdate(TTrackerTestEnvironment.Files, FFolder, FTarget, '75-1');
  Assert.AreEqual('', CacheText);
  TAtlasTrackerVersionLoad.Save(TTrackerTestEnvironment.Files, FFolder, FTarget, FullSnapshot);
  TAtlasTrackerVersionLoad.Outdate(TTrackerTestEnvironment.Files, FFolder, FTarget, '75-1');
  mState := Default(TAtlasTrackerVersionState);
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in');
  Assert.AreEqual(1, Integer(Length(mState.Snapshot.Versions)));
  Assert.AreEqual('75-2', mState.Snapshot.Versions[0].Id);
  Assert.IsTrue(TAtlasTrackerVersionLoad.Due(mState, 0, 5 * cMinuteMs, TestNow, 10));
  // Nach dem Verschieben fehlt keine Version, nur die Zahlen sind alt.
  TAtlasTrackerVersionLoad.Outdate(TTrackerTestEnvironment.Files, FFolder, FTarget, '');
  mState.Restore(TTrackerTestEnvironment.Files, FFolder, FTarget, 'Beheben in');
  Assert.AreEqual(1, Integer(Length(mState.Snapshot.Versions)));
end;

procedure TAtlasTrackerVersionsLoadTests.DueAfterTriesAndAge;
const
  cNow: UInt64 = 60 * cMinuteMs;
var
  mState: TAtlasTrackerVersionState;
begin
  mState := Default(TAtlasTrackerVersionState);
  Assert.IsTrue(TAtlasTrackerVersionLoad.Due(mState, 0, cNow, TestNow, 10), 'nie gefragt, kein Stand');
  Assert.IsFalse(TAtlasTrackerVersionLoad.Due(mState, cNow - cMinuteMs, cNow, TestNow, 10), 'Fehlversuch vor 1 min');
  Assert.IsTrue(TAtlasTrackerVersionLoad.Due(mState, cNow - 10 * cMinuteMs, cNow, TestNow, 10),
    'Fehlversuch vor 10 min');
  mState.HasSnapshot := True;
  mState.Snapshot.Fetched := IncMinute(TestNow, -9);
  Assert.IsFalse(TAtlasTrackerVersionLoad.Due(mState, 0, cNow, TestNow, 10), 'frische Datei');
  Assert.IsFalse(TAtlasTrackerVersionLoad.Due(mState, cNow - 30 * cMinuteMs, cNow, TestNow, 10),
    'frischer Stand der anderen Ansicht');
  mState.Snapshot.Fetched := IncMinute(TestNow, -11);
  Assert.IsTrue(TAtlasTrackerVersionLoad.Due(mState, 0, cNow, TestNow, 10), 'alte Datei');
  Assert.IsFalse(TAtlasTrackerVersionLoad.Due(mState, cNow - cMinuteMs, cNow, TestNow, 10),
    'alte Datei, Fehlversuch vor 1 min');
  mState.Snapshot.Fetched := IncMinute(TestNow, 30);
  Assert.IsTrue(TAtlasTrackerVersionLoad.Due(mState, 0, cNow, TestNow, 10), 'Uhr in der Zukunft');
end;

procedure TAtlasTrackerVersionsLoadTests.ExecuteTakesTheAnswer;
var
  mFake: TTrackerVersions;
  mJob: TAtlasTrackerVersionJob;
begin
  mFake := TTrackerVersions.Create;
  mJob := Default(TAtlasTrackerVersionJob);
  mJob.Access := mFake;
  mJob.Request.Setting := 'Beheben in';
  mJob.Request.Call := TTrackerPages.CallOf(nil, TAtlasTrackerTarget.cYouTrack, 'https://firma.youtrack.cloud',
    'ATL');
  mFake.Snapshot := FullSnapshot;
  mJob.Execute;
  Assert.IsTrue(mJob.Outcome.Succeeded);
  Assert.AreEqual(2, Integer(Length(mJob.Outcome.Snapshot.Versions)));
  Assert.AreEqual('Beheben in', mFake.Request.Setting);
  mFake.Error := TAtlasCiFetchError.NotFound;
  mJob.Execute;
  Assert.IsFalse(mJob.Outcome.Succeeded);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mJob.Outcome.Error);
  Assert.AreEqual('', mJob.Outcome.Aborted);
end;

procedure TAtlasTrackerVersionsLoadTests.ExceptionIsANetworkError;
var
  mFake: TTrackerVersions;
  mJob: TAtlasTrackerVersionJob;
begin
  mFake := TTrackerVersions.Create;
  mJob := Default(TAtlasTrackerVersionJob);
  mJob.Access := mFake;
  mJob.Request.Call.Transport := TTrackerPages.Create;
  mFake.OnLoad :=
    procedure
    begin
      raise EArgumentException.Create('Projekt ATL');
    end;
  mJob.Execute;
  Assert.IsFalse(mJob.Outcome.Succeeded);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, mJob.Outcome.Error);
  // Nur die Klasse, nie der Text: Er kann Namen und Adressen nennen.
  Assert.AreEqual('EArgumentException', mJob.Outcome.Aborted);
  Assert.IsNull(mJob.Request.Call.Transport);
end;

procedure TAtlasTrackerVersionsLoadTests.AccessKnowsBothTrackers;
begin
  Assert.IsNotNull(TAtlasTrackerVersionLoad.AccessOf(TAtlasTrackerTarget.cYouTrack));
  Assert.IsNotNull(TAtlasTrackerVersionLoad.AccessOf('GitHub'));
  Assert.IsNull(TAtlasTrackerVersionLoad.AccessOf('jira'));
  Assert.IsNull(TAtlasTrackerVersionLoad.AccessOf(''));
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Milestone,
    TAtlasTrackerVersionLoad.KindOf(TAtlasTrackerTarget.cGitHub));
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Version,
    TAtlasTrackerVersionLoad.KindOf(TAtlasTrackerTarget.cYouTrack));
end;

procedure TAtlasTrackerVersionsLoadTests.PageNamesTheProject;
begin
  Assert.AreEqual('https://firma.youtrack.cloud/issues?q=project%3A%20ATL', TAtlasTrackerVersionLoad.PageOf(FTarget));
  Assert.AreEqual('https://github.com/firma/kasse/milestones', TAtlasTrackerVersionLoad.PageOf(
    TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', 'firma/kasse', '')));
  FTarget.Project := ' ';
  Assert.AreEqual('', TAtlasTrackerVersionLoad.PageOf(FTarget));
  Assert.AreEqual('', TAtlasTrackerVersionLoad.PageOf(TAtlasTrackerTarget.Create('', '', '', '')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionsLoadTests);

end.
