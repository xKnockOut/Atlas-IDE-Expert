/// <summary>Tests des Ladens eigener Kacheln: Fälligkeit, Zwischenspeicher, Fehler, Kommen und Gehen des Trackers.
/// </summary>
unit Atlas.IDE.Welcome.Page.Providers.OwnTileQueries.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.OwnTiles.TestSupport,
  Atlas.IDE.Welcome.Page.Contract.OwnTileQueries;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileQueriesTests = class
  private
    FFolder: string;
    FNow: TDateTime;
    FFake: TFakeIssueQueries;
    FTracker: IAtlasIssueQueries;
    FQueries: IAtlasOwnTileQueries;
    FChanged: string;
    /// <summary>Neue Verwaltung über demselben Ordner, wie nach einem Neustart der IDE.</summary>
    procedure Restart;
    /// <summary>Kachel mit der Abfrage AQuery über AConnection, fünf Zeilen, alle 15 Minuten.</summary>
    function Tile(const AConnection, AQuery: string): TAtlasOwnTile;
    /// <summary>Tracker, den die Verwaltung gerade sieht.</summary>
    function Tracker: IAtlasIssueQueries;
    /// <summary>Kachel cBugs hat einen neuen Stand gemeldet.</summary>
    procedure NoteChange(const AId: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadsOnceAndShowsTheResult;
    [Test]
    procedure AsksAgainOnlyWhenDue;
    [Test]
    procedure ClockSetBackDoesNotStopLoading;
    [Test]
    procedure RefreshIgnoresTheInterval;
    [Test]
    procedure RestartShowsTheStoredStand;
    [Test]
    procedure ErrorKeepsTheOldIssues;
    [Test]
    procedure ChangedQueryDropsTheOldIssuesAndTheRun;
    /// <summary>Gleicher Name, aber die Einstellungen meinen damit jetzt etwas anderes: gleich fragen, die alten
    /// Treffer bleiben bis zur Antwort.</summary>
    [Test]
    procedure ChangedTargetIsDueAtOnce;
    [Test]
    procedure ChangedTargetIsDueAfterARestart;
    /// <summary>Während der Anfrage geändert: Die Antwort gehört noch zum alten Ziel.</summary>
    [Test]
    procedure TargetChangedWhileLoadingIsAskedAgain;
    /// <summary>Ein Fehler beim neuen Ziel führt nicht zum Dauerlauf.</summary>
    [Test]
    procedure FailureAtTheNewTargetWaits;
    /// <summary>Ohne Tracker ist kein Ziel bekannt: Der gespeicherte Stand gilt weiter.</summary>
    [Test]
    procedure WithoutTrackerTheTargetIsUnknown;
    /// <summary>Neues Ziel, aber der Tracker geht vor der Antwort: Der nächste wird gleich gefragt, denn die Treffer
    /// gehören noch zum alten.</summary>
    [Test]
    procedure TrackerLeavesBeforeTheNewTargetAnswers;
    /// <summary>Token nach einem Fehler eingetragen: gleich wieder fragen, danach wieder im Takt.</summary>
    [Test]
    procedure NewTokenRetriesTheFailedTile;
    /// <summary>Ein neues Token macht eine geladene Kachel nicht fällig.</summary>
    [Test]
    procedure NewTokenLeavesALoadedTile;
    [Test]
    procedure RaisingFingerprintChangesNothing;
    [Test]
    procedure ChangedIntervalKeepsTheIssues;
    [Test]
    procedure AnswerForTheFormerProjectIsIgnored;
    [Test]
    procedure WithoutProjectNothingIsAsked;
    [Test]
    procedure TrackerLeavesWhileLoading;
    [Test]
    procedure TrackerComesBack;
    /// <summary>Ein Fehler gehört zum alten Tracker: Mit dem neuen wird gleich gefragt, nicht erst nach der
    /// eingestellten Zeit bei „wird geladen“.</summary>
    [Test]
    procedure FailureEndsWithItsTracker;
    [Test]
    procedure DroppedTileIgnoresItsAnswer;
    [Test]
    procedure AnswerAfterTheEndIsIgnored;
    [Test]
    procedure RaisingTrackerIsAnError;
    [Test]
    procedure OpensTheIssueOfTheShownQuery;
  end;

implementation

uses
  System.DateUtils,
  System.IOUtils,
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Providers.OwnTileQueries;

const
  cBugs = 'atlas.widget.bugs';
  cProject = 'C:\Repo\App.dproj';

{ TAtlasOwnTileQueriesTests }

/// <summary>Sicht der Verwaltung auf ATest; eigene Routine, damit die Methodenreferenzen nur ATest halten.</summary>
function AccessOf(ATest: TAtlasOwnTileQueriesTests): TAtlasOwnTileQueriesAccess;
begin
  Result.Folder := ATest.FFolder;
  Result.Provider :=
    function: IAtlasIssueQueries
    begin
      Result := ATest.Tracker;
    end;
  Result.NowUtc :=
    function: TDateTime
    begin
      Result := ATest.FNow;
    end;
  Result.Changed :=
    procedure(AId: string)
    begin
      ATest.NoteChange(AId);
    end;
end;

procedure TAtlasOwnTileQueriesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-owntiles-' + TGUID.NewGuid.ToString);
  FNow := EncodeDateTime(2026, 12, 22, 12, 0, 0, 0);
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FChanged := '';
  Restart;
end;

procedure TAtlasOwnTileQueriesTests.TearDown;
begin
  FQueries := nil;
  FTracker := nil;
  FFake := nil;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FChanged := '';
end;

procedure TAtlasOwnTileQueriesTests.Restart;
begin
  FQueries := nil;
  FQueries := TAtlasOwnTileQueries.Create(AccessOf(Self));
end;

function TAtlasOwnTileQueriesTests.Tracker: IAtlasIssueQueries;
begin
  Result := FTracker;
end;

procedure TAtlasOwnTileQueriesTests.NoteChange(const AId: string);
begin
  FChanged := FChanged + '|' + AId;
end;

function TAtlasOwnTileQueriesTests.Tile(const AConnection, AQuery: string): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Id := 'bugs';
  Result.Kind := TAtlasOwnTileKind.Query;
  Result.Enabled := True;
  Result.Connection := AConnection;
  Result.Query := AQuery;
  Result.Rows := 5;
  Result.RefreshMinutes := 15;
end;

procedure TAtlasOwnTileQueriesTests.LoadsOnceAndShowsTheResult;
var
  mHits: TAtlasOwnTileHits;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Loading);
  FQueries.LoadIfDue(cBugs);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'ein Lauf zur Zeit');
  Assert.AreEqual('Bugs', FFake.Requests[0].Query.Name);
  Assert.AreEqual('Firma', FFake.Requests[0].Query.Connection);
  Assert.AreEqual(cProject, FFake.Requests[0].Project);
  Assert.AreEqual(5, FFake.Requests[0].MaxItems);
  FFake.Answer(1, TFakeIssueQueries.Loaded(5, 12));
  mHits := FQueries.HitsOf(cBugs);
  Assert.IsTrue(mHits.Phase = TAtlasOwnTilePhase.Ready);
  Assert.AreEqual(12, mHits.Total);
  Assert.AreEqual('K-1', mHits.Items[0].Key);
  Assert.AreEqual(FNow, mHits.LoadedAt, OneSecond);
  Assert.EndsWith('|' + cBugs, FChanged);
