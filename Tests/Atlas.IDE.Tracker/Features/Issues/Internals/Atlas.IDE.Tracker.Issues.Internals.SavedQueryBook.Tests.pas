/// <summary>Tests der Ablage gespeicherter Suchen je Verbindung (#2439).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.SavedQueryBook.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Merken je Verbindung, Fristen und Datei.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasSavedQueryBookTests = class
  private
    /// <summary>Ordner der Ablage.</summary>
    FFolder: string;
    /// <summary>Stand der Testuhr in Millisekunden.</summary>
    FNow: UInt64;
  public
    /// <summary>Leerer Ordner und feste Uhr.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Ordner und Uhr zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Suchen gehören zur Verbindung, nicht zum Projekt.</summary>
    [Test]
    procedure KeepsPerConnection;
    /// <summary>Nach dem Neustart sind die Suchen gleich da; fällig bleibt die Verbindung trotzdem.</summary>
    [Test]
    procedure SurvivesRestart;
    /// <summary>Keep meldet nur echte Änderungen.</summary>
    [Test]
    procedure ReportsChanges;
    /// <summary>Fällig: am Anfang, nach einer Stunde, nach einem Fehler nach zehn Minuten, nach „Aktualisieren“.
    /// </summary>
    [Test]
    procedure DueFollowsTheClock;
    /// <summary>Ohne Anmeldename bleibt bekannt, welche Suchen die eigenen sind, und der nächste Versuch kommt
    /// bald.</summary>
    [Test]
    procedure UnknownOwnerKeepsMine;
    /// <summary>Eine unlesbare Datei zählt wie keine.</summary>
    [Test]
    procedure BrokenFileIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Internals.SavedQueryBook,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.Files,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Eine Minute in Millisekunden.</summary>
  cMinute = 60 * 1000;

/// <summary>Eine eigene Suche AName mit der Kennung AId.</summary>
function Saved(const AId, AName: string): TAtlasSavedQuery;
begin
  Result := TAtlasSavedQuery.Create(AId, AName, 'q ' + AName, 'marie', True);
end;

{ TAtlasSavedQueryBookTests }

procedure TAtlasSavedQueryBookTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSavedQueryBook-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FNow := cMinute;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
end;

procedure TAtlasSavedQueryBookTests.TearDown;
begin
  TAtlasTicks.SetClock(nil);
  TTrackerTestEnvironment.Uninstall;
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

procedure TAtlasSavedQueryBookTests.KeepsPerConnection;
var
  mBook: TAtlasSavedQueryBook;
  mOther: TAtlasTrackerTarget;
begin
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    Assert.AreEqual(0, Integer(Length(mBook.QueriesOf(YouTrackTarget))));
    mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(Saved('1', 'Sprint')), True);
    mOther := YouTrackTarget;
    mOther.Project := 'KASSE';
    Assert.AreEqual(1, Integer(Length(mBook.QueriesOf(mOther))), 'anderes Projekt, gleiche Verbindung');
    mOther.Url := 'https://anders.youtrack.cloud';
    Assert.AreEqual(0, Integer(Length(mBook.QueriesOf(mOther))), 'andere Verbindung');
  finally
    mBook.Free;
  end;
end;

procedure TAtlasSavedQueryBookTests.SurvivesRestart;
var
  mBook: TAtlasSavedQueryBook;
  mQueries: TArray<TAtlasSavedQuery>;
begin
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(Saved('1', 'Sprint „Ä“'),
      TAtlasSavedQuery.Create('2', 'Team', '#Unresolved', '', False)), True);
  finally
    mBook.Free;
  end;
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mQueries := mBook.QueriesOf(YouTrackTarget);
    Assert.AreEqual(2, Integer(Length(mQueries)));
    Assert.AreEqual('1', mQueries[0].Id);
    Assert.AreEqual('Sprint „Ä“', mQueries[0].Name);
    Assert.AreEqual('q Sprint „Ä“', mQueries[0].Query);
    Assert.AreEqual('marie', mQueries[0].Owner);
    Assert.IsTrue(mQueries[0].Mine);
    Assert.IsFalse(mQueries[1].Mine);
    Assert.IsTrue(mBook.Due(YouTrackTarget), 'gemerkt ist nicht aktuell');
  finally
    mBook.Free;
  end;
  mQueries := nil;
