/// <summary>Vorgabe der Sichtbarkeit von Kommentaren je Tracker-Projekt aus den Einstellungen (#2436).</summary>
/// <remarks>
/// Der Anbieter fragt sie bei jedem Kommentar ohne eigene Wahl, auch bei Beginnen, Beenden, Board und „Bekannte
/// Fehler“. So geht kein Kommentar versehentlich an alle, dessen Weg die Sichtbarkeit nicht kennt. Geschrieben wird im
/// Hintergrund, die Einstellungen gibt es nur im Hauptthread: Refresh übernimmt sie dort, sobald sich ihre Revision
/// ändert; GroupFor liest die übernommenen Werte unter einer Sperre.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.CommentDefaults;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
  /// <summary>Übernommene Vorgaben.</summary>
  TAtlasCommentDefaults = class(TInterfacedObject, IAtlasCommentDefaults)
  strict private
    /// <summary>Schützt die übrigen Felder.</summary>
    FLock: TObject;
    /// <summary>Revision der Einstellungen beim letzten Übernehmen.</summary>
    FRevision: Cardinal;
    /// <summary>Schon einmal übernommen.</summary>
    FLoaded: Boolean;
    /// <summary>Zeilen aus issues.projects mit einer Gruppe.</summary>
    FMappings: TArray<TAtlasTrackerProjectMapping>;
    /// <summary>Verbindungen aus issues.connections.</summary>
    FConnections: TArray<TAtlasTrackerConnection>;
  public
    /// <summary>Ohne Vorgaben, bis Refresh sie übernimmt.</summary>
    constructor Create;
    /// <summary>Gibt die Sperre frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    function GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.Locked,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Projects;

{ TAtlasCommentDefaults }

constructor TAtlasCommentDefaults.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
end;

destructor TAtlasCommentDefaults.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TAtlasCommentDefaults.Refresh;
var
  mSettings: TAtlasTrackerIssuesValues;
  mMappings: TArray<TAtlasTrackerProjectMapping>;
  mMapping: TAtlasTrackerProjectMapping;
begin
  if (TThread.CurrentThread.ThreadID <> MainThreadID) or (FLoaded and (FRevision = TAtlasSettings.Revision)) then
  begin
    Exit;
  end;
  mSettings := TAtlasTrackerIssuesSettings.Current;
  mMappings := nil;
  for mMapping in TAtlasTrackerProjects.Read(mSettings.IssuesProjects) do
  begin
    if mMapping.CommentVisibility <> '' then
    begin
      mMappings := mMappings + [mMapping];
    end;
  end;
  System.TMonitor.Enter(FLock);
  try
    FRevision := TAtlasSettings.Revision;
    FLoaded := True;
    FMappings := mMappings;
    FConnections := TAtlasTrackerConnections.Read(mSettings.IssuesConnections);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TAtlasCommentDefaults.GroupFor(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mProject: string;
  mDash: Integer;
begin
  Refresh;
  mDash := AKey.LastIndexOf('-');
  mProject := ATarget.Project;
  if mDash > 0 then
  begin
    mProject := Trim(AKey.Substring(0, mDash));
  end;
  System.TMonitor.Enter(FLock);
  try
    Result := TAtlasTrackerProjects.CommentGroup(FMappings, FConnections, ATarget, mProject);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
