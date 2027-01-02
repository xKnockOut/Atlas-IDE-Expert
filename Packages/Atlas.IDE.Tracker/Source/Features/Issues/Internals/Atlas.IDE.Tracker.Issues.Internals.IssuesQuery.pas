/// <summary>Abfrage von „Meine Issues“ beim Issue-Tracker: beim Anzeigen, mit Abstand, im Hintergrund.</summary>
/// <remarks>
/// Abfrage von „Meine Issues“ beim Issue-Tracker (aus
/// Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues gelöst, #1455): nur mit welcomePage.issues, beim
/// Anzeigen, höchstens alle 10 Minuten, im Hintergrund mit 5 s; eine Abfrage
/// zur Zeit. Ohne Token kein Netzzugriff. Dazu die Schaltflächen der Kachel,
/// die neu abfragen: „Jetzt abfragen“, „Zugang hinterlegen“, Wahl der Abfrage
/// (#1262), „Abfragen bearbeiten …“ und „zuordnen …“ (#1261).
/// Daneben hält TAtlasIdeQueryInfo die gespeicherten Suchen des Trackers
/// (#2439) und die Trefferzahl je Abfrage (#2440) aktuell.
/// Bei „Alle Tracker-Projekte“ (#1928) kommen die Projekte nacheinander dran:
/// je Fetch das erste fällige; „Jetzt abfragen“ fragt jedes einmal.
/// Für „Mir zugewiesen“ (#2645) fragt es einmal je Verbindung den Anmeldenamen,
/// solange die Meldungen (#1271) ihn nicht kennen.
/// Protokoll anonym: Anbieter, Anzahl bzw. Fehlerart.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesQuery;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Internals.IssuesStatus,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssuesTools,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryInfo,
  Atlas.IDE.Tracker.Issues.Internals.QueryInfo,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.Access;

