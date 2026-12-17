/// <summary>Legt die Adapter der Teile des Moduls Tracker an und meldet sie über den Scope des Moduls an.</summary>
/// <remarks>
/// Adapter der Teile des Moduls Tracker (#1443): legt die Adapter
/// (Atlas.IDE.Tracker.Adapters.*) zu den Klassen der Wurzel an, hört für die Testergebnisse auf die
/// Zusammenfassungen von Base und meldet sie
/// über den Scope des Moduls an, damit Atlas.IDE.Tracker.Shell.Parts
/// nur die Teile startet und stoppt (Regel 4: alles über den Scope).
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.HostAdapters;

interface

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.IdeReview,
  Atlas.IDE.Tracker.Issues.IdeTestResults,
  Atlas.Plugin.Registration.Contract;

type
  TAtlasTrackerAdapters = class
  public
    /// <summary>Kacheln „Meine Issues“ und „Sprint“ (#765, #1277) und „Issue anlegen“ für Base (#1355) über
    /// AScope; die Registrierungen gibt der Aufrufer rückwärts frei.</summary>
    class function ProvideIssues(const AScope: IAtlasModuleScope;
      AIssues: TAtlasIdeIssues): TArray<IAtlasRegistration>; static;
    /// <summary>„Prüfen“ (#2126) hört als IAtlasTestsListener auf das Ende der betroffenen Tests.</summary>
    class function ProvideReview(const AScope: IAtlasModuleScope;
      AReview: TAtlasIdeIssueReview): IAtlasRegistration; static;
    /// <summary>Kachel „Testergebnisse“ (#763) und Zuhörer der Zusammenfassungen von Base.</summary>
    class function ProvideTests(const AScope: IAtlasModuleScope;
      ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>; static;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne Suche.</summary>
    class function PaletteSource(AIssues: TAtlasIdeIssues): IAtlasPaletteSource; static;
    /// <summary>Hook für TAtlasIdeIssuesHooks.CommentAssist (#1278).</summary>
    class function CommentAssist: TAtlasCommentAssistAdapt; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Adapters.NewIssue,
  Atlas.IDE.Tracker.Adapters.PaletteSearch,
  Atlas.IDE.Tracker.Adapters.Review,
  Atlas.IDE.Tracker.Adapters.Tiles,
  Atlas.IDE.Tracker.Issues.SprintTile,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.SprintTile,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Vcl.Theme.Service;

type
  /// <summary>Geänderte Zusammenfassungen von Base an ATests (Testlauf, Branch).</summary>
  TAtlasTestsSummaryListener = class(TInterfacedObject, IAtlasProjectSummaryListener)
  private
    FTests: TAtlasIdeTestResults;
    FTestsRef: IInterface;
  public
    constructor Create(ATests: TAtlasIdeTestResults);
    procedure SummaryChanged(const AProject: string);
  end;

  /// <summary>Ansicht einer Kachel für die Seite; reicht an das Steuerelement weiter und gibt es mit der letzten
  /// Referenz frei.</summary>
  TAtlasTrackerTileViewLink = class(TInterfacedObject, IAtlasWelcomeTileView)
  private
    FView: TAtlasTrackerTileView;
    /// <summary>Neues IDE-Thema auf die Kachel, solange sie an der Seite hängt.</summary>
    procedure ThemeChanged;
  public
    constructor Create(AView: TAtlasTrackerTileView; const AHost: IAtlasWelcomeTileHost);
    destructor Destroy; override;
    procedure Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
    function BodyHeight: Integer;
    procedure UpdateContent;
  end;

/// <summary>Höhe an die Seite melden; eigene Routine, damit die Methodenreferenz nur den Host hält.</summary>
function HeightToHost(const AHost: IAtlasWelcomeTileHost): TProc;
begin
  Result :=
    procedure
    begin
      if AHost <> nil then
      begin
        AHost.HeightChanged;
      end;
    end;
end;

{ TAtlasTrackerTileViewLink }

constructor TAtlasTrackerTileViewLink.Create(AView: TAtlasTrackerTileView; const AHost: IAtlasWelcomeTileHost);
begin
  inherited Create;
  FView := AView;
  FView.OnHeightChanged := HeightToHost(AHost);
  TAtlasUiTheme.Subscribe(Self, ThemeChanged);
end;

destructor TAtlasTrackerTileViewLink.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  FView.Free;
  inherited Destroy;
end;

procedure TAtlasTrackerTileViewLink.Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
begin
  if AParent = 0 then
  begin
    FView.Visible := False;
    FView.ParentWindow := 0;
    Exit;
  end;
  if (APixelsPerInch > 0) and (APixelsPerInch <> FView.CurrentPPI) then
  begin
    FView.ScaleForPPI(APixelsPerInch);
  end;
  if FView.ParentWindow <> AParent then
  begin
    FView.ParentWindow := AParent;
    // Ohne Parent (#3091) erbt die Kachel keinen StyleName und zeichnete im Systemstil: im dunklen Thema weiß
    // (Sprint, Meine Issues). Den Stil der IDE ausdrücklich an die Wurzel der Kachel setzen.
    TAtlasIdeDockWindow.ApplyIdeTheme(FView);
  end;
  FView.BoundsRect := ABounds;
  FView.Visible := True;
end;

procedure TAtlasTrackerTileViewLink.ThemeChanged;
begin
  if FView.ParentWindow <> 0 then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(FView);
    FView.Invalidate;
  end;
end;

function TAtlasTrackerTileViewLink.BodyHeight: Integer;
begin
  Result := FView.BodyHeight;
end;

procedure TAtlasTrackerTileViewLink.UpdateContent;
begin
  FView.UpdateContent;
end;

{ TAtlasTestsSummaryListener }

constructor TAtlasTestsSummaryListener.Create(ATests: TAtlasIdeTestResults);
begin
  inherited Create;
  FTests := ATests;
  FTestsRef := ATests;
end;

procedure TAtlasTestsSummaryListener.SummaryChanged(const AProject: string);
begin
  FTests.SummaryChanged(AProject);
end;

/// <summary>Quelle der Sprint-Kachel, solange die Sprint-Steuerung von AIssues läuft; sonst nil. Eigene Routine:
/// Die anonyme Methode hält nur AIssues.</summary>
function SprintSourceOf(AIssues: TAtlasIdeIssues): TFunc<IAtlasSprintSource>;
begin
  Result :=
    function: IAtlasSprintSource
    begin
      Result := nil;
      if AIssues.Services.Sprint <> nil then
      begin
        Result := AIssues.Services.Sprint;
      end;
    end;
end;

/// <summary>Kachel „Meine Issues“: Titel von AIssues, die Ansicht zeigt ASource (hält AIssues am Leben).
/// </summary>
function IssuesTile(AIssues: TAtlasIdeIssues; const ASource: IAtlasIssuesSource): TAtlasTrackerTileParts;
begin
  Result := Default(TAtlasTrackerTileParts);
  Result.Info :=
    function: TAtlasWelcomeTileInfo
    begin
      Result := Default(TAtlasWelcomeTileInfo);
      Result.Id := TAtlasIdeIssues.cTileId;
      Result.Title := AIssues.TileTitle;
      Result.Order := TAtlasIdeIssues.cOrder;
      Result.Column := TAtlasWelcomeTileColumn.Right;
      // Schalter und Weg zu den Tracker-Einstellungen im Optionsdialog der Willkommensseite (#1903).
      Result.SwitchKey := 'welcomePage.issues';
      Result.SettingsKey := 'issues.tracker';
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeIssuesTargets.Active;
    end;
  Result.CreateView :=
    function(AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView
    var
      mView: TAtlasTrackerIssuesView;
    begin
      mView := TAtlasTrackerIssuesView.Create(nil);
      Result := TAtlasTrackerTileViewLink.Create(mView, AHost);
      mView.Source := ASource;
    end;
end;

/// <summary>Kachel „Sprint“: ASource liefert die Quelle zur Sprint-Steuerung von AIssues (nil vor Start bzw. nach
/// Stop); AKeep hält AIssues.</summary>
function SprintTile(AIssues: TAtlasIdeIssues; const AKeep: IInterface;
  const ASource: TFunc<IAtlasSprintSource>): TAtlasTrackerTileParts;
begin
  Result := Default(TAtlasTrackerTileParts);
  Result.Info :=
    function: TAtlasWelcomeTileInfo
    begin
      Result := Default(TAtlasWelcomeTileInfo);
      Result.Id := TAtlasIdeSprint.cTileId;
      Result.Title := TAtlasTrackerSprintView.TitleText;
      Result.Order := TAtlasIdeSprint.cOrder;
      Result.Column := TAtlasWelcomeTileColumn.Right;
      Result.SwitchKey := 'welcomePage.sprint';
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := (AKeep <> nil) and TAtlasIdeSprint.Active and (AIssues.Services.Sprint <> nil);
    end;
  Result.CreateView :=
    function(AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView
    var
      mView: TAtlasTrackerSprintView;
      mSource: IAtlasSprintSource;
    begin
      Result := nil;
      mSource := ASource();
      if mSource = nil then
      begin
        Exit;
      end;
      mView := TAtlasTrackerSprintView.Create(nil);
      Result := TAtlasTrackerTileViewLink.Create(mView, AHost);
      mView.Source := mSource;
    end;
end;

/// <summary>Kachel „Testergebnisse“: die Ansicht zeigt ASource.</summary>
function TestsTile(const ASource: IAtlasTestResultsSource): TAtlasTrackerTileParts;
begin
  Result := Default(TAtlasTrackerTileParts);
  Result.Info :=
    function: TAtlasWelcomeTileInfo
    begin
      Result := Default(TAtlasWelcomeTileInfo);
      Result.Id := TAtlasIdeTestResults.cTileId;
      Result.Title := TAtlasIdeTestResults.Title;
      Result.Order := TAtlasIdeTestResults.cOrder;
      Result.Column := TAtlasWelcomeTileColumn.Left;
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeTestResults.Active;
    end;
  Result.CreateView :=
    function(AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView
    var
      mView: TAtlasTrackerTestResultsView;
    begin
      mView := TAtlasTrackerTestResultsView.Create(nil);
      Result := TAtlasTrackerTileViewLink.Create(mView, AHost);
      mView.Source := ASource;
    end;
end;

function AdaptCommentAssist(AAssist: TAtlasIdeCommentAssist): IAtlasCommentAssist;
begin
  Result := AAssist;
end;

{ TAtlasTrackerAdapters }

class function TAtlasTrackerAdapters.ProvideIssues(const AScope: IAtlasModuleScope;
  AIssues: TAtlasIdeIssues): TArray<IAtlasRegistration>;
var
  mSource: IAtlasIssuesSource;
begin
  mSource := AIssues;
  Result := [AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(IssuesTile(AIssues, mSource)) as
    IAtlasWelcomeTile),
    AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(SprintTile(AIssues, mSource,
    SprintSourceOf(AIssues))) as IAtlasWelcomeTile),
    AScope.Provide(IAtlasIssueCreation, TAtlasIdeIssueCreation.Create(TAtlasNewIssueEntry.Create) as
    IAtlasIssueCreation)];
end;

class function TAtlasTrackerAdapters.ProvideReview(const AScope: IAtlasModuleScope;
  AReview: TAtlasIdeIssueReview): IAtlasRegistration;
begin
  Result := AScope.Provide(IAtlasTestsListener, TAtlasReviewTestsListener.Create(AReview as IAtlasReviewTests) as
    IAtlasTestsListener);
end;

class function TAtlasTrackerAdapters.ProvideTests(const AScope: IAtlasModuleScope;
  ATests: TAtlasIdeTestResults): TArray<IAtlasRegistration>;
var
  mSource: IAtlasTestResultsSource;
begin
  mSource := ATests;
  Result := [AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(TestsTile(mSource)) as IAtlasWelcomeTile),
    AScope.Provide(IAtlasProjectSummaryListener,
    TAtlasTestsSummaryListener.Create(ATests) as IAtlasProjectSummaryListener)];
end;

class function TAtlasTrackerAdapters.PaletteSource(AIssues: TAtlasIdeIssues): IAtlasPaletteSource;
begin
  Result := nil;
  if (AIssues <> nil) and (AIssues.Services.PaletteSearch <> nil) then
  begin
    Result := TAtlasIssuePaletteSourceAdapter.Create(AIssues.Services.PaletteSearch);
  end;
end;

class function TAtlasTrackerAdapters.CommentAssist: TAtlasCommentAssistAdapt;
begin
  Result := AdaptCommentAssist;
end;

end.
