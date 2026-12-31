/// <summary>Laden des Fensters „Atlas-Board“: Tracker übernehmen, letzten Stand zeigen, im Hintergrund holen.</summary>
/// <remarks>
/// Laden des Fensters „Atlas-Board“ (#1272): Tracker des aktiven Projekts
/// übernehmen, sofort den letzten Stand aus dem Zwischenspeicher zeigen, das
/// Board im Hintergrund mit 10 s Zeitgrenze holen und ohne Antwort den letzten
/// Stand mit Grund zeigen (Ziehen gesperrt). Merkt sich Tracker, Board und
/// Sprint; das Verschieben (Atlas.IDE.Tracker.Issues.Internals.BoardMove) fragt hier, ob
/// geschrieben werden darf. Jedes Laden bricht das laufende ab und zählt die
/// Generation hoch (TAtlasBoardLoadRun); hat das neue Ziel keinen Tracker,
/// endet der Ladezustand sichtbar, die Antwort des alten zählt nicht.
/// Jeder gezeigte Stand bekommt die Sperren seiner Karten nach den Rechten im
/// Tracker (#2437); UpdateRights setzt sie neu, sobald sich die Rechte ändern.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BoardLoad;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>AKey mir zuweisen (#1266); ADone im Hauptthread, genau einmal.</summary>
  TAtlasBoardAssignHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string;
    const ADone: TAtlasTrackerSendDone);

  TAtlasBoardHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Tracker des aktiven Projekts; Server '' ohne.</summary>
    Target: TFunc<TAtlasTrackerTarget>;
    /// <summary>Issue in „Atlas-Issue“ zeigen (#1264).</summary>
    Preview: TProc<TAtlasTrackerTarget, string>;
    /// <summary>„Beginnen“ wie in „Meine Issues“ (#765).</summary>
    Start: TProc<TAtlasTrackerIssue>;
    /// <summary>„Prüfen …“ wie in „Meine Issues“ (#2126).</summary>
    Review: TProc<TAtlasTrackerIssue>;
    CanStart: TFunc<Boolean>;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
    /// <summary>Grund, warum „Beginnen“ für dieses Issue gesperrt ist (#2437); '' = frei.</summary>
    StartLock: TFunc<TAtlasTrackerIssue, string>;
    /// <summary>Grund, warum „Prüfen …“ für ein Issue gesperrt ist (#2437); '' = frei, nil = immer frei.</summary>
    ReviewLock: TFunc<TAtlasTrackerIssue, string>;
    /// <summary>Kennung des aktuellen Issues; '' ohne.</summary>
    ActiveKey: TFunc<string>;
    Assign: TAtlasBoardAssignHook;
    /// <summary>Neue Auswahl, wer den Kommentar beim Verschieben sieht (#2436); nil ohne.</summary>
    Audience: TAtlasAudienceHook;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Quelle des Abschnitts „Versionen“; liefert nil ohne.</summary>
    Versions: TFunc<IAtlasTrackerVersionsSource>;
  end;

  TAtlasIdeBoardLoad = class(TInterfacedObject)
  private
    type
      /// <summary>Laden im Hintergrund: was der Worker braucht.</summary>
      TLoadJob = record
        Generation: Integer;
        Target: TAtlasTrackerTarget;
        Boards: IAtlasTrackerBoards;
        Transport: IAtlasCiTransport;
        BoardId: string;
        SprintId: string;
        /// <summary>Schreibweg da: Ziehen erlaubt.</summary>
        Write: Boolean;
      end;
  private
    FHooks: TAtlasBoardHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FCacheFolder: string;
    FWorker: TAtlasBackgroundJobs;
    FStopped: Boolean;
    FCancel: IAtlasCiCancel;
    /// <summary>Generation des jüngsten Ladens und ob es läuft.</summary>
    FRun: TAtlasBoardLoadRun;
    FOnline: Boolean;
    FCanWrite: Boolean;
    FTarget: TAtlasTrackerTarget;
    FBoardId: string;
    FSprintId: string;
    /// <summary>Antwort des Ladens AGeneration zeigen, wenn sie noch zählt; mit AWrite ist Ziehen erlaubt.</summary>
    procedure Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget; ASucceeded: Boolean;
      const ASnapshot: TAtlasBoardSnapshot; AError: TAtlasCiFetchError; AWrite: Boolean);
    /// <summary>Ohne Antwort: den letzten Stand mit Grund zeigen bzw. den Fehler; Ziehen gesperrt.</summary>
    procedure ShowFailed(const AFrame: IAtlasBoardView; const ATarget: TAtlasTrackerTarget; AError: TAtlasCiFetchError);
    /// <summary>Tracker des aktiven Projekts, Board und Sprint übernehmen; ein anderer Tracker beginnt beim ersten
    /// Board.</summary>
    procedure SelectTarget(const AFrame: IAtlasBoardView; const ABoardId, ASprintId: string);
    /// <summary>Auftrag für das Laden zusammenstellen; False ohne Anbieter, Board-Zugriff oder Transport.</summary>
    function PrepareLoad(const AFrame: IAtlasBoardView; out AJob: TLoadJob): Boolean;
    /// <summary>Auftrag AJob im Hintergrund ausführen; Ziehen nur mit Schreibweg.</summary>
    procedure RunLoad(const AJob: TLoadJob);
    /// <summary>Text zum Fehler AError (Token, kein Board, Zeitgrenze …).</summary>
    function ErrorText(AError: TAtlasCiFetchError): string;
    /// <summary>Stand ASnapshot mit der Zeile AStatus zeigen und seine Karten ohne Recht sperren.</summary>
    procedure ShowSnapshot(const AFrame: IAtlasBoardView; const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
    /// <summary>Rechte, Verbindung und Sperre von „Beginnen“ für die Karten des gezeigten Boards.</summary>
    function LockSource: TAtlasBoardLockSource;
    /// <summary>Lesezugriff für Loading.</summary>
    function GetLoading: Boolean;
    /// <summary>Jetzt in UTC.</summary>
    class function NowUtc: TDateTime; static;
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = keiner); AWorker gehört dem Board. AEnvironment:
    /// Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasBoardHooks; const ACacheFolder: string; AWorker: TAtlasBackgroundJobs;
      const AEnvironment: IAtlasTrackerEnvironment);
    /// <summary>Board ABoardId mit Sprint ASprintId laden ('' = Vorgabe des Trackers), wenn das Fenster da
    /// ist.</summary>
    procedure Load(const ABoardId, ASprintId: string);
    /// <summary>Gezeigtes Board und gezeigten Sprint neu laden.</summary>
    procedure Reload;
    /// <summary>Laufende Abfrage abbrechen.</summary>
    procedure CancelLoad;
    /// <summary>Markierung des aktuellen Issues nachführen.</summary>
    procedure UpdateActive;
    /// <summary>Rechte (#2437) geändert: Sperren des gezeigten Boards neu setzen.</summary>
    procedure UpdateRights;
    /// <summary>„Aktualisieren“: Rechte beim Tracker des gezeigten Boards neu lesen; danach kommt UpdateRights.
    /// </summary>
    procedure ReloadRights;
    /// <summary>Sperre der Karte ACard nach den jetzt bekannten Rechten.</summary>
    function LockOf(const ACard: TAtlasBoardCard): TAtlasBoardCardLock;
    /// <summary>Grund, warum sich zu ACard nach den jetzt bekannten Rechten kein Kommentar schreiben lässt; '' = frei.
    /// </summary>
    function CommentLockOf(const ACard: TAtlasBoardCard): string;
    /// <summary>Abbrechen; danach wirkungslos (auf den Worker wartet das Board).</summary>
    procedure Stop;
    /// <summary>Anbieter des Trackers ATarget; nil ohne.</summary>
    function ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
    /// <summary>Board-Zugriff des Anbieters (optionale Fähigkeit IAtlasTrackerBoards); nil ohne Anbieter oder
    /// ohne Board.</summary>
    class function BoardsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerBoards; static;
    /// <summary>Tracker des gezeigten Boards.</summary>
    property Target: TAtlasTrackerTarget read FTarget;
    /// <summary>Kennung des gezeigten Boards ('' = Vorgabe des Trackers).</summary>
    property BoardId: string read FBoardId;
    /// <summary>Läuft ein Laden?</summary>
    property Loading: Boolean read GetLoading;
    /// <summary>Letztes Laden mit Antwort: Ziehen nur dann.</summary>
    property Online: Boolean read FOnline;
    /// <summary>Schreibweg beim letzten Laden da.</summary>
    property CanWrite: Boolean read FCanWrite;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

