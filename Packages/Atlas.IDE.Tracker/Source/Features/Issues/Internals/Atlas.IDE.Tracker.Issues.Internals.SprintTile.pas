/// <summary>Bereich „Sprint“ in der IDE: Quelle der Kachel, meldet der Willkommensseite Änderungen.</summary>
/// <remarks>
/// Bereich „Sprint“ in der IDE (#1277): Quelle der Kachel atlas.sprint (IAtlasSprintSource), meldet der
/// Willkommensseite Änderungen. Die Kachel selbst stellt Atlas.IDE.Tracker.Shell.Tiles bereit.
/// - Tracker wie „Meine Issues“ (Projekt des Bereichs: .atlas, sonst Zuordnung
///   #1261); Board-Zugriff wie das Fenster „Atlas-Board“ (#1272,
///   TAtlasIdeBoard.BoardsOf). Ohne Tracker bzw. Board der Hinweis mit
///   „zuordnen …“.
/// - Keine eigene Abfrage-Schleife: geladen wird beim Anzeigen des Bereichs
///   und nach jeder Abfrage von „Meine Issues“, höchstens alle 10 Minuten
///   (TAtlasMyIssues.cDueMinutes); „Jetzt abfragen“ lädt sofort, nach
///   einem Fehlschlag auch das nächste Anzeigen mit geänderten Einstellungen
///   (sie können ihn beheben). Im Hintergrund (TAtlasBackgroundJobs) mit
///   15 s für alles zusammen: aktueller Sprint, Arbeitstage (YouTrack, IAtlasTrackerWorkDays), mit
///   issues.sprint.report und Diagramm der Burndown-Bericht des Sprints
///   (YouTrack, IAtlasTrackerSprintReports) und mit issues.sprint.compare die
///   drei vorherigen Sprints.
/// - Der Bericht ersetzt nur Ist- und Ideallinie. Passt er nicht oder fehlt er,
///   bleibt ohne Meldung die eigene Rechnung aus den Karten.
/// - Zwischenspeicher neben dem Board (%LOCALAPPDATA%\Atlas\issues):
///   "&lt;TrackerId&gt;-sprint.json" (letzter Stand des aktuellen Sprints),
///   "&lt;TrackerId&gt;-workdays.json" (Arbeitstage als Text),
///   "&lt;TrackerId&gt;-sprint-report.json" (letzter Bericht) und je
///   abgeschlossenem Sprint "&lt;TrackerId&gt;-sprint-&lt;Board&gt;-&lt;Sprint&gt;.json" mit der
///   Zusammenfassung; die werden nie neu gefragt. Ohne Antwort bleibt der
///   letzte Stand mit „Stand vom … · Grund“.
/// - Mit welcomePage.sprint aus: kein Bereich, keine Abfrage.
/// - Protokoll anonym: nur Anbieter und Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SprintTile;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.SprintLoad,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Contract.SprintView,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>„Meine Issues“ auf AIssues beschränken, Beschriftung ACaption.</summary>
  TAtlasSprintFilterHook = reference to procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);

  TAtlasSprintHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Projekt des Bereichs „Meine Issues“; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Tracker dieses Projekts; Server '' ohne.</summary>
    Target: TFunc<string, TAtlasTrackerTarget>;
    /// <summary>Fenster „Atlas-Board“ (#1272).</summary>
    OpenBoard: TProc;
    Filter: TAtlasSprintFilterHook;
    CanAssign: TFunc<Boolean>;
    /// <summary>„zuordnen …“ (#1261).</summary>
    Assign: TProc;
    /// <summary>Meldungen an die Willkommensseite (gehört dem Aufrufer); nil ohne.</summary>
    Welcome: IAtlasTrackerWelcome;
  end;

  TAtlasIdeSprint = class(TInterfacedObject, IAtlasSprintSource)
  public const
    /// <summary>Kennung der Kachel; dieselbe wie früher als Bereich der Willkommensseite.</summary>
    cTileId = TAtlasTrackerTileIds.cSprint;
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts: direkt nach „Meine Issues“.</summary>
    cOrder = TAtlasTrackerTileIds.cSprintOrder;
    /// <summary>Name des Zwischenspeichers für den aktuellen Sprint bzw. die Arbeitstage.</summary>
    cCacheName = 'sprint';
    cWorkDaysName = 'workdays';
  private
    FHooks: TAtlasSprintHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FCacheFolder: string;
    FStarted: Boolean;
    /// <summary>Titel schon gemeldet, in der Sprache FTitleLanguage.</summary>
    FTitleShown: Boolean;
    FTitleLanguage: TAtlasLanguage;
    FActive: Boolean;
    FWorker: TAtlasBackgroundJobs;
    FCancel: IAtlasCiCancel;
    FGeneration: Integer;
    FLoading: Boolean;
    // Stand für den Tracker FTargetKey (Wechsel des Projekts: aus dem Zwischenspeicher neu).
    FTargetKey: string;
    FState: TAtlasSprintState;
    FLoadedTick: UInt64;
    /// <summary>Willkommensseite über die geänderte Kachel benachrichtigen.</summary>
    procedure Changed;
    /// <summary>Titel oder Schalter der Kachel geändert: der Willkommensseite melden.</summary>
    procedure UpdateTileInfo;
    /// <summary>Tracker des aktuellen Projekts in ATarget; False ohne.</summary>
    function CurrentTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Auf den Tracker ATarget umstellen; bei einem anderen Tracker gilt der Stand aus dem
    /// Zwischenspeicher, beim selben der im Speicher.</summary>
    procedure Prepare(const ATarget: TAtlasTrackerTarget);
    /// <summary>Abfrage starten, wenn sie fällig ist oder AForce gilt.</summary>
    procedure Load(AForce: Boolean);
    /// <summary>Fällige Abfrage vorbereiten; False, wenn nichts zu fragen ist.</summary>
    function Fetchable(AForce: Boolean; out AJob: TAtlasSprintJob): Boolean;
    /// <summary>Abfrage AJob im Hintergrund ausführen; AGeneration erkennt veraltete Ergebnisse.</summary>
    procedure Run(AGeneration: Integer; const AJob: TAtlasSprintJob);
    /// <summary>Ergebnis AResult für ATarget übernehmen, sofern AGeneration noch aktuell ist.</summary>
    procedure Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget; const AResult: TAtlasSprintResult);
    /// <summary>Laufende Abfrage abbrechen.</summary>
    procedure CancelLoad;
    /// <summary>Ist eine neue Abfrage fällig?</summary>
    function Due: Boolean;
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = keiner). AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(const AHooks: TAtlasSprintHooks; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Starten; die Kachel stellt die Komposition bereit.</summary>
    procedure Start;
    /// <summary>Abbrechen, Hooks lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen oder anderem Projekt: Sichtbarkeit, Titel und Inhalt neu.</summary>
    procedure Refresh;
    /// <summary>Nach einer Abfrage von „Meine Issues“ (#765): laden, wenn fällig; AForce bei „Jetzt abfragen“.
    /// </summary>
    procedure IssuesFetched(AForce: Boolean);
    /// <summary>welcomePage.sprint an?</summary>
    class function Active: Boolean; static;
    { IAtlasSprintSource }
    /// <inheritdoc/>
    function View: TAtlasSprintTile;
    /// <inheritdoc/>
    procedure Shown;
    /// <inheritdoc/>
    procedure OpenBoard;
    /// <inheritdoc/>
    procedure BrowseBoard;
    /// <inheritdoc/>
    procedure FilterIssues(ADone: Boolean);
    /// <inheritdoc/>
    procedure AssignProject;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Sprint,
  Atlas.IDE.Tracker.Issues.Internals.SprintReport,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.Internals.RequestCancel,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Sprint;

const
  cStopWaitMs = 1000;
  cLogAborted = 'Sprint: Abfrage mit %s abgebrochen';
  cLogOutcome = 'Sprint: %s, %s';

/// <summary>Grund einer fehlgeschlagenen Abfrage für die Kachel.</summary>
function ErrorText(AError: TAtlasCiFetchError): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken);
    TAtlasCiFetchError.Timeout:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorTimeout);
    TAtlasCiFetchError.Invalid, TAtlasCiFetchError.Server:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorInvalid);
  else
    Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorNetwork);
  end;
