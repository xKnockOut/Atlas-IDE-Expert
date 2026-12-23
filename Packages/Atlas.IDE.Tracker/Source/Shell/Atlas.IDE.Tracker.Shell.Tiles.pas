/// <summary>Meldet die Kacheln des Moduls Tracker für die Willkommensseite über den Scope des Moduls an.</summary>
/// <remarks>
/// Kacheln „Meine Issues“ (#765), „Sprint“ (#1277), „Versionen“ und „Testergebnisse“ (#763) für die Willkommensseite
/// (aus Atlas.IDE.Tracker.Shell.HostAdapters gelöst): Beschreibung, Schalter und Ansicht je Kachel, dazu die
/// Verbindung einer Ansicht mit der Seite (Größe, Schriftgrad, IDE-Thema). Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.Tiles;

interface

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView,
  Atlas.IDE.Tracker.Issues.IdeMyIssues;

type
  TAtlasTrackerShellTiles = class
  public
    /// <summary>Kacheln „Meine Issues“, „Sprint“ und „Versionen“ von AIssues über AScope; die Registrierungen gibt der
    /// Aufrufer rückwärts frei.</summary>
    class function Issues(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues): TArray<IAtlasRegistration>;
      static;
    /// <summary>Kachel „Testergebnisse“ mit den Zahlen aus ASource.</summary>
    class function Tests(const AScope: IAtlasModuleScope; const ASource: IAtlasTestResultsSource):
      IAtlasRegistration; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.SprintTile,
  Atlas.IDE.Tracker.Issues.IdeVersions,
  Atlas.IDE.Tracker.Issues.IdeTestResults,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.SprintTile,
  Atlas.IDE.Tracker.Issues.Hosting.VersionsTile,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults,
  Atlas.IDE.Tracker.Adapters.Tiles,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Vcl.Theme.Service;

const
  // Schalter und Weg zu den Tracker-Einstellungen im Optionsdialog der Willkommensseite (#1903).
  cIssuesSwitch = 'welcomePage.issues';
  cSprintSwitch = 'welcomePage.sprint';
  cVersionsSwitch = 'welcomePage.versions';
  cTrackerSettings = 'issues.tracker';

type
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

/// <summary>Beschreibung einer Kachel der rechten Spalte mit dem Schalter ASwitch; ASettings ist die Einstellung,
/// zu der ihr Optionsdialog führt ('' ohne).</summary>
function RightTile(const AId, ATitle: string; AOrder: Integer; const ASwitch, ASettings: string):
  TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  Result.Id := AId;
  Result.Title := ATitle;
  Result.Order := AOrder;
  Result.Column := TAtlasWelcomeTileColumn.Right;
  Result.SwitchKey := ASwitch;
  Result.SettingsKey := ASettings;
end;

/// <summary>Quelle der Sprint-Kachel, solange die Sprint-Steuerung von AIssues läuft; sonst nil. Eigene Routine:
/// Die anonyme Methode hält nur AIssues.</summary>
function SprintSourceOf(AIssues: TAtlasIdeIssues): TFunc<IAtlasSprintSource>;
begin
  Result :=
    function: IAtlasSprintSource
    begin
      Result := nil;
      if AIssues.Services.Tiles.Sprint <> nil then
      begin
        Result := AIssues.Services.Tiles.Sprint;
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
      Result := RightTile(TAtlasIdeIssuesContext.cTileId, AIssues.TileTitle, TAtlasIdeIssuesContext.cOrder,
        cIssuesSwitch, cTrackerSettings);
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
      Result := RightTile(TAtlasIdeSprint.cTileId, TAtlasTrackerSprintView.TitleText, TAtlasIdeSprint.cOrder,
        cSprintSwitch, '');
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := (AKeep <> nil) and TAtlasIdeSprint.Active and (AIssues.Services.Tiles.Sprint <> nil);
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

/// <summary>Quelle der Kachel „Versionen“, solange sie läuft; sonst nil. Eigene Routine: Die anonyme Methode hält nur
/// AIssues.</summary>
function VersionsSourceOf(AIssues: TAtlasIdeIssues): TFunc<IAtlasTrackerVersionsSource>;
begin
  Result :=
    function: IAtlasTrackerVersionsSource
    begin
      Result := AIssues.Services.Tiles.Versions;
    end;
end;

/// <summary>Kachel „Versionen“ bzw. „Meilensteine“: ASource liefert die Quelle (nil vor Start bzw. nach Stop); AKeep
/// hält deren Besitzer.</summary>
function VersionsTile(const AKeep: IInterface; const ASource: TFunc<IAtlasTrackerVersionsSource>):
  TAtlasTrackerTileParts;
begin
  Result := Default(TAtlasTrackerTileParts);
  Result.Info :=
    function: TAtlasWelcomeTileInfo
    var
      mSource: IAtlasTrackerVersionsSource;
      mKind: TAtlasTrackerVersionKind;
    begin
      mKind := TAtlasTrackerVersionKind.Version;
      mSource := ASource();
      if mSource <> nil then
      begin
        mKind := mSource.View.Kind;
      end;
      Result := RightTile(TAtlasIdeVersions.cTileId, TAtlasTrackerVersionsTileView.TitleText(mKind),
        TAtlasIdeVersions.cOrder, cVersionsSwitch, cTrackerSettings);
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := (AKeep <> nil) and TAtlasIdeVersions.Active and (ASource() <> nil);
    end;
  Result.CreateView :=
    function(AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView
    var
      mView: TAtlasTrackerVersionsTileView;
      mSource: IAtlasTrackerVersionsSource;
    begin
      Result := nil;
      mSource := ASource();
      if mSource <> nil then
      begin
        mView := TAtlasTrackerVersionsTileView.Create(nil);
        Result := TAtlasTrackerTileViewLink.Create(mView, AHost);
        mView.Source := mSource;
      end;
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

{ TAtlasTrackerShellTiles }

class function TAtlasTrackerShellTiles.Issues(const AScope: IAtlasModuleScope; AIssues: TAtlasIdeIssues):
  TArray<IAtlasRegistration>;
var
  mSource: IAtlasIssuesSource;
begin
  mSource := AIssues;
  Result := [AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(IssuesTile(AIssues, mSource)) as
    IAtlasWelcomeTile),
    AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(SprintTile(AIssues, mSource,
    SprintSourceOf(AIssues))) as IAtlasWelcomeTile),
    AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(VersionsTile(mSource, VersionsSourceOf(AIssues))) as
    IAtlasWelcomeTile)];
end;

class function TAtlasTrackerShellTiles.Tests(const AScope: IAtlasModuleScope;
  const ASource: IAtlasTestResultsSource): IAtlasRegistration;
begin
  Result := AScope.Provide(IAtlasWelcomeTile, TAtlasTrackerTile.Create(TestsTile(ASource)) as IAtlasWelcomeTile);
end;

end.