end;

procedure TAtlasSavedQueryBookTests.ReportsChanges;
var
  mBook: TAtlasSavedQueryBook;
  mQuery: TAtlasSavedQuery;
begin
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mQuery := Saved('1', 'Sprint');
    Assert.IsTrue(mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(mQuery), True));
    Assert.IsFalse(mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(mQuery), True), 'gleich');
    mQuery.Query := 'anders';
    Assert.IsTrue(mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(mQuery), True), 'Suchtext geändert');
    mQuery.Name := 'Neu';
    Assert.IsTrue(mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(mQuery), True), 'umbenannt');
    Assert.IsTrue(mBook.Keep(YouTrackTarget, nil, True), 'gelöscht');
    Assert.IsFalse(mBook.Keep(YouTrackTarget, nil, True));
  finally
    mBook.Free;
  end;
end;

procedure TAtlasSavedQueryBookTests.DueFollowsTheClock;
var
  mBook: TAtlasSavedQueryBook;
begin
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    Assert.IsTrue(mBook.Due(YouTrackTarget));
    mBook.Keep(YouTrackTarget, nil, True);
    Assert.IsFalse(mBook.Due(YouTrackTarget));
    Inc(FNow, 59 * cMinute);
    Assert.IsFalse(mBook.Due(YouTrackTarget));
    Inc(FNow, cMinute);
    Assert.IsTrue(mBook.Due(YouTrackTarget), 'nach einer Stunde');
    mBook.Failed(YouTrackTarget);
    Assert.IsFalse(mBook.Due(YouTrackTarget), 'nach einem Fehler nicht gleich wieder');
    Inc(FNow, 10 * cMinute);
    Assert.IsTrue(mBook.Due(YouTrackTarget));
    mBook.Keep(YouTrackTarget, nil, True);
    mBook.Expire;
    Assert.IsTrue(mBook.Due(YouTrackTarget), '„Aktualisieren“ lädt neu');
    Assert.IsFalse(mBook.Due(TAtlasTrackerTarget.Create('', '', '', '')), 'ohne Tracker nie');
  finally
    mBook.Free;
  end;
end;

procedure TAtlasSavedQueryBookTests.UnknownOwnerKeepsMine;
var
  mBook: TAtlasSavedQueryBook;
  mQueries: TArray<TAtlasSavedQuery>;
begin
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(Saved('2', 'Sprint')), True);
    mQueries := TArray<TAtlasSavedQuery>.Create(Saved('1', 'Alle'), Saved('2', 'Sprint neu'));
    mQueries[0].Mine := False;
    mQueries[1].Mine := False;
    Assert.IsTrue(mBook.Keep(YouTrackTarget, mQueries, False));
    mQueries := mBook.QueriesOf(YouTrackTarget);
    Assert.AreEqual('Sprint neu', mQueries[0].Name, 'eigene zuerst');
    Assert.IsTrue(mQueries[0].Mine);
    Assert.IsFalse(mQueries[1].Mine);
    Inc(FNow, 9 * cMinute);
    Assert.IsFalse(mBook.Due(YouTrackTarget));
    Inc(FNow, cMinute);
    Assert.IsTrue(mBook.Due(YouTrackTarget), 'nicht erst nach einer Stunde');
  finally
    mBook.Free;
  end;
end;

procedure TAtlasSavedQueryBookTests.BrokenFileIsEmpty;
var
  mBook: TAtlasSavedQueryBook;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, TAtlasSavedQueryBook.cFileName), '{"connections": [', TEncoding.UTF8);
  mBook := TAtlasSavedQueryBook.Create(FFolder, TTrackerTestEnvironment.Files);
  try
    Assert.AreEqual(0, Integer(Length(mBook.QueriesOf(YouTrackTarget))));
    Assert.IsTrue(mBook.Keep(YouTrackTarget, TArray<TAtlasSavedQuery>.Create(Saved('1', 'Sprint')), True));
  finally
    mBook.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSavedQueryBookTests);

end.
