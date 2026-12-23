/// <summary>Kacheln neben „Meine Issues“: hält die Steuerung des Sprints und verbindet sie mit dem Tracker.</summary>
/// <remarks>
/// Kacheln der Willkommensseite neben „Meine Issues“ (aus
/// Atlas.IDE.Tracker.Issues.IssuesServices gelöst): legt die Steuerung des Sprints
/// (#1277) an, gibt ihr Projekt, Tracker und Transport aus dem Kontext, meldet ihr
/// die Abfragen von „Meine Issues“ und hält sie an. Ihre Hooks halten den Besitzer;
/// Stop löst den Ring. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.IssuesTiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.SprintTile,
  Atlas.IDE.Tracker.Issues.IssuesContext;

type
  TAtlasIdeIssuesTiles = class
  private
    FContext: TAtlasIdeIssuesContext;
    FSprint: TAtlasIdeSprint;
    FSprintRef: IInterface;
  public
    /// <summary>Über den Kontext AContext.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext);
    /// <summary>Stop, falls noch nicht geschehen.</summary>
    destructor Destroy; override;
    /// <summary>Alles anlegen und starten; AFolder ist der Zwischenspeicher, AOpenBoard zeigt das Board.</summary>
    procedure Start(const AFolder: string; const AOpenBoard: TProc);
    /// <summary>Alles anhalten und lösen; danach wirkungslos bis zum nächsten Start.</summary>
    procedure Stop;
    /// <summary>Einstellungen oder Projekt geändert.</summary>
    procedure Refresh;
    /// <summary>„Meine Issues“ hat abgefragt; AForce bei „Jetzt abfragen“ und nach eigenen Änderungen.</summary>
    procedure IssuesFetched(AForce: Boolean);
    /// <summary>Sprint-Kachel (#1277; nil vor Start bzw. nach Stop).</summary>
    property Sprint: TAtlasIdeSprint read FSprint;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract;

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
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := mLink.Context.ProviderOf(AName);
      end;
    end;
  AHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := mLink.Context.TransportOf(AProvider, ATarget);
      end;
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
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.SetFilter(ACaption, AIssues);
      end;
    end;
  AHooks.CanAssign :=
    function: Boolean
    begin
      Result := (mLink.Keep <> nil) and mLink.Context.CanAssign;
    end;
  AHooks.Assign :=
    procedure
    begin
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.AssignProject;
      end;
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

{ TAtlasIdeIssuesTiles }

constructor TAtlasIdeIssuesTiles.Create(AContext: TAtlasIdeIssuesContext);
begin
  inherited Create;
  FContext := AContext;
end;

destructor TAtlasIdeIssuesTiles.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeIssuesTiles.Start(const AFolder: string; const AOpenBoard: TProc);
begin
  Stop;
  FSprint := TAtlasIdeSprint.Create(SprintHooks(FContext, AOpenBoard), AFolder);
  FSprintRef := FSprint;
  FSprint.Start;
end;

procedure TAtlasIdeIssuesTiles.Stop;
begin
  if FSprint <> nil then
  begin
    FSprint.Stop;
  end;
  FSprint := nil;
  FSprintRef := nil;
end;

procedure TAtlasIdeIssuesTiles.Refresh;
begin
  if FSprint <> nil then
  begin
    FSprint.Refresh;
  end;
end;

procedure TAtlasIdeIssuesTiles.IssuesFetched(AForce: Boolean);
begin
  if FSprint <> nil then
  begin
    FSprint.IssuesFetched(AForce);
  end;
end;

end.
