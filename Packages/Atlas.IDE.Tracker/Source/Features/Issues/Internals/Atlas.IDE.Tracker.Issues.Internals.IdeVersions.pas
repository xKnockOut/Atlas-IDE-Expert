/// <summary>Versionen in der IDE: Quelle der Kachel „Versionen“ und des Abschnitts im Fenster „Atlas-Board“.</summary>
/// <remarks>
/// Eine Klasse, zwei Instanzen (Atlas.IDE.Tracker.Issues.Internals.IssuesTiles): Die Kachel zeigt den Tracker des
/// Projekts aus „Meine Issues“, das Board den des aktiven Projekts der IDE. Den Unterschied macht nur der Haken Target.
/// - Stand und Abfrage liegen in Atlas.IDE.Tracker.Issues.Internals.VersionsQuery, geschrieben wird nur über
///   Atlas.IDE.Tracker.Issues.Internals.VersionRelease (mit Rückfrage).
/// - Ein Auftrag hält Projekt, Stand und Version vom Klick fest: Ein Projektwechsel während des Dialogs ändert ihn
///   nicht.
/// - Offene Issues einer Version: Abfrage beim Tracker, höchstens cMaxOpen, dann als Filter in „Meine Issues“. Zeigt
///   der Bereich das Projekt nicht oder ist er aus, die Suchseite der Version im Browser.
/// - Nach Stop bewirkt keine Antwort und kein Klick mehr etwas.
/// - Protokoll anonym: nur Anbieter und Ergebnis.
/// Hauptthread; ohne Open Tools API und VCL.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeVersions;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.IDE.Tracker.Issues.Internals.VersionsQuery,
  Atlas.IDE.Tracker.Issues.Internals.VersionRelease,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>„Meine Issues“ auf AIssues beschränken, Beschriftung ACaption.</summary>
  TAtlasTrackerVersionFilterHook = reference to procedure(const ACaption: string;
    const AIssues: TArray<TAtlasTrackerIssue>);

  /// <summary>Was die Quelle vom Besitzer braucht; jedes Feld darf fehlen. Stop löst sie.</summary>
  TAtlasTrackerVersionHooks = record
    /// <summary>Projekt, Zugang und Schalter der Ansicht.</summary>
    Query: TAtlasTrackerVersionQueryHooks;
    /// <summary>Zeigt „Meine Issues“ genau dieses Projekt und kann es filtern? nil = nein.</summary>
    CanFilter: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>Offene Issues in „Meine Issues“ zeigen.</summary>
    Filter: TAtlasTrackerVersionFilterHook;
    /// <summary>„zuordnen …“ möglich?</summary>
    CanAssign: TFunc<Boolean>;
    /// <summary>„zuordnen …“.</summary>
    Assign: TProc;
    /// <summary>Rechte im Tracker; ohne Haken oder Dienst ist nichts gesperrt.</summary>
    Rights: TFunc<IAtlasTrackerRights>;
    /// <summary>Titel oder Schalter der Ansicht geändert.</summary>
    InfoChanged: TProc;
    /// <summary>Atlas hat im Tracker geschrieben: Invalidate für jede Ansicht rufen, dann neu laden.</summary>
    Updated: TProc;
  end;

  /// <summary>Offene Issues einer Version aus dem Hintergrund.</summary>
  TAtlasTrackerVersionOpenJob = record
  public const
    /// <summary>Höchstens so viele offene Issues zeigt der Filter in „Meine Issues“.</summary>
    cMaxOpen = 100;
  public
    /// <summary>Anbieter des Trackers.</summary>
    Provider: IAtlasTrackerProvider;
    /// <summary>Transport; nach Execute frei.</summary>
    Transport: IAtlasCiTransport;
    /// <summary>Projekt mit der Abfrage „offen in dieser Version“.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Version vom Klick.</summary>
    Version: TAtlasTrackerVersion;
    /// <summary>Issues gilt.</summary>
    Succeeded: Boolean;
    /// <summary>Gefundene Issues.</summary>
    Issues: TArray<TAtlasTrackerIssue>;
    /// <summary>Grund ohne Erfolg.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Klasse einer Ausnahme (für das Protokoll); '' sonst.</summary>
    Aborted: string;
    /// <summary>Läuft im Hintergrund und lässt keine Ausnahme durch.</summary>
    procedure Execute;
  end;

  /// <summary>Quelle der Versionen für eine Ansicht.</summary>
  TAtlasIdeVersions = class(TInterfacedObject, IAtlasTrackerVersionsSource)
  private
    FHooks: TAtlasTrackerVersionHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FStarted: Boolean;
    FWorker: TAtlasBackgroundJobs;
    FQuery: TAtlasIdeVersionQuery;
    FQueryRef: IInterface;
    FRelease: TAtlasTrackerVersionRelease;
    FReleaseRef: IInterface;
    /// <summary>Projekt des laufenden bzw. letzten Schreibauftrags.</summary>
    FReleaseTarget: TAtlasTrackerTarget;
    /// <summary>„Verschiebe 50 von 120 …“; '' ohne.</summary>
    FProgress: string;
    /// <summary>Abfrage der offenen Issues einer Version.</summary>
    FOpen: TAtlasBoardLoadRun;
    FOpenCancel: IAtlasCiCancel;
    /// <summary>Sprache, Schalter und Art, mit denen InfoChanged zuletzt gemeldet wurde.</summary>
    FInfo: string;
    /// <summary>Neu zeichnen lassen.</summary>
    procedure Changed;
    /// <summary>Titel oder Schalter geändert: melden.</summary>
    procedure UpdateInfo;
    /// <summary>Atlas hat im Projekt FReleaseTarget geschrieben.</summary>
    procedure Written;
    /// <summary>Version zur Zeile AId des Projekts ATarget; False, wenn es sie nicht (mehr) gibt oder die Zeile noch
    /// von einem anderen Projekt stammt.</summary>
    function VersionOf(const AId: string; out ATarget: TAtlasTrackerTarget;
      out AVersion: TAtlasTrackerVersion): Boolean;
    /// <summary>Auftrag zur Version AId; ohne Token meldet er das und liefert False.</summary>
    function StepOf(const AId: string; out AStep: TAtlasTrackerVersionStep): Boolean;
    /// <summary>Laufende Abfrage offener Issues abbrechen.</summary>
    procedure CancelOpen;
    /// <summary>Offene Issues zu AStep im Hintergrund holen.</summary>
    procedure FetchOpen(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Offene Issues aus AJob zeigen, sofern AGeneration noch zählt und das Projekt noch gezeigt
    /// wird.</summary>
    procedure Opened(AGeneration: Integer; const AJob: TAtlasTrackerVersionOpenJob);
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = keiner). AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(const AHooks: TAtlasTrackerVersionHooks; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    /// <summary>Stop, falls noch nicht geschehen.</summary>
    destructor Destroy; override;
    /// <summary>Starten; gefragt wird erst nach Shown.</summary>
    procedure Start;
    /// <summary>Abbrechen, kurz warten, Haken lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Einstellungen oder Projekt geändert.</summary>
    procedure Refresh;
    /// <summary>„Meine Issues“ hat abgefragt; AForce bei „Jetzt abfragen“ und nach eigenen Änderungen.</summary>
    procedure IssuesFetched(AForce: Boolean);
    /// <summary>Rechte gelesen oder issues.rights umgestellt: Sperren neu zeigen.</summary>
    procedure RightsChanged;
    /// <summary>Atlas hat Versionen oder Issues geändert: Die nächste Abfrage darf sofort.</summary>
    procedure Invalidate;
    /// <summary>Wege des Schreibablaufs in diese Quelle; sie halten sie nicht, Stop löst sie.</summary>
    function ReleaseHooks: TAtlasTrackerVersionReleaseHooks;
    /// <summary>welcomePage.versions an?</summary>
    class function Active: Boolean; static;
    { IAtlasShownSource }
    /// <inheritdoc/>
    procedure Shown;
    { IAtlasTrackerVersionsSource }
    /// <inheritdoc/>
    function View: TAtlasTrackerVersionsView;
    /// <inheritdoc/>
    procedure ShowOpen(const AId: string);
    /// <inheritdoc/>
    procedure ShowMenu(const AId: string; const APoint: TPoint);
    /// <inheritdoc/>
    procedure Release(const AId: string);
    /// <inheritdoc/>
    procedure MoveOpen(const AId: string);
    /// <inheritdoc/>
    procedure CancelMove;
    /// <inheritdoc/>
    procedure Browse;
    /// <inheritdoc/>
    procedure AssignProject;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.VersionMover,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad,
  Atlas.IDE.Tracker.Issues.Internals.VersionsPlan,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
{$SCOPEDENUMS ON}
  /// <summary>Befehle im Kontextmenü einer Version.</summary>
  TVersionCommand = (Open, Release, Move, Cancel, Browse);
{$SCOPEDENUMS OFF}

const
  /// <summary>So lange wartet Stop höchstens auf den Hintergrund.</summary>
  cStopWaitMs = 1000;
  cLogAborted = 'Versionen: offene Issues mit %s abgebrochen'; // german-ok: Diagnoseprotokoll
  cLogOutcome = 'Versionen: %s, offene Issues, %s';
  /// <summary>Gesperrter Eintrag im Menü: Befehl und Grund.</summary>
  cLockedEntry = '%s – %s';

/// <summary>Warum Zahlen fehlen. Zeitlimit heißt hier auch: Der Tracker hat geantwortet, aber noch gezählt.</summary>
function CountsErrorText(AError: TAtlasCiFetchError): string;
begin
  if AError = TAtlasCiFetchError.Timeout then
  begin
    Result := TAtlasVersionMessages.Text(TAtlasVersionMessageId.CountsLate);
  end
  else
  begin
    Result := TAtlasVersionMessages.ReadError(AError);
  end;
end;

/// <summary>Was die Ansicht zum Stand AState zeigt; ALoading: Eine Abfrage läuft.</summary>
function StatusOf(const AState: TAtlasTrackerVersionState; ALoading: Boolean): TAtlasTrackerVersionsStatus;
begin
  if AState.Error = TAtlasCiFetchError.NotFound then
  begin
    Result := TAtlasTrackerVersionsStatus.NoField;
  end
  else if AState.HasSnapshot and (AState.Snapshot.Versions = nil) then
  begin
    Result := TAtlasTrackerVersionsStatus.NoVersions;
  end
  else if AState.HasSnapshot then
  begin
    Result := TAtlasTrackerVersionsStatus.Ready;
  end
  else if AState.Stale and not ALoading then
  begin
    Result := TAtlasTrackerVersionsStatus.Failed;
  end
  else
  begin
    Result := TAtlasTrackerVersionsStatus.Loading;
  end;
end;

/// <summary>Beschriftung des Befehls „verschieben“; '' ohne offene Issues oder ohne bekannte Zahl.</summary>
function MoveTextOf(AOpen: Integer): string;
begin
  Result := '';
  if AOpen = 1 then
  begin
    Result := TAtlasVersionMessages.Text(TAtlasVersionMessageId.MoveCaptionOne);
  end
  else if AOpen > 1 then
  begin
    Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveCaption, [AOpen]);
  end;