type
  /// <summary>Eine Abfrage: was gefragt wird und (nach Execute im Hintergrund) die Antwort.</summary>
  TAtlasIssuesFetchJob = record
    Project: string;
    /// <summary>Kennung der Abfrage (TAtlasTrackerQuery.Key) für die Trefferzahl; '' = keine merken.</summary>
    QueryName: string;
    Target: TAtlasTrackerTarget;
    Provider: IAtlasTrackerProvider;
    Transports: TAtlasTrackerTransportHook;
    /// <summary>Beginn der Abfrage (UTC): Was währenddessen geschrieben wurde (Stern, #2435), kennt die Antwort nicht.
    /// </summary>
    Started: TDateTime;
    /// <summary>Nach der Liste den Anmeldenamen fragen: „Mir zugewiesen“ (#2645) braucht ihn, und er ist noch
    /// unbekannt.</summary>
    AsksLogin: Boolean;
    /// <summary>Stand des Zugangs beim Start (TAtlasIdeIssueNotify.Access): Danach gilt Me nicht mehr.</summary>
    Access: Integer;
    /// <summary>Gefragter Anmeldename; '' = nicht gefragt oder ohne Antwort.</summary>
    Me: string;
    Succeeded: Boolean;
    Issues: TArray<TAtlasTrackerIssue>;
    Error: TAtlasCiFetchError;
    /// <summary>Im Hintergrund: Token lesen und abfragen; Fehler werden zu Netzfehlern, kein Dialog.</summary>
    procedure Execute;
  end;

  TAtlasIdeIssuesQuery = class
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FStatus: TAtlasIdeIssuesStatus;
    FWorker: TAtlasWorkerSlot;
    // Bei „Alle“ nach „Jetzt abfragen“ noch zu fragen (#1928).
    FForced: TArray<string>;
    /// <summary>Hintergrundarbeit von FInfo.</summary>
    FInfoJobs: TAtlasBackgroundJobs;
    /// <summary>Die Kachel hat schon einmal gefragt.</summary>
    FShown: Boolean;
    /// <summary>Gespeicherte Suchen und Trefferzahlen (#2439, #2440).</summary>
    FInfo: TAtlasIdeQueryInfo;
    /// <summary>Übernehmen, zusätzlich filtern, bearbeiten.</summary>
    FTools: TAtlasIdeIssuesTools;
    /// <summary>Hält FTools.</summary>
    FToolsRef: IAtlasIssuesTools;
    /// <summary>Beiträge für FInfo.</summary>
    function InfoHooks: TAtlasQueryInfoHooks;
    /// <summary>Beiträge für FTools.</summary>
    function ToolsHooks: TAtlasIssuesToolsHooks;
    /// <summary>Tracker und eigene Abfragen von AProject für FInfo; False ohne Tracker.</summary>
    function InfoPlan(const AProject: string; out APlan: TAtlasQueryInfoPlan): Boolean;
    /// <summary>Gezählte Treffer AInfo zu AProject merken und zeigen.</summary>
    procedure HitsCounted(AProject: string; AInfo: TAtlasQueryInfo);
    /// <summary>Andere gespeicherte Suchen: Klappliste und Wahl neu; fehlt die gewählte, gilt die erste.</summary>
    procedure SavedChanged;
    /// <summary>Hat AProject einen vollständigen Tracker mit bekanntem Anbieter?</summary>
    function CanFetch(AProject: string): Boolean;
    /// <summary>Nächstes Projekt: zuerst die noch zu fragenden, sonst das erste fällige; nicht eingerichtete werden
    /// übergangen. False ohne.</summary>
    function NextProject(AForce: Boolean; out AProject: string; out AForced: Boolean): Boolean;
    /// <summary>Abfrage vorbereiten; False, wenn aus, ohne Transport, ohne fälliges Projekt oder wenn eine
    /// läuft.</summary>
    function Prepare(AForce: Boolean; out AJob: TAtlasIssuesFetchJob): Boolean;
    /// <summary>Gilt für das Projekt von AJob noch derselbe Tracker? Er kann während der Abfrage neu zugeordnet sein.
    /// </summary>
    function StillFits(const AJob: TAtlasIssuesFetchJob): Boolean;
    /// <summary>Ergebnis der Abfrage übernehmen und die Kachel nachziehen.</summary>
    procedure Fetched(const AJob: TAtlasIssuesFetchJob);
    /// <summary>Liste, Suchen und Zahlen gleich neu: „Jetzt abfragen“ und nach einem neuen Zugang.</summary>
    procedure FetchAnew;
    /// <summary>Fetch(False) über die Nachrichtenschleife, z. B. nach einer Abfrage.</summary>
    procedure QueueFetch;
    /// <summary>Rechte (#2437) an den Trackern der gezeigten Projekte neu lesen.</summary>
    procedure ReloadRights;
    /// <summary>Ergebnis im Hauptthread an AOwner übergeben.</summary>
    class procedure Deliver(const AKeep: IAtlasIdeIssuesActions; AOwner: TAtlasIdeIssuesQuery;
      const AJob: TAtlasIssuesFetchJob); static;
  public
    /// <summary>Abfrage über Kontext und Dienste der Sitzung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
      AStatus: TAtlasIdeIssuesStatus);
    destructor Destroy; override;
    /// <summary>Andere Einstellungen: Was sie neu zeigen, gleich holen; nichts, solange die Kachel nie zu sehen war.
    /// </summary>
    procedure SettingsChanged;
    /// <summary>Abfragen, wenn fällig (AForce: sofort).</summary>
    procedure Fetch(AForce: Boolean);
    /// <summary>Beendeten Abfrage-Thread freigeben; AWait: bis zur Zeitgrenze warten, dann an
    /// TAtlasOverdueThreads übergeben.</summary>
    procedure Release(AWait: Boolean);
    /// <summary>„Jetzt abfragen“: Liste und Sprint-Kachel sofort.</summary>
    procedure QueryNow;
    /// <summary>„Zugang hinterlegen“ für den Tracker des Bereichs, danach gleich fragen.</summary>
    procedure Credentials;
    /// <summary>Befehl Atlas.TrackerLogin: Zugang für den Tracker des aktiven Projekts.</summary>
    procedure EnterCredentialsForActive;
    /// <summary>Abfrage AKey (TAtlasTrackerQuery.Key) für das Projekt merken (#1262) und gleich fragen.</summary>
    procedure SelectQuery(const AKey: string);
    /// <summary>Dem Projekt einen Tracker zuordnen.</summary>
    procedure AssignProject;
    /// <summary>Klappliste „Abfrage“: übernehmen, zusätzlich filtern, bearbeiten.</summary>
    property Tools: IAtlasIssuesTools read FToolsRef;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.NotifyPlan,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  cLogAborted = 'Meine Issues: Abfrage beim Tracker mit %s abgebrochen';
  cLogFetched = 'Meine Issues: %s, %d Issues';
  cLogNotFetched = 'Meine Issues: %s nicht abgefragt (%s)';
  /// <summary>So lange wartet das Beenden auf das Zählen.</summary>
  cStopWaitMs = 1000;