{ TAtlasIdeBoardLoad }

constructor TAtlasIdeBoardLoad.Create(const AHooks: TAtlasBoardHooks; const ACacheFolder: string;
  AWorker: TAtlasBackgroundJobs; const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FCacheFolder := ACacheFolder;
  FWorker := AWorker;
end;

function TAtlasIdeBoardLoad.ProviderOf(const ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider;
begin
  Result := nil;
  if Assigned(FHooks.Provider) then
  begin
    Result := FHooks.Provider(ATarget.Provider);
  end;
end;

class function TAtlasIdeBoardLoad.BoardsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerBoards;
begin
  // Der Anbieter kommt über die Hooks aus der Komposition; ein Board bietet er als weitere Fähigkeit an.
  if not Supports(AProvider, IAtlasTrackerBoards, Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasIdeBoardLoad.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function TAtlasIdeBoardLoad.ErrorText(AError: TAtlasCiFetchError): string;
begin
  case TAtlasBoardPlan.ReasonOf(AError) of
    TAtlasBoardReason.Token:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken);
    TAtlasBoardReason.NoBoard:
      Result := TAtlasBoardMessages.Text(TAtlasBoardMessageId.BoardNoBoard);
    TAtlasBoardReason.Timeout:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorTimeout);
    TAtlasBoardReason.NoTracker:
      Result := TAtlasBoardMessages.Text(TAtlasBoardMessageId.BoardNoTracker);
    TAtlasBoardReason.Invalid:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorInvalid);
  else
    Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorNetwork);
  end;