end;

/// <summary>Beschriftung des Filters in „Meine Issues“ für ACount gelesene Issues von AVersion.</summary>
function FilterCaption(const AVersion: TAtlasTrackerVersion; ACount: Integer): string;
begin
  // Unter der Grenze sind es alle, auch wenn die Version mehr zählt: GitHub zählt Pull Requests mit.
  if ACount < TAtlasTrackerVersionOpenJob.cMaxOpen then
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterVersion, [AVersion.Name]);
  end
  else if AVersion.Counts.Open > ACount then
  begin
    Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.FilterCapped, [AVersion.Name, ACount,
      AVersion.Counts.Open]);
  end
  else if AVersion.Counts.Open < 0 then
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterFirst, [AVersion.Name, ACount]);
  end
  else
  begin
    Result := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesFilterVersion, [AVersion.Name]);
  end;
end;

{ TAtlasTrackerVersionOpenJob }

procedure TAtlasTrackerVersionOpenJob.Execute;
begin
  try
    Succeeded := Provider.Fetch(Target, Transport, TAtlasTrackerBoard.cTimeoutMs, TAtlasTrackerVersionOpenJob.cMaxOpen,
      Issues,
      Error);
  except
    // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten; der Hauptthread schreibt die Klasse ins Protokoll.
    on E: Exception do
    begin
      Succeeded := False;
      Error := TAtlasCiFetchError.Network;
      Aborted := E.ClassName;
    end;
  end;
  Transport := nil;
