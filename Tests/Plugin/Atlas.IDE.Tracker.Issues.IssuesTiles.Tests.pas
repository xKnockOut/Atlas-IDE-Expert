unit Atlas.IDE.Tracker.Issues.IssuesTiles.Tests;

// Kacheln neben „Meine Issues“: Start meldet den Sprint an, eine Abfrage von „Meine Issues“ erreicht ihn, Board und
// Zuordnung laufen über die Wege des Besitzers, und nach Stop hält nichts mehr den Besitzer. Ohne IDE und ohne Netz:
// Der Transport fehlt, gezählt wird, wie oft nach ihm gefragt wurde.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IssuesTiles;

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

  /// <summary>Besitzer der Kacheln; zählt „zuordnen …“.</summary>
  TFakeTilesActions = class(TInterfacedObject, IAtlasIdeIssuesActions)
  public
    FAssigned: Integer;
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    procedure StartFocused(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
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
    FTiles: TAtlasIdeIssuesTiles;
    FTransports: Integer;
    FBoards: Integer;
    /// <summary>Haken: Anbieter YouTrack, Transport immer nil (gezählt), „zuordnen …“ möglich.</summary>
    function CountingHooks: TAtlasIdeIssuesHooks;
    /// <summary>Kacheln starten; AOpenBoard zählt FBoards.</summary>
    procedure StartTiles;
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.Tests.FixedSettings;

const
  cProject = 'C:\Kasse\Kasse.dproj';
  cSprintTile = 'atlas.sprint;';

/// <summary>Der Tracker aus der .atlas: YouTrack, Projekt KASSE.</summary>
function TeamTracker(AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://youtrack.firma.local', 'KASSE', '');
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

{ TFakeTilesActions }

procedure TFakeTilesActions.Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesActions.StartFocused(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesActions.EndActive;
begin
  // Hier ohne Bedeutung.
end;

procedure TFakeTilesActions.SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  // Hier ohne Bedeutung.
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
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.TeamTracker := TeamTracker;
  TAtlasTrackerViews.Use(mWindows);
  FTransports := 0;
  FBoards := 0;
  FWelcome := TFakeTilesWelcome.Create;
  FWelcomeRef := FWelcome;
  FActions := TFakeTilesActions.Create;
  FActionsRef := FActions;
  FContext := TAtlasIdeIssuesContext.Create(FWelcomeRef, nil);
  FContext.Hooks := CountingHooks;
  FContext.Actions := FActionsRef;
  FContext.Started := True;
  FTiles := TAtlasIdeIssuesTiles.Create(FContext);
end;

procedure TIssuesTilesTests.TearDown;
begin
  FreeAndNil(FTiles);
  FreeAndNil(FContext);
  FActionsRef := nil;
  FWelcomeRef := nil;
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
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
      Result := nil;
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
  FTiles.Start('',
    procedure
    begin
      Inc(FBoards);
    end);
end;

procedure TIssuesTilesTests.WithoutStartNothingHappens;
begin
  Assert.IsTrue(FTiles.Sprint = nil);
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
  Assert.AreEqual(cSprintTile, FWelcome.FInfos);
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
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesProjectPicker := True;
  mSettings.IssuesAllProjects := True;
  mSettings.IssuesWelcomeProject := '*';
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
  Assert.AreEqual(cSprintTile, FWelcome.FContents);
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

initialization
  TDUnitX.RegisterTestFixture(TIssuesTilesTests);

end.
