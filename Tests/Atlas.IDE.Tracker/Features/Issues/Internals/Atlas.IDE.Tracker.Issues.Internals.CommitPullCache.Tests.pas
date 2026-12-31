unit Atlas.IDE.Tracker.Issues.Internals.CommitPullCache.Tests;

// Zwischenspeicher der Pull Requests je Commit (#2588): fertige Commits fragt Atlas nie wieder, offene Pull Requests
// und solche mit unbekannten verknüpften Issues höchstens täglich, Commits ohne einen je nach Alter täglich,
// wöchentlich oder monatlich; nach Fehlern ruht der Commit bzw. das Repository.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CommitPullCache;

type
  /// <summary>Tests des Zwischenspeichers mit Dateien in einem eigenen Ordner.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommitPullCacheTests = class
  private
    FFolder: string;
    FCache: TAtlasCommitPullCache;
    /// <summary>Ein Pull Request mit AState zum Commit cSha, abgefragt zu cNow; ADate: Zeit des Commits.</summary>
    procedure PutOne(AState: TAtlasTrackerPullState; ADate: TDateTime);
    /// <summary>Zwischenspeicher neu anlegen, wie nach einem Neustart der IDE.</summary>
    procedure Restart;
  public
    /// <summary>Dateizugriff anmelden, leerer Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Abmelden und Ordner löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Unbekannter Commit: nichts da, Abfrage fällig.</summary>
    [Test]
    procedure UnknownCommitIsDue;
    /// <summary>Gemergter Pull Request: nie wieder, auch nach einem Neustart.</summary>
    [Test]
    procedure MergedPullIsAskedOnce;
    /// <summary>Offener Pull Request: am nächsten Tag wieder.</summary>
    [Test]
    procedure OpenPullIsAskedDaily;
    /// <summary>Pull Request ohne bekannten Zustand: am nächsten Tag wieder, er kann noch offen sein.</summary>
    [Test]
    procedure UnknownStateIsAskedDaily;
    /// <summary>Gemergt, aber die verknüpften Issues waren nicht zu erfahren: am nächsten Tag wieder.</summary>
    [Test]
    procedure UnknownLinksAreAskedDaily;
    /// <summary>Kein Pull Request: Je älter der Commit, desto länger gilt das, aber nie für immer.</summary>
    [Test]
    [TestCase('Jung', '6,1')]
    [TestCase('Über eine Woche', '8,7')]
    [TestCase('Über einen Monat', '31,30')]
    [TestCase('Uralt', '2000,30')]
    procedure WithoutPullIsAskedAgain(AAge, AWait: Integer);
    /// <summary>Commit unbekannter Zeit ohne Pull Request zählt als jung.</summary>
    [Test]
    procedure WithoutPullUnknownDateIsYoung;
    /// <summary>422: nur dieser Commit ruht.</summary>
    [Test]
    procedure UnknownToGitHubPausesCommit;
    /// <summary>Anderer Fehler: das ganze Repository ruht, ein anderes nicht.</summary>
    [Test]
    procedure FailurePausesRepository;
    /// <summary>Alle Felder überstehen die Platte.</summary>
    [Test]
    procedure FileKeepsAllFields;
    /// <summary>Kaputte Datei gilt als unbekannt.</summary>
    [Test]
    procedure BrokenFileIsUnknown;
    /// <summary>Ein Hash mit Pfadzeichen erreicht nie die Platte.</summary>
    [Test]
    procedure OddCommitStaysOffDisk;
    /// <summary>Prune löscht nur alte Dateien.</summary>
    [Test]
    procedure PruneDeletesOldFiles;
    /// <summary>Ohne Ordner nur im Speicher.</summary>
    [Test]
    procedure WorksWithoutFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cSha = '8d10d40464e2ad3f1e0e3d6a5f5c1e8a7b9c0d11';
  cOther = '66dfddce00112233445566778899aabbccddeeff';
  cNow = 46323.5;
  cMinute = 1 / (24 * 60);

function Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

