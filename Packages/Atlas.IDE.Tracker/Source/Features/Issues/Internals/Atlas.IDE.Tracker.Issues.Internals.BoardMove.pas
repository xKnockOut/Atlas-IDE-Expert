/// <summary>Verschieben im Fenster „Atlas-Board“: Prüfen, Rückfrage, sofort zeigen, im Hintergrund schreiben,
/// zurückspringen.</summary>
/// <remarks>
/// Verschieben im Fenster „Atlas-Board“ (#1272): Prüfen, ob die Karte in die
/// Spalte darf (ohne Verbindung oder Recht im Tracker, #2437, gesperrt,
/// Workflow von YouTrack nennt die erlaubten Übergänge), Rückfrage (issues.board.confirmMove; „Nicht mehr
/// fragen“ schaltet sie aus), die Karte sofort in der Zielspalte zeigen und im
/// Hintergrund über IAtlasTrackerBoards.MoveCard schreiben. Moving sperrt schon
/// während der Rückfrage Aktualisieren und weiteres Ziehen; danach werden Karte
/// und Spalte über Kennung und Namen im gezeigten Stand wiedergefunden
/// (TAtlasBoardPlan.Relocate). Bei einem Fehler
/// springt sie zurück und die Statuszeile nennt den Grund; nach dem Erfolg lädt
/// das Board neu (der Tracker kann mehr geändert haben).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BoardMove;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Internals.BoardLoad,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIdeBoardMove = class(TInterfacedObject)
  private
    type
      /// <summary>Verschieben im Hintergrund: was der Worker braucht.</summary>
      TMoveJob = record
        Target: TAtlasTrackerTarget;
        Boards: IAtlasTrackerBoards;
        Transport: IAtlasCiTransport;
        /// <summary>Stand vor dem Verschieben.</summary>
        Snapshot: TAtlasBoardSnapshot;
        Card: TAtlasBoardCard;
        Column: Integer;
        ColumnName: string;
        Comment: string;
        /// <summary>Wer den Kommentar sieht (#2436).</summary>
        Audience: TAtlasCommentAudience;
        /// <summary>Wert vor dem Verschieben (zum Zurückspringen).</summary>
        Old: string;
      end;
  private
    FLoad: TAtlasIdeBoardLoad;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FLoadRef: IInterface;
    FTransport: TAtlasTrackerTransportHook;
    /// <summary>Neue Auswahl, wer den Kommentar sieht (#2436); nil ohne.</summary>
    FAudience: TAtlasAudienceHook;
    FMessage: TAtlasMessageSink;
    FWorker: TAtlasBackgroundJobs;
    FStopped: Boolean;
    FMoving: Boolean;
    /// <summary>Darf die Karte ACard in die Spalte AColumn? Sonst Grund in der Statuszeile; AJob mit Karte und
    /// Spalte.</summary>
    function Allowed(const AFrame: IAtlasBoardView; ACard, AColumn: Integer; out AJob: TMoveJob): Boolean;
    /// <summary>Rückfrage zu AJob; danach steht der Kommentar darin und wer ihn sieht. False = abgebrochen.</summary>
    function Confirmed(var AJob: TMoveJob): Boolean;
    /// <summary>Anbieter, Board-Zugriff und Transport in AJob; False ohne.</summary>
    function Prepare(const AFrame: IAtlasBoardView; var AJob: TMoveJob): Boolean;
    /// <summary>Karte im aktuellen Stand wiederfinden; False mit Hinweis, wenn sie inzwischen fehlt.</summary>
    function Relocated(const AFrame: IAtlasBoardView; var AJob: TMoveJob; out ACard: Integer): Boolean;
    /// <summary>Verschieben AJob im Hintergrund schreiben.</summary>
    procedure Run(const AJob: TMoveJob);
    /// <summary>Ergebnis des Verschiebens: bei Fehler zurückspringen mit Meldung, sonst neu laden.</summary>
    procedure Moved(const ACard: TAtlasBoardCard; const AColumn, AOldState: string;
      const AResult: TAtlasTrackerWriteResult);
  public
    /// <summary>ALoad liefert Tracker und Verbindung und lädt nach dem Verschieben neu; AWorker gehört dem Board.
    /// AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(ALoad: TAtlasIdeBoardLoad; const AHooks: TAtlasBoardHooks; AWorker: TAtlasBackgroundJobs;
      const AEnvironment: IAtlasTrackerEnvironment);
    /// <summary>Karte ACard nach Spalte AColumn ziehen (Ereignis des Frames).</summary>
    procedure Move(ACard, AColumn: Integer);
    /// <summary>Danach wirkungslos (auf den Worker wartet das Board).</summary>
    procedure Stop;
    /// <summary>Ein Verschieben läuft noch.</summary>
    property Moving: Boolean read FMoving;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.BoardPlan,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Board;