end;

procedure TAtlasOwnTileQueriesTests.AsksAgainOnlyWhenDue;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FNow := IncMinute(FNow, 14);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
  FNow := IncMinute(FNow, 1);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  FFake.Answer(2, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.Failed, 'Netz'));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)), 'nach einem Fehler nicht im Dauerlauf');
end;

procedure TAtlasOwnTileQueriesTests.ClockSetBackDoesNotStopLoading;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FNow := IncDay(FNow, -3);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  FFake.Answer(2, TFakeIssueQueries.Loaded(1, 1));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)), 'danach wieder im Takt');
end;

procedure TAtlasOwnTileQueriesTests.RefreshIgnoresTheInterval;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FQueries.LoadNow(cBugs);
  FQueries.LoadNow(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Loading);
  Assert.AreEqual(1, Integer(Length(FQueries.HitsOf(cBugs).Items)), 'die Treffer bleiben beim Neuladen');
end;

procedure TAtlasOwnTileQueriesTests.RestartShowsTheStoredStand;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FNow := IncMinute(FNow, 5);
  Restart;
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), '');
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Ready);
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'der Stand ist noch frisch');
end;

procedure TAtlasOwnTileQueriesTests.ErrorKeepsTheOldIssues;
var
  mHits: TAtlasOwnTileHits;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FQueries.LoadNow(cBugs);
  FFake.Answer(2, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.NotFound, 'fort (HTTP 404)'));
  mHits := FQueries.HitsOf(cBugs);
  Assert.IsTrue(mHits.Phase = TAtlasOwnTilePhase.Failed);
  Assert.AreEqual('fort (HTTP 404)', mHits.ErrorText);
  Assert.AreEqual(2, Integer(Length(mHits.Items)));
  FQueries.LoadNow(cBugs);
  FFake.Answer(3, TFakeIssueQueries.Loaded(1, 1));
  Assert.AreEqual('', FQueries.HitsOf(cBugs).ErrorText);