end;

{ TAtlasIdeSprint }

constructor TAtlasIdeSprint.Create(const AHooks: TAtlasSprintHooks; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FCacheFolder := ACacheFolder;
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FState.Calendar := TAtlasSprintCalendar.WorkWeek;
end;

destructor TAtlasIdeSprint.Destroy;
begin
  FWorker.Free;
  inherited;
end;

procedure TAtlasIdeSprint.Changed;
begin
  if FStarted and (FHooks.Welcome <> nil) then
  begin
    FHooks.Welcome.TileChanged(cTileId);
  end;
end;

procedure TAtlasIdeSprint.UpdateTileInfo;
begin
  if not FStarted then
  begin
    Exit;
  end;
  // Den Titel bildet die Ansicht; er hängt nur an der Sprache. Nur beim ersten Mal, nach einem Sprachwechsel
  // bzw. mit umgeschaltetem welcomePage.sprint.
  if not FTitleShown or (TAtlasStrings.Language <> FTitleLanguage) or (FActive <> Active) then
  begin
    FTitleShown := True;
    FTitleLanguage := TAtlasStrings.Language;
    FActive := Active;
    if FHooks.Welcome <> nil then
    begin
      FHooks.Welcome.TileInfoChanged(cTileId);
    end;
  end;
end;

function TAtlasIdeSprint.CurrentTarget(out ATarget: TAtlasTrackerTarget): Boolean;
var
  mProject: string;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  mProject := '';
  if Assigned(FHooks.Project) then
  begin
    mProject := FHooks.Project();
  end;
  Result := mProject <> '';
  if Result and Assigned(FHooks.Target) then
  begin
    ATarget := FHooks.Target(mProject);
  end;
end;

procedure TAtlasIdeSprint.Prepare(const ATarget: TAtlasTrackerTarget);
begin
  // Derselbe Tracker: Was im Speicher steht, ist mindestens so neu wie der Zwischenspeicher.
  if SameText(FTargetKey, ATarget.Key) then
  begin
    Exit;
  end;
  // Anderer Tracker: laufende Abfrage gilt nicht mehr, letzter Stand aus dem Zwischenspeicher.
  Inc(FGeneration);
  CancelLoad;
  FLoading := False;
  FLoadedTick := 0;
  FTargetKey := ATarget.Key;
  FState.Restore(FEnvironment.Files, FCacheFolder, ATarget, cCacheName, cWorkDaysName);
end;

/// <summary>Nach dem Bericht des Trackers fragen? Nur mit Diagramm, sonst zeigt ihn niemand.</summary>
function ReportWanted: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesSprintReport and
    TAtlasTrackerIssuesSettings.Current.IssuesSprintBurndown;
end;

procedure TAtlasIdeSprint.Load(AForce: Boolean);
var
  mJob: TAtlasSprintJob;
  mGeneration: Integer;
begin
  if not Fetchable(AForce, mJob) then
  begin
    Exit;
  end;
  Inc(FGeneration);
  mGeneration := FGeneration;
  FLoadedTick := TThread.GetTickCount64;
  // Schon mit der Frage: Auch nach einem Fehlschlag fehlen Bericht und Vergleich nicht, sonst fragte die Kachel gleich
  // wieder.
  FState.WithReport := mJob.WithReport;
  FState.WithPrevious := TAtlasTrackerIssuesSettings.Current.IssuesSprintCompare;
  if mJob.Transport = nil then
  begin
    Loaded(mGeneration, mJob.Target, TAtlasSprintResult.Failed(FState.Calendar, TAtlasCiFetchError.Unauthorized));
    Exit;
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  if not Supports(mJob.Boards, IAtlasTrackerWorkDays, mJob.WorkDays) then
  begin
    mJob.WorkDays := nil;
  end;
  if not Supports(mJob.Boards, IAtlasTrackerSprintReports, mJob.Reports) then
  begin
    mJob.Reports := nil;
  end;
  FLoading := True;
  Run(mGeneration, mJob);
  Changed;
end;

function TAtlasIdeSprint.Fetchable(AForce: Boolean; out AJob: TAtlasSprintJob): Boolean;
var
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
begin
  AJob := Default(TAtlasSprintJob);
  // welcomePage.sprint aus: keine Abfrage.
  Result := FStarted and Active and not FLoading;
  if not Result or not CurrentTarget(mTarget) or (mTarget.Server = '') then
  begin
    Exit(False);
  end;
  Prepare(mTarget);
  mProvider := nil;
  if Assigned(FHooks.Provider) then
  begin
    mProvider := FHooks.Provider(mTarget.Provider);
  end;
  AJob.Target := mTarget;
  AJob.WithReport := ReportWanted;
  AJob.Boards := TAtlasIdeBoard.BoardsOf(mProvider);
  Result := (AForce or Due) and (mProvider <> nil) and (AJob.Boards <> nil);
  if Result and Assigned(FHooks.Transport) then
  begin
    AJob.Transport := FHooks.Transport(mProvider, mTarget);
  end;
end;

procedure TAtlasIdeSprint.Run(AGeneration: Integer; const AJob: TAtlasSprintJob);
var
  mJob: TAtlasSprintJob;
  mGeneration: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeSprint;
begin
  mJob := AJob;
  mGeneration := AGeneration;
  mKeep := Self;
  mOwner := Self;
  mJob.Files := FEnvironment.Files;
  mJob.Folder := FCacheFolder;
  // Gewähltes Board behalten (das erste des Projekts, solange keins bekannt ist).
  if FState.HasSnapshot then
  begin
    mJob.BoardId := FState.Snapshot.Board.Id;
  end;
  // issues.sprint.compare aus: kein früherer Sprint wird gefragt.
  mJob.Compare := TAtlasTrackerIssuesSettings.Current.IssuesSprintCompare;
  mJob.Outcome := TAtlasSprintResult.Failed(FState.Calendar, TAtlasCiFetchError.Network);
  if not FWorker.Run(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Loaded(mGeneration, mJob.Target, mJob.Outcome);
      end;
    end) then
  begin
    Loaded(mGeneration, mJob.Target, TAtlasSprintResult.Failed(FState.Calendar, TAtlasCiFetchError.Cancelled));
  end;
end;

procedure TAtlasIdeSprint.Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget;
  const AResult: TAtlasSprintResult);