function Pull(ANumber: Integer; AState: TAtlasTrackerPullState): TAtlasCommitPull;
begin
  Result := Default(TAtlasCommitPull);
  Result.Number := ANumber;
  Result.Title := 'Belege erneut drucken "ä"';
  Result.Body := 'Zeile 1'#10'Closes #412';
  Result.Linked := TArray<string>.Create('beispiel/atlas#413', 'beispiel/issues#7');
  Result.State := AState;
end;

{ TAtlasCommitPullCacheTests }

procedure TAtlasCommitPullCacheTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCommitPulls-' + TGUID.NewGuid.ToString);
  FCache := TAtlasCommitPullCache.Create(FFolder, TTrackerTestEnvironment.Files);
end;

procedure TAtlasCommitPullCacheTests.TearDown;
begin
  FreeAndNil(FCache);
  TTrackerTestEnvironment.Uninstall;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TAtlasCommitPullCacheTests.PutOne(AState: TAtlasTrackerPullState; ADate: TDateTime);
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  SetLength(mPulls, 1);
  mPulls[0] := Pull(418, AState);
  FCache.Put(Target, cSha, ADate, cNow, mPulls);
end;

procedure TAtlasCommitPullCacheTests.Restart;
begin
  FreeAndNil(FCache);
  FCache := TAtlasCommitPullCache.Create(FFolder, TTrackerTestEnvironment.Files);
end;

procedure TAtlasCommitPullCacheTests.UnknownCommitIsDue;
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  Assert.IsFalse(FCache.Get(Target, cSha, mPulls));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow));
end;

procedure TAtlasCommitPullCacheTests.MergedPullIsAskedOnce;
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  PutOne(TAtlasTrackerPullState.Merged, cNow - 1);
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 100));
  Restart;
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 100), 'nach dem Neustart');
  Assert.IsTrue(FCache.Get(Target, cSha, mPulls));
  Assert.AreEqual(1, Integer(Length(mPulls)));
end;

procedure TAtlasCommitPullCacheTests.OpenPullIsAskedDaily;
begin
  PutOne(TAtlasTrackerPullState.Open, cNow - 30);
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 0.9));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 1.1));
  Restart;
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 0.9), 'nach dem Neustart');
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 1.1), 'nach dem Neustart');
end;

procedure TAtlasCommitPullCacheTests.UnknownStateIsAskedDaily;
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  PutOne(TAtlasTrackerPullState.Unknown, cNow - 30);
  Restart;
  Assert.IsTrue(FCache.Get(Target, cSha, mPulls));
  Assert.AreEqual<TAtlasTrackerPullState>(TAtlasTrackerPullState.Unknown, mPulls[0].State);
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 0.9));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 1.1));
end;

procedure TAtlasCommitPullCacheTests.UnknownLinksAreAskedDaily;
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  mPulls := TArray<TAtlasCommitPull>.Create(Pull(418, TAtlasTrackerPullState.Merged));
  mPulls[0].LinkedUnknown := True;
  FCache.Put(Target, cSha, cNow - 30, cNow, mPulls);
  Restart;
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 0.9));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 1.1));
end;

procedure TAtlasCommitPullCacheTests.WithoutPullIsAskedAgain(AAge, AWait: Integer);
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  FCache.Put(Target, cSha, cNow - AAge, cNow, nil);
  Assert.IsTrue(FCache.Get(Target, cSha, mPulls), 'keine ist auch eine Antwort');
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + AWait - 0.1));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + AWait + 0.1));
  Restart;
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + AWait - 0.1), 'nach dem Neustart');
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + AWait + 0.1), 'nach dem Neustart');
end;

procedure TAtlasCommitPullCacheTests.WithoutPullUnknownDateIsYoung;
begin
  FCache.Put(Target, cSha, 0, cNow, nil);
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 0.9));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 1.1));
end;

procedure TAtlasCommitPullCacheTests.UnknownToGitHubPausesCommit;
begin
  FCache.Failed(Target, cSha, TAtlasCiFetchError.Invalid, cNow);
  Assert.IsFalse(FCache.Due(Target, cSha, cNow + 9 * cMinute));
  Assert.IsTrue(FCache.Due(Target, cOther, cNow + cMinute), 'anderer Commit');
  Assert.IsTrue(FCache.Due(Target, cSha, cNow + 11 * cMinute));