end;

procedure TAtlasOwnTileQueriesTests.ChangedQueryDropsTheOldIssuesAndTheRun;
var
  mHits: TAtlasOwnTileHits;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FQueries.LoadNow(cBugs);
  FQueries.Define(cBugs, Tile('Firma', 'Andere'), cProject);
  Assert.AreEqual(1, Integer(Length(FFake.Cancelled)));
  Assert.AreEqual(2, FFake.Cancelled[0]);
  mHits := FQueries.HitsOf(cBugs);
  Assert.AreEqual(0, Integer(Length(mHits.Items)));
  FFake.Answer(2, TFakeIssueQueries.Loaded(2, 9));
  Assert.AreEqual(0, Integer(Length(FQueries.HitsOf(cBugs).Items)), 'Antwort der alten Abfrage');
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual('Andere', FFake.Requests[2].Query.Name);
end;

procedure TAtlasOwnTileQueriesTests.ChangedTargetIsDueAtOnce;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'gleiches Ziel, frischer Stand');
  FFake.Target := 'Type: Bug #Unresolved';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total, 'der alte Stand bleibt sichtbar');
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total, 'auch beim Laden');
  FFake.Answer(2, TFakeIssueQueries.Loaded(1, 3));
  Assert.AreEqual(3, FQueries.HitsOf(cBugs).Total);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)), 'danach wieder im Takt');
end;

procedure TAtlasOwnTileQueriesTests.ChangedTargetIsDueAfterARestart;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  Restart;
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'gleiches Ziel');
  Restart;
  FFake.Target := 'Type: Task';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.TargetChangedWhileLoadingIsAskedAgain;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Target := 'Type: Task';
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'ein Lauf zur Zeit');
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.FailureAtTheNewTargetWaits;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FFake.Target := 'Type:';
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(2, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.Failed, 'HTTP 400'));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total);
end;

procedure TAtlasOwnTileQueriesTests.WithoutTrackerTheTargetIsUnknown;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FTracker := nil;
  FFake := nil;
  Restart;
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total);
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FFake.Target := 'Type: Bug';
  FQueries.ProviderChanged;
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(0, Integer(Length(FFake.Requests)), 'der Tracker kommt später, das Ziel ist dasselbe');
end;

procedure TAtlasOwnTileQueriesTests.TrackerLeavesBeforeTheNewTargetAnswers;
begin
  FFake.Target := 'Type: Bug';
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FFake.Target := 'Type: Task';
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
  FTracker := nil;
  FFake := nil;
  FQueries.ProviderChanged;
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FFake.Target := 'Type: Task';
  FQueries.ProviderChanged;
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.NewTokenRetriesTheFailedTile;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.Unauthorized, 'kein Token'));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'ohne neues Token im Takt');
  FFake.Access := 1;
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)), 'neues Token');
  FFake.Answer(2, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.Unauthorized, 'abgelehnt'));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)), 'dasselbe Token nicht im Dauerlauf');
end;

procedure TAtlasOwnTileQueriesTests.NewTokenLeavesALoadedTile;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FFake.Access := 1;
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.RaisingFingerprintChangesNothing;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadIfDue(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  FFake.RaiseOnLoad := True;
  FQueries.LoadIfDue(cBugs);
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Ready);
  Assert.AreEqual(9, FQueries.HitsOf(cBugs).Total);