var
  mFile: string;
begin
  if AGeneration <> FGeneration then
  begin
    Exit;
  end;
  FCancel := nil;
  FLoading := False;
  if not FStarted then
  begin
    Exit;
  end;
  if AResult.Aborted <> '' then
  begin
    TAtlasGuard.Log(Format(cLogAborted, [AResult.Aborted], TFormatSettings.Invariant));
  end;
  // Anonym: Anbieter und Ergebnis; nie Adresse, Board, Sprint oder Kennungen.
  TAtlasGuard.Log(Format(cLogOutcome, [ATarget.Provider, TAtlasCiBuild.ErrorKey(AResult.Error)],
    TFormatSettings.Invariant));
  if not AResult.Succeeded then
  begin
    // Letzter Stand bleibt mit „Stand vom … · Grund“; ohne Stand der Grund allein.
    FState.Fail(AResult.Error);
    Changed;
    Exit;
  end;
  FState.Take(AResult, TAtlasSprintLoad.NowUtc);
  TAtlasTrackerBoard.Save(FEnvironment.Files, FCacheFolder, ATarget, cCacheName, FState.Snapshot);
  TAtlasSprintLoad.SaveReport(FEnvironment.Files, FCacheFolder, ATarget, FState.Report);
  if AResult.CalendarKnown then
  begin
    mFile := TAtlasTrackerBoard.CacheFile(FCacheFolder, ATarget, cWorkDaysName);
    if mFile <> '' then
    begin
      TAtlasTrackerBoard.WriteText(FEnvironment.Files, mFile, FState.Calendar.Text);
    end;
  end;
  Changed;
