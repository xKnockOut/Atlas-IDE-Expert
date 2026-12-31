/// <summary>Beobachten für die Dienste von „Meine Issues“ (#2435): legt den Dienst an, kennt den Stern einer Zeile und
/// meldet das Umschalten unter der Liste.</summary>
/// <remarks>
/// Zugänge und Hintergrundarbeit kommen von den Rechten im Tracker (TAtlasIdeIssuesRights.Access); deshalb nach ihnen
/// starten und vor ihnen anhalten. Stand einer Zeile ist der ihrer letzten Abfrage, bis das Umschalten einen jüngeren
/// setzt (TAtlasIdeStars).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesStars;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Internals.IdeStars,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesRights;

type
  /// <summary>Sterne während einer Sitzung von „Meine Issues“.</summary>
  TAtlasIdeIssuesStars = class
  strict private
    /// <summary>Tracker und Stand der Projekte.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Rechte und Zugänge.</summary>
    FRights: TAtlasIdeIssuesRights;
    /// <summary>Der Dienst; nil vor Start bzw. nach Stop.</summary>
    FService: TAtlasIdeStars;
    /// <summary>Hält FService.</summary>
    FKeep: IInterface;
    /// <summary>Zugänge des Dienstes; AChanged nach jedem Umschalten.</summary>
    function Hooks(const AChanged: TProc): TAtlasTrackerStarHooks;
    /// <summary>Ergebnis AResult für AKey unter der Liste von AProject zeigen; AStarred ist der gewünschte Stand.
    /// </summary>
    procedure ShowResult(const AProject, AKey: string; AStarred: Boolean; const AResult: TAtlasTrackerWriteResult);
  public
    /// <summary>Sterne über den Kontext AContext mit den Zugängen von ARights; beide gehören dem Aufrufer.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; ARights: TAtlasIdeIssuesRights);
    /// <summary>Hält an und gibt frei.</summary>
    destructor Destroy; override;
    /// <summary>Dienst anlegen; AChanged zeigt den neuen Stand in Vorschau und Liste (Hauptthread).</summary>
    procedure Start(const AChanged: TProc);
    /// <summary>Anhalten: Laufendes meldet nichts mehr.</summary>
    procedure Stop;
    /// <summary>Stern von AIssue aus der Liste des Projekts AProject.</summary>
    function RowState(const AProject: string; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
    /// <summary>„Beobachten“ bzw. „Nicht mehr beobachten“ an AIssue aus der Liste des Projekts AProject; das Ergebnis
    /// steht unter der Liste.</summary>
    procedure ToggleRow(const AProject: string; const AIssue: TAtlasTrackerIssue);
    /// <summary>Der Dienst für das Fenster „Atlas-Issue“; nil vor Start bzw. nach Stop.</summary>
    property Service: TAtlasIdeStars read FService;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasIdeIssuesStars }

constructor TAtlasIdeIssuesStars.Create(AContext: TAtlasIdeIssuesContext; ARights: TAtlasIdeIssuesRights);
begin
  inherited Create;
  FContext := AContext;
  FRights := ARights;
end;

destructor TAtlasIdeIssuesStars.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TAtlasIdeIssuesStars.Hooks(const AChanged: TProc): TAtlasTrackerStarHooks;
var
  mRights: TAtlasIdeIssuesRights;
begin
  mRights := FRights;
  Result.Access := FRights.Access(AChanged);
  Result.Rights :=
    function: IAtlasTrackerRights
    begin
      Result := mRights.Link;
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssuesTargets.NowUtc;
    end;
end;

procedure TAtlasIdeIssuesStars.Start(const AChanged: TProc);
begin
  Stop;
  FService := TAtlasIdeStars.Create(Hooks(AChanged));
  FKeep := FService;
end;

procedure TAtlasIdeIssuesStars.Stop;
begin
  if FService <> nil then
  begin
    FService.Stop;
  end;
  FService := nil;
  FKeep := nil;
end;

/// <summary>Frage nach dem Stern der Zeile AIssue im Projekt AProject.</summary>
function RowAsk(AContext: TAtlasIdeIssuesContext; const AProject: string;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarAsk;
var
  mState: TAtlasIssuesState;
begin
  mState := AContext.StateOf(AProject);
  Result := TAtlasTrackerStarAsk.ForRow(AContext.TargetOf(AProject), AIssue, mState.Items, mState.At);
end;

function TAtlasIdeIssuesStars.RowState(const AProject: string;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Default(TAtlasTrackerStarState);
  if FService <> nil then
  begin
    Result := FService.StateOf(RowAsk(FContext, AProject, AIssue));
  end;
end;

procedure TAtlasIdeIssuesStars.ToggleRow(const AProject: string; const AIssue: TAtlasTrackerIssue);
var
  mProject, mKey: string;
  mStarred: Boolean;
begin
  if FService = nil then
  begin
    Exit;
  end;
  mProject := AProject;
  mKey := AIssue.Key;
  mStarred := not RowState(AProject, AIssue).Starred;
  FService.Toggle(RowAsk(FContext, AProject, AIssue),
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      ShowResult(mProject, mKey, mStarred, AResult);
    end);
end;

procedure TAtlasIdeIssuesStars.ShowResult(const AProject, AKey: string; AStarred: Boolean;
  const AResult: TAtlasTrackerWriteResult);
var
  mText: string;
begin
  if not AResult.Succeeded then
  begin
    mText := TAtlasWorkflowMessages.WriteError(AKey, AResult);
  end
  else if AStarred then
  begin
    mText := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStarred, [AKey]);
  end
  else
  begin
    mText := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesUnstarred, [AKey]);
  end;
  FContext.Notice := TAtlasIssuesNotice.Create(AProject, mText, not AResult.Succeeded);
  FContext.Changed;
end;

end.
