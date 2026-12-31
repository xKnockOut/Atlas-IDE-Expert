/// <summary>Rechte im Tracker für die Dienste von „Meine Issues“ (#2437): legt den Dienst an und beantwortet, ob
/// „Beginnen“ gesperrt ist.</summary>
/// <remarks>
/// Hält TAtlasIdeTrackerRights samt Hintergrundarbeit; Anbieter und Transport kommen aus dem Kontext. Die Hooks
/// halten den Besitzer (Context.Actions) bis Stop. „Beginnen“ braucht nur dann ein Recht, wenn es den Tracker
/// nachführt (issues.syncState mit Zustand oder Zuweisung); ohne bleibt es lokal und frei.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesRights;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.IdeRights,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesTracking;

type
  /// <summary>Rechte im Tracker während einer Sitzung von „Meine Issues“.</summary>
  TAtlasIdeIssuesRights = class
  strict private
    /// <summary>Anbieter, Transport und Besitzer.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Nachführen: Schreibt „Beginnen“ überhaupt in den Tracker?</summary>
    FTracking: TAtlasIdeIssuesTracking;
    /// <summary>Der Dienst; nil vor Start bzw. nach Stop.</summary>
    FService: TAtlasIdeTrackerRights;
    /// <summary>Hält FService.</summary>
    FLink: IAtlasTrackerRights;
    /// <summary>Liest im Hintergrund.</summary>
    FJobs: TAtlasBackgroundJobs;
  public
    /// <summary>Rechte über den Kontext AContext und das Nachführen ATracking; beide gehören dem Aufrufer.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; ATracking: TAtlasIdeIssuesTracking);
    /// <summary>Hält an und gibt frei.</summary>
    destructor Destroy; override;
    /// <summary>Dienst anlegen; AChanged berechnet nach dem Lesen die Sperren neu (Hauptthread).</summary>
    procedure Start(const AChanged: TProc);
    /// <summary>Anhalten: keine Meldung mehr, kurz auf eine laufende Abfrage warten.</summary>
    procedure Stop;
    /// <summary>Anbieter, Transport, Hintergrundarbeit und Uhr für diesen Dienst und andere, die im Tracker fragen
    /// (Sterne, #2435); AChanged nach jeder Antwort. Erst nach Start, gilt bis Stop.</summary>
    function Access(const AChanged: TProc): TAtlasTrackerRightsHooks;
    /// <summary>„Aktualisieren“: Rechte bei ATarget neu lesen.</summary>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
    /// <summary>Token eingetragen oder entfernt: Was mit dem alten gelesen wurde, gilt nicht mehr.</summary>
    procedure AccessChanged;
    /// <summary>„Beginnen“ ändert bei ATarget das Issue im Tracker, braucht also ein Recht.</summary>
    function StartNeedsRight(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Grund, warum „Beginnen“ für AIssue bei ATarget gesperrt ist; '' = frei.</summary>
    function StartLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
    /// <summary>„Prüfen …“ (#2126) ändert bei ATarget das Issue selbst, braucht also ein Recht.</summary>
    class function ReviewNeedsRight(const ATarget: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Grund, warum „Prüfen …“ für AIssue bei ATarget gesperrt ist; '' = frei.</summary>
    function ReviewLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
    /// <summary>Auskunft über Rechte für die Hooks der Fenster; nil vor Start bzw. nach Stop.</summary>
    property Link: IAtlasTrackerRights read FLink;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>So lange wartet Stop höchstens auf eine laufende Abfrage.</summary>
  cStopTimeoutMs = 1000;

{ TAtlasIdeIssuesRights }

constructor TAtlasIdeIssuesRights.Create(AContext: TAtlasIdeIssuesContext; ATracking: TAtlasIdeIssuesTracking);
begin
  inherited Create;
  FContext := AContext;
  FTracking := ATracking;
end;

destructor TAtlasIdeIssuesRights.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function TAtlasIdeIssuesRights.Access(const AChanged: TProc): TAtlasTrackerRightsHooks;
var
  mKeep: IInterface;
  mContext: TAtlasIdeIssuesContext;
  mJobs: TAtlasBackgroundJobs;
begin
  // Hält den Besitzer und damit Kontext und Aufträge, bis Stop die Hooks löst.
  mKeep := FContext.Actions;
  mContext := FContext;
  mJobs := FJobs;
  Result := Default(TAtlasTrackerRightsHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := nil;
      if mKeep <> nil then
      begin
        Result := mContext.ProviderOf(AName);
      end;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
      if mKeep <> nil then
      begin
        Result := mContext.TransportOf(AProvider, ATarget);
      end;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mJobs.Run(AWork, ADone);
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasTrackerIssuesSettings.Current.IssuesRights;
    end;
  Result.Ticks :=
    function: UInt64
    begin
      Result := GetTickCount64;
    end;
  Result.Changed := AChanged;
end;

procedure TAtlasIdeIssuesRights.Start(const AChanged: TProc);
begin
  Stop;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FService := TAtlasIdeTrackerRights.Create(Access(AChanged));
  FLink := FService;
end;

procedure TAtlasIdeIssuesRights.Stop;
begin
  if FService <> nil then
  begin
    FService.Stop;
  end;
  FService := nil;
  FLink := nil;
  if FJobs <> nil then
  begin
    FJobs.Stop(cStopTimeoutMs);
  end;
  FreeAndNil(FJobs);
end;

procedure TAtlasIdeIssuesRights.Reload(const ATarget: TAtlasTrackerTarget);
begin
  if FLink <> nil then
  begin
    FLink.Reload(ATarget);
  end;
end;

procedure TAtlasIdeIssuesRights.AccessChanged;
begin
  if FService <> nil then
  begin
    FService.AccessChanged;
  end;
end;

/// <summary>Grund, warum AIssue bei ATarget nach ARights nicht zuzuweisen ist und kein Label für den Zustand bekommt;
/// '' = frei.</summary>
function AssignLock(const ARights: IAtlasTrackerRights; const ATarget: TAtlasTrackerTarget;
  const AIssue: TAtlasTrackerIssue): string;
begin
  Result := TAtlasTrackerRightsPlan.Lock(ARights, TAtlasTrackerRightAsk.ForIssue(ATarget, AIssue.Key, AIssue.Author),
    TAtlasTrackerRightsPlan.AssignRight(ATarget));
end;

function TAtlasIdeIssuesRights.StartNeedsRight(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (FLink <> nil) and (FTracking.Sync <> nil) and
    FTracking.Sync.Enabled(FContext.ProviderOf(ATarget.Provider), ATarget) and
    TAtlasTrackerSyncPlan.UpdatesOnStart(TAtlasIdeTrackerSync.Options(ATarget), ATarget);
end;

function TAtlasIdeIssuesRights.StartLock(const ATarget: TAtlasTrackerTarget;
  const AIssue: TAtlasTrackerIssue): string;
begin
  Result := '';
  if StartNeedsRight(ATarget) then
  begin
    Result := AssignLock(FLink, ATarget, AIssue);
  end;
end;

class function TAtlasIdeIssuesRights.ReviewNeedsRight(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := TAtlasTrackerSyncPlan.UpdatesOnReview(TAtlasIdeTrackerSync.Options(ATarget), ATarget);
end;

function TAtlasIdeIssuesRights.ReviewLock(const ATarget: TAtlasTrackerTarget;
  const AIssue: TAtlasTrackerIssue): string;
begin
  Result := '';
  if ReviewNeedsRight(ATarget) then
  begin
    Result := AssignLock(FLink, ATarget, AIssue);
  end;
end;

end.
