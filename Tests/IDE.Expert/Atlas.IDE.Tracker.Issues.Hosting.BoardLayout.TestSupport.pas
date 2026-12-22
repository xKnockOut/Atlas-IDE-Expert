unit Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport;

// Gemeinsames der Board-Tests: ein Board mit drei Spalten (Offen, In Arbeit,
// Erledigt) und vier Karten, zwei davon für „marco“; feste Rechte im Projekt ATL (#2437).

interface

uses
  Atlas.IDE.Tracker.Issues.Board,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Auskunft über Rechte aus einem festen Stand statt vom Tracker (#2437).</summary>
  TBoardTestRights = class(TInterfacedObject, IAtlasTrackerRights)
  strict private
    /// <summary>Stand der Rechte.</summary>
    FRights: TAtlasTrackerRights;
    /// <summary>Verbindung des letzten Reload; Server '' ohne.</summary>
    FReloaded: TAtlasTrackerTarget;
  public
    /// <summary>Beginnt mit dem Stand ARights.</summary>
    constructor Create(const ARights: TAtlasTrackerRights);
    /// <inheritdoc/>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <inheritdoc/>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <inheritdoc/>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
    /// <summary>Stand der Rechte; ändern wie im Tracker.</summary>
    property Rights: TAtlasTrackerRights read FRights write FRights;
    /// <summary>Verbindung des letzten Reload; Server '' ohne.</summary>
    property Reloaded: TAtlasTrackerTarget read FReloaded;
  end;

/// <summary>Rechte in ATL: Issues bearbeiten fehlt.</summary>
function ReadOnlyRights: TAtlasTrackerRights;
/// <summary>Rechte in ATL: nur eigene Issues bearbeiten; Benutzer „marco“.</summary>
function OwnIssuesRights: TAtlasTrackerRights;
/// <summary>Karte AKey im Zustand AState, zugewiesen an ALogin ('' = niemand).</summary>
function SampleCard(const AKey, AState, ALogin: string): TAtlasBoardCard;
/// <summary>Agiles Board: ATL-1 Open (marco), ATL-2 Submitted (anna), ATL-3 In Progress (marco), ATL-4 Done.</summary>
function SampleBoard: TAtlasBoardSnapshot;

implementation

uses
  Atlas.IDE.Tracker.Issues.Rights;

{ TBoardTestRights }

constructor TBoardTestRights.Create(const ARights: TAtlasTrackerRights);
begin
  inherited Create;
  FRights := ARights;
end;

function TBoardTestRights.Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
begin
  Result := TAtlasTrackerRightsPlan.Can(FRights, AAsk, ARight);
end;

function TBoardTestRights.Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
begin
  Result := TAtlasTrackerRightsPlan.Hint(FRights, AAsk, ARight);
end;

procedure TBoardTestRights.Reload(const ATarget: TAtlasTrackerTarget);
begin
  FReloaded := ATarget;
end;

function ReadOnlyRights: TAtlasTrackerRights;
begin
  Result := TAtlasTrackerRights.Unknown;
  Result.Reported := [TAtlasTrackerRight.CreateIssue, TAtlasTrackerRight.UpdateIssue];
  Result.Projects := TArray<string>.Create('ATL');
end;

function OwnIssuesRights: TAtlasTrackerRights;
begin
  Result := ReadOnlyRights;
  Result.Grants[TAtlasTrackerRight.CreateIssue].Everywhere := True;
  Result.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue];
  Result.Me := 'marco';
end;

function SampleCard(const AKey, AState, ALogin: string): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
  Result.Key := AKey;
  Result.Title := 'Titel ' + AKey;
  Result.State := AState;
  if ALogin <> '' then
  begin
    Result.Logins := TArray<string>.Create(ALogin);
  end;
end;

function SampleBoard: TAtlasBoardSnapshot;
begin
  Result := TAtlasBoardSnapshot.Empty;
  Result.Kind := TAtlasBoardKind.Agile;
  Result.Field := 'State';
  Result.Me := 'marco';
  Result.Columns := [TAtlasBoardColumn.Create('Offen', TArray<string>.Create('Open', 'Submitted'), '', False),
    TAtlasBoardColumn.Create('In Arbeit', TArray<string>.Create('In Progress'), '', False),
    TAtlasBoardColumn.Create('Erledigt', TArray<string>.Create('Done'), '', True)];
  Result.Cards := [SampleCard('ATL-1', 'Open', 'marco'), SampleCard('ATL-2', 'Submitted', 'anna'),
    SampleCard('ATL-3', 'In Progress', 'marco'), SampleCard('ATL-4', 'Done', '')];
end;

end.