{ TAtlasIssuesFetchJob }

procedure TAtlasIssuesFetchJob.Execute;
var
  mTransport: IAtlasCiTransport;
begin
  Issues := nil;
  Succeeded := False;
  Error := TAtlasCiFetchError.Unauthorized;
  try
    // Liest das Token aus dem Anmeldespeicher von Windows (ohne Dialog); ohne Token kein Netz.
    mTransport := nil;
    if Assigned(Transports) then
    begin
      mTransport := Transports(Provider, Target);
    end;
    if mTransport <> nil then
    begin
      Succeeded := Provider.Fetch(Target, mTransport, TAtlasMyIssues.cFetchTimeoutMs, TAtlasMyIssues.cMaxItems,
        Issues, Error);
      if Succeeded and AsksLogin then
      begin
        Me := TAtlasNotifyPlan.AskLogin('', Provider.ProbeUrl(Target), mTransport);
      end;
    end
    else
    begin
      Error := TAtlasCiFetchError.NoCredentials;
    end;
  except
    // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
    on E: Exception do
    begin
      Succeeded := False;
      Error := TAtlasCiFetchError.Network;
      TAtlasGuard.Log(Format(cLogAborted, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
  mTransport := nil;
end;

{ TAtlasIdeIssuesQuery }

constructor TAtlasIdeIssuesQuery.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
  AStatus: TAtlasIdeIssuesStatus);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FStatus := AStatus;
  FWorker := TAtlasWorkerSlot.Create(HInstance);
  FInfoJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FInfo := TAtlasIdeQueryInfo.Create(InfoHooks, FContext.Selection.Choice.Saved, FContext.Counting);
  FTools := TAtlasIdeIssuesTools.Create(FContext, ToolsHooks);
  FToolsRef := FTools;
end;

destructor TAtlasIdeIssuesQuery.Destroy;
begin
  FToolsRef := nil;
  // Zuerst die Arbeit: Ihr Ergebnis geht an FInfo.
  FInfoJobs.Free;
  FInfo.Free;
  FWorker.Free;
  inherited;
end;

function TAtlasIdeIssuesQuery.ToolsHooks: TAtlasIssuesToolsHooks;
begin
  Result.Fetch :=
    procedure
    begin
      Fetch(False);
    end;
  Result.Refresh :=
    procedure
    begin
      QueryNow;
    end;
  Result.Run := FInfoJobs.Run;
  Result.Star :=
    function(AProject: string; AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState
    begin
      Result := FServices.Stars.RowState(AProject, AIssue);
    end;
end;

function TAtlasIdeIssuesQuery.InfoHooks: TAtlasQueryInfoHooks;
begin
  Result.Projects :=
    function: TArray<string>
    begin
      Result := nil;
      if FContext.Started and TAtlasIdeIssuesTargets.Active and Assigned(FContext.Hooks.Transport) then
      begin
        Result := FContext.Selection.Projects;
      end;
    end;
  Result.Plan := InfoPlan;
  Result.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      Result := FContext.ProviderOf(AName);
    end;
  Result.Transport := FContext.TransportOf;
  Result.Run := FInfoJobs.Run;
  Result.Counted := HitsCounted;
  Result.SavedChanged := SavedChanged;
end;

function TAtlasIdeIssuesQuery.InfoPlan(const AProject: string; out APlan: TAtlasQueryInfoPlan): Boolean;
var
  mCached: TAtlasIssuesCachedTarget;
  mQuery: TAtlasTrackerQuery;
begin
  APlan := Default(TAtlasQueryInfoPlan);
  mCached := FContext.CachedTargetOf(AProject);
  APlan.Target := mCached.Target;
  APlan.Target.Query := '';
  for mQuery in mCached.Queries do
  begin
    if not mQuery.IsSaved then
    begin
      APlan.Own := APlan.Own + [mQuery];
    end;
  end;
  Result := mCached.Target.Configured;
end;

procedure TAtlasIdeIssuesQuery.HitsCounted(AProject: string; AInfo: TAtlasQueryInfo);
var
  mState: TAtlasIssuesState;
begin
  if FContext.Started then
  begin
    mState := FContext.StateOf(AProject);
    mState.CountFor(FContext.CachedTargetOf(AProject).Target);
    mState.KeepCounts(AInfo.Queries, AInfo.Counts);
    FContext.SaveState(AProject, mState);
    FContext.Changed;
  end;
end;

procedure TAtlasIdeIssuesQuery.SavedChanged;
begin
  if FContext.Started then
  begin
    FContext.ForgetTargets;
    FContext.Changed;
    // Die gewählte Suche kann umformuliert oder weg sein: dann ist ihre Liste fällig.
    QueueFetch;
  end;
end;

function TAtlasIdeIssuesQuery.CanFetch(AProject: string): Boolean;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := FContext.CachedTargetOf(AProject).Target;
  Result := mTarget.Configured and (FContext.ProviderOf(mTarget.Provider) <> nil);
end;

function TAtlasIdeIssuesQuery.NextProject(AForce: Boolean; out AProject: string; out AForced: Boolean): Boolean;
var
  mProjects: TArray<string>;
  mProject: string;
begin
  mProjects := FContext.Selection.Projects;
  if AForce then
  begin
    FForced := Copy(mProjects);
  end;
  AForced := TAtlasMyIssuesPlan.TakeWaiting(FForced, CanFetch, AProject);
  if AForced then
  begin
    Exit(True);
  end;
  for mProject in mProjects do
  begin
    if CanFetch(mProject) and TAtlasMyIssues.Due(FContext.StateOf(mProject),
      FContext.CachedTargetOf(mProject).Target, TAtlasIdeIssuesTargets.NowUtc, False) then
    begin
      AProject := mProject;
      Exit(True);
    end;
  end;
  AProject := '';
  Result := False;
end;

function TAtlasIdeIssuesQuery.Prepare(AForce: Boolean; out AJob: TAtlasIssuesFetchJob): Boolean;
var
  mCached: TAtlasIssuesCachedTarget;
  mForced: Boolean;
begin
  AJob := Default(TAtlasIssuesFetchJob);
  // welcomePage.issues aus: kein Netzzugriff. Eine Abfrage zur Zeit; die nächste kommt beim nächsten Anzeigen.
  Release(False);
  AJob.Transports := FContext.Hooks.Transport;
  AJob.Started := TAtlasIdeIssuesTargets.NowUtc;
  Result := FContext.Started and TAtlasIdeIssuesTargets.Active and Assigned(AJob.Transports) and not FWorker.Busy;
  if not Result then
  begin
    Exit;
  end;
  Result := NextProject(AForce, AJob.Project, mForced);
  if not Result then
  begin
    Exit;
  end;
  mCached := FContext.CachedTargetOf(AJob.Project);
  AJob.Target := mCached.Target;
  if mCached.QueryIndex >= 0 then
  begin
    // Zusätzlich gefiltert (#2438) ist die Liste kürzer als die Treffer der Abfrage: keine Trefferzahl.
    if FContext.Selection.ExtraOf(AJob.Project) = '' then
    begin
      AJob.QueryName := mCached.Queries[mCached.QueryIndex].Key;
    end;
  end;
  Result := TAtlasMyIssues.Due(FContext.StateOf(AJob.Project), AJob.Target, TAtlasIdeIssuesTargets.NowUtc,
    mForced);
  if Result then
  begin
    AJob.Provider := FContext.ProviderOf(AJob.Target.Provider);
    Result := AJob.Provider <> nil;
    AJob.AsksLogin := FContext.Selection.AllMode and TAtlasTrackerIssuesSettings.Current.IssuesAllTogether and
      (FServices.Notify <> nil) and (FServices.Notify.LoginOf(AJob.Target) = '');
    if AJob.AsksLogin then
    begin
      AJob.Access := FServices.Notify.Access;
    end;
  end;
end;

function TAtlasIdeIssuesQuery.StillFits(const AJob: TAtlasIssuesFetchJob): Boolean;
var
  mNow: TAtlasTrackerTarget;
begin
  mNow := FContext.CachedTargetOf(AJob.Project).Target;
  mNow.Query := AJob.Target.Query;
  Result := mNow.Key = AJob.Target.Key;
end;

procedure TAtlasIdeIssuesQuery.Fetched(const AJob: TAtlasIssuesFetchJob);
var
  mState: TAtlasIssuesState;
begin
  FContext.QueryProject := '';
  Release(False);
  if not FContext.Started then
  begin
    Exit;
  end;
  mState := FContext.StateOf(AJob.Project);
  TAtlasMyIssues.Recorded(mState, AJob.Target, AJob.Started, AJob.Succeeded, AJob.Issues,
    AJob.Error);
  // Trefferzahl für die Klappliste (#1262). Anonym: Anbieter, Anzahl bzw. Fehlerart; nie Adresse, Projekt,
  // Kennungen oder Titel.
  if AJob.Succeeded then
  begin
    if FServices.Notify <> nil then
    begin
      FServices.Notify.KeepLogin(AJob.Target, AJob.Me, AJob.Access);
    end;
    // Die späte Liste eines vorigen Trackers verwirft nicht die Zahlen des neuen.
    if StillFits(AJob) then
    begin
      mState.CountFor(AJob.Target);
      mState.ListCounted(AJob.QueryName, Length(AJob.Issues));
    end;
    // Wieder geöffnete Issues (#2127): erledigt beendete, die jetzt offen in der Liste stehen.
    if FServices.Reopened <> nil then
    begin
      FServices.Reopened.ListRecorded(AJob.Target, mState);
    end;
    TAtlasGuard.Log(Format(cLogFetched, [AJob.Target.Provider, Length(AJob.Issues)], TFormatSettings.Invariant));
  end
  else
  begin
    TAtlasGuard.Log(Format(cLogNotFetched, [AJob.Target.Provider, TAtlasCiBuild.ErrorKey(AJob.Error)],
      TFormatSettings.Invariant));
  end;
  FContext.SaveState(AJob.Project, mState);
  FStatus.Update;
  FContext.Changed;
  // Während der Abfrage eine andere Abfrage gewählt (#1262): danach deren Liste holen; sonst ist nichts fällig.
  QueueFetch;
end;

procedure TAtlasIdeIssuesQuery.QueueFetch;
var
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssuesQuery;
begin
  // Erst nach dem Ende des Abfrage-Threads (Fetch fragt nur, wenn keiner mehr läuft).
  mKeep := FContext.Actions;
  mOwner := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Fetch(False);
      end;
    end);
  // Sprint-Kachel lädt mit „Meine Issues“ (#1277), wenn fällig.
  FServices.Tiles.IssuesFetched(False);
end;

class procedure TAtlasIdeIssuesQuery.Deliver(const AKeep: IAtlasIdeIssuesActions; AOwner: TAtlasIdeIssuesQuery;
  const AJob: TAtlasIssuesFetchJob);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Tracker,
    procedure
    begin
      if AKeep <> nil then
      begin
        AOwner.Fetched(AJob);
      end;
    end);