end;

{ TAtlasIdeVersions }

constructor TAtlasIdeVersions.Create(const AHooks: TAtlasTrackerVersionHooks; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FQuery := TAtlasIdeVersionQuery.Create(AHooks.Query, ACacheFolder, FWorker, AEnvironment.Files);
  FQueryRef := FQuery;
  FRelease := TAtlasTrackerVersionRelease.Create(ReleaseHooks, AEnvironment);
  FReleaseRef := FRelease;
end;

destructor TAtlasIdeVersions.Destroy;
begin
  Stop;
  FWorker.Free;
  inherited;
end;

procedure TAtlasIdeVersions.Start;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  UpdateInfo;
end;

procedure TAtlasIdeVersions.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  // Zuerst der Schreibablauf: Er könnte noch einen Dialog zeigen.
  FRelease.Stop;
  CancelOpen;
  FQuery.Stop;
  FWorker.Stop(cStopWaitMs);
  FProgress := '';
  // Die Haken halten den Besitzer: Stop löst den Ring.
  FHooks := Default(TAtlasTrackerVersionHooks);
end;

procedure TAtlasIdeVersions.Changed;
begin
  TAtlasCalls.Call(FHooks.Query.Changed);
end;

/// <summary>Versionen oder Meilensteine: Art des Projekts, das AQuery zeigt.</summary>
function ShownKind(AQuery: TAtlasIdeVersionQuery): TAtlasTrackerVersionKind;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerVersionKind.Version;
  if AQuery.Current(mTarget) then
  begin
    Result := TAtlasTrackerVersionLoad.KindOf(mTarget.Provider);
  end;
end;

procedure TAtlasIdeVersions.UpdateInfo;
var
  mInfo: string;
begin
  // Den Titel bildet die Ansicht aus Sprache und Art.
  mInfo := Format('%d/%d/%d', [Ord(TAtlasStrings.Language), Ord(FQuery.Active), Ord(ShownKind(FQuery))],
    TFormatSettings.Invariant);
  if (mInfo <> FInfo) and Assigned(FHooks.InfoChanged) then
  begin
    FInfo := mInfo;
    FHooks.InfoChanged();
  end;
end;

procedure TAtlasIdeVersions.Refresh;
begin
  if FStarted then
  begin
    UpdateInfo;
    FQuery.Refresh;
  end;
end;

procedure TAtlasIdeVersions.IssuesFetched(AForce: Boolean);
begin
  if FStarted then
  begin
    FQuery.IssuesFetched(AForce);
  end;
end;

procedure TAtlasIdeVersions.RightsChanged;
begin
  if FStarted then
  begin
    Changed;
  end;
end;

procedure TAtlasIdeVersions.Invalidate;
begin
  FQuery.Invalidate;
end;

procedure TAtlasIdeVersions.Shown;
begin
  if FStarted then
  begin
    FQuery.Shown;
  end;
end;

class function TAtlasIdeVersions.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.WelcomePageVersions;
end;

/// <summary>ADone, danach AChanged (neu zeichnen). Hält AOwner, bis die Rückmeldung zu Ende ist: ADone zeigt Dialoge,
/// und währenddessen kann das Modul gehen.</summary>
function KeptDone(const AOwner: IInterface; const ADone, AChanged: TProc): TProc;
var
  mKeep: IInterface;
  mDone, mChanged: TProc;
begin
  mKeep := AOwner;
  mDone := ADone;
  mChanged := AChanged;
  Result :=
    procedure
    begin
      try
        mDone();
      finally
        if mKeep <> nil then
        begin
          mChanged();
        end;
      end;
    end;
end;

function TAtlasIdeVersions.ReleaseHooks: TAtlasTrackerVersionReleaseHooks;
var
  mOwner: TAtlasIdeVersions;
begin
  mOwner := Self;
  Result := Default(TAtlasTrackerVersionReleaseHooks);
  Result.Mover :=
    function(ATarget: TAtlasTrackerTarget): TAtlasTrackerVersionMover
    begin
      Result := TAtlasTrackerVersionMoves.Through(mOwner.FQuery.ProviderOf(ATarget));
    end;
  Result.Rights := FHooks.Rights;
  Result.Run :=
    function(AWork, ADone: TProc): Boolean
    begin
      Result := mOwner.FWorker.Run(AWork, KeptDone(mOwner, ADone,
        procedure
        begin
          mOwner.Changed;
        end));
      // Die Befehle sind jetzt gesperrt.
      mOwner.Changed;
    end;
  Result.Progress :=
    procedure(AText: string)
    begin
      mOwner.FProgress := AText;
      mOwner.Changed;
    end;
  Result.Written :=
    procedure
    begin
      mOwner.Written;
    end;
  Result.Removed :=
    procedure(AId: string)
    begin
      mOwner.FQuery.Remove(mOwner.FReleaseTarget, AId);
    end;
end;

procedure TAtlasIdeVersions.Written;
begin
  if not FStarted then
  begin
    Exit;
  end;
  // Auch wenn inzwischen ein anderes Projekt gezeigt wird: Die Datei des geänderten ist überholt.
  FQuery.Remove(FReleaseTarget, '');
  TAtlasCalls.Call(FHooks.Updated);
end;

/// <summary>Version AVersion von ATarget fertig zum Zeichnen; Art und Sperren aus ASnapshot und ARelease.</summary>
function RowOf(const ASnapshot: TAtlasTrackerVersionSnapshot; ARelease: TAtlasTrackerVersionRelease;
  const ATarget: TAtlasTrackerTarget; const AVersion: TAtlasTrackerVersion): TAtlasTrackerVersionRow;
const
  cReleaseIds: array[TAtlasTrackerVersionKind] of TAtlasVersionMessageId = (TAtlasVersionMessageId.ReleaseCaption,
    TAtlasVersionMessageId.CloseCaption);
begin
  Result := Default(TAtlasTrackerVersionRow);
  Result.Id := TAtlasTrackerVersionPlan.RowId(ATarget, AVersion.Id);
  Result.Name := AVersion.Name;
  Result.ReleaseDate := AVersion.ReleaseDate;
  Result.Counts := AVersion.Counts;
  Result.ReleaseText := TAtlasVersionMessages.Fmt(cReleaseIds[ASnapshot.Kind], [AVersion.Name]);
  Result.ReleaseLocked := ARelease.ReleaseLocked(ATarget);
  Result.MoveText := MoveTextOf(AVersion.Counts.Open);
  if Result.MoveText <> '' then
  begin
    Result.MoveLocked := ARelease.MoveLocked(ATarget, ASnapshot);
  end;
  if ARelease.Busy then
  begin
    Result.ReleaseLocked := TAtlasVersionMessages.Text(TAtlasVersionMessageId.LockedBusy);
    Result.MoveLocked := Result.ReleaseLocked;
  end;
end;

/// <summary>Stand AState in AView: Art, Alter, Gründe und Status; ALoading: Die Versionen werden gerade
/// gefragt.</summary>
procedure AddState(const AState: TAtlasTrackerVersionState; ALoading: Boolean; var AView: TAtlasTrackerVersionsView);
begin
  if AState.HasSnapshot then
  begin
    AView.Kind := AState.Snapshot.Kind;
  end;
  AView.Stale := AState.Stale;
  AView.Fetched := AState.Snapshot.Fetched;
  AView.Status := StatusOf(AState, ALoading);
  if AView.Status <> TAtlasTrackerVersionsStatus.NoField then
  begin
    AView.ErrorText := TAtlasVersionMessages.ReadError(AState.Error);
  end;
  if AState.Snapshot.CountsError <> TAtlasCiFetchError.None then
  begin
    AView.CountsText := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.CountsMissing,
      [CountsErrorText(AState.Snapshot.CountsError)]);
  end;
