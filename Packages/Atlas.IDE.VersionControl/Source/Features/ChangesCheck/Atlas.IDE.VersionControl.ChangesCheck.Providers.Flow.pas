/// <summary>Ablauf der Prüfung der Änderungen (#2585): Befehl und Commit-Dialog, Scheiben, Abbruch, Ergebnis und
/// Zurücksetzen.</summary>
/// <remarks>
/// - Check prüft alle nicht eingecheckten Änderungen der Arbeitskopie eines Projekts im laufenden Server und zeigt sie
///   im Fenster „Atlas-Ergebnisse“. Es läuft immer nur eine Prüfung: Eine neue ersetzt die alte, auch im Server.
/// - Mit vcs.checkChanges.beforeCommit startet ein neu geöffneter Commit-Dialog die Prüfung. Dann öffnet sich kein
///   Fenster; Befunde nennen Statuszeile und Hinweis. Der Commit wartet nie darauf.
/// - Ist der Server noch nicht da oder lädt er Projekte und Index, wartet der Ablauf und fragt wieder, bis zu einer
///   Grenze. Kennt der Server den Lauf nicht mehr, beginnt er einmal von vorn.
/// - Wer abbricht oder das Projekt wechselt, gibt den Lauf im Server frei (#4346). Zu welcher Arbeitskopie eine
///   Prüfung gehört, steht erst in der ersten Antwort; bis dahin bleibt sie.
/// - Die Statuszeile gilt nur für den geprüften Stand. Sie verschwindet, sobald eine Datei der Arbeitskopie gespeichert
///   wird, sich ein ungespeicherter Puffer oder auf der Platte eine geänderte Datei ändert, nach einem Commit oder
///   Wechsel des Branchs und mit einem Projekt aus einer anderen Arbeitskopie.
/// Ohne VCL und Open Tools API; Dienste, Uhr und Takt kommen aus der Shell, Texte und Statuszeile über
/// IAtlasChangesCheckDisplay. Jeder Lauf hat eine Nummer, Antworten älterer verfallen. Nur im
/// Hauptthread; Protokoll ohne Inhalt.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Providers.Flow;

interface

uses
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow,
  Atlas.IDE.VersionControl.ChangesCheck.Internals.Run;

