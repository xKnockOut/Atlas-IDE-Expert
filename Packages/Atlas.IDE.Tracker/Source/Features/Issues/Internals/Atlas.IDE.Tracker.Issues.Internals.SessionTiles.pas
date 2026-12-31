/// <summary>Quellen der Kacheln der laufenden Sitzung hinter IAtlasIssuesTiles.</summary>
/// <remarks>
/// „Sprint“ und „Versionen“ gibt es nur zwischen Start und Stop der Sitzung; davor und danach liefert der Teil
/// nil.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SessionTiles;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues;

type
  /// <summary>Quellen der Kacheln; hält die Sitzung.</summary>
  TAtlasIssuesSessionTiles = class(TInterfacedObject, IAtlasIssuesTiles)
  private
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FKeep: IInterface;
  public
    /// <summary>Teil der Sitzung AIssues.</summary>
    constructor Create(AIssues: TAtlasIdeIssues);
    /// <inheritdoc/>
    function Title: string;
    /// <inheritdoc/>
    function IssuesActive: Boolean;
    /// <inheritdoc/>
    function Issues: IAtlasIssuesSource;
    /// <inheritdoc/>
    function SprintActive: Boolean;
    /// <inheritdoc/>
    function Sprint: IAtlasSprintSource;
    /// <inheritdoc/>
    function VersionsActive: Boolean;
    /// <inheritdoc/>
    function Versions: IAtlasTrackerVersionsSource;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.SprintTile,
  Atlas.IDE.Tracker.Issues.Internals.IdeVersions;

{ TAtlasIssuesSessionTiles }

constructor TAtlasIssuesSessionTiles.Create(AIssues: TAtlasIdeIssues);
begin
  inherited Create;
  FIssues := AIssues;
  FKeep := AIssues;
end;

function TAtlasIssuesSessionTiles.Title: string;
begin
  Result := FIssues.TileTitle;
end;

function TAtlasIssuesSessionTiles.IssuesActive: Boolean;
begin
  Result := TAtlasIdeIssuesTargets.Active;
end;

function TAtlasIssuesSessionTiles.Issues: IAtlasIssuesSource;
begin
  Result := FIssues;
end;

function TAtlasIssuesSessionTiles.SprintActive: Boolean;
begin
  Result := TAtlasIdeSprint.Active and (FIssues.Services.Tiles.Sprint <> nil);
end;

function TAtlasIssuesSessionTiles.Sprint: IAtlasSprintSource;
begin
  Result := nil;
  if FIssues.Services.Tiles.Sprint <> nil then
  begin
    Result := FIssues.Services.Tiles.Sprint;
  end;
end;

function TAtlasIssuesSessionTiles.VersionsActive: Boolean;
begin
  Result := TAtlasIdeVersions.Active and (FIssues.Services.Tiles.Versions <> nil);
end;

function TAtlasIssuesSessionTiles.Versions: IAtlasTrackerVersionsSource;
begin
  Result := nil;
  if FIssues.Services.Tiles.Versions <> nil then
  begin
    Result := FIssues.Services.Tiles.Versions;
  end;
end;

end.