end;

function TAtlasIdeVersions.View: TAtlasTrackerVersionsView;
var
  mTarget: TAtlasTrackerTarget;
  mVersions: TArray<TAtlasTrackerVersion>;
  mIndex: Integer;
begin
  Result := Default(TAtlasTrackerVersionsView);
  if not FStarted or not FQuery.Active then
  begin
    Exit;
  end;
  Result.CanAssign := Assigned(FHooks.CanAssign) and FHooks.CanAssign();
  if not FQuery.Current(mTarget) then
  begin
    Exit;
  end;
  Result.Kind := TAtlasTrackerVersionLoad.KindOf(mTarget.Provider);
  if (FQuery.AccessOf(mTarget) = nil) or (FQuery.ProviderOf(mTarget) = nil) then
  begin
    Result.Status := TAtlasTrackerVersionsStatus.NoTracker;
    Exit;
  end;
  AddState(FQuery.State, FQuery.Loading, Result);
  Result.Loading := FQuery.Loading or FOpen.Loading;
  Result.Progress := FProgress;
  if Result.Status = TAtlasTrackerVersionsStatus.Ready then
  begin
    mVersions := FQuery.State.Snapshot.Versions;
    SetLength(Result.Rows, Length(mVersions));
    for mIndex := 0 to High(mVersions) do
    begin
      Result.Rows[mIndex] := RowOf(FQuery.State.Snapshot, FRelease, mTarget, mVersions[mIndex]);
    end;
    Result.More := FQuery.State.Snapshot.More;
  end;