type
  /// <summary>Ablauf der Prüfung; lebt, bis die letzte Antwort da ist.</summary>
  TAtlasChangesCheckFlow = class(TInterfacedObject, IAtlasChangesCheckFlow)
  private
    FServices: TAtlasChangesCheckServices;
    FClosed: Boolean;
    /// <summary>Zählt jede Prüfung und jedes Zurücksetzen; Antworten von davor verfallen.</summary>
    FNumber: Integer;
    FRun: TAtlasChangesCheckRun;
    FStatus: TAtlasChangesCheckStatus;
    FLine: IAtlasChangesCheckStatusLine;
    /// <summary>Lauf, den der Server noch hält; '' ohne. Die nächste Prüfung ersetzt ihn.</summary>
    FServerRun: string;
    /// <summary>Wann Projekt, Puffer und Dateien wieder verglichen werden (Uhr des Rechners).</summary>
    FLookAt: UInt64;
    /// <summary>Der Hintergrund liest gerade.</summary>
    FLooking: Boolean;
    /// <summary>Meldet AId ohne Platzhalter.</summary>
    procedure Report(AId: TAtlasChangesCheckNews);
    /// <summary>Zeigt AStatus und schaltet den Takt danach.</summary>
    procedure ShowStatus(const AStatus: TAtlasChangesCheckStatus);
    /// <summary>Zeigt den laufenden Stand AState mit den Zahlen des Ergebnisses bis jetzt.</summary>
    procedure ShowBusy(AState: TAtlasChangesCheckState);
    /// <summary>Neue Prüfung für AProject; ersetzt eine laufende.</summary>
    procedure Start(const AProject: string; AByCommand: Boolean);
    /// <summary>Hält den jetzigen Stand fest und fragt nach der ersten Scheibe.</summary>
    procedure SendFirst;
    /// <summary>Schickt die Anfrage der Prüfung; ohne Server wartet der Ablauf.</summary>
    procedure Send;
    /// <summary>Antwort AJson auf die letzte Anfrage.</summary>
    procedure Answered(const AJson: string);
    /// <summary>Scheibe AAnswer übernehmen und die nächste holen.</summary>
    procedure Take(const AAnswer: TAtlasChangesCheckAnswer);
    /// <summary>Beginnt nach „expired“ einmal von vorn; beim zweiten Mal endet die Prüfung mit AReason.</summary>
    procedure StartOver(const AReason: string);
    /// <summary>Wartet in AState und fragt später wieder; nach der Grenze endet die Prüfung.</summary>
    procedure Wait(AState: TAtlasChangesCheckState);
    /// <summary>Fragt wieder, wenn es so weit ist.</summary>
    procedure Retry;
    /// <summary>Alle Scheiben sind da: Ergebnis zeigen.</summary>
    procedure Finish;
    /// <summary>Ergebnis ins Ergebnisfenster: AOpen öffnet es, sonst folgt nur eine schon gezeigte Liste.</summary>
    procedure Deliver(AOpen: Boolean);
    /// <summary>Beendet die Prüfung, weil es nichts zu melden gibt; AReason erfährt nur, wer den Befehl gerufen
    /// hat.</summary>
    procedure Quit(AReason: TAtlasChangesCheckNews);
    /// <summary>Beendet die Prüfung mit der Meldung AText.</summary>
    procedure Fail(const AText: string);
    /// <summary>Verwirft Prüfung bzw. Ergebnis und nimmt Statuszeile und Hinweis weg.</summary>
    procedure Drop;
    /// <summary>Wie Drop; gibt auch den Lauf frei, den der Server noch hält.</summary>
    procedure Cancel;
    /// <summary>Gilt der geprüfte Stand nicht mehr?</summary>
    function IsStale: Boolean;
    /// <summary>Vergleicht in Abständen Projekt, Puffer und Dateien mit dem geprüften Stand.</summary>
    procedure Watch;
    /// <summary>Liest Marke und Dateien im Hintergrund.</summary>
    procedure Look;
    /// <summary>Vergleicht ALook mit dem geprüften Stand.</summary>
    procedure Looked(const ALook: TAtlasChangesCheckLook);
    /// <summary>Ein Commit-Dialog ist aufgegangen.</summary>
    procedure DialogOpened;
    /// <summary>Klick auf die Statuszeile: abbrechen bzw. Ergebnis zeigen.</summary>
    procedure Click;
  public
    /// <summary>Ablauf mit den Diensten AServices, ohne Prüfung.</summary>
    constructor Create(const AServices: TAtlasChangesCheckServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    procedure Check(const AProject: string);
    /// <inheritdoc/>
    procedure ShowResults;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <inheritdoc/>
    procedure Tick;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Base.Foundation.Results;

const
  /// <summary>Die Prüfung läuft oder wartet.</summary>
  cBusy = [TAtlasChangesCheckState.WaitingForServer, TAtlasChangesCheckState.WaitingForIndex,
    TAtlasChangesCheckState.Running];
  /// <summary>Es gibt ein gültiges Ergebnis.</summary>
  cFinished = [TAtlasChangesCheckState.Clean, TAtlasChangesCheckState.Findings];
  /// <summary>Abstand, in dem ein wartender Ablauf den Server wieder fragt, in ms.</summary>
  cRetryMs = 2000;
  /// <summary>Abstand, in dem Projekt, Puffer und Dateien mit dem geprüften Stand verglichen werden, in ms.
  /// </summary>
  cLookMs = 2000;
  /// <summary>So lange wartet der Ablauf auf den Start des Servers, in ms.</summary>
  cServerLimitMs = 60000;
  /// <summary>So lange wartet er auf Projekte und Index, in ms; große Projekte brauchen beim ersten Mal Minuten.
  /// </summary>
  cIndexLimitMs = 600000;

/// <summary>Gibt über AServices den Lauf ARun des Projekts AProject im Server frei; '' tut nichts.</summary>
procedure Release(const AServices: TAtlasChangesCheckServices; const AProject, ARun: string);
var
  mRequest: TAtlasChangesCheckRequest;
begin
  if ARun = '' then
  begin
    Exit;
  end;
  mRequest := Default(TAtlasChangesCheckRequest);
  mRequest.Folder := AProject;
  mRequest.Run := ARun;
  mRequest.Release := True;
  // Ohne Server gibt es auch den Lauf nicht mehr.
  AServices.Ask(AServices.Plan.Arguments(mRequest),
    procedure(AAnswer: string)
    begin
      // Nichts zu tun: Der Server hat den Lauf freigegeben oder kannte ihn nicht.
    end);
end;

/// <summary>Späte Antwort AJson einer verworfenen Prüfung von AProject: Ihr Lauf wird nicht mehr gebraucht. Den Lauf
/// ACurrent ersetzt die neue Prüfung selbst.</summary>
procedure ReleaseDiscarded(const AServices: TAtlasChangesCheckServices; const AProject, AJson, ACurrent: string);
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mAnswer := AServices.Plan.Read(AJson);
  if (mAnswer.Error = TAtlasChangesCheckError.None) and not mAnswer.Done and (mAnswer.Run <> ACurrent) then
  begin
    Release(AServices, AProject, mAnswer.Run);
  end;
end;

/// <summary>Gehört das aktive Projekt nicht mehr zur Arbeitskopie, die ARun prüft? Ein anderes Projekt zählt erst,
/// wenn der Server sie genannt hat.</summary>
function LeftWorkingCopy(const AServices: TAtlasChangesCheckServices; const ARun: TAtlasChangesCheckRun): Boolean;
var
  mProject: string;
begin
  mProject := AServices.ActiveProject();
  Result := not TPathKeys.Same(mProject, ARun.Active) and ((mProject = '') or
    ((ARun.Result.Root <> '') and not AServices.Plan.Covers(ARun.Result, mProject)));
end;

{ TAtlasChangesCheckFlow }

constructor TAtlasChangesCheckFlow.Create(const AServices: TAtlasChangesCheckServices);
begin
  inherited Create;
  FServices := AServices;
  FLine := FServices.Display.NewLine(
    procedure
    begin
      Click;
    end);
end;

destructor TAtlasChangesCheckFlow.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAtlasChangesCheckFlow.Close;
begin
  if not FClosed then
  begin
    Drop;
    FServices.Beat(False);
  end;
  FClosed := True;
  FLine := nil;
  FServices := Default(TAtlasChangesCheckServices);
end;

procedure TAtlasChangesCheckFlow.Report(AId: TAtlasChangesCheckNews);
begin
  FServices.Report(FServices.Display.NewsText(AId));
end;

procedure TAtlasChangesCheckFlow.ShowStatus(const AStatus: TAtlasChangesCheckStatus);
begin
  FStatus := AStatus;
  FLine.Show(AStatus);
  ApplySettings;
end;

procedure TAtlasChangesCheckFlow.ShowBusy(AState: TAtlasChangesCheckState);
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus := Default(TAtlasChangesCheckStatus);
  mStatus.State := AState;
  mStatus.Position := Length(FRun.Result.Files);
  mStatus.Total := FRun.Result.Total;
  ShowStatus(mStatus);
end;

procedure TAtlasChangesCheckFlow.ApplySettings;
begin
  if FClosed then
  begin
    Exit;
  end;
  FServices.Beat((FStatus.State <> TAtlasChangesCheckState.Idle) or FServices.BeforeCommit());
end;

procedure TAtlasChangesCheckFlow.Check(const AProject: string);
begin
  if FClosed then
  begin
    Exit;
  end;
  if AProject = '' then
  begin
    Report(TAtlasChangesCheckNews.NoWorkingCopy);
  end
  else
  begin
    Start(AProject, True);
  end;
end;

procedure TAtlasChangesCheckFlow.Start(const AProject: string; AByCommand: Boolean);
begin
  Drop;
  FRun.Project := AProject;
  FRun.Active := FServices.ActiveProject();
  FRun.ByCommand := AByCommand;
  FRun.ForCommit := not AByCommand;
  FLookAt := FServices.Ticks() + cLookMs;
  SendFirst;
end;

procedure TAtlasChangesCheckFlow.SendFirst;
begin
  FRun.Request := Default(TAtlasChangesCheckRequest);
  FRun.Request.Folder := FRun.Project;
  FRun.Request.ChangedLines := FServices.ChangedLinesOnly();
  FRun.Request.Run := FServerRun;
  FRun.Request.Texts := FServices.UnsentTexts();
  FRun.Result := Default(TAtlasChangesCheckResult);
  FRun.Result.ChangedLines := FRun.Request.ChangedLines;
  FRun.StartedUtc := FServices.UtcNow();
  FRun.Edits := FServices.Edits();
  FRun.MarkerKnown := False;
  FRun.Stale := False;
  Look;
  Send;
end;

procedure TAtlasChangesCheckFlow.Send;
var
  mKeep: IAtlasChangesCheckFlow;
  mNumber: Integer;
  mProject: string;
begin
  mKeep := Self;
  mNumber := FNumber;
  mProject := FRun.Project;
  FRun.Pending := FServices.Ask(FServices.Plan.Arguments(FRun.Request),
    procedure(AAnswer: string)
    begin
      if (mKeep = nil) or FClosed then
      begin
        Exit;
      end;
      if mNumber = FNumber then
      begin
        Answered(AAnswer);
      end
      else
      begin
        ReleaseDiscarded(FServices, mProject, AAnswer, FServerRun);
      end;
    end);
  if not FRun.Pending then
  begin
    Wait(TAtlasChangesCheckState.WaitingForServer);
  end
  else if FStatus.State <> TAtlasChangesCheckState.WaitingForIndex then
  begin
    ShowBusy(TAtlasChangesCheckState.Running);
  end;
end;

procedure TAtlasChangesCheckFlow.Answered(const AJson: string);
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  FRun.Pending := False;
  mAnswer := FServices.Plan.Read(AJson);
  if (mAnswer.Error = TAtlasChangesCheckError.None) and not mAnswer.Done and
    (mAnswer.Next <= FRun.Request.From) then
  begin
    // Ohne Fortschritt fragte der Ablauf endlos weiter.
    mAnswer.Error := TAtlasChangesCheckError.Failed;
  end;
  case mAnswer.Error of
    TAtlasChangesCheckError.None:
      Take(mAnswer);
    TAtlasChangesCheckError.IndexLoading:
      Wait(TAtlasChangesCheckState.WaitingForIndex);
    TAtlasChangesCheckError.NoWorkingCopy:
      Quit(TAtlasChangesCheckNews.NoWorkingCopy);
    TAtlasChangesCheckError.Expired:
      StartOver(FServices.Display.Failure(mAnswer));
  else
    Fail(FServices.Display.Failure(mAnswer));
  end;
end;

procedure TAtlasChangesCheckFlow.Take(const AAnswer: TAtlasChangesCheckAnswer);
begin
  FRun.Result := FServices.Plan.Joined(FRun.Result, AAnswer);
  FServerRun := AAnswer.Run;
  if AAnswer.Done then
  begin
    FServerRun := '';
  end;
  if LeftWorkingCopy(FServices, FRun) then
  begin
    Cancel;
  end
  else if AAnswer.Done then
  begin
    Finish;
  end
  else
  begin
    FRun.Request := FServices.Plan.FollowUp(FRun.Request, AAnswer);
    ShowBusy(TAtlasChangesCheckState.Running);
    Send;
  end;
end;

procedure TAtlasChangesCheckFlow.StartOver(const AReason: string);
begin
  FServerRun := '';
  if FRun.Restarted then
  begin
    Fail(AReason);
  end
  else
  begin
    FRun.Restarted := True;
    SendFirst;
  end;
end;

procedure TAtlasChangesCheckFlow.Wait(AState: TAtlasChangesCheckState);
var
  mNow, mLimit: UInt64;
  mReason: TAtlasChangesCheckNews;
begin
  mNow := FServices.Ticks();
  mLimit := cServerLimitMs;
  mReason := TAtlasChangesCheckNews.NoServer;
  if AState = TAtlasChangesCheckState.WaitingForIndex then
  begin
    mLimit := cIndexLimitMs;
    mReason := TAtlasChangesCheckNews.IndexLoading;
  end;
  if FStatus.State <> AState then
  begin
    FRun.WaitingSince := mNow;
  end;
  if mNow - FRun.WaitingSince >= mLimit then
  begin
    Fail(FServices.Display.NewsText(mReason));
  end
  else
  begin
    FRun.RetryAt := mNow + cRetryMs;
    ShowBusy(AState);
  end;
end;

procedure TAtlasChangesCheckFlow.Retry;
begin
  if FRun.Pending or (FServices.Ticks() < FRun.RetryAt) then
  begin
    Exit;
  end;
  if FRun.Request.From = 0 then
  begin
    // Bis hierhin kann der Benutzer weitergetippt haben.
    SendFirst;
  end
  else
  begin
    Send;
  end;
end;

procedure TAtlasChangesCheckFlow.Deliver(AOpen: Boolean);
var
  mWindow: IAtlasResultsItems;
begin
  mWindow := FServices.Results();
  if mWindow = nil then
  begin
    Exit;
  end;
  if AOpen then
  begin
    mWindow.ShowItems(FServices.Display.Results(FRun.Result));
  end
  else
  begin
    mWindow.RefreshItems(FServices.Display.Results(FRun.Result));
  end;
end;

procedure TAtlasChangesCheckFlow.Finish;
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus := FServices.Plan.StatusOf(FRun.Result);
  if mStatus.Total = 0 then
  begin
    Quit(TAtlasChangesCheckNews.NoChanges);
    Exit;
  end;
  Deliver(FRun.ByCommand);
  if mStatus.State = TAtlasChangesCheckState.Idle then
  begin
    Quit(TAtlasChangesCheckNews.NothingChecked);
  end
  else if IsStale then
  begin
    Fail(FServices.Display.NewsText(TAtlasChangesCheckNews.ChangedMeanwhile));
  end
  else
  begin
    ShowStatus(mStatus);
    // Der nächste Takt nimmt den Stand der geprüften Dateien auf.
    FLookAt := 0;
    if FRun.ForCommit and (mStatus.State = TAtlasChangesCheckState.Findings) then
    begin
      FServices.Notify(FServices.Display.Notice(FRun.Result), mStatus.HasErrors);
    end;
  end;
end;

procedure TAtlasChangesCheckFlow.Quit(AReason: TAtlasChangesCheckNews);
begin
  if FRun.ByCommand then
  begin
    Fail(FServices.Display.NewsText(AReason));
  end
  else
  begin
    Drop;
  end;
end;

procedure TAtlasChangesCheckFlow.Fail(const AText: string);
begin
  Cancel;
  FServices.Report(AText);
end;

procedure TAtlasChangesCheckFlow.Drop;
begin
  Inc(FNumber);
  FRun := Default(TAtlasChangesCheckRun);
  FServices.Dismiss();
  ShowStatus(Default(TAtlasChangesCheckStatus));
end;

procedure TAtlasChangesCheckFlow.Cancel;
var
  mProject, mRun: string;
begin
  mProject := FRun.Project;
  mRun := FServerRun;
  FServerRun := '';
  Drop;
  Release(FServices, mProject, mRun);
end;

function TAtlasChangesCheckFlow.IsStale: Boolean;
begin
  Result := FRun.Stale or (FServices.Edits() <> FRun.Edits);
end;

procedure TAtlasChangesCheckFlow.Watch;
begin
  if FServices.Ticks() < FLookAt then
  begin
    Exit;
  end;
  FLookAt := FServices.Ticks() + cLookMs;
  if LeftWorkingCopy(FServices, FRun) then
  begin
    Cancel;
  end
  else if FStatus.State in cFinished then
  begin
    if IsStale then
    begin
      Drop;
    end
    else
    begin
      Look;
    end;
  end;
end;

procedure TAtlasChangesCheckFlow.Look;
var
  mKeep: IAtlasChangesCheckFlow;
  mPlan: IAtlasChangesCheckPlan;
  mMarker: TFunc<string, string>;
  mResult: TAtlasChangesCheckResult;
  mProject: string;
  mStartedUtc: TDateTime;
  mNumber: Integer;
  mComplete: Boolean;
  mLook: TAtlasChangesCheckLook;
begin
  if FLooking then
  begin
    Exit;
  end;
  mKeep := Self;
  mNumber := FNumber;
  // Der Hintergrund fasst nur an, was hier kopiert ist.
  mPlan := FServices.Plan;
  mMarker := FServices.Marker;
  mResult := FRun.Result;
  mProject := FRun.Project;
  mStartedUtc := FRun.StartedUtc;
  // Der Stempel einer noch unvollständigen Liste wiche am Ende vom fertigen Ergebnis ab (#4346).
  mComplete := FStatus.State in cFinished;
  FLooking := FServices.Work(
    procedure
    begin
      mLook.Marker := mMarker(mProject);
      if mComplete then
      begin
        mLook.Stamp := mPlan.Stamp(mResult);
        mLook.Written := mPlan.AnyWrittenSince(mResult, mStartedUtc);
      end;
    end,
    procedure
    begin
      if (mKeep = nil) or FClosed then
      begin
        Exit;
      end;
      FLooking := False;
      if mNumber = FNumber then
      begin
        Looked(mLook);
      end
      else if FStatus.State in cBusy then
      begin
        // Eine neue Prüfung hat begonnen, während der Hintergrund noch für die alte las.
        Look;
      end;
    end);
end;

procedure TAtlasChangesCheckFlow.Looked(const ALook: TAtlasChangesCheckLook);
begin
  if not FRun.MarkerKnown then
  begin
    FRun.Marker := ALook.Marker;
    FRun.MarkerKnown := True;
  end;
  FRun.Stale := FRun.Stale or (ALook.Marker <> FRun.Marker);
  if ALook.Stamp <> '' then
  begin
    if FRun.Stamp = '' then
    begin
      FRun.Stamp := ALook.Stamp;
      FRun.Stale := FRun.Stale or ALook.Written;
    end;
    FRun.Stale := FRun.Stale or (ALook.Stamp <> FRun.Stamp);
  end;
  if FRun.Stale and (FStatus.State in cFinished) then
  begin
    Drop;
  end;
end;

procedure TAtlasChangesCheckFlow.FileSaved(const AFileName: string);
begin
  // Die IDE meldet Gespeichertes erst nach einem Moment: Was vor der Prüfung auf der Platte lag, ist geprüft.
  if (FStatus.State <> TAtlasChangesCheckState.Idle) and
    ((FRun.Result.Root = '') or FServices.Plan.Covers(FRun.Result, AFileName)) and
    FServices.Plan.WrittenSince(AFileName, FRun.StartedUtc) then
  begin
    FRun.Stale := True;
    if FStatus.State in cFinished then
    begin
      Drop;
    end;
  end;
end;

procedure TAtlasChangesCheckFlow.DialogOpened;
var
  mProject: string;
begin
  if FStatus.State in cBusy then
  begin
    FRun.ForCommit := True;
  end
  else
  begin
    mProject := FServices.ActiveProject();
    if mProject <> '' then
    begin
      Start(mProject, False);
    end;
  end;
end;

procedure TAtlasChangesCheckFlow.Tick;
begin
  if FClosed then
  begin
    Exit;
  end;
  if FServices.BeforeCommit() and FServices.CommitDialogOpened() then
  begin
    DialogOpened;
  end;
  if FStatus.State <> TAtlasChangesCheckState.Idle then
  begin
    Watch;
  end;
  if FStatus.State in [TAtlasChangesCheckState.WaitingForServer, TAtlasChangesCheckState.WaitingForIndex] then
  begin
    Retry;
  end;
end;

procedure TAtlasChangesCheckFlow.ShowResults;
begin
  if FStatus.State in cFinished then
  begin
    Deliver(True);
  end;
end;

procedure TAtlasChangesCheckFlow.Click;
begin
  if FStatus.State in cBusy then
  begin
    Cancel;
    Report(TAtlasChangesCheckNews.Cancelled);
  end
  else
  begin
    ShowResults;
  end;
end;

end.
