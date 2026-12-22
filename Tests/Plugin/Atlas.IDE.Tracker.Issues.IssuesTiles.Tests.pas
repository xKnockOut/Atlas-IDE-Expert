unit Atlas.IDE.Tracker.Issues.IssuesTiles.Tests;

// Kacheln neben „Meine Issues“: Start meldet Sprint und Versionen an, eine Abfrage von „Meine Issues“ erreicht beide
// samt den Versionen im Board, Board und Zuordnung laufen über die Wege des Besitzers, und nach Stop hält nichts mehr
// den Besitzer. Ohne IDE und ohne Netz: Der Transport fehlt meist, gezählt wird, wie oft nach ihm gefragt wurde.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IssuesRights,
  Atlas.IDE.Tracker.Issues.IssuesTiles,
  Atlas.IDE.Tracker.Issues.IssuesTracking;

type
  /// <summary>Willkommensseite mit einem Projekt; merkt sich die gemeldeten Kacheln.</summary>
  TFakeTilesWelcome = class(TInterfacedObject, IAtlasTrackerWelcome)
  public
    FInfos: string;
    FContents: string;
    function Projects: TArray<TAtlasWelcomeProject>;
    function Selected: string;
    function NameOf(const AProject: string): string;
    procedure Open(const AProject: string);
    procedure Refresh(const AProject: string);
    function VcsOf(const AProject: string): TAtlasProjectVcs;
    function LoadSummary(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean;
    procedure UpdateSummary(const AProject: string; const AChange: TAtlasTrackerSummaryChange);
    procedure TileChanged(const AId: string);
    procedure TileInfoChanged(const AId: string);
  end;

  /// <summary>Fenster „Atlas-Board“ samt Inhalt; merkt sich nur die Quelle der Versionen.</summary>
  TFakeTilesBoard = class(TInterfacedObject, IAtlasBoardWindow, IAtlasBoardView)
  public
    FVisible: Boolean;
    FSource: IAtlasTrackerVersionsSource;
    FShows: Integer;
    { IAtlasBoardWindow }
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    function Show: IAtlasBoardView;
    function View: IAtlasBoardView;
    function Visible: Boolean;
    procedure Hide;
    procedure ApplyTheme;
    procedure Prepare;
    procedure Release;
    function AskMove(const AKey, AColumn: string; out AComment: string; out ADontAsk: Boolean): Boolean;
    { IAtlasBoardView }
    procedure SetRules(const ARules: IAtlasBoardRules);
    procedure SetEvents(const AEvents: TAtlasBoardFrameEvents);
    procedure UseIdeColors(AEnabled: Boolean);
    procedure SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
    procedure ShowNotice(const AText: string);
    procedure SetStatus(const AText: string);
    procedure SetLoading(AValue: Boolean);
    function MoveCard(ACard, AColumn: Integer): string;
    procedure RevertMove(const AKey, AState: string);
    procedure SetActiveKey(const AKey: string);
    procedure SetCanDrag(AValue: Boolean);
    procedure SetOnlyMine(AValue: Boolean);
    procedure ShowVersions(const ASource: IAtlasTrackerVersionsSource);
    function Card(AIndex: Integer): TAtlasBoardCard;
    function ColumnCaption(AColumn: Integer): string;
    function GetSnapshot: TAtlasBoardSnapshot;
    function GetHasSnapshot: Boolean;
  end;

  /// <summary>Tracker, der auf jede Anfrage dieselben Issues liefert, und Browser, der mitschreibt.</summary>
  TFakeTilesNet = class(TInterfacedObject, IAtlasCiTransport, IAtlasTrackerShell)
  public
    FOpened: string;
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    function Open(const ATarget: string): Boolean;
    function OpenFile(const AFileName: string): Boolean;
    function Reveal(const AFileName: string): Boolean;
  end;

  /// <summary>Besitzer der Kacheln; zählt „zuordnen …“ und merkt sich den Filter.</summary>
  TFakeTilesActions = class(TInterfacedObject, IAtlasIdeIssuesActions)
  public
    FAssigned: Integer;
    FFilter: string;
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    procedure EndActive;
    procedure SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    procedure AssignProject;
    procedure UpdateTileInfo;
    function ViewOf(const AProject: string): TAtlasIssuesView;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TIssuesTilesTests = class
  private
    FPrevious: TAtlasSettingsSource;
    FWelcome: TFakeTilesWelcome;
    FWelcomeRef: IAtlasTrackerWelcome;
    FActions: TFakeTilesActions;
    FActionsRef: IAtlasIdeIssuesActions;
    FContext: TAtlasIdeIssuesContext;
    FTracking: TAtlasIdeIssuesTracking;
    FRights: TAtlasIdeIssuesRights;
    FTiles: TAtlasIdeIssuesTiles;
    FBoard: TFakeTilesBoard;
    FBoardRef: IAtlasBoardWindow;
    FNet: TFakeTilesNet;
    FNetRef: IAtlasTrackerShell;
    /// <summary>Transport der Haken; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    FFolder: string;
    FTransports: Integer;
    FBoards: Integer;
    FUpdates: Integer;
    /// <summary>Haken: Anbieter YouTrack, Transport FTransport (gezählt), „zuordnen …“ möglich.</summary>
    function CountingHooks: TAtlasIdeIssuesHooks;
    /// <summary>Kacheln starten; AOpenBoard zählt FBoards, AUpdated FUpdates.</summary>
    procedure StartTiles;
    /// <summary>Einstellungen ohne Sprint: Gezählt werden nur die Versionen.</summary>
    function OnlyVersions: TAtlasPluginSettings;
    /// <summary>Dazu „Alle Tracker-Projekte“ in „Meine Issues“ gewählt.</summary>
    function AllProjects: TAtlasPluginSettings;
    /// <summary>Zwischenspeicher mit der Version v2 (75-1), geladen mit dem Versionsfeld ASetting.</summary>
    procedure SaveVersions(const ASetting: string);
    /// <summary>Einstellungen ASettings gelten, bis der Test endet.</summary>
    procedure UseSettings(const ASettings: TAtlasPluginSettings);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutStartNothingHappens;
    [Test]
    procedure StartAnnouncesTheSprint;
    [Test]
    procedure FetchedIssuesReachTheSprint;
    [Test]
    procedure AllProjectsHaveNoSprint;
    [Test]
    procedure SprintReachesBoardAndOwner;
    [Test]
    procedure RefreshReportsTheTile;
    [Test]
    procedure StopReleasesTheOwner;
    [Test]
    procedure SecondStartReplacesTheSprint;
    /// <summary>Erst nach dem ersten Zeigen; danach fragen Kachel und Board je für sich.</summary>
    [Test]
    procedure FetchedIssuesReachBothVersions;
    [Test]
    procedure SwitchedOffTileAsksNothing;
    [Test]
    procedure HiddenBoardAsksNothing;
    /// <summary>Die Kachel kennt nur ein Projekt, das Board zeigt weiter das der IDE.</summary>
    [Test]
    procedure AllProjectsKeepTheBoard;
    [Test]
    procedure BoardShowsItsVersions;
    [Test]
    procedure WritingReloadsBothViews;
    /// <summary>Beide Ansichten fragen denselben Dienst und zeichnen neu, wenn die Rechte da sind.</summary>
    [Test]
    procedure RightsReachBothVersions;
    [Test]
    procedure OpenIssuesFilterMyIssues;
    /// <summary>Ohne den Bereich und bei mehreren Projekten gibt es keinen Filter: Suchseite im Browser.</summary>
    [Test]
    procedure OpenIssuesWithoutFilterUseTheBrowser;
    [Test]
    procedure VersionFieldComesFromTheProject;
    [Test]
    procedure StopSilencesTheVersions;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.VersionsLoad,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.Tests.Wait;

const
  cProject = 'C:\Kasse\Kasse.dproj';
  cTiles = 'atlas.sprint;atlas.versions;';
  cServer = 'https://youtrack.firma.local';
  cPage = 'https://youtrack.firma.local/issues?q=v2';

/// <summary>Der Tracker aus der .atlas: YouTrack, Projekt KASSE.</summary>
function TeamTracker(AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, 'KASSE', '');
end;

{ TFakeTilesWelcome }

function TFakeTilesWelcome.Projects: TArray<TAtlasWelcomeProject>;
begin
  Result := nil;
end;

function TFakeTilesWelcome.Selected: string;
begin
  Result := cProject;
end;

function TFakeTilesWelcome.NameOf(const AProject: string): string;
begin
  Result := AProject;
end;

procedure TFakeTilesWelcome.Open(const AProject: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesWelcome.Refresh(const AProject: string);
begin
  // Hier ohne Bedeutung.
end;

function TFakeTilesWelcome.VcsOf(const AProject: string): TAtlasProjectVcs;
begin
  Result := Default(TAtlasProjectVcs);
end;

function TFakeTilesWelcome.LoadSummary(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean;
begin
  ASummary := Default(TAtlasProjectSummary);
  Result := False;
end;

procedure TFakeTilesWelcome.UpdateSummary(const AProject: string; const AChange: TAtlasTrackerSummaryChange);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesWelcome.TileChanged(const AId: string);
begin
  FContents := FContents + AId + ';';
end;

procedure TFakeTilesWelcome.TileInfoChanged(const AId: string);
begin
  FInfos := FInfos + AId + ';';
end;

{ TFakeTilesBoard }

procedure TFakeTilesBoard.SetOnView(const AEvent: TAtlasBoardViewCreated);
begin
  // Hier ohne Bedeutung.
end;

function TFakeTilesBoard.Show: IAtlasBoardView;
begin
  Result := Self;
end;

function TFakeTilesBoard.View: IAtlasBoardView;
begin
  Result := Self;
end;

function TFakeTilesBoard.Visible: Boolean;
begin
  Result := FVisible;
end;

procedure TFakeTilesBoard.Hide;
begin
  FVisible := False;
end;

procedure TFakeTilesBoard.ApplyTheme;
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.Prepare;
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.Release;
begin
  FSource := nil;
end;

function TFakeTilesBoard.AskMove(const AKey, AColumn: string; out AComment: string; out ADontAsk: Boolean): Boolean;
begin
  AComment := '';
  ADontAsk := False;
  Result := False;
end;

procedure TFakeTilesBoard.SetRules(const ARules: IAtlasBoardRules);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetEvents(const AEvents: TAtlasBoardFrameEvents);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.UseIdeColors(AEnabled: Boolean);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.ShowNotice(const AText: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetStatus(const AText: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetLoading(AValue: Boolean);
begin
  // Hier ohne Bedeutung.
end;

function TFakeTilesBoard.MoveCard(ACard, AColumn: Integer): string;
begin
  Result := '';
end;

procedure TFakeTilesBoard.RevertMove(const AKey, AState: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetActiveKey(const AKey: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetCanDrag(AValue: Boolean);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.SetOnlyMine(AValue: Boolean);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesBoard.ShowVersions(const ASource: IAtlasTrackerVersionsSource);
begin
  FSource := ASource;
  Inc(FShows);
end;

function TFakeTilesBoard.Card(AIndex: Integer): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
end;

function TFakeTilesBoard.ColumnCaption(AColumn: Integer): string;
begin
  Result := '';
end;

function TFakeTilesBoard.GetSnapshot: TAtlasBoardSnapshot;
begin
  Result := Default(TAtlasBoardSnapshot);
end;

function TFakeTilesBoard.GetHasSnapshot: Boolean;
begin
  Result := False;
end;

{ TFakeTilesNet }

function TFakeTilesNet.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := TAtlasHttpStatus.cOk;
  AText := '[{"idReadable": "KASSE-7", "summary": "Bon fehlt"}]';
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TFakeTilesNet.Open(const ATarget: string): Boolean;
begin
  FOpened := FOpened + ATarget + ';';
  Result := True;
end;

function TFakeTilesNet.OpenFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TFakeTilesNet.Reveal(const AFileName: string): Boolean;
begin
  Result := False;
end;

{ TFakeTilesActions }

procedure TFakeTilesActions.Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesActions.EndActive;
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesActions.SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  FFilter := ACaption + ': ' + AIssues[0].Key;
end;

procedure TFakeTilesActions.AssignProject;
begin
  Inc(FAssigned);
end;

procedure TFakeTilesActions.UpdateTileInfo;
begin
  // Hier ohne Bedeutung.
end;

function TFakeTilesActions.ViewOf(const AProject: string): TAtlasIssuesView;
begin
  Result := Default(TAtlasIssuesView);
end;

{ TIssuesTilesTests }

procedure TIssuesTilesTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FPrevious := TAtlasSettings.Source;
  UseSettings(TAtlasPluginSettings.Defaults);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-tiles-' + TGUID.NewGuid.ToString);
  FBoard := TFakeTilesBoard.Create;
  FBoardRef := FBoard;
  FNet := TFakeTilesNet.Create;
  FNetRef := FNet;
  TAtlasTrackerFiles.Install(TAtlasTrackerTestFiles.Create, FNetRef);
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Board := FBoardRef;
  mWindows.Services.TeamTracker := TeamTracker;
  TAtlasTrackerViews.Use(mWindows);
  FTransports := 0;
  FBoards := 0;
  FUpdates := 0;
  FWelcome := TFakeTilesWelcome.Create;
  FWelcomeRef := FWelcome;
  FActions := TFakeTilesActions.Create;
  FActionsRef := FActions;
  FContext := TAtlasIdeIssuesContext.Create(FWelcomeRef, nil);
  FContext.Hooks := CountingHooks;
  FContext.Actions := FActionsRef;
  FContext.Started := True;
  FTracking := TAtlasIdeIssuesTracking.Create(FContext);
  FRights := TAtlasIdeIssuesRights.Create(FContext, FTracking);
  FTiles := TAtlasIdeIssuesTiles.Create(FContext, FRights);
end;

procedure TIssuesTilesTests.TearDown;
begin
  FreeAndNil(FTiles);
  FreeAndNil(FRights);
  FreeAndNil(FTracking);
  FreeAndNil(FContext);
  FActionsRef := nil;
  FWelcomeRef := nil;
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  TAtlasTrackerFiles.Uninstall;
  FTransport := nil;
  FNetRef := nil;
  FBoardRef := nil;
  TTestTempFolder.Remove(FFolder);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TIssuesTilesTests.UseSettings(const ASettings: TAtlasPluginSettings);
begin
  TAtlasSettings.Use(TTestSettings.Fixed(ASettings));
end;

function TIssuesTilesTests.CountingHooks: TAtlasIdeIssuesHooks;
begin
  Result := Default(TAtlasIdeIssuesHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
      Inc(FTransports);
    end;
  Result.AssignProject :=
    procedure(AMatch: string)
    begin
      // Vorhanden reicht: „zuordnen …“ ist möglich.
    end;
end;

procedure TIssuesTilesTests.StartTiles;
begin
  FTiles.Start(FFolder,
    procedure
    begin
      Inc(FBoards);
    end,
    procedure
    begin
      Inc(FUpdates);
    end);
end;

function TIssuesTilesTests.OnlyVersions: TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  Result.WelcomePageSprint := False;
end;

function TIssuesTilesTests.AllProjects: TAtlasPluginSettings;
begin
  Result := OnlyVersions;
  Result.WelcomePageIssues := True;
  Result.IssuesProjectPicker := True;
  Result.IssuesAllProjects := True;
  Result.IssuesWelcomeProject := '*';
end;

procedure TIssuesTilesTests.SaveVersions(const ASetting: string);
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  mSnapshot.Setting := ASetting;
  mSnapshot.Field.Name := 'Fix versions';
  mSnapshot.Field.Query := 'Fix versions';
  mSnapshot.Fetched := TAtlasIdeIssuesTargets.NowUtc;
  SetLength(mSnapshot.Versions, 1);
  mSnapshot.Versions[0] := Default(TAtlasTrackerVersion);
  mSnapshot.Versions[0].Id := '75-1';
  mSnapshot.Versions[0].Name := 'v2';
  mSnapshot.Versions[0].Page := cPage;
  mSnapshot.Versions[0].Counts := TAtlasTrackerVersionCounts.Unknown;
  TAtlasTrackerVersionLoad.Save(FFolder, TeamTracker(cProject), mSnapshot);
end;

procedure TIssuesTilesTests.WithoutStartNothingHappens;
begin
  Assert.IsTrue(FTiles.Sprint = nil);
  Assert.IsTrue((FTiles.Versions = nil) and (FTiles.BoardVersions = nil));
  FTiles.IssuesFetched(True);
  FTiles.Refresh;
  FTiles.Stop;
  Assert.AreEqual(0, FTransports);
  Assert.AreEqual('', FWelcome.FInfos + FWelcome.FContents);
end;

procedure TIssuesTilesTests.StartAnnouncesTheSprint;
begin
  StartTiles;
  Assert.IsTrue(FTiles.Sprint <> nil);
  Assert.AreEqual(cTiles, FWelcome.FInfos);
end;

procedure TIssuesTilesTests.FetchedIssuesReachTheSprint;
var
  mSettings: TAtlasPluginSettings;
begin
  // Mit Vergleich wäre die Kachel ohne frühere Sprints immer fällig.
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesSprintCompare := False;
  UseSettings(mSettings);
  StartTiles;
  FTiles.IssuesFetched(False);
  Assert.AreEqual(1, FTransports, 'das erste Mal fällig');
  FTiles.IssuesFetched(False);
  Assert.AreEqual(1, FTransports, 'nicht vor der Zeit');
  FTiles.IssuesFetched(True);
  Assert.AreEqual(2, FTransports, 'Jetzt abfragen');
end;

procedure TIssuesTilesTests.AllProjectsHaveNoSprint;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := AllProjects;
  mSettings.WelcomePageSprint := True;
  UseSettings(mSettings);
  StartTiles;
  FTiles.IssuesFetched(True);
  Assert.AreEqual(0, FTransports);
  Assert.AreEqual<TAtlasSprintTileStatus>(TAtlasSprintTileStatus.NoProject, FTiles.Sprint.View.Status);
end;

procedure TIssuesTilesTests.SprintReachesBoardAndOwner;
begin
  StartTiles;
  Assert.IsTrue(FTiles.Sprint.View.CanAssign);
  FTiles.Sprint.OpenBoard;
  FTiles.Sprint.AssignProject;
  Assert.AreEqual(1, FBoards);
  Assert.AreEqual(1, FActions.FAssigned);
end;

procedure TIssuesTilesTests.RefreshReportsTheTile;
begin
  StartTiles;
  FWelcome.FContents := '';
  FTiles.Refresh;
  Assert.AreEqual(cTiles, FWelcome.FContents);
end;

procedure TIssuesTilesTests.StopReleasesTheOwner;
var
  mBefore: Integer;
begin
  mBefore := FActions.RefCount;
  StartTiles;
  Assert.IsTrue(FActions.RefCount > mBefore, 'die Kachel hält den Besitzer');
  FTiles.Stop;
  Assert.IsTrue(FTiles.Sprint = nil);
  Assert.AreEqual(mBefore, FActions.RefCount, 'Stop löst den Ring');
  FTiles.IssuesFetched(True);
  Assert.AreEqual(0, FTransports);
end;

procedure TIssuesTilesTests.SecondStartReplacesTheSprint;
var
  mBefore: Integer;
begin
  mBefore := FActions.RefCount;
  StartTiles;
  StartTiles;
  FTiles.Stop;
  Assert.AreEqual(mBefore, FActions.RefCount, 'der erste Sprint hält nichts mehr');
end;

procedure TIssuesTilesTests.FetchedIssuesReachBothVersions;
begin
  UseSettings(OnlyVersions);
  FBoard.FVisible := True;
  StartTiles;
  FTiles.IssuesFetched(True);
  Assert.AreEqual(0, FTransports, 'noch nicht gezeigt');
  FTiles.Versions.Shown;
  Assert.AreEqual(1, FTransports, 'die Kachel');
  FTiles.BoardVersions.Shown;
  Assert.AreEqual(2, FTransports, 'das Board');
  FTiles.IssuesFetched(False);
  Assert.AreEqual(2, FTransports, 'nicht vor der Zeit');
  FTiles.IssuesFetched(True);
  Assert.AreEqual(4, FTransports, 'Jetzt abfragen');
end;

procedure TIssuesTilesTests.SwitchedOffTileAsksNothing;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := OnlyVersions;
  mSettings.WelcomePageVersions := False;
  UseSettings(mSettings);
  StartTiles;
  FTiles.Versions.Shown;
  FTiles.Refresh;
  FTiles.IssuesFetched(True);
  Assert.AreEqual(0, FTransports);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoProject, FTiles.Versions.View.Status);
end;

procedure TIssuesTilesTests.HiddenBoardAsksNothing;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := OnlyVersions;
  mSettings.WelcomePageVersions := False;
  UseSettings(mSettings);
  StartTiles;
  FTiles.BoardVersions.Shown;
  FTiles.Refresh;
  FTiles.IssuesFetched(True);
  Assert.AreEqual(0, FTransports, 'verdeckt');
  FBoard.FVisible := True;
  FTiles.IssuesFetched(True);
  Assert.AreEqual(1, FTransports, 'zu sehen, auch ohne die Kachel');
  mSettings.IssuesBoard := False;
  UseSettings(mSettings);
  FTiles.IssuesFetched(True);
  Assert.AreEqual(1, FTransports, 'Board ausgeschaltet');
end;

procedure TIssuesTilesTests.AllProjectsKeepTheBoard;
begin
  UseSettings(AllProjects);
  FBoard.FVisible := True;
  StartTiles;
  FTiles.Versions.Shown;
  Assert.AreEqual(0, FTransports);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.NoProject, FTiles.Versions.View.Status);
  FTiles.BoardVersions.Shown;
  Assert.AreEqual(1, FTransports);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Failed,
    FTiles.BoardVersions.View.Status);
end;

procedure TIssuesTilesTests.BoardShowsItsVersions;
var
  mSource: TFunc<IAtlasTrackerVersionsSource>;
  mExpected: IAtlasTrackerVersionsSource;
begin
  mSource := FTiles.BoardSource();
  Assert.IsTrue(mSource() = nil, 'vor Start');
  StartTiles;
  mExpected := FTiles.BoardVersions;
  Assert.AreSame(mExpected, mSource());
  FTiles.Refresh;
  Assert.IsTrue(FBoard.FShows > 0, 'neu gezeichnet');
  Assert.AreSame(mExpected, FBoard.FSource);
  FTiles.Stop;
  Assert.IsTrue(mSource() = nil, 'nach Stop');
end;

procedure TIssuesTilesTests.WritingReloadsBothViews;
begin
  UseSettings(OnlyVersions);
  FBoard.FVisible := True;
  StartTiles;
  FTiles.Versions.Shown;
  FTiles.BoardVersions.Shown;
  FTiles.Versions.ReleaseHooks.Written();
  Assert.AreEqual(1, FUpdates);
  FTiles.IssuesFetched(False);
  Assert.AreEqual(4, FTransports, 'beide fragen vor der Zeit');
  FTiles.BoardVersions.ReleaseHooks.Written();
  Assert.AreEqual(2, FUpdates);
end;

procedure TIssuesTilesTests.RightsReachBothVersions;
begin
  FTiles.RightsChanged;
  Assert.AreEqual('', FWelcome.FContents, 'vor Start');
  StartTiles;
  FWelcome.FContents := '';
  FBoard.FShows := 0;
  FTiles.RightsChanged;
  Assert.AreEqual('atlas.versions;', FWelcome.FContents);
  Assert.AreEqual(1, FBoard.FShows);
  FRights.Start(nil);
  Assert.IsTrue(FTiles.Versions.ReleaseHooks.Rights() = FRights.Link);
  Assert.IsTrue(FTiles.BoardVersions.ReleaseHooks.Rights() = FRights.Link);
  FRights.Stop;
  Assert.IsTrue(FTiles.Versions.ReleaseHooks.Rights() = nil, 'Dienst angehalten');
end;

procedure TIssuesTilesTests.OpenIssuesFilterMyIssues;
var
  mSettings: TAtlasPluginSettings;
  mActions: TFakeTilesActions;
begin
  SaveVersions('');
  mSettings := OnlyVersions;
  mSettings.WelcomePageIssues := True;
  UseSettings(mSettings);
  FTransport := FNet;
  StartTiles;
  FTiles.Versions.ShowOpen('75-1');
  mActions := FActions;
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := mActions.FFilter <> '';
    end));
  Assert.AreEqual(TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterVersion, ['v2']) +
    ': KASSE-7', FActions.FFilter);
  Assert.AreEqual('', FNet.FOpened);
end;

procedure TIssuesTilesTests.OpenIssuesWithoutFilterUseTheBrowser;
var
  mSettings: TAtlasPluginSettings;
begin
  SaveVersions('');
  mSettings := OnlyVersions;
  mSettings.WelcomePageIssues := False;
  UseSettings(mSettings);
  StartTiles;
  FTiles.Versions.ShowOpen('75-1');
  Assert.AreEqual(cPage + ';', FNet.FOpened, 'Bereich aus');
  UseSettings(AllProjects);
  FTiles.BoardVersions.ShowOpen('75-1');
  Assert.AreEqual(cPage + ';' + cPage + ';', FNet.FOpened, 'mehrere Projekte');
  Assert.AreEqual(0, FTransports);
end;

procedure TIssuesTilesTests.VersionFieldComesFromTheProject;
var
  mSettings: TAtlasPluginSettings;
begin
  SaveVersions('Beheben in');
  UseSettings(OnlyVersions);
  StartTiles;
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Loading, FTiles.Versions.View.Status,
    'Stand eines anderen Felds');
  mSettings := OnlyVersions;
  mSettings.IssuesConnections := '[{"name": "Firma", "provider": "youtrack", "url": "' + cServer + '"}]';
  mSettings.IssuesProjects := '[{"match": "C:\\Lager", "connection": "Firma", "project": "KASSE", ' +
    '"versionField": "Beheben in"}]';
  UseSettings(mSettings);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Ready, FTiles.Versions.View.Status);
  Assert.AreEqual<TAtlasTrackerVersionsStatus>(TAtlasTrackerVersionsStatus.Ready,
    FTiles.BoardVersions.View.Status);
end;

procedure TIssuesTilesTests.StopSilencesTheVersions;
var
  mTile, mBoard: IAtlasTrackerVersionsSource;
begin
  UseSettings(OnlyVersions);
  FBoard.FVisible := True;
  StartTiles;
  mTile := FTiles.Versions;
  mBoard := FTiles.BoardVersions;
  FTiles.Stop;
  FBoard.FShows := 0;
  FWelcome.FContents := '';
  mTile.Shown;
  mBoard.Shown;
  mTile.AssignProject;
  CheckSynchronize(20);
  Assert.IsTrue((FTiles.Versions = nil) and (FTiles.BoardVersions = nil));
  Assert.AreEqual(0, FTransports + FActions.FAssigned + FBoard.FShows + FUpdates);
  Assert.AreEqual('', FWelcome.FContents);
end;

initialization
  TDUnitX.RegisterTestFixture(TIssuesTilesTests);

end.