end;

function TAtlasIdeVersions.VersionOf(const AId: string; out ATarget: TAtlasTrackerTarget;
  out AVersion: TAtlasTrackerVersion): Boolean;
var
  mPrefix: string;
  mIndex: Integer;
begin
  AVersion := Default(TAtlasTrackerVersion);
  Result := FStarted and FQuery.Active and FQuery.Current(ATarget) and FQuery.State.HasSnapshot;
  if not Result then
  begin
    Exit;
  end;
  mPrefix := TAtlasTrackerVersionPlan.RowId(ATarget, '');
  if not AId.StartsWith(mPrefix) then
  begin
    // Das Projekt hat gewechselt, ohne dass jemand neu gezeichnet hat: nichts tun, nur die richtigen Zeilen zeigen.
    Changed;
    Exit(False);
  end;
  mIndex := FQuery.State.Snapshot.IndexOf(AId.Substring(Length(mPrefix)));
  Result := mIndex >= 0;
  if Result then
  begin
    AVersion := FQuery.State.Snapshot.Versions[mIndex];
  end;
end;

function TAtlasIdeVersions.StepOf(const AId: string; out AStep: TAtlasTrackerVersionStep): Boolean;
var
  mTarget: TAtlasTrackerTarget;
begin
  AStep := Default(TAtlasTrackerVersionStep);
  Result := VersionOf(AId, mTarget, AStep.Version);
  if not Result then
  begin
    Exit;
  end;
  AStep.Access := FQuery.AccessOf(mTarget);
  AStep.Snapshot := FQuery.State.Snapshot;
  AStep.Call := TAtlasTrackerCall.Create(mTarget, FQuery.TransportOf(mTarget), TAtlasTrackerVersionLoad.cTimeoutMs);
  Result := (AStep.Access <> nil) and (AStep.Call.Transport <> nil);
  if not Result then
  begin
    FEnvironment.Views.Prompts.Warn(TAtlasVersionMessages.ReadError(TAtlasCiFetchError.Unauthorized));
  end;