end;

procedure TAtlasOwnTileQueriesTests.ChangedIntervalKeepsTheIssues;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile('Firma', 'Bugs');
  FQueries.Define(cBugs, mTile, cProject);
  FQueries.LoadNow(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  mTile.RefreshMinutes := 5;
  mTile.Title := 'Neu';
  FQueries.Define(cBugs, mTile, cProject);
  Assert.AreEqual(2, Integer(Length(FQueries.HitsOf(cBugs).Items)));
  FNow := IncMinute(FNow, 6);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(2, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.AnswerForTheFormerProjectIsIgnored;
begin
  FQueries.Define(cBugs, Tile('', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FQueries.Define(cBugs, Tile('', 'Bugs'), 'C:\Repo\Lib.dproj');
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  Assert.AreEqual(0, Integer(Length(FQueries.HitsOf(cBugs).Items)));
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual('C:\Repo\Lib.dproj', FFake.Requests[1].Project);
end;

procedure TAtlasOwnTileQueriesTests.WithoutProjectNothingIsAsked;
begin
  FQueries.Define(cBugs, Tile('', 'Bugs'), '');
  FQueries.LoadNow(cBugs);
  Assert.AreEqual(0, Integer(Length(FFake.Requests)));
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.NoProject);
  FQueries.Define(cBugs, Tile('', 'Bugs'), cProject);
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Loading);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.TrackerLeavesWhileLoading;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FTracker := nil;
  FQueries.ProviderChanged;
  FFake := nil;
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.NoTracker);
  Assert.EndsWith('|' + cBugs, FChanged);
  FQueries.LoadNow(cBugs);
  FQueries.OpenIssue(cBugs, 'K-1');
  FQueries.Define(cBugs, Tile('Firma', 'Andere'), cProject);
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.NoTracker);
end;

procedure TAtlasOwnTileQueriesTests.TrackerComesBack;
var
  mFirst: IAtlasIssueQueries;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  mFirst := FTracker;
  FTracker := nil;
  FQueries.ProviderChanged;
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FQueries.ProviderChanged;
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Loading);
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'der abgebrochene Lauf zählt nicht als Versuch');
  FChanged := '';
  FQueries.ProviderChanged;
  Assert.AreEqual('', FChanged, 'nichts geändert, nichts melden');
  mFirst := nil;
end;

procedure TAtlasOwnTileQueriesTests.FailureEndsWithItsTracker;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FFake.Answer(1, TFakeIssueQueries.Failure(TAtlasIssueQueryOutcome.Failed, 'HTTP 503'));
  FTracker := nil;
  FQueries.ProviderChanged;
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.NoTracker);
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FQueries.LoadIfDue(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)), 'gleich gefragt');
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Loading);
end;

procedure TAtlasOwnTileQueriesTests.DroppedTileIgnoresItsAnswer;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FChanged := '';
  FQueries.Drop(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Cancelled)));
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  Assert.AreEqual('', FChanged);
  Assert.AreEqual(0, Integer(Length(FQueries.HitsOf(cBugs).Items)));
end;

procedure TAtlasOwnTileQueriesTests.AnswerAfterTheEndIsIgnored;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  FChanged := '';
  FQueries := nil;
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 9));
  Assert.AreEqual('', FChanged);
end;

procedure TAtlasOwnTileQueriesTests.RaisingTrackerIsAnError;
begin
  FFake.RaiseOnLoad := True;
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.LoadNow(cBugs);
  Assert.IsTrue(FQueries.HitsOf(cBugs).Phase = TAtlasOwnTilePhase.Failed);
  Assert.AreEqual('Tracker kaputt', FQueries.HitsOf(cBugs).ErrorText);
  FFake.RaiseOnLoad := False;
  FQueries.LoadNow(cBugs);
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
end;

procedure TAtlasOwnTileQueriesTests.OpensTheIssueOfTheShownQuery;
begin
  FQueries.Define(cBugs, Tile('Firma', 'Bugs'), cProject);
  FQueries.OpenIssue(cBugs, 'K-3');
  FQueries.OpenIssue('atlas.widget.weg', 'K-4');
  Assert.AreEqual('Bugs:K-3', FFake.Opened);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileQueriesTests);

end.