{ TAtlasIdeBoardMove }

constructor TAtlasIdeBoardMove.Create(ALoad: TAtlasIdeBoardLoad; const AHooks: TAtlasBoardHooks;
  AWorker: TAtlasBackgroundJobs; const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FLoad := ALoad;
  FLoadRef := ALoad;
  FTransport := AHooks.Transport;
  FAudience := AHooks.Audience;
  FMessage := TAtlasMessageSink.Create(AHooks.Message);
  FWorker := AWorker;
end;

procedure TAtlasIdeBoardMove.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  FTransport := nil;
  FAudience := nil;
  FMessage.Clear;
end;

/// <summary>Darf ACard nach AColumn? Ohne Verbindung kein Schreiben (#1272: Ziehen ohne Netz gesperrt); fehlt das
/// Recht, nennt die Statuszeile es, verbietet es der Workflow des Trackers, die erlaubten Übergänge.</summary>
function TAtlasIdeBoardMove.Allowed(const AFrame: IAtlasBoardView; ACard,
  AColumn: Integer; out AJob: TMoveJob): Boolean;
var
  mCard: TAtlasBoardCard;
  mCheck: TAtlasBoardMoveCheck;
  mLock: string;
begin
  AJob := Default(TMoveJob);
  AJob.Snapshot := AFrame.Snapshot;
  // Die Ansicht lässt gesperrte Karten nicht ziehen; die Rechte können seitdem neu gelesen sein.
  mLock := FLoad.LockOf(AFrame.Card(ACard)).Move;
  mCheck := TAtlasBoardPlan.MoveCheck(FLoad.Online, FLoad.CanWrite, mLock = '', AJob.Snapshot, ACard, AColumn);
  Result := mCheck = TAtlasBoardMoveCheck.Allowed;
  case mCheck of
    TAtlasBoardMoveCheck.Allowed:
      begin
        AJob.Card := AJob.Snapshot.Cards[ACard];
        AJob.Column := AColumn;
        AJob.ColumnName := AFrame.ColumnCaption(AColumn);
      end;
    TAtlasBoardMoveCheck.Locked:
      AFrame.SetStatus(TAtlasBoardMessages.Text(TAtlasBoardMessageId.BoardMoveLocked));
    TAtlasBoardMoveCheck.NoRight:
      AFrame.SetStatus(mLock);
    TAtlasBoardMoveCheck.Refused:
      // Gleiche Spalte oder Spalte ohne Wert: ohne Meldung.
      ;
    TAtlasBoardMoveCheck.NoTransition:
      begin
        // Die Zustandsmaschine von YouTrack lässt diese Spalte nicht zu: gleich sagen, welche gehen.
        mCard := AJob.Snapshot.Cards[ACard];
        AFrame.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveNoTransition, [mCard.Key, mCard.State]));
      end;
    TAtlasBoardMoveCheck.NotAllowed:
      begin
        mCard := AJob.Snapshot.Cards[ACard];
        AFrame.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveNotAllowed, [mCard.Key,
          AFrame.ColumnCaption(AColumn), mCard.State, TAtlasBoardTransitions.Names(mCard)]));
      end;
  end;