end;

/// <summary>Lassen sich die Issues von ATarget über AHooks in „Meine Issues“ zeigen?</summary>
function Filterable(const AHooks: TAtlasTrackerVersionHooks; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := Assigned(AHooks.Filter) and Assigned(AHooks.CanFilter) and AHooks.CanFilter(ATarget);
end;

procedure TAtlasIdeVersions.CancelOpen;
begin
  FOpen.Next;
  TAtlasCiCancels.Cancel(FOpenCancel);
  FOpenCancel := nil;
end;

procedure TAtlasIdeVersions.ShowOpen(const AId: string);
var
  mTarget: TAtlasTrackerTarget;
  mVersion: TAtlasTrackerVersion;
  mStep: TAtlasTrackerVersionStep;
begin
  if not VersionOf(AId, mTarget, mVersion) then
  begin
    Exit;
  end;
  if not Filterable(FHooks, mTarget) then
  begin
    TAtlasIssuePreview.Browse(FEnvironment.Shell, mVersion.Page);
    Exit;
  end;
  if StepOf(AId, mStep) then
  begin
    FetchOpen(mStep);
  end;
end;

procedure TAtlasIdeVersions.FetchOpen(const AStep: TAtlasTrackerVersionStep);
var
  mJob: TAtlasTrackerVersionOpenJob;
  mGeneration: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeVersions;
begin
  CancelOpen;
  mJob := Default(TAtlasTrackerVersionOpenJob);
  mJob.Target := AStep.Call.Target;
  mJob.Target.Query := AStep.Access.OpenQuery(AStep.Snapshot.Field, AStep.Version);
  if mJob.Target.Query = '' then
  begin
    // Die Suche kann die Version nicht nennen; ihre Seite zeigt die Issues trotzdem.
    TAtlasIssuePreview.Browse(FEnvironment.Shell, AStep.Version.Page);
    Changed;
    Exit;
  end;
  mGeneration := FOpen.Generation;
  mKeep := Self;
  mOwner := Self;
  mJob.Provider := FQuery.ProviderOf(AStep.Call.Target);
  mJob.Transport := AStep.Call.Transport;
  mJob.Version := AStep.Version;
  mJob.Error := TAtlasCiFetchError.Cancelled;
  if not Supports(mJob.Transport, IAtlasCiCancel, FOpenCancel) then
  begin
    FOpenCancel := nil;
  end;
  FOpen.Started;
  if not FWorker.Run(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Opened(mGeneration, mJob);
      end;
    end) then
  begin
    Opened(mGeneration, mJob);
  end;
  Changed;
end;

procedure TAtlasIdeVersions.Opened(AGeneration: Integer; const AJob: TAtlasTrackerVersionOpenJob);
var
  mAsked, mShown: TAtlasTrackerTarget;
begin
  if not FStarted or not FOpen.Answered(AGeneration) then
  begin
    Exit;
  end;
  FOpenCancel := nil;
  if AJob.Aborted <> '' then
  begin
    TAtlasGuard.Log(Format(cLogAborted, [AJob.Aborted], TFormatSettings.Invariant));
  end;
  TAtlasGuard.Log(Format(cLogOutcome, [AJob.Target.Provider, TAtlasCiBuild.ErrorKey(AJob.Error)],
    TFormatSettings.Invariant));
  Changed;
  mAsked := AJob.Target;
  mAsked.Query := '';
  // Inzwischen ein anderes Projekt: Dessen Liste nicht mit fremden Issues füllen.
  if not FQuery.Current(mShown) or (mShown.Key <> mAsked.Key) then
  begin
    Exit;
  end;
  if not AJob.Succeeded then
  begin
    FEnvironment.Views.Prompts.Warn(TAtlasVersionMessages.ReadError(AJob.Error));
  end
  else if AJob.Issues = nil then
  begin
    FEnvironment.Views.Prompts.Inform(TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveNoIssues,
      [AJob.Version.Name]));
  end
  else if Filterable(FHooks, mAsked) then
  begin
    FHooks.Filter(FilterCaption(AJob.Version, Length(AJob.Issues)), AJob.Issues);
  end
  else
  begin
    // „Meine Issues“ zeigt inzwischen ein anderes Projekt.
    TAtlasIssuePreview.Browse(FEnvironment.Shell, AJob.Version.Page);
  end;
