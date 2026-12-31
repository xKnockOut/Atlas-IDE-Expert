/// <summary>Tests des Zwischenspeichers der offenen Issues für die Nennungen im Code (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionStore.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore;

type
  /// <summary>Schreiben, Lesen, Alter und defekte Dateien.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionStoreTests = class
  private
    /// <summary>Ordner der Dateien.</summary>
    FFolder: string;
    /// <summary>Geprüfter Speicher.</summary>
    FStore: TAtlasMentionStore;
    /// <summary>Tracker der Tests.</summary>
    function Target(const AProject: string): TAtlasTrackerTarget;
    /// <summary>Ein Stand mit zwei Issues vom Zeitpunkt AFetched.</summary>
    function Sample(AFetched: TDateTime): TAtlasOpenIssues;
  public
    /// <summary>Legt Ordner und Speicher an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Speicher und Ordner frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gespeichertes kommt unverändert zurück, je Tracker getrennt.</summary>
    [Test]
    procedure RoundTripPerTracker;
    /// <summary>Defekte Datei und fremde Version gelten als leer.</summary>
    [Test]
    procedure BrokenFileIsEmpty;
    /// <summary>Neu holen: ohne Stand, nach einer Stunde, wenn Kommentare fehlen oder die Uhr zurückging.</summary>
    [Test]
    procedure DueAfterAnHour;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TAtlasMentionStoreTests }

procedure TAtlasMentionStoreTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMentionStore-' + TGUID.NewGuid.ToString);
  FStore := TAtlasMentionStore.Create(FFolder, TTrackerTestEnvironment.Files);
end;

procedure TAtlasMentionStoreTests.TearDown;
begin
  FreeAndNil(FStore);
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasMentionStoreTests.Target(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', AProject, '');
end;

function TAtlasMentionStoreTests.Sample(AFetched: TDateTime): TAtlasOpenIssues;
begin
  Result := TAtlasOpenIssues.Empty;
  Result.Fetched := AFetched;
  Result.Comments := True;
  Result.Issues := [TAtlasIssueText.Create('#7', 'Größe "x"', 'Shop.Kasse'#10'TKasse.Buchen'),
    TAtlasIssueText.Create('#9', '', '')];
end;

procedure TAtlasMentionStoreTests.RoundTripPerTracker;
var
  mRead: TAtlasOpenIssues;
  mFetched: TDateTime;
begin
  mFetched := EncodeDateTime(2026, 12, 22, 7, 30, 0, 0);
  Assert.AreEqual(0, Integer(Length(FStore.Load(Target('a/b')).Issues)));
  FStore.Save(Target('a/b'), Sample(mFetched));
  mRead := FStore.Load(Target('a/b'));
  Assert.IsTrue(SameDateTime(mFetched, mRead.Fetched));
  Assert.IsTrue(mRead.Comments);
  Assert.AreEqual(2, Integer(Length(mRead.Issues)));
  Assert.AreEqual('#7 Größe "x"', mRead.Issues[0].Key + ' ' + mRead.Issues[0].Title);
  Assert.AreEqual('Shop.Kasse'#10'TKasse.Buchen', mRead.Issues[0].Body);
  Assert.AreEqual(0, Integer(Length(FStore.Load(Target('a/c')).Issues)));
end;

procedure TAtlasMentionStoreTests.BrokenFileIsEmpty;
var
  mFile: string;
begin
  TDirectory.CreateDirectory(FFolder);
  mFile := TPath.Combine(FFolder, TAtlasTrackerIssueCache.TrackerId(Target('a/b')) + '.json');
  TFile.WriteAllText(mFile, '{"version":1,"issues":[');
  Assert.AreEqual(0, Integer(Length(FStore.Load(Target('a/b')).Issues)));
  TFile.WriteAllText(mFile, '{"version":99,"fetched":"2026-12-22T07:30:00.000Z","issues":[{"key":"#1"}]}');
  Assert.AreEqual(0, Integer(Length(FStore.Load(Target('a/b')).Issues)));
end;

procedure TAtlasMentionStoreTests.DueAfterAnHour;
var
  mNow: TDateTime;
  mPlain: TAtlasOpenIssues;
begin
  mNow := EncodeDateTime(2026, 12, 22, 7, 30, 0, 0);
  Assert.IsTrue(TAtlasOpenIssues.Empty.Due(mNow, False));
  Assert.IsFalse(Sample(IncMinute(mNow, -59)).Due(mNow, True));
  Assert.IsTrue(Sample(IncMinute(mNow, -61)).Due(mNow, True));
  Assert.IsTrue(Sample(IncMinute(mNow, 5)).Due(mNow, True));
  mPlain := Sample(mNow);
  mPlain.Comments := False;
  Assert.IsTrue(mPlain.Due(mNow, True));
  Assert.IsFalse(mPlain.Due(mNow, False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionStoreTests);

end.