end;

function TAtlasIdeBoardLoad.GetLoading: Boolean;
begin
  Result := FRun.Loading;
end;

procedure TAtlasIdeBoardLoad.CancelLoad;
begin
  TAtlasCiCancels.Cancel(FCancel);
end;

function TAtlasIdeBoardLoad.LockSource: TAtlasBoardLockSource;
begin
  Result.Rights := FHooks.Rights;
  Result.Target := FTarget;
  Result.StartLock := FHooks.StartLock;
  Result.ReviewLock := FHooks.ReviewLock;
end;

function TAtlasIdeBoardLoad.LockOf(const ACard: TAtlasBoardCard): TAtlasBoardCardLock;
begin
  Result := TAtlasBoardPlan.CardLock(LockSource, ACard);
end;

function TAtlasIdeBoardLoad.CommentLockOf(const ACard: TAtlasBoardCard): string;
begin
  Result := TAtlasBoardPlan.CommentLock(LockSource, ACard);
end;

procedure TAtlasIdeBoardLoad.ShowSnapshot(const AFrame: IAtlasBoardView; const ASnapshot: TAtlasBoardSnapshot;
  const AStatus: string);
begin
  AFrame.SetSnapshot(ASnapshot, AStatus);
  AFrame.SetLocks(TAtlasBoardPlan.CardLocks(LockSource, ASnapshot.Cards));
end;

procedure TAtlasIdeBoardLoad.UpdateRights;
var
  mFrame: IAtlasBoardView;
begin
  mFrame := FEnvironment.Views.BoardView;
  if not FStopped and (mFrame <> nil) then
  begin
    mFrame.SetLocks(TAtlasBoardPlan.CardLocks(LockSource, mFrame.Snapshot.Cards));
  end;
end;

procedure TAtlasIdeBoardLoad.ReloadRights;
begin
  if FHooks.Rights <> nil then
  begin
    FHooks.Rights.Reload(FTarget);
  end;
end;

procedure TAtlasIdeBoardLoad.UpdateActive;
var
  mFrame: IAtlasBoardView;
begin
  mFrame := FEnvironment.Views.BoardView;
  if (mFrame <> nil) and Assigned(FHooks.ActiveKey) then
  begin
    mFrame.SetActiveKey(FHooks.ActiveKey());
  end;
end;

procedure TAtlasIdeBoardLoad.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  FRun.Next;
  CancelLoad;
  FHooks := Default(TAtlasBoardHooks);