end;

/// <summary>Öffnet APage über AShell im Browser.</summary>
function PageOpener(const AShell: IAtlasTrackerShell; const APage: string): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIssuePreview.Browse(AShell, APage);
    end;
end;

/// <summary>Klick auf ACommand für die Version AId, „Im Browser öffnen“ über ABrowse (sonst nil); der Eintrag hält
/// AOwner, solange das Menü steht.</summary>
function CommandClick(AOwner: TAtlasIdeVersions; ACommand: TVersionCommand; const AId: string;
  const ABrowse: TProc): TProc;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeVersions;
  mCommand: TVersionCommand;
  mId: string;
  mBrowse: TProc;
begin
  mKeep := AOwner;
  mOwner := AOwner;
  mCommand := ACommand;
  mId := AId;
  mBrowse := ABrowse;
  Result :=
    procedure
    begin
      if mKeep = nil then
      begin
        Exit;
      end;
      case mCommand of
        TVersionCommand.Open:
          mOwner.ShowOpen(mId);
        TVersionCommand.Release:
          mOwner.Release(mId);
        TVersionCommand.Move:
          mOwner.MoveOpen(mId);
        TVersionCommand.Cancel:
          mOwner.CancelMove;
        TVersionCommand.Browse:
          mBrowse();
      end;
    end;