end;

/// <summary>Rückfrage AAsk (issues.board.confirmMove) mit Kommentar; False = abgebrochen.</summary>
function ConfirmMove(const AViews: IAtlasTrackerViews; const AAsk: TAtlasBoardMoveAsk; out AComment: string): Boolean;
var
  mDontAsk: Boolean;
  mNext: TAtlasTrackerIssuesValues;
  mWindow: IAtlasBoardWindow;
begin
  AComment := '';
  Result := True;
  mWindow := AViews.Board;
  if TAtlasTrackerIssuesSettings.Current.IssuesBoardConfirmMove and (mWindow <> nil) then
  begin
    Result := mWindow.AskMove(AAsk, AComment, mDontAsk);
    if Result and mDontAsk then
    begin
      mNext := TAtlasTrackerIssuesSettings.Stored;
      mNext.IssuesBoardConfirmMove := False;
      TAtlasTrackerIssuesSettings.Update(mNext);
    end;
  end;
end;

function TAtlasIdeBoardMove.Confirmed(var AJob: TMoveJob): Boolean;
var
  mAsk: TAtlasBoardMoveAsk;
begin
  mAsk := TAtlasBoardMoveAsk.Create(AJob.Card.Key, AJob.ColumnName);
  mAsk.CommentLock := FLoad.CommentLockOf(AJob.Card);
  // Ohne Kommentar keine Sichtbarkeit, und die Gruppen müssen nicht gelesen werden.
  if (mAsk.CommentLock = '') and Assigned(FAudience) then
  begin
    mAsk.Audience := FAudience(FLoad.Target, AJob.Card.Key);
  end;
  Result := ConfirmMove(FEnvironment.Views, mAsk, AJob.Comment);
  AJob.Audience := TAtlasAudienceChoices.AudienceOf(mAsk.Audience);
end;

/// <summary>Board-Zugriff und Transport für das Verschieben; ohne Schreibweg False und Grund in der
/// Statuszeile.</summary>
function TAtlasIdeBoardMove.Prepare(const AFrame: IAtlasBoardView; var AJob: TMoveJob): Boolean;
var
  mProvider: IAtlasTrackerProvider;
begin
  AJob.Target := FLoad.Target;
  mProvider := FLoad.ProviderOf(AJob.Target);
  AJob.Boards := TAtlasIdeBoardLoad.BoardsOf(mProvider);
  AJob.Transport := nil;
  if (mProvider <> nil) and Assigned(FTransport) then
  begin
    AJob.Transport := FTransport(mProvider, AJob.Target);
  end;
  Result := (AJob.Boards <> nil) and (AJob.Transport <> nil);
  if not Result then
  begin
    AFrame.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveFailed, [AJob.Card.Key,
      TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured)]));
  end;
end;

/// <summary>Karte im Hintergrund verschieben; das Ergebnis geht im Hauptthread an Moved.</summary>
procedure TAtlasIdeBoardMove.Run(const AJob: TMoveJob);
var
  mJob: TMoveJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeBoardMove;
  mMove: TAtlasBoardMove;
  mResult: TAtlasTrackerWriteResult;