end;

/// <summary>Anzeige nach dem Laden ohne Antwort: letzter Stand, Hinweis oder nichts; Ziehen gesperrt.</summary>
procedure TAtlasIdeBoardLoad.ShowFailed(const AFrame: IAtlasBoardView; const ATarget: TAtlasTrackerTarget;
  AError: TAtlasCiFetchError);
var
  mCached: TAtlasBoardSnapshot;
  mHasCache: Boolean;
  mWhen: string;
begin
  // Ohne Antwort: der letzte Stand mit Grund, Ziehen gesperrt.
  FOnline := False;
  AFrame.SetCanDrag(False);
  mHasCache := TAtlasTrackerBoard.Load(FEnvironment.Files, FCacheFolder, ATarget, mCached);
  case TAtlasBoardPlan.LoadView(False, False, mHasCache, AError) of
    TAtlasBoardLoadView.Cached:
      begin
        mWhen := FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(mCached.Fetched), FormatSettings);
        ShowSnapshot(AFrame, mCached, TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardOffline,
          [mWhen, ErrorText(AError)]));
        UpdateActive;
      end;
    TAtlasBoardLoadView.Notice:
      begin
        AFrame.ShowNotice(ErrorText(AError));
        AFrame.SetStatus('');
      end;
  end;
end;

procedure TAtlasIdeBoardLoad.Loaded(AGeneration: Integer; const ATarget: TAtlasTrackerTarget; ASucceeded: Boolean;
  const ASnapshot: TAtlasBoardSnapshot; AError: TAtlasCiFetchError; AWrite: Boolean);
var
  mFrame: IAtlasBoardView;
  mSnapshot: TAtlasBoardSnapshot;
  mNotice: string;
begin
  if not FRun.Answered(AGeneration) then
  begin
    Exit;
  end;
  FCancel := nil;
  mFrame := FEnvironment.Views.BoardView;
  if FStopped or (mFrame = nil) then
  begin
    Exit;
  end;
  mFrame.SetLoading(False);
  TAtlasGuard.Log('Atlas-Board: ' + ATarget.Provider + ', ' + TAtlasCiBuild.ErrorKey(AError));
  if not ASucceeded then
  begin
    ShowFailed(mFrame, ATarget, AError);
    Exit;
  end;
  mSnapshot := ASnapshot;
  mSnapshot.Fetched := NowUtc;
  TAtlasTrackerBoard.Save(FEnvironment.Files, FCacheFolder, ATarget, mSnapshot);
  FBoardId := mSnapshot.Board.Id;
  FSprintId := mSnapshot.Sprint.Id;
  FOnline := True;
  FCanWrite := AWrite;
  // GitHub: Ohne Recht auf Projekte zeigt das Board Offen/Geschlossen und sagt warum.
  mNotice := '';
  if TAtlasBoardPlan.LoadView(True, mSnapshot.ProjectsDenied, False, AError) = TAtlasBoardLoadView.FreshDenied then
  begin
    mNotice := TAtlasBoardMessages.Text(TAtlasBoardMessageId.BoardErrorScopes);
  end;
  ShowSnapshot(mFrame, mSnapshot, mNotice);
  mFrame.SetCanDrag(AWrite);
  UpdateActive;
end;

/// <summary>Tracker des aktiven Projekts übernehmen; bei anderem Tracker (Projektwechsel) gelten Auswahl von
/// Board und Sprint und der gezeigte Stand nicht mehr.</summary>
procedure TAtlasIdeBoardLoad.SelectTarget(const AFrame: IAtlasBoardView; const ABoardId, ASprintId: string);
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := Default(TAtlasTrackerTarget);
  if Assigned(FHooks.Target) then
  begin
    mTarget := FHooks.Target();
  end;
  FBoardId := ABoardId;
  FSprintId := ASprintId;
  if TAtlasBoardPlan.TargetChanged(FTarget, mTarget) then
  begin
    FBoardId := '';
    FSprintId := '';
    AFrame.ShowNotice('');
  end;
  FTarget := mTarget;
  FOnline := False;
  AFrame.SetCanDrag(False);
  UpdateActive;
end;