end;

/// <summary>Eintrag ACaption; mit ALocked gesperrt und mit dem Grund dahinter. „&amp;“ aus Namen bleibt
/// lesbar.</summary>
function CommandEntry(const ACaption, ALocked: string; const AClick: TProc): TAtlasTrackerMenuEntry;
begin
  if ALocked = '' then
  begin
    Result := TAtlasTrackerMenuEntry.Make(ACaption.Replace('&', '&&'), AClick);
  end
  else
  begin
    Result := TAtlasTrackerMenuEntry.Make(Format(cLockedEntry, [ACaption, ALocked]).Replace('&', '&&'), nil);
  end;
end;

procedure TAtlasIdeVersions.ShowMenu(const AId: string; const APoint: TPoint);
var
  mTarget: TAtlasTrackerTarget;
  mVersion: TAtlasTrackerVersion;
  mRow: TAtlasTrackerVersionRow;
  mEntries: TAtlasTrackerMenuEntries;
begin
  if not VersionOf(AId, mTarget, mVersion) then
  begin
    Exit;
  end;
  mRow := RowOf(FQuery.State.Snapshot, FRelease, mTarget, mVersion);
  mEntries := [CommandEntry(TAtlasVersionMessages.Text(TAtlasVersionMessageId.MenuOpen), '',
    CommandClick(Self, TVersionCommand.Open, AId, nil)), TAtlasTrackerMenuEntry.Line,
    CommandEntry(mRow.ReleaseText, mRow.ReleaseLocked, CommandClick(Self, TVersionCommand.Release, AId, nil))];
  if mRow.MoveText <> '' then
  begin
    mEntries := mEntries + [CommandEntry(mRow.MoveText, mRow.MoveLocked,
      CommandClick(Self, TVersionCommand.Move, AId, nil))];
  end;
  if FProgress <> '' then
  begin
    mEntries := mEntries + [CommandEntry(TAtlasVersionMessages.Text(TAtlasVersionMessageId.MenuCancelMove), '',
      CommandClick(Self, TVersionCommand.Cancel, AId, nil))];
  end;
  if mVersion.Page <> '' then
  begin
    mEntries := mEntries + [TAtlasTrackerMenuEntry.Line,
      CommandEntry(TAtlasVersionMessages.Text(TAtlasVersionMessageId.MenuBrowse), '',
      CommandClick(Self, TVersionCommand.Browse, AId, PageOpener(FEnvironment.Shell, mVersion.Page)))];
  end;
  FEnvironment.Views.Host.PopupMenu(mEntries, APoint);
end;

procedure TAtlasIdeVersions.Release(const AId: string);
var
  mStep: TAtlasTrackerVersionStep;
  mKeep: IInterface;
begin
  if FStarted and not FRelease.Busy and StepOf(AId, mStep) then
  begin
    // Während der Rückfrage kann das Modul gehen.
    mKeep := Self;
    FReleaseTarget := mStep.Call.Target;
    FRelease.Release(mStep);
    // „Nein“: Was während der Frage gezeichnet wurde, ist noch gesperrt. Läuft die Arbeit, meldet sie sich selbst.
    if (mKeep <> nil) and FStarted and not FRelease.Busy then
    begin
      Changed;
    end;
  end;
end;

procedure TAtlasIdeVersions.MoveOpen(const AId: string);
var
  mStep: TAtlasTrackerVersionStep;
begin
  if FStarted and not FRelease.Busy and StepOf(AId, mStep) then
  begin
    FReleaseTarget := mStep.Call.Target;
    FRelease.MoveOpen(mStep);
  end;
end;

procedure TAtlasIdeVersions.CancelMove;
begin
  if FStarted then
  begin
    FRelease.Cancel;
  end;
end;

procedure TAtlasIdeVersions.Browse;
var
  mTarget: TAtlasTrackerTarget;
begin
  if FStarted and FQuery.Current(mTarget) then
  begin
    TAtlasIssuePreview.Browse(FEnvironment.Shell, TAtlasTrackerVersionLoad.PageOf(mTarget));
  end;
end;

procedure TAtlasIdeVersions.AssignProject;
begin
  TAtlasCalls.Call(FHooks.Assign);
end;

end.