end;

procedure TAtlasIdeSprint.CancelLoad;
begin
  TAtlasRequestCancel.Drop(FCancel);
end;

function TAtlasIdeSprint.Due: Boolean;
begin
  Result := TAtlasSprintLoad.Due(FLoadedTick, TThread.GetTickCount64, TAtlasMyIssues.cDueMinutes,
    FState.Lacks(TAtlasTrackerIssuesSettings.Current.IssuesSprintCompare, ReportWanted));
end;

procedure TAtlasIdeSprint.Start;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  FTitleShown := False;
  UpdateTileInfo;
end;

procedure TAtlasIdeSprint.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  Inc(FGeneration);
  CancelLoad;
  FWorker.Stop(cStopWaitMs);
  // Die Hooks halten den Bereich „Meine Issues“: Stop löst den Ring.
  FHooks := Default(TAtlasSprintHooks);
end;

procedure TAtlasIdeSprint.Refresh;
begin
  if not FStarted then
  begin
    Exit;
  end;
  UpdateTileInfo;
  // Die neuen Einstellungen (Zugang, Adresse) können den Grund eines Fehlschlags beheben: gleich wieder fragen.
  if FState.Stale and not FLoading then
  begin
    FLoadedTick := 0;
  end;
  // Anderes Projekt bzw. andere Zuordnung stellt View um (Prepare).
  Changed;
end;

procedure TAtlasIdeSprint.IssuesFetched(AForce: Boolean);
begin
  Load(AForce);
end;

class function TAtlasIdeSprint.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.WelcomePageSprint;
end;

procedure TAtlasIdeSprint.Shown;
begin
  Load(False);
end;

