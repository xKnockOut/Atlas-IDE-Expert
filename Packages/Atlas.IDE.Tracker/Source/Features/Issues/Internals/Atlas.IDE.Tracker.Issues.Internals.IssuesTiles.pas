/// <summary>Kacheln neben „Meine Issues“: hält die Steuerungen von Sprint und Versionen und verbindet sie mit dem
/// Tracker.</summary>
/// <remarks>
/// Kacheln der Willkommensseite neben „Meine Issues“ (aus
/// Atlas.IDE.Tracker.Issues.Internals.IssuesServices gelöst): legt die Steuerung des Sprints
/// (#1277) an, gibt ihr Projekt, Tracker und Transport aus dem Kontext, meldet ihr
/// die Abfragen von „Meine Issues“ und hält sie an. Ihre Hooks halten den Besitzer;
/// Stop löst den Ring. Hauptthread.
/// Versionen gibt es zweimal, weil die Ansichten verschiedene Projekte zeigen können: die Kachel das von „Meine
/// Issues“, der Abschnitt im Board das aktive der IDE. Der Abschnitt fragt nur, solange das Board zu sehen ist.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesTiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.IdeVersions,
  Atlas.IDE.Tracker.Issues.Internals.SprintTile,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesRights;

type
  TAtlasIdeIssuesTiles = class
  private
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Rechte im Tracker; gehört dem Aufrufer.</summary>
    FRights: TAtlasIdeIssuesRights;
    FSprint: TAtlasIdeSprint;
    FVersions: TAtlasIdeVersions;
    FBoardVersions: TAtlasIdeVersions;
    /// <summary>Hält die Steuerungen bis Stop.</summary>
    FRefs: TArray<IInterface>;
    /// <summary>Lädt nach dem Schreiben im Tracker Board und Kacheln neu.</summary>
    FUpdated: TProc;
    /// <summary>Atlas hat Versionen geändert: Der Stand beider Ansichten gilt nicht mehr, alles neu laden.</summary>
    procedure VersionsWritten;
    /// <summary>Den Abschnitt „Versionen“ im Board neu zeichnen; ohne Fenster nichts.</summary>
    procedure ShowInBoard;
  public
    /// <summary>Über den Kontext AContext mit den Rechten ARights; beide gehören dem Aufrufer.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; ARights: TAtlasIdeIssuesRights);
    /// <summary>Stop, falls noch nicht geschehen.</summary>
    destructor Destroy; override;
    /// <summary>Alles anlegen und starten; AFolder ist der Zwischenspeicher, AOpenBoard zeigt das Board, AUpdated
    /// lädt nach dem Schreiben im Tracker neu.</summary>
    procedure Start(const AFolder: string; const AOpenBoard, AUpdated: TProc);
    /// <summary>Alles anhalten und lösen; danach wirkungslos bis zum nächsten Start.</summary>
    procedure Stop;
    /// <summary>Einstellungen oder Projekt geändert.</summary>
    procedure Refresh;
    /// <summary>„Meine Issues“ hat abgefragt; AForce bei „Jetzt abfragen“ und nach eigenen Änderungen.</summary>
    procedure IssuesFetched(AForce: Boolean);
    /// <summary>Rechte gelesen oder issues.rights umgestellt: Sperren der Versionen neu zeigen.</summary>
    procedure RightsChanged;
    /// <summary>Weg des Boards zur Quelle seines Abschnitts „Versionen“; er liefert nil vor Start und nach Stop.
    /// </summary>
    function BoardSource: TFunc<IAtlasTrackerVersionsSource>;
    /// <summary>Sprint-Kachel (#1277; nil vor Start bzw. nach Stop).</summary>
    property Sprint: TAtlasIdeSprint read FSprint;
    /// <summary>Versionen der Kachel: Tracker des Projekts aus „Meine Issues“; nil vor Start bzw. nach Stop.
    /// </summary>
    property Versions: TAtlasIdeVersions read FVersions;
    /// <summary>Versionen im Board: Tracker des aktiven Projekts der IDE; nil vor Start bzw. nach Stop.</summary>
    property BoardVersions: TAtlasIdeVersions read FBoardVersions;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Was die Hooks der Kacheln einfangen: den Besitzer (hält ihn bis Stop) und den Kontext.</summary>
  TAtlasTilesLink = record
    Keep: IAtlasIdeIssuesActions;
    Context: TAtlasIdeIssuesContext;
    /// <summary>Besitzer und Kontext aus AContext.</summary>
    class function Create(AContext: TAtlasIdeIssuesContext): TAtlasTilesLink; static;
    /// <summary>Projekt der Kacheln: bei „Alle Tracker-Projekte“ (#1928) '', die Kacheln kennen nur eines.
    /// </summary>
    function Project: string;
    /// <summary>Tracker des Projekts AProject; ohne Besitzer keiner.</summary>
    function Target(const AProject: string): TAtlasTrackerTarget;
    /// <summary>Tracker des Projekts der Kacheln; False ohne Projekt.</summary>
    function TileTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Tracker des aktiven Projekts der IDE, sonst des Bereichs; False ohne Projekt.</summary>
    function BoardTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Zeigt „Meine Issues“ genau das Projekt zu ATarget? Bei mehreren Projekten nicht: Dort gibt es keinen
    /// Filter und keinen Weg, ihn aufzuheben.</summary>
    function CanFilter(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>„Meine Issues“ auf AIssues beschränken.</summary>
    procedure Filter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>„zuordnen …“ möglich?</summary>
    function CanAssign: Boolean;
    /// <summary>„zuordnen …“.</summary>
    procedure Assign;
  end;

{ TAtlasTilesLink }

class function TAtlasTilesLink.Create(AContext: TAtlasIdeIssuesContext): TAtlasTilesLink;
begin
  Result.Keep := AContext.Actions;
  Result.Context := AContext;
end;

function TAtlasTilesLink.Project: string;
begin
  Result := '';
  if (Keep <> nil) and not Context.Selection.AllMode then
  begin
    Result := Context.Selection.CurrentProject;
  end;
end;

function TAtlasTilesLink.Target(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('', '', '', '');
  if Keep <> nil then
  begin
    Result := Context.TargetOf(AProject);
  end;
end;

function TAtlasTilesLink.TileTarget(out ATarget: TAtlasTrackerTarget): Boolean;
var
  mProject: string;
begin
  mProject := Project;
  Result := mProject <> '';
  ATarget := Target(mProject);
end;

function TAtlasTilesLink.BoardTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  Result := Keep <> nil;
  if Result then
  begin
    Context.ActiveTarget(ATarget);
    Result := (ATarget.Server <> '') or (Context.Selection.CurrentProject <> '');
  end;
end;

function TAtlasTilesLink.CanFilter(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (Keep <> nil) and TAtlasIdeIssuesTargets.Active and not Context.Selection.AllMode and
    (Context.Selection.ProjectOf(ATarget) <> '');
end;

procedure TAtlasTilesLink.Filter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  if (Keep <> nil) and (Context.Actions <> nil) then
  begin
    Context.Actions.SetFilter(ACaption, AIssues);
  end;
end;

function TAtlasTilesLink.CanAssign: Boolean;
begin
  Result := (Keep <> nil) and Context.CanAssign;
end;

procedure TAtlasTilesLink.Assign;
begin
  if (Keep <> nil) and (Context.Actions <> nil) then
  begin
    Context.Actions.AssignProject;
  end;
end;

/// <summary>Projekt, Anbieter, Tracker und Transport der Sprint-Kachel in AHooks.</summary>
procedure SprintAccessHooks(const ALink: TAtlasTilesLink; var AHooks: TAtlasSprintHooks);
var
  mLink: TAtlasTilesLink;
begin
  mLink := ALink;
  AHooks.Project :=
    function: string
    begin
      Result := mLink.Project;
    end;
  AHooks.Target :=
    function(AProject: string): TAtlasTrackerTarget
    begin
      Result := mLink.Target(AProject);
    end;
  AHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Context.ProviderOf(AName);
    end;
  AHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Context.TransportOf(AProvider, ATarget);
    end;
end;

/// <summary>Was die Sprint-Kachel beim Besitzer auslöst, in AHooks.</summary>
procedure SprintActionHooks(const ALink: TAtlasTilesLink; var AHooks: TAtlasSprintHooks);
var
  mLink: TAtlasTilesLink;
begin
  mLink := ALink;
  AHooks.Filter :=
    procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>)
    begin
      mLink.Filter(ACaption, AIssues);
    end;
  AHooks.CanAssign :=
    function: Boolean
    begin
      Result := mLink.CanAssign;
    end;
  AHooks.Assign :=
    procedure
    begin
      mLink.Assign;
    end;
end;

/// <summary>Hooks der Sprint-Kachel über AContext; AOpenBoard zeigt das Board.</summary>
function SprintHooks(AContext: TAtlasIdeIssuesContext; const AOpenBoard: TProc): TAtlasSprintHooks;
var
  mLink: TAtlasTilesLink;
begin
  mLink := TAtlasTilesLink.Create(AContext);
  Result := Default(TAtlasSprintHooks);
  SprintAccessHooks(mLink, Result);
  SprintActionHooks(mLink, Result);
  Result.OpenBoard := AOpenBoard;
  Result.Welcome := AContext.Welcome;
end;

/// <summary>Zugang beider Ansichten der Versionen zum Tracker, in AHooks.</summary>
procedure VersionAccessHooks(const ALink: TAtlasTilesLink; var AHooks: TAtlasTrackerVersionHooks);
var
  mLink: TAtlasTilesLink;
begin
  mLink := ALink;
  AHooks.Query.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Context.ProviderOf(AName);
    end;
  AHooks.Query.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Context.TransportOf(AProvider, ATarget);
    end;
  AHooks.Query.VersionField :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := TAtlasTrackerProjects.VersionFieldOf(
        TAtlasTrackerProjects.Read(TAtlasTrackerIssuesSettings.Current.IssuesProjects),
        TAtlasTrackerConnections.Read(TAtlasTrackerIssuesSettings.Current.IssuesConnections), ATarget);
    end;
end;

/// <summary>Was beide Ansichten der Versionen beim Besitzer auslösen, in AHooks.</summary>
procedure VersionActionHooks(const ALink: TAtlasTilesLink; var AHooks: TAtlasTrackerVersionHooks);
var
  mLink: TAtlasTilesLink;
begin
  mLink := ALink;
  AHooks.CanFilter :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanFilter(ATarget);
    end;
  AHooks.Filter :=
    procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>)
    begin
      mLink.Filter(ACaption, AIssues);
    end;
  AHooks.CanAssign :=
    function: Boolean
    begin
      Result := mLink.CanAssign;
    end;
  AHooks.Assign :=
    procedure
    begin
      mLink.Assign;
    end;
end;

/// <summary>Weg zum Dienst von ARights; er entsteht erst beim Start und geht beim Anhalten.</summary>
function RightsHook(ARights: TAtlasIdeIssuesRights): TFunc<IAtlasTrackerRights>;
begin
  Result :=
    function: IAtlasTrackerRights
    begin
      Result := ARights.Link;
    end;
end;

/// <summary>Hooks der Kachel „Versionen“ ohne Rights und Updated: Projekt aus „Meine Issues“, Meldungen an die
/// Willkommensseite.</summary>
function TileVersionHooks(AContext: TAtlasIdeIssuesContext): TAtlasTrackerVersionHooks;
var
  mLink: TAtlasTilesLink;
begin
  mLink := TAtlasTilesLink.Create(AContext);
  Result := Default(TAtlasTrackerVersionHooks);
  VersionAccessHooks(mLink, Result);
  VersionActionHooks(mLink, Result);
  Result.Query.Target :=
    function(out ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.TileTarget(ATarget);
    end;
  Result.Query.Active :=
    function: Boolean
    begin
      Result := TAtlasIdeVersions.Active;
    end;
  Result.Query.Changed :=
    procedure
    begin
      if mLink.Context.Welcome <> nil then
      begin
        mLink.Context.Welcome.TileChanged(TAtlasTrackerTileIds.cVersions);
      end;
    end;
  Result.InfoChanged :=
    procedure
    begin
      if mLink.Context.Welcome <> nil then
      begin
        mLink.Context.Welcome.TileInfoChanged(TAtlasTrackerTileIds.cVersions);
      end;
    end;
end;

/// <summary>Hooks der Versionen im Board ohne Changed, Rights und Updated: aktives Projekt der IDE, nur solange das
/// Board zu sehen ist.</summary>
function BoardVersionHooks(AContext: TAtlasIdeIssuesContext): TAtlasTrackerVersionHooks;
var
  mLink: TAtlasTilesLink;
  mViews: IAtlasTrackerViews;
begin
  mViews := AContext.Environment.Views;
  mLink := TAtlasTilesLink.Create(AContext);
  Result := Default(TAtlasTrackerVersionHooks);
  VersionAccessHooks(mLink, Result);
  VersionActionHooks(mLink, Result);
  Result.Query.Target :=
    function(out ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.BoardTarget(ATarget);
    end;
  Result.Query.Active :=
    function: Boolean
    begin
      Result := TAtlasIdeBoard.Active;
    end;
  Result.Query.Visible :=
    function: Boolean
    begin
      Result := (mViews.Board <> nil) and mViews.Board.Visible;
    end;
end;

{ TAtlasIdeIssuesTiles }

constructor TAtlasIdeIssuesTiles.Create(AContext: TAtlasIdeIssuesContext; ARights: TAtlasIdeIssuesRights);
begin
  inherited Create;
  FContext := AContext;
  FRights := ARights;
end;

destructor TAtlasIdeIssuesTiles.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeIssuesTiles.Start(const AFolder: string; const AOpenBoard, AUpdated: TProc);
const
  /// <summary>
  ///   Quellen, die FRefs hält: Sprint, Versionen und Versionen des Boards.
  /// </summary>
  cSources = 3;
var
  mHooks: TAtlasTrackerVersionHooks;
begin
  Stop;
  FUpdated := AUpdated;
  // Jede Quelle ist gehalten, bevor sie startet.
  SetLength(FRefs, cSources);
  FSprint := TAtlasIdeSprint.Create(SprintHooks(FContext, AOpenBoard), AFolder, FContext.Environment);
  FRefs[0] := FSprint;
  FSprint.Start;
  mHooks := TileVersionHooks(FContext);
  mHooks.Rights := RightsHook(FRights);
  mHooks.Updated := VersionsWritten;
  FVersions := TAtlasIdeVersions.Create(mHooks, AFolder, FContext.Environment);
  FRefs[1] := FVersions;
  mHooks := BoardVersionHooks(FContext);
  mHooks.Rights := RightsHook(FRights);
  mHooks.Query.Changed := ShowInBoard;
  mHooks.Updated := VersionsWritten;
  FBoardVersions := TAtlasIdeVersions.Create(mHooks, AFolder, FContext.Environment);
  FRefs[2] := FBoardVersions;
  FVersions.Start;
  FBoardVersions.Start;
end;

procedure TAtlasIdeIssuesTiles.Stop;
begin
  if FSprint <> nil then
  begin
    FSprint.Stop;
    FVersions.Stop;
    FBoardVersions.Stop;
  end;
  FSprint := nil;
  FVersions := nil;
  FBoardVersions := nil;
  FUpdated := nil;
  FRefs := nil;
end;

procedure TAtlasIdeIssuesTiles.Refresh;
begin
  if FSprint <> nil then
  begin
    FSprint.Refresh;
    FVersions.Refresh;
    FBoardVersions.Refresh;
  end;
end;

procedure TAtlasIdeIssuesTiles.IssuesFetched(AForce: Boolean);
begin
  if FSprint <> nil then
  begin
    FSprint.IssuesFetched(AForce);
    FVersions.IssuesFetched(AForce);
    FBoardVersions.IssuesFetched(AForce);
  end;
end;

procedure TAtlasIdeIssuesTiles.RightsChanged;
begin
  if FVersions <> nil then
  begin
    FVersions.RightsChanged;
    FBoardVersions.RightsChanged;
  end;
end;

procedure TAtlasIdeIssuesTiles.VersionsWritten;
begin
  if FVersions = nil then
  begin
    Exit;
  end;
  FVersions.Invalidate;
  FBoardVersions.Invalidate;
  TAtlasCalls.Call(FUpdated);
end;

procedure TAtlasIdeIssuesTiles.ShowInBoard;
var
  mView: IAtlasBoardView;
begin
  mView := FContext.Environment.Views.BoardView;
  if (mView <> nil) and (FBoardVersions <> nil) then
  begin
    mView.ShowVersions(FBoardVersions);
  end;
end;

function TAtlasIdeIssuesTiles.BoardSource: TFunc<IAtlasTrackerVersionsSource>;
begin
  Result :=
    function: IAtlasTrackerVersionsSource
    begin
      Result := FBoardVersions;
    end;
end;

end.