end;

procedure TAtlasCommitPullCacheTests.FailurePausesRepository;
begin
  FCache.Failed(Target, cSha, TAtlasCiFetchError.Unauthorized, cNow);
  Assert.IsFalse(FCache.Due(Target, cOther, cNow + 9 * cMinute));
  Assert.IsTrue(FCache.Due(Target, cOther, cNow + 11 * cMinute));
  Assert.IsTrue(FCache.Due(TAtlasTrackerTarget.Create('github', '', 'beispiel/andere', ''), cSha, cNow + cMinute));
end;

procedure TAtlasCommitPullCacheTests.FileKeepsAllFields;
var
  mPulls: TArray<TAtlasCommitPull>;
  mPull: TAtlasCommitPull;
begin
  PutOne(TAtlasTrackerPullState.Closed, cNow - 1);
  Restart;
  Assert.IsTrue(FCache.Get(Target, UpperCase(cSha), mPulls), 'Groß- und Kleinschreibung zählt nicht');
  mPull := Pull(418, TAtlasTrackerPullState.Closed);
  Assert.AreEqual(1, Integer(Length(mPulls)));
  Assert.AreEqual(mPull.Number, mPulls[0].Number);
  Assert.AreEqual(mPull.Title, mPulls[0].Title);
  Assert.AreEqual(mPull.Body, mPulls[0].Body);
  Assert.AreEqual(string.Join(' ', mPull.Linked), string.Join(' ', mPulls[0].Linked));
  Assert.AreEqual<TAtlasTrackerPullState>(mPull.State, mPulls[0].State);
end;

procedure TAtlasCommitPullCacheTests.BrokenFileIsUnknown;
var
  mFile: string;
  mPulls: TArray<TAtlasCommitPull>;
begin
  PutOne(TAtlasTrackerPullState.Merged, cNow - 1);
  for mFile in TDirectory.GetFiles(FFolder, '*.json', TSearchOption.soAllDirectories) do
  begin
    TFile.WriteAllText(mFile, '{"version":1,"asked":');
  end;
  Restart;
  Assert.IsFalse(FCache.Get(Target, cSha, mPulls));
  Assert.IsTrue(FCache.Due(Target, cSha, cNow));
end;

procedure TAtlasCommitPullCacheTests.OddCommitStaysOffDisk;
begin
  FCache.Put(Target, '..' + PathDelim + '..' + PathDelim + 'boese', cNow - 1, cNow, nil);
  Assert.IsFalse(TDirectory.Exists(FFolder));
end;

procedure TAtlasCommitPullCacheTests.PruneDeletesOldFiles;
var
  mFiles: TArray<string>;
begin
  PutOne(TAtlasTrackerPullState.Merged, cNow - 1);
  FCache.Put(Target, cOther, cNow - 8, cNow, nil);
  mFiles := TDirectory.GetFiles(FFolder, cSha + '.json', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  TFile.SetLastWriteTime(mFiles[0], Now - 200);
  TAtlasCommitPullCache.Prune(TTrackerTestEnvironment.Files, FFolder, Now);
  Assert.IsFalse(TFile.Exists(mFiles[0]));
  mFiles := TDirectory.GetFiles(FFolder, '*.json', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  // Das Aufräumen der Issue-Vorschau fasst diese Dateien nicht an.
  Assert.AreEqual('commits', ExtractFileName(ExtractFileDir(mFiles[0])));
  Assert.AreEqual(TAtlasTrackerIssueCache.TrackerId(Target),
    ExtractFileName(ExtractFileDir(ExtractFileDir(mFiles[0]))));
end;

procedure TAtlasCommitPullCacheTests.WorksWithoutFolder;
var
  mPulls: TArray<TAtlasCommitPull>;
begin
  FreeAndNil(FCache);
  FCache := TAtlasCommitPullCache.Create('', TTrackerTestEnvironment.Files);
  PutOne(TAtlasTrackerPullState.Merged, cNow - 1);
  Assert.IsTrue(FCache.Get(Target, cSha, mPulls));
  TAtlasCommitPullCache.Prune(TTrackerTestEnvironment.Files, '', Now);
end;

end.
