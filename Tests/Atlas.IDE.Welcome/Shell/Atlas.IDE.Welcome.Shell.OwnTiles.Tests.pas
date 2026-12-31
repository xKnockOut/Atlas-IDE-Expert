/// <summary>Tests der Verwaltung eigener Kacheln: Abgleich mit den Einstellungen, Takt, Klicks, Ende.</summary>
unit Atlas.IDE.Welcome.Shell.OwnTiles.Tests;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.OwnTiles.TestSupport,
  Atlas.IDE.Welcome.Shell.OwnTiles,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Values;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdeOwnTilesTests = class
  private
    FFolder: string;
    FNow: TDateTime;
    FSettings: TAtlasPluginSettings;
    FTeam: string;
    FProject: string;
    FNumbers: TAtlasOwnTileNumbers;
    FNumberCalls: Integer;
    FVersion: Integer;
    FFake: TFakeIssueQueries;
    FTracker: IAtlasIssueQueries;
    FCommands: string;
    FLog: string;
    FTicking: Boolean;
    FVisible: Boolean;
    FLater: TQueue<TProc>;
    FProvided: TDictionary<string, IAtlasWelcomeTile>;
    FTiles: TAtlasIdeOwnTiles;
    /// <summary>Zugänge der Verwaltung auf diesen Test.</summary>
    function Access: TAtlasOwnTilesAccess;
    /// <summary>AText an das Protokoll des Tests hängen.</summary>
    procedure Note(const AText: string);
    /// <summary>Alles Aufgeschobene ausführen.</summary>
    procedure RunLater;
    /// <summary>Protokoll holen und leeren.</summary>
    function TakeLog: string;
    /// <summary>Angemeldete Kacheln „Kennung=Titel“, ausgeblendete in Klammern, sortiert.</summary>
    function Provided: string;
    /// <summary>Quelle der Ansichten der Kachel AId.</summary>
    function Source(const AId: string): IAtlasOwnTileSource;
    /// <summary>Eine Ansicht der Kachel AId an die Seite hängen.</summary>
    function PlaceView(const AId: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ProvidesPersonalAndTeamTiles;
    [Test]
    procedure SwitchedOffMeansNoTilesAndNoTimer;
    [Test]
    procedure SecondSyncChangesNothing;
    [Test]
    procedure RenamedTileKeepsItsObject;
    [Test]
    procedure ChangedContentIsReportedOnce;
    [Test]
    procedure SyncDuringSyncIsSafe;
    [Test]
    procedure DeletedTileForgetsItsPlace;
    [Test]
    procedure UnreadableSettingsForgetNothing;
    [Test]
    procedure ProjectSwitchBringsItsTeamTiles;
    [Test]
    procedure LoadsOnlyWhileVisible;
    [Test]
    procedure TimerRunsOnlyWithViews;
    [Test]
    procedure AgeIsReportedAsTimePasses;
    /// <summary>Ein startendes Modul stellt seine Dienste bereit, bevor es als aktiv gilt: Beim Melden ist der Tracker
    /// noch nicht zu haben, erst danach. Vorhandene Treffer erscheinen trotzdem gleich wieder.</summary>
    [Test]
    procedure TrackerCountsOnceItIsActive;
    [Test]
    procedure NumbersFollowProjectAndProblems;
    [Test]
    procedure ButtonsKnowTheirTargets;
    [Test]
    procedure OnlyWebAddressesAreOpened;
    /// <summary>„issue:312“ in Notizen (#1123): Adresse aus dem Zugang, nach dem Ende keine.</summary>
    [Test]
    procedure IssueLinksAskTheTracker;
    [Test]
    procedure EditReplacesThePersonalTile;
    [Test]
    procedure TeamTileIsOnlyShownByTheDialog;
    [Test]
    procedure ActionsDependOnTheKind;
    [Test]
    procedure TickingATaskIsSaved;
    [Test]
    procedure NothingHappensAfterStop;
  end;

implementation

uses
  System.DateUtils,
  System.IOUtils,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Shell.LayoutSettings,
  Atlas.IDE.Welcome.Page.Internals.Layout;

const
  cItems = '[{"id":"bugs","title":"Fehler","type":"query","connection":"Firma","query":"Bugs"},' +
    '{"id":"zahlen","title":"Zahlen","type":"numbers"},' +
    '{"id":"links","title":"Links","type":"links","links":[{"caption":"Wiki","url":"https://wiki.example.com"},' +
    '{"command":"Atlas.Bauen"},{"caption":"Alt","command":"Atlas.Weg"}]}]';
  cTeam = '[{"id":"bugs","title":"Release","type":"note","text":"- [ ] Tag"}]';
  cBugs = 'atlas.widget.bugs';
  cNumbers = 'atlas.widget.zahlen';
  cLinks = 'atlas.widget.links';
  cTeamBugs = 'atlas.widget.team.bugs';
  cProject = 'C:\Repo\App.dproj';

type
  /// <summary>Anmeldung, die ihre Kachel beim Widerruf aus der Liste des Tests nimmt.</summary>
  TRegistration = class(TInterfacedObject, IAtlasRegistration)
  private
    FTest: TAtlasIdeOwnTilesTests;
    FTile: IAtlasWelcomeTile;
  public
    /// <inheritdoc/>
    procedure Revoke;
    /// <inheritdoc/>
    function IsRevoked: Boolean;
  end;

{ TRegistration }

procedure TRegistration.Revoke;
begin
  if FTile <> nil then
  begin
    FTest.Note('-' + FTile.Info.Id);
    FTest.FProvided.Remove(FTile.Info.Id);
    FTile := nil;
  end;
end;

function TRegistration.IsRevoked: Boolean;
begin
  Result := FTile = nil;
end;

/// <summary>Zugänge zum Lesen aus ATest; eigene Routine, damit die Methodenreferenzen nur ATest halten.</summary>
procedure FillReading(ATest: TAtlasIdeOwnTilesTests; var AAccess: TAtlasOwnTilesAccess);
begin
  AAccess.Folder := ATest.FFolder;
  AAccess.Settings :=
    function: TAtlasPluginSettings
    begin
      Result := ATest.FSettings;
    end;
  AAccess.Team :=
    function: string
    begin
      Result := ATest.FTeam;
    end;
  AAccess.Project :=
    function: string
    begin
      Result := ATest.FProject;
    end;
  AAccess.Tracker :=
    function: IAtlasIssueQueries
    begin
      Result := ATest.FTracker;
    end;
  AAccess.IssueUrl :=
    function(const AKey: string): string
    begin
      Result := 'https://tracker.example.com/' + AKey;
    end;
  AAccess.NowUtc :=
    function: TDateTime
    begin
      Result := ATest.FNow;
    end;
  AAccess.Numbers :=
    function(AProject: string): TAtlasOwnTileNumbers
    begin
      Inc(ATest.FNumberCalls);
      Result := ATest.FNumbers;
    end;
  AAccess.NumbersVersion :=
    function: Integer
    begin
      Result := ATest.FVersion;
    end;
  AAccess.CommandCaption :=
    function(AId: string): string
    begin
      Result := '';
      if ATest.FCommands.Contains(AId + ';') then
      begin
        Result := 'Befehl ' + AId;
      end;
    end;
end;

/// <summary>Zugänge zum Handeln, die ATest mitschreibt.</summary>
procedure FillActing(ATest: TAtlasIdeOwnTilesTests; var AAccess: TAtlasOwnTilesAccess);
begin
  AAccess.Change :=
    procedure(AChange: TAtlasOwnTilesChange)
    begin
      ATest.FSettings := AChange(ATest.FSettings);
      ATest.Note('gespeichert');
    end;
  AAccess.TileChanged :=
    procedure(AId: string)
    begin
      ATest.Note('Inhalt ' + AId);
    end;
  AAccess.InfoChanged :=
    procedure(AId: string)
    begin
      ATest.Note('Kopf ' + AId);
      // Wie auf der Seite: Der geänderte Kopf füllt sie neu, und die Verwaltung gleicht wieder ab.
      ATest.FTiles.Sync;
    end;
  AAccess.Later :=
    procedure(AAction: TProc)
    begin
      ATest.FLater.Enqueue(AAction);
    end;
  AAccess.Ticking :=
    procedure(AOn: Boolean)
    begin
      ATest.FTicking := AOn;
    end;
  AAccess.RunCommand :=
    procedure(AId: string)
    begin
      ATest.Note('Befehl ' + AId);
    end;
  AAccess.OpenWeb :=
    procedure(AUrl: string)
    begin
      ATest.Note('Web ' + AUrl);
    end;
end;

{ TAtlasIdeOwnTilesTests }

function TAtlasIdeOwnTilesTests.Access: TAtlasOwnTilesAccess;
var
  mTest: TAtlasIdeOwnTilesTests;
begin
  Result := Default(TAtlasOwnTilesAccess);
  FillReading(Self, Result);
  FillActing(Self, Result);
  mTest := Self;
  Result.Provide :=
    function(const ATile: IAtlasWelcomeTile): IAtlasRegistration
    var
      mRegistration: TRegistration;
    begin
      mRegistration := TRegistration.Create;
      mRegistration.FTest := mTest;
      mRegistration.FTile := ATile;
      Result := mRegistration;
      mTest.FProvided.Add(ATile.Info.Id, ATile);
      mTest.Note('+' + ATile.Info.Id);
      // Wie auf der Seite: Eine neue Kachel füllt sie neu.
      if mTest.FTiles <> nil then
      begin
        mTest.FTiles.Sync;
      end;
    end;
end;

procedure TAtlasIdeOwnTilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-owntiles-' + TGUID.NewGuid.ToString);
  FNow := EncodeDateTime(2026, 12, 22, 12, 0, 0, 0);
  FSettings := TAtlasPluginSettings.Defaults;
  PutSetting(FSettings, 'WelcomePageWidgets', True);
  PutSetting(FSettings, 'WelcomePageWidgetsItems', cItems);
  FTeam := cTeam;
  FProject := cProject;
  FNumbers := Default(TAtlasOwnTileNumbers);
  FNumberCalls := 0;
  FVersion := 1;
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FCommands := 'Atlas.Bauen;';
  FLog := '';
  FTicking := False;
  FVisible := True;
  FLater := TQueue<TProc>.Create;
  FProvided := TDictionary<string, IAtlasWelcomeTile>.Create;
  FTiles := TAtlasIdeOwnTiles.Create(Access);
  FTiles.Sync;
end;

procedure TAtlasIdeOwnTilesTests.TearDown;
begin
  FreeAndNil(FTiles);
  FreeAndNil(FProvided);
  FreeAndNil(FLater);
  FTracker := nil;
  FFake := nil;
  FSettings := Default(TAtlasPluginSettings);
  FNumbers := Default(TAtlasOwnTileNumbers);
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FLog := '';
  FTeam := '';
  FProject := '';
  FCommands := '';
end;

procedure TAtlasIdeOwnTilesTests.Note(const AText: string);
begin
  TOwnTileTestLog.Add(FLog, AText);
end;

procedure TAtlasIdeOwnTilesTests.RunLater;
var
  mAction: TProc;
begin
  while FLater.Count > 0 do
  begin
    mAction := FLater.Dequeue();
    mAction();
  end;
end;

function TAtlasIdeOwnTilesTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

function TAtlasIdeOwnTilesTests.Provided: string;
var
  mIds: TArray<string>;
  mId: string;
begin
  Result := '';
  mIds := FProvided.Keys.ToArray;
  TArray.Sort<string>(mIds);
  for mId in mIds do
  begin
    if FProvided[mId].Enabled then
    begin
      Result := Result + mId.Substring(13) + '=' + FProvided[mId].Info.Title + ' ';
    end
    else
    begin
      Result := Result + '(' + mId.Substring(13) + ') ';
    end;
  end;
  Result := Result.Trim;
end;

function TAtlasIdeOwnTilesTests.Source(const AId: string): IAtlasOwnTileSource;
begin
  Result := FTiles.SourceOf(AId);
end;

function TAtlasIdeOwnTilesTests.PlaceView(const AId: string): Integer;
var
  mTest: TAtlasIdeOwnTilesTests;
begin
  mTest := Self;
  Result := Source(AId).ViewPlaced(
    function: Boolean
    begin
      Result := mTest.FVisible;
    end);
end;

procedure TAtlasIdeOwnTilesTests.ProvidesPersonalAndTeamTiles;
begin
  PutSetting(FSettings, 'WelcomePageWidgetsHidden', cTeamBugs);
  FTiles.Sync;
  Assert.AreEqual('bugs=Fehler links=Links (team.bugs) zahlen=Zahlen · App', Provided);
  Assert.IsTrue(FProvided[cBugs].Info.Order > 100, 'unter den eingebauten');
  Assert.AreEqual('', FProvided[cBugs].Info.SwitchKey);
  Assert.AreNotEqual('', FProvided[cBugs].Info.Description);
end;

procedure TAtlasIdeOwnTilesTests.SwitchedOffMeansNoTilesAndNoTimer;
begin
  PlaceView(cBugs);
  PutSetting(FSettings, 'WelcomePageWidgets', False);
  FTiles.Sync;
  RunLater;
  Assert.AreEqual('', Provided);
  Assert.IsFalse(FTicking);
  FTiles.Tick;
  Assert.AreEqual(0, Integer(Length(FFake.Requests)));
  TakeLog;
  RunLater;
  Assert.AreEqual('', TakeLog, 'ausgeschaltet ist nicht gelöscht: Plätze bleiben');
end;

procedure TAtlasIdeOwnTilesTests.SecondSyncChangesNothing;
begin
  RunLater;
  TakeLog;
  FTiles.Sync;
  RunLater;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.RenamedTileKeepsItsObject;
var
  mBefore: IAtlasWelcomeTile;
begin
  mBefore := FProvided[cBugs];
  TakeLog;
  PutSetting(FSettings, 'WelcomePageWidgetsItems', cItems.Replace('"Fehler"', '"Offen"'));
  FTiles.Sync;
  Assert.AreEqual('Kopf ' + cBugs, TakeLog);
  Assert.IsTrue(mBefore = FProvided[cBugs]);
  Assert.AreEqual('Offen', mBefore.Info.Title);
  PutSetting(FSettings, 'WelcomePageWidgetsItems', cItems.Replace('"id":"bugs",', '"id":"bugs","enabled":false,'));
  FTiles.Sync;
  Assert.IsFalse(mBefore.Enabled);
end;

procedure TAtlasIdeOwnTilesTests.ChangedContentIsReportedOnce;
begin
  TakeLog;
  PutSetting(FSettings, 'WelcomePageWidgetsItems', cItems.Replace('wiki.example', 'doku.example'));
  FTiles.Sync;
  Assert.AreEqual('Inhalt ' + cLinks, TakeLog);
  FTiles.Sync;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.SyncDuringSyncIsSafe;
begin
  FreeAndNil(FTiles);
  FProvided.Clear;
  TakeLog;
  FTiles := TAtlasIdeOwnTiles.Create(Access);
  // Jede Anmeldung ruft Sync erneut auf (siehe Access): Trotzdem gibt es jede Kachel einmal.
  FTiles.Sync;
  Assert.AreEqual('+' + cBugs + '|+' + cNumbers + '|+' + cLinks + '|+' + cTeamBugs, TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.DeletedTileForgetsItsPlace;
var
  mLayouts: TAtlasWelcomeLayouts;
begin
  mLayouts := TAtlasWelcomeCustomizing.Load(FSettings);
  mLayouts := mLayouts.WithCurrent(mLayouts.Current.MovedTo(cBugs, 0, '').MovedTo(cNumbers, 0, ''));
  FSettings := TAtlasWelcomeCustomizing.Stored(FSettings, mLayouts);
  TakeLog;
  PutSetting(FSettings, 'WelcomePageWidgetsItems', '[{"id":"zahlen","title":"Zahlen","type":"numbers"}]');
  FTiles.Sync;
  Assert.AreEqual('team.bugs=Release zahlen=Zahlen · App', Provided);
  TakeLog;
  RunLater;
  Assert.AreEqual('gespeichert', TakeLog, 'Plätze gelöschter Kacheln, aufgeschoben und einmal');
  Assert.DoesNotContain(TAtlasWelcomeSettings.From(FSettings).WelcomePageLayouts, cBugs);
  Assert.Contains(TAtlasWelcomeSettings.From(FSettings).WelcomePageLayouts, cNumbers);
  RunLater;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.UnreadableSettingsForgetNothing;
begin
  RunLater;
  TakeLog;
  PutSetting(FSettings, 'WelcomePageWidgetsItems', '[{"id":');
  FTiles.Sync;
  TakeLog;
  RunLater;
  Assert.AreEqual('', TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.ProjectSwitchBringsItsTeamTiles;
begin
  FTeam := '';
  FProject := 'C:\Repo\Lib.dproj';
  FTiles.Sync;
  RunLater;
  Assert.AreEqual('bugs=Fehler links=Links zahlen=Zahlen · Lib', Provided);
end;

procedure TAtlasIdeOwnTilesTests.LoadsOnlyWhileVisible;
begin
  FVisible := False;
  PlaceView(cBugs);
  RunLater;
  FTiles.Tick;
  Assert.AreEqual(0, Integer(Length(FFake.Requests)), 'verdeckte Seite');
  FVisible := True;
  FTiles.Tick;
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
  TakeLog;
  FFake.Answer(1, TFakeIssueQueries.Loaded(2, 2));
  Assert.AreEqual('Inhalt ' + cBugs, TakeLog);
  Assert.AreEqual(2, Integer(Length(Source(cBugs).Hits.Items)));
end;

procedure TAtlasIdeOwnTilesTests.TimerRunsOnlyWithViews;
var
  mFirst, mSecond: Integer;
begin
  Assert.IsFalse(FTicking);
  PlaceView(cTeamBugs);
  Assert.IsFalse(FTicking, 'eine Notiz braucht keinen Zeitgeber');
  mFirst := PlaceView(cBugs);
  mSecond := PlaceView(cBugs);
  Assert.IsTrue(FTicking);
  Source(cBugs).ViewGone(mFirst);
  Assert.IsTrue(FTicking);
  Source(cBugs).ViewGone(mSecond);
  Assert.IsFalse(FTicking);
end;

procedure TAtlasIdeOwnTilesTests.AgeIsReportedAsTimePasses;
begin
  PlaceView(cBugs);
  RunLater;
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FTiles.Tick;
  TakeLog;
  FTiles.Tick;
  Assert.AreEqual('', TakeLog, 'gleiche Minute');
  FNow := IncMinute(FNow, 3);
  FTiles.Tick;
  Assert.AreEqual('Inhalt ' + cBugs, TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.TrackerCountsOnceItIsActive;
begin
  PlaceView(cBugs);
  RunLater;
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  FTracker := nil;
  FTiles.TrackerChanged;
  Assert.IsTrue(Source(cBugs).Hits.Phase = TAtlasOwnTilePhase.NoTracker, 'gegangen: sofort');
  RunLater;
  FFake := TFakeIssueQueries.Create;
  FTiles.TrackerChanged;
  FTracker := FFake;
  TakeLog;
  RunLater;
  Assert.IsTrue(Source(cBugs).Hits.Phase = TAtlasOwnTilePhase.Ready, 'aktiv');
  Assert.AreEqual('Inhalt ' + cBugs, TakeLog);
  Assert.AreEqual(0, Integer(Length(FFake.Requests)), 'noch nicht fällig');
end;

procedure TAtlasIdeOwnTilesTests.NumbersFollowProjectAndProblems;
var
  mCalls: Integer;
begin
  FNumbers.FindingsKnown := True;
  FNumbers.Errors := 3;
  PlaceView(cNumbers);
  RunLater;
  Assert.AreEqual(3, Source(cNumbers).Numbers.Errors);
  mCalls := FNumberCalls;
  TakeLog;
  FTiles.Tick;
  Source(cNumbers).Numbers;
  Assert.AreEqual(mCalls, FNumberCalls, 'ohne neue Befunde nicht neu zählen');
  FNumbers.Errors := 1;
  Inc(FVersion);
  FTiles.Tick;
  Assert.AreEqual('Inhalt ' + cNumbers, TakeLog);
  Assert.AreEqual(1, Source(cNumbers).Numbers.Errors);
  FNumbers.Errors := 7;
  FTiles.NumbersChanged;
  RunLater;
  Assert.AreEqual('Inhalt ' + cNumbers, TakeLog, 'Zusammenfassung geändert');
  Assert.AreEqual(7, Source(cNumbers).Numbers.Errors);
  FProject := '';
  FTiles.Sync;
  Assert.AreEqual('', Source(cNumbers).Numbers.Project);
  Assert.AreEqual('Zahlen', FProvided[cNumbers].Info.Title);
end;

procedure TAtlasIdeOwnTilesTests.ButtonsKnowTheirTargets;
var
  mButtons: TArray<TAtlasOwnTileButtonInfo>;
begin
  mButtons := Source(cLinks).Buttons;
  Assert.AreEqual(3, Integer(Length(mButtons)));
  Assert.AreEqual('Wiki|https://wiki.example.com', mButtons[0].Caption + '|' + mButtons[0].Target);
  Assert.AreEqual('Befehl Atlas.Bauen', mButtons[1].Caption, 'ohne eigene Beschriftung der Name des Befehls');
  Assert.IsTrue(mButtons[1].Known);
  Assert.AreEqual('Alt|Atlas.Weg', mButtons[2].Caption + '|' + mButtons[2].Target);
  Assert.IsFalse(mButtons[2].Known);
  TakeLog;
  Source(cLinks).PressButton(0);
  Source(cLinks).PressButton(1);
  Source(cLinks).PressButton(2);
  Source(cLinks).PressButton(9);
  Assert.AreEqual('', TakeLog, 'nicht im Mausereignis der Ansicht');
  RunLater;
  Assert.AreEqual('Web https://wiki.example.com|Befehl Atlas.Bauen', TakeLog);
  // Kommt das Modul des Befehls später, wird der Knopf beim nächsten Takt nutzbar.
  PlaceView(cLinks);
  RunLater;
  TakeLog;
  FCommands := FCommands + 'Atlas.Weg;';
  FTiles.Tick;
  Assert.AreEqual('Inhalt ' + cLinks, TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.OnlyWebAddressesAreOpened;
begin
  TakeLog;
  Source(cTeamBugs).OpenWeb('file:///C:/Windows/System32/calc.exe');
  Source(cTeamBugs).OpenWeb('C:\Windows\System32\calc.exe');
  Source(cTeamBugs).OpenWeb('javascript:alert(1)');
  Source(cTeamBugs).OpenWeb('https://example.com/a');
  RunLater;
  Assert.AreEqual('Web https://example.com/a', TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.IssueLinksAskTheTracker;
var
  mSource: IAtlasOwnTileSource;
begin
  mSource := Source(cTeamBugs);
  Assert.AreEqual('https://tracker.example.com/312', mSource.IssueUrl('312'));
  FreeAndNil(FTiles);
  Assert.AreEqual('', mSource.IssueUrl('312'));
end;

procedure TAtlasIdeOwnTilesTests.EditReplacesThePersonalTile;
var
  mShown: string;
begin
  Assert.IsFalse(Source(cBugs).CanEdit, 'ohne Dialog kein „Bearbeiten …“');
  FTiles.OnEdit :=
    function(var ATile: TAtlasOwnTile): Boolean
    begin
      mShown := ATile.Title;
      ATile.Title := 'Neu';
      Result := True;
    end;
  Assert.IsTrue(Source(cBugs).CanEdit);
  TakeLog;
  Source(cBugs).Edit;
  RunLater;
  Assert.AreEqual('Fehler', mShown);
  Assert.AreEqual('gespeichert', TakeLog);
  Assert.AreEqual('Neu',
    TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(FSettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal)[0].Title);
  FTiles.OnEdit := nil;
end;

procedure TAtlasIdeOwnTilesTests.TeamTileIsOnlyShownByTheDialog;
begin
  FTiles.OnEdit :=
    function(var ATile: TAtlasOwnTile): Boolean
    begin
      ATile.Title := 'Neu';
      Result := True;
    end;
  TakeLog;
  FTiles.EditTile(cTeamBugs);
  RunLater;
  Assert.AreEqual('', TakeLog);
  FTiles.OnEdit := nil;
end;

procedure TAtlasIdeOwnTilesTests.ActionsDependOnTheKind;
begin
  Assert.IsTrue(FTiles.ActionsOf(cBugs) = [TAtlasOwnTileAction.Refresh]);
  Assert.IsTrue(FTiles.ActionsOf(cLinks) = []);
  Assert.IsTrue(FTiles.ActionsOf('atlas.projects') = []);
  FTiles.OnEdit :=
    function(var ATile: TAtlasOwnTile): Boolean
    begin
      Result := False;
    end;
  Assert.IsTrue(FTiles.ActionsOf(cNumbers) = [TAtlasOwnTileAction.Edit, TAtlasOwnTileAction.Refresh]);
  Assert.IsTrue(FTiles.ActionsOf(cTeamBugs) = [TAtlasOwnTileAction.Edit]);
  FTiles.RefreshTile(cBugs);
  RunLater;
  Assert.AreEqual(1, Integer(Length(FFake.Requests)));
  FTiles.OnEdit := nil;
end;

procedure TAtlasIdeOwnTilesTests.TickingATaskIsSaved;
const
  cNote = 'atlas.widget.notiz';
begin
  PutSetting(FSettings, 'WelcomePageWidgetsItems', '[{"id":"notiz","title":"Notiz","type":"note","text":"- [ ] Tag"}]');
  FTiles.Sync;
  RunLater;
  TakeLog;
  Source(cNote).ToggleTask(0, '- [ ] alt');
  Source(cTeamBugs).ToggleTask(0, '- [ ] Tag');
  RunLater;
  Assert.AreEqual('', TakeLog, 'geänderter Text und Kachel der .atlas');
  Source(cNote).ToggleTask(0, '- [ ] Tag');
  Assert.AreEqual('', TakeLog, 'nicht im Mausereignis der Ansicht');
  RunLater;
  Assert.AreEqual('gespeichert', TakeLog);
  FTiles.Sync;
  Assert.AreEqual('- [x] Tag', Source(cNote).Tile.Text);
  Assert.AreEqual('Inhalt ' + cNote, TakeLog);
end;

procedure TAtlasIdeOwnTilesTests.NothingHappensAfterStop;
var
  mSource: IAtlasOwnTileSource;
begin
  mSource := Source(cBugs);
  PlaceView(cBugs);
  RunLater;
  mSource.Refresh;
  mSource.Edit;
  FreeAndNil(FTiles);
  Assert.AreEqual('', Provided);
  Assert.IsFalse(FTicking);
  TakeLog;
  RunLater;
  FFake.Answer(1, TFakeIssueQueries.Loaded(1, 1));
  mSource.OpenIssue('K-1');
  mSource.OpenWeb('https://example.com');
  mSource.PressButton(0);
  mSource.ViewGone(1);
  mSource.ViewPlaced(nil);
  Assert.AreEqual(0, Integer(Length(mSource.Hits.Items)));
  Assert.AreEqual('', mSource.Numbers.Project);
  RunLater;
  Assert.AreEqual('', TakeLog);
  Assert.AreEqual('', FFake.Opened);
end;

initialization
  // Wie die Shell beim Anmelden des Moduls. Kein Release: Andere Testunits brauchen die Regeln weiter.
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  TDUnitX.RegisterTestFixture(TAtlasIdeOwnTilesTests);

end.