/// <summary>Anbieter, Board-Zugriff und Transport für das Laden; False, wenn nicht geladen wird (dann ist
/// das Fenster schon beschriftet bzw. Loaded gemeldet).</summary>
function TAtlasIdeBoardLoad.PrepareLoad(const AFrame: IAtlasBoardView; out AJob: TLoadJob): Boolean;
var
  mProvider: IAtlasTrackerProvider;
  mCached: TAtlasBoardSnapshot;
begin
  AJob := Default(TLoadJob);
  AJob.Generation := FRun.Generation;
  AJob.Target := FTarget;
  AJob.BoardId := FBoardId;
  AJob.SprintId := FSprintId;
  mProvider := ProviderOf(AJob.Target);
  AJob.Boards := BoardsOf(mProvider);
  Result := (AJob.Target.Server <> '') and (mProvider <> nil) and (AJob.Boards <> nil);
  if not Result then
  begin
    // Ein laufendes Laden (anderes Ziel) ist abgebrochen und zählt nicht mehr: Ladezustand sichtbar beenden.
    AFrame.SetLoading(False);
    AFrame.ShowNotice(TAtlasBoardMessages.Text(TAtlasBoardMessageId.BoardNoTracker));
    AFrame.SetStatus('');
  end
  else
  begin
    // Sofort der letzte Stand; frisch geladen ersetzt ihn.
    if not AFrame.HasSnapshot and TAtlasTrackerBoard.Load(FEnvironment.Files, FCacheFolder, AJob.Target, mCached) then
    begin
      ShowSnapshot(AFrame, mCached, '');
    end;
    AFrame.SetLoading(True);
    FRun.Started;
    if Assigned(FHooks.Transport) then
    begin
      AJob.Transport := FHooks.Transport(mProvider, AJob.Target);
    end;
    Result := AJob.Transport <> nil;
    if not Result then
    begin
      // Ohne Token kein Transport.
      Loaded(AJob.Generation, AJob.Target, False, TAtlasBoardSnapshot.Empty, TAtlasCiFetchError.Unauthorized, False);
    end;
  end;
end;

/// <summary>Board im Hintergrund laden; das Ergebnis geht im Hauptthread an Loaded.</summary>
procedure TAtlasIdeBoardLoad.RunLoad(const AJob: TLoadJob);
var
  mJob: TLoadJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeBoardLoad;
  mOk: Boolean;
  mSnapshot: TAtlasBoardSnapshot;
  mError: TAtlasCiFetchError;
begin
  mJob := AJob;
  if not Supports(mJob.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  // Ziehen nur mit Schreibweg.
  mJob.Write := Supports(mJob.Transport, IAtlasCiSend);
  mKeep := Self;
  mOwner := Self;
  mSnapshot := TAtlasBoardSnapshot.Empty;
  mOk := False;
  mError := TAtlasCiFetchError.Network;
  if not FWorker.Run(
    procedure
    begin
      try
        mOk := mJob.Boards.LoadBoard(TAtlasBoardRequest.Create(mJob.Target, mJob.Transport, mJob.BoardId,
          mJob.SprintId, TAtlasTrackerBoard.cTimeoutMs), mSnapshot, mError);
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mOk := False;
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Atlas-Board: Abfrage mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mJob.Transport := nil;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Loaded(mJob.Generation, mJob.Target, mOk, mSnapshot, mError, mJob.Write);
      end;
    end) then
  begin
    Loaded(mJob.Generation, mJob.Target, False, TAtlasBoardSnapshot.Empty, TAtlasCiFetchError.Cancelled, False);
  end;
end;

procedure TAtlasIdeBoardLoad.Load(const ABoardId, ASprintId: string);
var
  mFrame: IAtlasBoardView;
  mJob: TLoadJob;
begin
  mFrame := FEnvironment.Views.BoardView;
  if not FStopped and (mFrame <> nil) then
  begin
    CancelLoad;
    FRun.Next;
    SelectTarget(mFrame, ABoardId, ASprintId);
    if PrepareLoad(mFrame, mJob) then
    begin
      RunLoad(mJob);
    end;
  end;
end;

procedure TAtlasIdeBoardLoad.Reload;
begin
  Load(FBoardId, FSprintId);
end;

end.