begin
  mJob := AJob;
  mMove := TAtlasBoardMove.Create(mJob.Target, mJob.Transport, mJob.Card, mJob.Column, mJob.Comment,
    TAtlasTrackerBoard.cMoveTimeoutMs);
  mMove.Audience := mJob.Audience;
  mJob.Transport := nil;
  mKeep := Self;
  mOwner := Self;
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  if not FWorker.Run(
    procedure
    begin
      try
        mResult := mJob.Boards.MoveCard(mMove, mJob.Snapshot);
      except
        on E: Exception do
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
          TAtlasGuard.Log('Atlas-Board: Verschieben mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mMove.Transport := nil;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Moved(mJob.Card, mJob.ColumnName, mJob.Old, mResult);
      end;
    end) then
  begin
    Moved(mJob.Card, mJob.ColumnName, mJob.Old, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
  end;
end;

/// <summary>Nach der Rückfrage: Karte und Spalte im jetzt gezeigten Stand über Kennung und Spaltennamen (kann
/// inzwischen neu geladen sein) und dort erneut prüfen; fehlt eine, Grund in der Statuszeile.</summary>
function TAtlasIdeBoardMove.Relocated(const AFrame: IAtlasBoardView; var AJob: TMoveJob; out ACard: Integer): Boolean;
var
  mColumn: Integer;
  mComment: string;
  mAudience: TAtlasCommentAudience;
  mKey: string;
begin
  mKey := AJob.Card.Key;
  mComment := AJob.Comment;
  mAudience := AJob.Audience;
  Result := TAtlasBoardPlan.Relocate(AFrame.Snapshot, mKey, AJob.Snapshot.Columns[AJob.Column].Name, ACard,
    mColumn);
  if not Result then
  begin
    AFrame.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveStale, [mKey]));
    Exit;
  end;
  Result := Allowed(AFrame, ACard, mColumn, AJob);
  AJob.Comment := mComment;
  AJob.Audience := mAudience;
end;

procedure TAtlasIdeBoardMove.Move(ACard, AColumn: Integer);
var
  mFrame: IAtlasBoardView;
  mJob: TMoveJob;
  mCard: Integer;
  mGo: Boolean;
begin
  mFrame := FEnvironment.Views.BoardView;
  if FStopped or (mFrame = nil) or FMoving or not Allowed(mFrame, ACard, AColumn, mJob) then
  begin
    Exit;
  end;
  // Schon während der Rückfrage gesperrt: Aktualisieren ersetzt den Stand nicht, ein zweites Ziehen wartet.
  FMoving := True;
  try
    mGo := Confirmed(mJob) and Relocated(mFrame, mJob, mCard) and Prepare(mFrame, mJob);
  except
    FMoving := False;
    raise;
  end;
  if not mGo then
  begin
    FMoving := False;
    Exit;
  end;
  // Sofort in der Zielspalte; bei einem Fehler springt die Karte zurück.
  mJob.Old := mFrame.MoveCard(mCard, mJob.Column);
  mFrame.SetStatus(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoving, [mJob.Card.Key]));
  Run(mJob);
end;

/// <summary>Text der Statuszeile, wenn das Verschieben scheiterte.</summary>
function MoveFailedText(const ACard: TAtlasBoardCard; const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveFailed, [ACard.Key,
    TAtlasWorkflowMessages.WriteError(ACard.Key, AResult)]);
  // Abgelehnt (400) unter einer Zustandsmaschine: die erlaubten Übergänge dazu.
  if TAtlasBoardPlan.ShowsTransitions(ACard, AResult) then
  begin
    Result := TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoveTransitions, [Result, ACard.State,
      TAtlasBoardTransitions.Names(ACard)]);
  end;
end;

procedure TAtlasIdeBoardMove.Moved(const ACard: TAtlasBoardCard; const AColumn, AOldState: string;
  const AResult: TAtlasTrackerWriteResult);
var
  mFrame: IAtlasBoardView;
begin
  FMoving := False;
  mFrame := FEnvironment.Views.BoardView;
  if FStopped or (mFrame = nil) then
  begin
    Exit;
  end;
  TAtlasGuard.Log('Atlas-Board: verschoben, ' + TAtlasCiBuild.ErrorKey(AResult.Error));
  if not AResult.Succeeded then
  begin
    mFrame.RevertMove(ACard.Key, AOldState);
    mFrame.SetStatus(MoveFailedText(ACard, AResult));
    Exit;
  end;
  FMessage.Say(TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoved, [ACard.Key, AColumn]));
  // Der Tracker kann mehr geändert haben (Workflow-Regeln): neu laden.
  FLoad.Reload;
end;

end.