/// <summary>Status ohne Stand: lädt noch, kein Board oder fehlgeschlagen.</summary>
function MissingStatus(const AState: TAtlasSprintState; ALoading: Boolean): TAtlasSprintTileStatus;
begin
  if ALoading or not AState.Stale then
  begin
    Result := TAtlasSprintTileStatus.Loading;
  end
  else if AState.Error = TAtlasCiFetchError.NotFound then
  begin
    Result := TAtlasSprintTileStatus.NoBoard;
  end
  else
  begin
    Result := TAtlasSprintTileStatus.Failed;
  end;
end;

/// <summary>Status nach dem Sprint der Kachel: ohne Sprint NoSprint; ohne Zeitraum (#3449) Name und Zahlen, aber
/// kein Burndown und kein Vergleich, beides braucht die Tage.</summary>
procedure SetSprintStatus(var ATile: TAtlasSprintTile);
begin
  if not ATile.Sprint.Present then
  begin
    ATile.Status := TAtlasSprintTileStatus.NoSprint;
  end
  else
  begin
    ATile.Status := TAtlasSprintTileStatus.Ready;
    ATile.Burndown := ATile.Burndown and ATile.Sprint.Known;
    ATile.Compare := ATile.Compare and ATile.Sprint.Known;
  end;
end;

function TAtlasIdeSprint.View: TAtlasSprintTile;
var
  mTarget: TAtlasTrackerTarget;
  mSettings: TAtlasTrackerIssuesValues;
  mPrevious: TArray<TAtlasSprintSummary>;
begin
  Result := Default(TAtlasSprintTile);
  if not FStarted or not Active then
  begin
    Exit;
  end;
  mSettings := TAtlasTrackerIssuesSettings.Current;
  Result.Burndown := mSettings.IssuesSprintBurndown;
  Result.Compare := mSettings.IssuesSprintCompare;
  Result.CanAssign := Assigned(FHooks.CanAssign) and FHooks.CanAssign();
  if not CurrentTarget(mTarget) then
  begin
    Result.Status := TAtlasSprintTileStatus.NoProject;
    Exit;
  end;
  if (mTarget.Server = '') or not Assigned(FHooks.Provider) or
    (TAtlasIdeBoard.BoardsOf(FHooks.Provider(mTarget.Provider)) = nil) then
  begin
    Result.Status := TAtlasSprintTileStatus.NoTracker;
    Exit;
  end;
  Prepare(mTarget);
  Result.Loading := FLoading;
  Result.Stale := FState.Stale;
  Result.Error := FState.Error;
  Result.ErrorText := ErrorText(FState.Error);
  if not FState.HasSnapshot then
  begin
    Result.Status := MissingStatus(FState, FLoading);
    Exit;
  end;
  // Ohne Vergleich keine Vorsprints (Linie, Abweichung, Velocity).
  mPrevious := nil;
  if Result.Compare then
  begin
    mPrevious := FState.Previous;
  end;
  Result.Sprint := TAtlasTrackerSprint.View(FState.Snapshot, FState.Calendar, TAtlasSprintLoad.NowUtc, mPrevious);
  if mSettings.IssuesSprintReport and FState.Report.Fits(FState.Snapshot.Board.Id, FState.Snapshot.Sprint.Id) then
  begin
    // Passt der Bericht nicht zu den Tagen, bleibt die eigene Rechnung.
    TAtlasSprintReportCurve.Apply(Result.Sprint, FState.Report);
  end;
  SetSprintStatus(Result);
end;

procedure TAtlasIdeSprint.OpenBoard;
begin
  if FStarted and Assigned(FHooks.OpenBoard) then
  begin
    FHooks.OpenBoard();
  end;
end;

procedure TAtlasIdeSprint.BrowseBoard;
begin
  if FStarted and FState.HasSnapshot and (FState.Snapshot.Page <> '') then
  begin
    FEnvironment.Shell.Open(FState.Snapshot.Page);
  end;
end;

procedure TAtlasIdeSprint.FilterIssues(ADone: Boolean);
var
  mTile: TAtlasSprintTile;
begin
  if not FStarted or not Assigned(FHooks.Filter) then
  begin
    Exit;
  end;
  mTile := View;
  if mTile.Status <> TAtlasSprintTileStatus.Ready then
  begin
    Exit;
  end;
  if ADone then
  begin
    FHooks.Filter(TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterDone, [mTile.Sprint.Name]),
      mTile.Sprint.MineDone);
  end
  else
  begin
    FHooks.Filter(TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterOpen, [mTile.Sprint.Name]),
      mTile.Sprint.MineOpen);
  end;
end;

procedure TAtlasIdeSprint.AssignProject;
begin
  if FStarted and Assigned(FHooks.Assign) then
  begin
    FHooks.Assign();
  end;
end;

end.
