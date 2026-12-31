/// <summary>Abfrage der Versionen für eine Ansicht: Projekt, Stand und wann im Hintergrund gefragt wird.</summary>
/// <remarks>
/// Hält für eine Ansicht (Kachel oder Board) den Stand des Tracker-Projekts, das ihr Haken Target nennt; was gezeigt
/// und ausgelöst wird, entscheidet Atlas.IDE.Tracker.Issues.Internals.IdeVersions.
/// - Gefragt wird nur, wenn die Ansicht in dieser Sitzung gezeigt wurde (Shown), eingeschaltet (Active) und zu sehen
///   ist (Visible). Sonst höchstens alle TAtlasMyIssues.cDueMinutes, auf Wunsch des Benutzers höchstens einmal je
///   Minute, nach eigenem Schreiben (Invalidate) sofort.
/// - Hat die andere Ansicht inzwischen gefragt, gilt deren Stand aus der Datei.
/// - Anderes Projekt oder anderes Versionsfeld: Die laufende Abfrage wird abgebrochen und ihre Antwort verworfen; es
///   gilt der Stand aus der Datei des neuen. Die gewählte Abfrage von „Meine Issues“ spielt keine Rolle.
/// - Protokoll anonym: nur Anbieter und Ergebnis.
/// Hauptthread; ohne Open Tools API und VCL.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsQuery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.IDE.Tracker.Issues.Internals.VersionsLoad,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Tracker-Anbieter zum Namen ("github", "youtrack"); nil, wenn es ihn nicht gibt.</summary>
  TAtlasTrackerVersionProviderHook = reference to function(const AName: string): IAtlasTrackerProvider;
  /// <summary>Transport für ATarget mit dem Token aus dem Anmeldespeicher; nil ohne Token.</summary>
  TAtlasTrackerVersionTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  /// <summary>Tracker des Projekts der Ansicht; False ohne Projekt, ATarget.Server '' ohne Tracker.</summary>
  TAtlasTrackerVersionTargetHook = reference to function(out ATarget: TAtlasTrackerTarget): Boolean;

  /// <summary>Was die Abfrage vom Besitzer braucht; jedes Feld darf fehlen.</summary>
  TAtlasTrackerVersionQueryHooks = record
    /// <summary>Anbieter des Trackers.</summary>
    Provider: TAtlasTrackerVersionProviderHook;
    /// <summary>Transport mit Token.</summary>
    Transport: TAtlasTrackerVersionTransportHook;
    /// <summary>Projekt der Ansicht.</summary>
    Target: TAtlasTrackerVersionTargetHook;
    /// <summary>Zugriff auf die Versionen; nil = TAtlasTrackerVersionLoad.AccessOf.</summary>
    Access: TFunc<string, IAtlasTrackerVersions>;
    /// <summary>Versionsfeld aus den Einstellungen; nil = automatisch.</summary>
    VersionField: TFunc<TAtlasTrackerTarget, string>;
    /// <summary>Ansicht eingeschaltet? nil = ja.</summary>
    Active: TFunc<Boolean>;
    /// <summary>Ansicht zu sehen? nil = ja, sobald sie einmal gezeigt wurde.</summary>
    Visible: TFunc<Boolean>;
    /// <summary>Stand oder Ladezustand geändert: neu zeichnen.</summary>
    Changed: TProc;
    /// <summary>Millisekunden seit dem Start des Systems; nil = Uhr des Systems.</summary>
    Tick: TFunc<UInt64>;
  end;

  /// <summary>Stand und Abfrage der Versionen für eine Ansicht.</summary>
  TAtlasIdeVersionQuery = class(TInterfacedObject)
  public const
    /// <summary>So oft wird auf Wunsch des Benutzers höchstens gefragt.</summary>
    cForcedMinutes = 1;
  private
    FHooks: TAtlasTrackerVersionQueryHooks;
    FCacheFolder: string;
    FWorker: TAtlasBackgroundJobs;
    FStopped: Boolean;
    /// <summary>Die Ansicht wurde in dieser Sitzung gezeigt.</summary>
    FShown: Boolean;
    FRun: TAtlasBoardLoadRun;
    FCancel: IAtlasCiCancel;
    /// <summary>Tracker-Projekt und Versionsfeld, zu denen FState gehört.</summary>
    FKey: string;
    FSetting: string;
    FState: TAtlasTrackerVersionState;
    /// <summary>Letzter Versuch, auch ohne Token.</summary>
    FTriedTick: UInt64;
    /// <summary>Letzte Anfrage an den Tracker.</summary>
    FAskedTick: UInt64;
    /// <summary>Atlas hat im Tracker geschrieben: Der Stand gilt trotz seines Alters nicht mehr.</summary>
    FOutdated: Boolean;
    /// <summary>Auf den Tracker ATarget umstellen; ein anderer beginnt mit dem Stand aus seiner Datei.</summary>
    procedure Prepare(const ATarget: TAtlasTrackerTarget);
    /// <summary>Laufende Abfrage abbrechen; ihre Antwort zählt nicht mehr.</summary>
    procedure Drop;
    /// <summary>Letzter Versuch und Stand alt genug für eine neue Abfrage?</summary>
    function Due: Boolean;
    /// <summary>Darf jetzt gefragt werden? Übernimmt vorher einen neueren Stand der anderen Ansicht.</summary>
    function MayAsk(AForce: Boolean; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Abfrage vorbereiten; False, wenn nichts zu fragen ist.</summary>
    function Fetchable(AForce: Boolean; out AJob: TAtlasTrackerVersionJob): Boolean;
    /// <summary>Abfrage starten, wenn sie fällig ist oder AForce gilt.</summary>
    procedure Load(AForce: Boolean);
    /// <summary>AJob im Hintergrund ausführen; AGeneration erkennt überholte Antworten.</summary>
    procedure Run(AGeneration: Integer; const AJob: TAtlasTrackerVersionJob);
    /// <summary>Antwort AResult von ATarget übernehmen, sofern AGeneration noch zählt.</summary>
    procedure Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget;
      const AResult: TAtlasTrackerVersionResult);
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = keiner); AWorker gehört dem Besitzer.</summary>
    constructor Create(const AHooks: TAtlasTrackerVersionQueryHooks; const ACacheFolder: string;
      AWorker: TAtlasBackgroundJobs);
    /// <summary>Abbrechen und die Haken lösen; danach wirkungslos. Auf den Hintergrund wartet der Besitzer.</summary>
    procedure Stop;
    /// <summary>Die Ansicht wird gezeigt: laden, wenn fällig.</summary>
    procedure Shown;
    /// <summary>Einstellungen oder Projekt geändert: neu zeichnen und laden, wenn fällig.</summary>
    procedure Refresh;
    /// <summary>„Meine Issues“ hat abgefragt: laden, wenn fällig; mit AForce auch einen frischen Stand.</summary>
    procedure IssuesFetched(AForce: Boolean);
    /// <summary>Atlas hat Versionen oder Issues geändert: Eine laufende Abfrage zählt nicht mehr, die nächste darf
    /// sofort.</summary>
    procedure Invalidate;
    /// <summary>Version AId von ATarget ist veröffentlicht ('' = nur Zahlen geändert): aus Datei und Stand nehmen.
    /// </summary>
    procedure Remove(const ATarget: TAtlasTrackerTarget; const AId: string);
    /// <summary>Tracker-Projekt der Ansicht jetzt (ohne die Abfrage von „Meine Issues“); State gehört danach dazu.
    /// False ohne Projekt.</summary>
    function Current(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Eingeschaltet?</summary>
    function Active: Boolean;
    /// <summary>Läuft eine Abfrage?</summary>
    function Loading: Boolean;
    /// <summary>Anbieter von ATarget; nil ohne.</summary>
    function ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
    /// <summary>Zugriff auf die Versionen von ATarget; nil, wenn der Anbieter keine kennt.</summary>
    function AccessOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerVersions;
    /// <summary>Transport zu ATarget; nil ohne Anbieter oder Token.</summary>
    function TransportOf(const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
    /// <summary>Stand des Projekts aus Current.</summary>
    property State: TAtlasTrackerVersionState read FState;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.SprintLoad,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

const
  cLogAborted = 'Versionen: Abfrage mit %s abgebrochen'; // german-ok: Diagnoseprotokoll, nicht in der Oberfläche
  cLogOutcome = 'Versionen: %s, %s';

/// <summary>Antwort auf AQuestion; ohne Haken ja.</summary>
function Agreed(const AQuestion: TFunc<Boolean>): Boolean;
begin
  Result := not Assigned(AQuestion) or AQuestion();
end;

/// <summary>AHooks mit der Vorgabe für den Zugriff auf die Versionen und die Uhr des Systems, wo sie fehlen.</summary>
function WithDefaults(const AHooks: TAtlasTrackerVersionQueryHooks): TAtlasTrackerVersionQueryHooks;
begin
  Result := AHooks;
  if not Assigned(Result.Access) then
  begin
    Result.Access :=
      function(AProvider: string): IAtlasTrackerVersions
      begin
        Result := TAtlasTrackerVersionLoad.AccessOf(AProvider);
      end;
  end;
  if not Assigned(Result.Tick) then
  begin
    Result.Tick :=
      function: UInt64
      begin
        Result := TThread.GetTickCount64;
      end;
  end;
end;

/// <summary>Zählen über AProvider; nil, wenn er nicht zählen kann.</summary>
function CountThrough(const AProvider: IAtlasTrackerProvider): TAtlasTrackerVersionCount;
var
  mCounts: IAtlasTrackerIssueCounts;
begin
  Result := nil;
  if Supports(AProvider, IAtlasTrackerIssueCounts, mCounts) then
  begin
    Result :=
      function(const ACall: TAtlasTrackerCall; const AQuery: string; out ACount: Integer;
        out AError: TAtlasCiFetchError): Boolean
      var
        mCall: TAtlasTrackerCall;
      begin
        mCall := ACall;
        mCall.Target.Query := AQuery;
        Result := mCounts.CountIssues(mCall, ACount, AError);
      end;
  end;
end;

{ TAtlasIdeVersionQuery }

constructor TAtlasIdeVersionQuery.Create(const AHooks: TAtlasTrackerVersionQueryHooks; const ACacheFolder: string;
  AWorker: TAtlasBackgroundJobs);
begin
  inherited Create;
  FHooks := WithDefaults(AHooks);
  FCacheFolder := ACacheFolder;
  FWorker := AWorker;
end;

procedure TAtlasIdeVersionQuery.Stop;
begin
  FStopped := True;
  Drop;
  FHooks := Default(TAtlasTrackerVersionQueryHooks);
end;

procedure TAtlasIdeVersionQuery.Drop;
begin
  FRun.Next;
  TAtlasCiCancels.Cancel(FCancel);
  FCancel := nil;
end;

procedure TAtlasIdeVersionQuery.Prepare(const ATarget: TAtlasTrackerTarget);
var
  mSetting, mKey: string;
begin
  mSetting := '';
  if (ATarget.Server <> '') and Assigned(FHooks.VersionField) then
  begin
    mSetting := FHooks.VersionField(ATarget);
  end;
  mKey := ATarget.Key + '|' + LowerCase(mSetting);
  if FKey = mKey then
  begin
    Exit;
  end;
  Drop;
  FKey := mKey;
  FSetting := mSetting;
  FTriedTick := 0;
  FAskedTick := 0;
  FOutdated := False;
  FState.Restore(FCacheFolder, ATarget, mSetting);
end;

function TAtlasIdeVersionQuery.Current(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  Result := Assigned(FHooks.Target) and FHooks.Target(ATarget);
  // Die Abfrage gehört zu „Meine Issues“: Ihr Wechsel ändert die Versionen nicht.
  ATarget.Query := '';
  if not FStopped then
  begin
    Prepare(ATarget);
  end;
end;

function TAtlasIdeVersionQuery.Active: Boolean;
begin
  Result := not FStopped and Agreed(FHooks.Active);
end;

function TAtlasIdeVersionQuery.Loading: Boolean;
begin
  Result := FRun.Loading;
end;

function TAtlasIdeVersionQuery.ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
begin
  Result := nil;
  if (ATarget.Server <> '') and Assigned(FHooks.Provider) then
  begin
    Result := FHooks.Provider(ATarget.Provider);
  end;
end;

function TAtlasIdeVersionQuery.AccessOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerVersions;
begin
  Result := nil;
  if (ATarget.Server <> '') and not FStopped then
  begin
    Result := FHooks.Access(ATarget.Provider);
  end;
end;

function TAtlasIdeVersionQuery.TransportOf(const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := nil;
  mProvider := ProviderOf(ATarget);
  if (mProvider <> nil) and Assigned(FHooks.Transport) then
  begin
    Result := FHooks.Transport(mProvider, ATarget);
  end;
end;

function TAtlasIdeVersionQuery.Due: Boolean;
begin
  // Nach eigenem Schreiben zählt nur der letzte Versuch, nicht das Alter des Standes.
  Result := FOutdated or TAtlasTrackerVersionLoad.Due(FState, FTriedTick, FHooks.Tick(), TAtlasSprintLoad.NowUtc,
    TAtlasMyIssues.cDueMinutes);
end;

function TAtlasIdeVersionQuery.MayAsk(AForce: Boolean; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  if AForce then
  begin
    Result := TAtlasSprintLoad.Due(FAskedTick, FHooks.Tick(), cForcedMinutes, False);
    Exit;
  end;
  Result := Due;
  if Result and FState.Renew(FCacheFolder, ATarget, FSetting) then
  begin
    FOutdated := False;
    TAtlasCalls.Call(FHooks.Changed);
    Result := Due;
  end;
end;

function TAtlasIdeVersionQuery.Fetchable(AForce: Boolean; out AJob: TAtlasTrackerVersionJob): Boolean;
var
  mTarget: TAtlasTrackerTarget;
begin
  AJob := Default(TAtlasTrackerVersionJob);
  Result := FShown and Active and Agreed(FHooks.Visible) and Current(mTarget) and not Loading;
  if not Result then
  begin
    Exit;
  end;
  AJob.Access := AccessOf(mTarget);
  Result := (AJob.Access <> nil) and (ProviderOf(mTarget) <> nil) and MayAsk(AForce, mTarget);
  if Result then
  begin
    AJob.Request.Call := TAtlasTrackerCall.Create(mTarget, TransportOf(mTarget), TAtlasTrackerVersionLoad.cTimeoutMs);
    AJob.Request.Setting := FSetting;
    AJob.Request.KnownQuery := FState.Snapshot.Field.Query;
    AJob.Request.Count := CountThrough(ProviderOf(mTarget));
  end;
end;

procedure TAtlasIdeVersionQuery.Load(AForce: Boolean);
var
  mJob: TAtlasTrackerVersionJob;
  mGeneration: Integer;
begin
  if not Fetchable(AForce, mJob) then
  begin
    Exit;
  end;
  mGeneration := FRun.Next;
  FTriedTick := FHooks.Tick();
  FOutdated := False;
  if mJob.Request.Call.Transport = nil then
  begin
    Loaded(mGeneration, mJob.Request.Call.Target, TAtlasTrackerVersionResult.Failed(TAtlasCiFetchError.Unauthorized));
    Exit;
  end;
  FAskedTick := FTriedTick;
  if not Supports(mJob.Request.Call.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  FRun.Started;
  Run(mGeneration, mJob);
  TAtlasCalls.Call(FHooks.Changed);
end;

procedure TAtlasIdeVersionQuery.Run(AGeneration: Integer; const AJob: TAtlasTrackerVersionJob);
var
  mJob: TAtlasTrackerVersionJob;
  mGeneration: Integer;
  mTarget: TAtlasTrackerTarget;
  mKeep: IInterface;
  mOwner: TAtlasIdeVersionQuery;
begin
  mJob := AJob;
  mTarget := AJob.Request.Call.Target;
  mGeneration := AGeneration;
  mKeep := Self;
  mOwner := Self;
  if not FWorker.Run(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Loaded(mGeneration, mTarget, mJob.Outcome);
      end;
    end) then
  begin
    Loaded(mGeneration, mTarget, TAtlasTrackerVersionResult.Failed(TAtlasCiFetchError.Cancelled));
  end;
end;

procedure TAtlasIdeVersionQuery.Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget;
  const AResult: TAtlasTrackerVersionResult);
var
  mTarget: TAtlasTrackerTarget;
begin
  if FStopped then
  begin
    Exit;
  end;
  // Das Projekt kann während der Abfrage gewechselt haben, ohne dass jemand gezeichnet hat: erst umstellen.
  Current(mTarget);
  if not FRun.Answered(AGeneration) then
  begin
    TAtlasCalls.Call(FHooks.Changed);
    Load(False);
    Exit;
  end;
  FCancel := nil;
  if AResult.Aborted <> '' then
  begin
    TAtlasGuard.Log(Format(cLogAborted, [AResult.Aborted], TFormatSettings.Invariant));
  end;
  // Anonym: nie Adresse, Projekt oder Name einer Version.
  TAtlasGuard.Log(Format(cLogOutcome, [ATarget.Provider, TAtlasCiBuild.ErrorKey(AResult.Error)],
    TFormatSettings.Invariant));
  if AResult.Succeeded then
  begin
    FState.Take(AResult, TAtlasSprintLoad.NowUtc);
    TAtlasTrackerVersionLoad.Save(FCacheFolder, ATarget, FState.Snapshot);
  end
  else
  begin
    FState.Fail(AResult.Error);
  end;
  TAtlasCalls.Call(FHooks.Changed);
end;

procedure TAtlasIdeVersionQuery.Shown;
begin
  FShown := True;
  Load(False);
end;

procedure TAtlasIdeVersionQuery.Refresh;
var
  mTarget: TAtlasTrackerTarget;
begin
  if FStopped then
  begin
    Exit;
  end;
  Current(mTarget);
  TAtlasCalls.Call(FHooks.Changed);
  Load(False);
end;

procedure TAtlasIdeVersionQuery.IssuesFetched(AForce: Boolean);
begin
  Load(AForce);
end;

procedure TAtlasIdeVersionQuery.Invalidate;
begin
  Drop;
  FTriedTick := 0;
  FAskedTick := 0;
  FOutdated := True;
end;

procedure TAtlasIdeVersionQuery.Remove(const ATarget: TAtlasTrackerTarget; const AId: string);
var
  mTarget: TAtlasTrackerTarget;
begin
  if FStopped then
  begin
    Exit;
  end;
  TAtlasTrackerVersionLoad.Outdate(FCacheFolder, ATarget, AId);
  // Nummern von Meilensteinen gibt es in jedem Repository: nur im Stand desselben Projekts entfernen.
  if Current(mTarget) and (mTarget.Key = ATarget.Key) then
  begin
    FState.Remove(AId);
    TAtlasCalls.Call(FHooks.Changed);
  end;
end;

end.