end;

procedure TAtlasIdeIssuesQuery.Fetch(AForce: Boolean);
var
  mJob: TAtlasIssuesFetchJob;
  mKeep: IAtlasIdeIssuesActions;
  mOwner: TAtlasIdeIssuesQuery;
begin
  FShown := True;
  // Suchen und Zahlen haben eigene Fristen und einen eigenen Thread.
  FInfo.Refresh;
  if not Prepare(AForce, mJob) then
  begin
    Exit;
  end;
  FContext.QueryProject := mJob.Project;
  mKeep := FContext.Actions;
  mOwner := Self;
  FWorker.Start(TThread.CreateAnonymousThread(
    procedure
    begin
      mJob.Execute;
      if not TAtlasShutdown.Signalled then
      begin
        Deliver(mKeep, mOwner, mJob);
      end;
    end));
  FContext.Changed;
end;

procedure TAtlasIdeIssuesQuery.SettingsChanged;
begin
  if FShown then
  begin
    QueueFetch;
  end;
end;

procedure TAtlasIdeIssuesQuery.FetchAnew;
begin
  FInfo.Expire;
  Fetch(True);
  if Assigned(FContext.Hooks.Requeried) then
  begin
    FContext.Hooks.Requeried();
  end;
end;

procedure TAtlasIdeIssuesQuery.Release(AWait: Boolean);
begin
  if AWait then
  begin
    FTools.Stop;
    FInfoJobs.Stop(cStopWaitMs);
  end;
  FWorker.Release(AWait);
end;

procedure TAtlasIdeIssuesQuery.ReloadRights;
var
  mProject: string;
begin
  for mProject in FContext.Selection.Projects do
  begin
    FServices.Rights.Reload(FContext.TargetOf(mProject));
  end;
end;

procedure TAtlasIdeIssuesQuery.QueryNow;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      ReloadRights;
      FetchAnew;
      FServices.Tiles.IssuesFetched(True);
    end);
end;

procedure TAtlasIdeIssuesQuery.Credentials;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mTarget: TAtlasTrackerTarget;
      mProvider: IAtlasTrackerProvider;
    begin
      if not FContext.CanEnterCredentials then
      begin
        Exit;
      end;
      mTarget := FContext.TargetOf(FContext.Selection.CurrentProject);
      mProvider := FContext.ProviderOf(mTarget.Provider);
      if (mProvider = nil) or (mTarget.Server = '') then
      begin
        FContext.Messages.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginNoTracker));
      end
      else if FContext.Hooks.Credentials(mProvider, mTarget) then
      begin
        FetchAnew;
      end;
    end);
end;

procedure TAtlasIdeIssuesQuery.EnterCredentialsForActive;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mTarget: TAtlasTrackerTarget;
      mProvider: IAtlasTrackerProvider;
    begin
      if not FContext.CanEnterCredentials then
      begin
        Exit;
      end;
      mProvider := FContext.ActiveTarget(mTarget);
      if mProvider = nil then
      begin
        FContext.Messages.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginNoTracker));
      end
      else if FContext.Hooks.Credentials(mProvider, mTarget) then
      begin
        FetchAnew;
      end;
    end);
end;

procedure TAtlasIdeIssuesQuery.SelectQuery(const AKey: string);
var
  mProject: string;
  mState: TAtlasIssuesState;
  mChanged: Boolean;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  // Bei „Alle“ (#1928) für jedes Tracker-Projekt, sonst nur für das gezeigte.
  mChanged := False;
  for mProject in FContext.Selection.Projects do
  begin
    mState := FContext.StateOf(mProject);
    if SameText(mState.Selected, AKey) then
    begin
      Continue;
    end;
    // Je Projekt gemerkt; das neue Ziel (andere Abfrage) ist sofort fällig, unabhängig von DueMinutes.
    mState.Selected := AKey;
    FContext.SaveState(mProject, mState);
    FContext.ForgetTarget(mProject);
    mChanged := True;
  end;
  if mChanged then
  begin
    FContext.Changed;
    Fetch(False);
  end;
end;

procedure TAtlasIdeIssuesQuery.AssignProject;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mProject: string;
      mAssign: TProc<string>;
    begin
      mProject := FContext.Selection.CurrentProject;
      mAssign := FContext.Hooks.AssignProject;
      if not FContext.CanAssign or (mProject = '') or not Assigned(mAssign) then
      begin
        Exit;
      end;
      // Die geöffnete .groupproj, wenn das Projekt darin ist, sonst die .dproj (wie „Aktuelles Projekt hinzufügen“).
      mAssign(TAtlasTrackerProjects.CurrentMatch(mProject, TAtlasIdeFiles.GroupOfProject(mProject)));
      // Nach dem Dialog gilt die neue Zuordnung sofort.
      FContext.ForgetTargets;
      FContext.Changed;
      Fetch(False);
    end);
end;

end.
