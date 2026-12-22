/// <summary>Ablauf der Prüfung der Änderungen (#2585): Befehl und Commit-Dialog, Scheiben, Abbruch, Ergebnis und
/// Zurücksetzen.</summary>
/// <remarks>
/// - Check prüft alle nicht eingecheckten Änderungen der Arbeitskopie eines Projekts im laufenden Server und zeigt sie
///   im Fenster „Atlas-Ergebnisse“. Es läuft immer nur eine Prüfung: Eine neue ersetzt die alte, auch im Server.
/// - Mit vcs.checkChanges.beforeCommit startet ein neu geöffneter Commit-Dialog die Prüfung. Dann öffnet sich kein
///   Fenster; Befunde nennen Statuszeile und Hinweis. Der Commit wartet nie darauf.
/// - Ist der Server noch nicht da oder lädt er Projekte und Index, wartet der Ablauf und fragt wieder, bis zu einer
///   Grenze. Kennt der Server den Lauf nicht mehr, beginnt er einmal von vorn.
/// - Die Statuszeile gilt nur für den geprüften Stand. Sie verschwindet, sobald eine Datei der Arbeitskopie gespeichert
///   wird, sich ein ungespeicherter Puffer oder auf der Platte eine geänderte Datei ändert, nach einem Commit oder
///   Wechsel des Branchs und mit einem Projekt aus einer anderen Arbeitskopie.
/// Ohne VCL und Open Tools API; Dienste, Uhr und Takt kommen aus der Shell (Install). Jeder Lauf hat eine Nummer,
/// Antworten älterer verfallen. Nur im Hauptthread; Protokoll ohne Inhalt.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>Schickt AArguments mit atlas.server.checkChanges an den Server; ADone bekommt später die Antwort im
  /// Hauptthread, '' ohne eine. False ohne laufenden Server, dann kommt ADone nicht.</summary>
  TAtlasChangesCheckAsk = reference to function(const AArguments: string; const ADone: TProc<string>): Boolean;

  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasChangesCheckWork = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was die Prüfung der Änderungen von außen bekommt (aus der Shell).</summary>
  TAtlasChangesCheckServices = record
    /// <summary>JSON, Zählung und die Frage, ob ein Ergebnis noch gilt.</summary>
    Plan: IAtlasChangesCheckPlan;
    /// <summary>Statusfeld.</summary>
    Status: IAtlasStatusRegistry;
    /// <summary>vcs.checkChanges.beforeCommit.</summary>
    BeforeCommit: TFunc<Boolean>;
    /// <summary>vcs.checkChanges.changedLinesOnly.</summary>
    ChangedLinesOnly: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>True einmal je Commit-Dialog, sobald er vorn liegt.</summary>
    CommitDialogOpened: TFunc<Boolean>;
    /// <summary>Gleicht offene Puffer mit dem Server ab und liefert die Texte ungespeicherter Dateien, die er nicht
    /// kennt.</summary>
    UnsentTexts: TFunc<TArray<TAtlasChangesCheckText>>;
    /// <summary>Kennzeichen aller ungespeicherten Puffer; ändert sich mit jedem anderen Text.</summary>
    Edits: TFunc<string>;
    /// <summary>Marke der Arbeitskopie eines Projekts (IAtlasVersionControl.ChangeMarker). Läuft im Hintergrund.
    /// </summary>
    Marker: TFunc<string, string>;
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasChangesCheckAsk;
    /// <summary>Arbeit im Hintergrund.</summary>
    Work: TAtlasChangesCheckWork;
    /// <summary>Ergebnisfenster; nil ohne. Wird jedes Mal neu gefragt.</summary>
    Results: TFunc<IAtlasResultsItems>;
    /// <summary>Hinweis mit Überschrift und Text und dem Weg zum Ergebnis.</summary>
    Notify: TProc<string, string>;
    /// <summary>Nimmt den Hinweis weg.</summary>
    Dismiss: TProc;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Report: TProc<string>;
    /// <summary>Schaltet den Takt ein oder aus, in dem Tick kommt.</summary>
    Beat: TProc<Boolean>;
    /// <summary>Uhr des Rechners in ms.</summary>
    Ticks: TFunc<UInt64>;
    /// <summary>Jetzige Zeit in UTC, vergleichbar mit Schreibzeiten von Dateien.</summary>
    UtcNow: TFunc<TDateTime>;
  end;

  /// <summary>Prüfung der Änderungen von außen: anhalten, Befehl, Einstellungen und Ereignisse der IDE.</summary>
  TAtlasIdeChangesCheck = class
  private class var
    FState: IInterface;
  public
    /// <summary>Startet den Ablauf mit den Diensten aus der Shell.</summary>
    class procedure Install(const AServices: TAtlasChangesCheckServices); static;
    /// <summary>Hält den Ablauf an: Statuszeile und Hinweis verschwinden, Antworten unterwegs verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehl „Änderungen prüfen“ für die Arbeitskopie des Projekts AProject.</summary>
    class procedure Check(const AProject: string); static;
    /// <summary>Zeigt das gültige Ergebnis noch einmal; ohne eines nichts.</summary>
    class procedure ShowResults; static;
    /// <summary>Übernimmt vcs.checkChanges.beforeCommit.</summary>
    class procedure ApplySettings; static;
    /// <summary>Die IDE hat AFileName gespeichert.</summary>
    class procedure FileSaved(const AFileName: string); static;
    /// <summary>Ein Takt: Commit-Dialog, Warten und Zurücksetzen (Zeitgeber, Tests).</summary>
    class procedure Tick; static;
  end;

implementation

uses
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.StatusLine,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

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

type
  /// <summary>Zugang zum laufenden Ablauf hinter FState.</summary>
  IChangesCheckState = interface
    ['{E4A1C7D2-90B3-4F58-B6E1-2D7C58A9F036}']
    /// <summary>Hört auf; spätere Antworten verfallen.</summary>
    procedure Close;
    /// <summary>Prüft die Arbeitskopie von AProject auf Befehl.</summary>
    procedure Check(const AProject: string);
    /// <summary>Zeigt das gültige Ergebnis.</summary>
    procedure ShowResults;
    /// <summary>Takt nach Einstellung und Stand ein- oder ausschalten.</summary>
    procedure ApplySettings;
    /// <summary>AFileName wurde gespeichert.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Ein Takt.</summary>
    procedure Tick;
  end;

  /// <summary>Eine Prüfung mit dem Stand der Dateien, für den sie gilt.</summary>
  TChangesCheckRun = record
    /// <summary>Geprüftes Projekt.</summary>
    Project: string;
    /// <summary>Aktives Projekt beim Start; beim Kontextmenü nicht immer dasselbe.</summary>
    Active: string;
    /// <summary>Auf Befehl gestartet: zeigt das Ergebnisfenster und meldet auch, wenn nichts zu prüfen war.</summary>
    ByCommand: Boolean;
    /// <summary>Ein Commit-Dialog wartet: Befunde kommen als Hinweis.</summary>
    ForCommit: Boolean;
    /// <summary>Hat nach „expired“ schon einmal von vorn begonnen.</summary>
    Restarted: Boolean;
    /// <summary>Eine Anfrage ist unterwegs.</summary>
    Pending: Boolean;
    /// <summary>Beginn der ersten Scheibe; spätere Schreibzeiten gehören nicht mehr zum geprüften Stand.</summary>
    StartedUtc: TDateTime;
    /// <summary>Ungespeicherte Puffer beim Beginn.</summary>
    Edits: string;
    /// <summary>Marke der Arbeitskopie beim Beginn; gilt erst mit MarkerKnown.</summary>
    Marker: string;
    MarkerKnown: Boolean;
    /// <summary>Größe und Zeit der Dateien nach der Prüfung; '' noch nicht gelesen.</summary>
    Stamp: string;
    /// <summary>Seit dem Beginn hat sich etwas geändert.</summary>
    Stale: Boolean;
    /// <summary>Seit wann der Ablauf wartet und wann er wieder fragt (Uhr des Rechners).</summary>
    WaitingSince: UInt64;
    RetryAt: UInt64;
    /// <summary>Anfrage nach der Scheibe, auf die der Ablauf wartet.</summary>
    Request: TAtlasChangesCheckRequest;
    /// <summary>Ergebnis bis jetzt.</summary>
    Result: TAtlasChangesCheckResult;
  end;

  /// <summary>Was der Hintergrund gelesen hat.</summary>
  TChangesCheckLook = record
    /// <summary>Marke der Arbeitskopie.</summary>
    Marker: string;
    /// <summary>Größe und Zeit der Dateien des Ergebnisses.</summary>
    Stamp: string;
    /// <summary>Eine davon wurde nach dem Beginn der Prüfung geschrieben.</summary>
    Written: Boolean;
  end;

  /// <summary>Ablauf der Prüfung; lebt, bis die letzte Antwort da ist.</summary>
  TChangesCheckState = class(TInterfacedObject, IChangesCheckState)
  private
    FServices: TAtlasChangesCheckServices;
    FClosed: Boolean;
    /// <summary>Zählt jede Prüfung und jedes Zurücksetzen; Antworten von davor verfallen.</summary>
    FNumber: Integer;
    FRun: TChangesCheckRun;
    FStatus: TAtlasChangesCheckStatus;
    FLine: TAtlasChangesCheckStatusLine;
    /// <summary>Lauf, den der Server noch hält; '' ohne. Die nächste Prüfung ersetzt ihn.</summary>
    FServerRun: string;
    /// <summary>Wann Projekt, Puffer und Dateien wieder verglichen werden (Uhr des Rechners).</summary>
    FLookAt: UInt64;
    /// <summary>Der Hintergrund liest gerade.</summary>
    FLooking: Boolean;
    /// <summary>Meldet AId ohne Platzhalter.</summary>
    procedure Report(AId: TAtlasChangesCheckTextId);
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
    procedure Quit(AReason: TAtlasChangesCheckTextId);
    /// <summary>Beendet die Prüfung mit der Meldung AText.</summary>
    procedure Fail(const AText: string);
    /// <summary>Verwirft Prüfung bzw. Ergebnis und nimmt Statuszeile und Hinweis weg.</summary>
    procedure Drop;
    /// <summary>Gehört das aktive Projekt nicht mehr zur geprüften Arbeitskopie?</summary>
    function LeftWorkingCopy: Boolean;
    /// <summary>Gilt der geprüfte Stand nicht mehr?</summary>
    function IsStale: Boolean;
    /// <summary>Vergleicht in Abständen Projekt, Puffer und Dateien mit dem geprüften Stand.</summary>
    procedure Watch;
    /// <summary>Liest Marke und Dateien im Hintergrund.</summary>
    procedure Look;
    /// <summary>Vergleicht ALook mit dem geprüften Stand.</summary>
    procedure Looked(const ALook: TChangesCheckLook);
    /// <summary>Ein Commit-Dialog ist aufgegangen.</summary>
    procedure DialogOpened;
    /// <summary>Klick auf die Statuszeile: abbrechen bzw. Ergebnis zeigen.</summary>
    procedure Click;
    { IChangesCheckState }
    procedure Close;
    procedure Check(const AProject: string);
    procedure ShowResults;
    procedure ApplySettings;
    procedure FileSaved(const AFileName: string);
    procedure Tick;
  public
    /// <summary>Ablauf mit den Diensten AServices, ohne Prüfung.</summary>
    constructor Create(const AServices: TAtlasChangesCheckServices);
    /// <inheritdoc/>
    destructor Destroy; override;
  end;

{ TChangesCheckState }

constructor TChangesCheckState.Create(const AServices: TAtlasChangesCheckServices);
begin
  inherited Create;
  FServices := AServices;
  FLine := TAtlasChangesCheckStatusLine.Create(FServices.Status,
    procedure
    begin
      Click;
    end);
end;

destructor TChangesCheckState.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TChangesCheckState.Close;
begin
  if not FClosed then
  begin
    Drop;
    FServices.Beat(False);
  end;
  FClosed := True;
  FreeAndNil(FLine);
  FServices := Default(TAtlasChangesCheckServices);
end;

procedure TChangesCheckState.Report(AId: TAtlasChangesCheckTextId);
begin
  FServices.Report(TAtlasChangesCheckTexts.Text(AId));
end;

procedure TChangesCheckState.ShowStatus(const AStatus: TAtlasChangesCheckStatus);
begin
  FStatus := AStatus;
  FLine.Show(AStatus);
  ApplySettings;
end;

procedure TChangesCheckState.ShowBusy(AState: TAtlasChangesCheckState);
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus := Default(TAtlasChangesCheckStatus);
  mStatus.State := AState;
  mStatus.Position := Length(FRun.Result.Files);
  mStatus.Total := FRun.Result.Total;
  ShowStatus(mStatus);
end;

procedure TChangesCheckState.ApplySettings;
begin
  FServices.Beat((FStatus.State <> TAtlasChangesCheckState.Idle) or FServices.BeforeCommit());
end;

procedure TChangesCheckState.Check(const AProject: string);
begin
  if AProject = '' then
  begin
    Report(TAtlasChangesCheckTextId.NoWorkingCopy);
  end
  else
  begin
    Start(AProject, True);
  end;
end;

procedure TChangesCheckState.Start(const AProject: string; AByCommand: Boolean);
begin
  Drop;
  FRun.Project := AProject;
  FRun.Active := FServices.ActiveProject();
  FRun.ByCommand := AByCommand;
  FRun.ForCommit := not AByCommand;
  FLookAt := FServices.Ticks() + cLookMs;
  SendFirst;
end;

procedure TChangesCheckState.SendFirst;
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

procedure TChangesCheckState.Send;
var
  mKeep: IChangesCheckState;
  mNumber: Integer;
begin
  mKeep := Self;
  mNumber := FNumber;
  FRun.Pending := FServices.Ask(FServices.Plan.Arguments(FRun.Request),
    procedure(AAnswer: string)
    begin
      if (mKeep <> nil) and not FClosed and (mNumber = FNumber) then
      begin
        Answered(AAnswer);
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

procedure TChangesCheckState.Answered(const AJson: string);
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
      Quit(TAtlasChangesCheckTextId.NoWorkingCopy);
    TAtlasChangesCheckError.Expired:
      StartOver(TAtlasChangesCheckCaptions.Failure(mAnswer));
  else
    Fail(TAtlasChangesCheckCaptions.Failure(mAnswer));
  end;
end;

procedure TChangesCheckState.Take(const AAnswer: TAtlasChangesCheckAnswer);
begin
  FRun.Result := FServices.Plan.Joined(FRun.Result, AAnswer);
  if AAnswer.Done then
  begin
    FServerRun := '';
    Finish;
  end
  else
  begin
    FServerRun := AAnswer.Run;
    FRun.Request := FServices.Plan.FollowUp(FRun.Request, AAnswer);
    ShowBusy(TAtlasChangesCheckState.Running);
    Send;
  end;
end;

procedure TChangesCheckState.StartOver(const AReason: string);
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

procedure TChangesCheckState.Wait(AState: TAtlasChangesCheckState);
var
  mNow, mLimit: UInt64;
  mReason: TAtlasChangesCheckTextId;
begin
  mNow := FServices.Ticks();
  mLimit := cServerLimitMs;
  mReason := TAtlasChangesCheckTextId.NoServer;
  if AState = TAtlasChangesCheckState.WaitingForIndex then
  begin
    mLimit := cIndexLimitMs;
    mReason := TAtlasChangesCheckTextId.IndexLoading;
  end;
  if FStatus.State <> AState then
  begin
    FRun.WaitingSince := mNow;
  end;
  if mNow - FRun.WaitingSince >= mLimit then
  begin
    Fail(TAtlasChangesCheckTexts.Text(mReason));
  end
  else
  begin
    FRun.RetryAt := mNow + cRetryMs;
    ShowBusy(AState);
  end;
end;

procedure TChangesCheckState.Retry;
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

procedure TChangesCheckState.Deliver(AOpen: Boolean);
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
    mWindow.ShowItems(TAtlasChangesCheckCaptions.Results(FRun.Result));
  end
  else
  begin
    mWindow.RefreshItems(TAtlasChangesCheckCaptions.Results(FRun.Result));
  end;
end;

procedure TChangesCheckState.Finish;
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus := FServices.Plan.StatusOf(FRun.Result);
  if mStatus.Total = 0 then
  begin
    Quit(TAtlasChangesCheckTextId.NoChanges);
    Exit;
  end;
  Deliver(FRun.ByCommand);
  if mStatus.State = TAtlasChangesCheckState.Idle then
  begin
    Quit(TAtlasChangesCheckTextId.NothingChecked);
  end
  else if IsStale then
  begin
    Fail(TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.ChangedMeanwhile));
  end
  else
  begin
    ShowStatus(mStatus);
    // Der nächste Takt nimmt den Stand der geprüften Dateien auf.
    FLookAt := 0;
    if FRun.ForCommit and (mStatus.State = TAtlasChangesCheckState.Findings) then
    begin
      FServices.Notify(TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeTitle),
        TAtlasChangesCheckCaptions.Notice(FRun.Result));
    end;
  end;
end;

procedure TChangesCheckState.Quit(AReason: TAtlasChangesCheckTextId);
begin
  if FRun.ByCommand then
  begin
    Fail(TAtlasChangesCheckTexts.Text(AReason));
  end
  else
  begin
    Drop;
  end;
end;

procedure TChangesCheckState.Fail(const AText: string);
begin
  Drop;
  FServices.Report(AText);
end;

procedure TChangesCheckState.Drop;
begin
  Inc(FNumber);
  FRun := Default(TChangesCheckRun);
  FServices.Dismiss();
  ShowStatus(Default(TAtlasChangesCheckStatus));
end;

function TChangesCheckState.LeftWorkingCopy: Boolean;
var
  mProject: string;
begin
  mProject := FServices.ActiveProject();
  Result := not SameFileName(mProject, FRun.Active) and not FServices.Plan.Covers(FRun.Result, mProject);
end;

function TChangesCheckState.IsStale: Boolean;
begin
  Result := FRun.Stale or (FServices.Edits() <> FRun.Edits);
end;

procedure TChangesCheckState.Watch;
begin
  if FServices.Ticks() < FLookAt then
  begin
    Exit;
  end;
  FLookAt := FServices.Ticks() + cLookMs;
  if LeftWorkingCopy then
  begin
    Drop;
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

procedure TChangesCheckState.Look;
var
  mKeep: IChangesCheckState;
  mPlan: IAtlasChangesCheckPlan;
  mMarker: TFunc<string, string>;
  mResult: TAtlasChangesCheckResult;
  mProject: string;
  mStartedUtc: TDateTime;
  mNumber: Integer;
  mLook: TChangesCheckLook;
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
  FLooking := FServices.Work(
    procedure
    begin
      mLook.Marker := mMarker(mProject);
      mLook.Stamp := mPlan.Stamp(mResult);
      mLook.Written := mPlan.AnyWrittenSince(mResult, mStartedUtc);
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

procedure TChangesCheckState.Looked(const ALook: TChangesCheckLook);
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

procedure TChangesCheckState.FileSaved(const AFileName: string);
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

procedure TChangesCheckState.DialogOpened;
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

procedure TChangesCheckState.Tick;
begin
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

procedure TChangesCheckState.ShowResults;
begin
  if FStatus.State in cFinished then
  begin
    Deliver(True);
  end;
end;

procedure TChangesCheckState.Click;
begin
  if FStatus.State in cBusy then
  begin
    Drop;
    Report(TAtlasChangesCheckTextId.Cancelled);
  end
  else
  begin
    ShowResults;
  end;
end;

{ TAtlasIdeChangesCheck }

/// <summary>Führt AProc mit dem laufenden Ablauf AState aus; nichts, solange keiner läuft.</summary>
procedure WithState(const AState: IInterface; const AProc: TProc<IChangesCheckState>);
var
  mState: IChangesCheckState;
begin
  if Supports(AState, IChangesCheckState, mState) then
  begin
    AProc(mState);
  end;
end;

class procedure TAtlasIdeChangesCheck.Install(const AServices: TAtlasChangesCheckServices);
begin
  Uninstall;
  FState := TChangesCheckState.Create(AServices);
  ApplySettings;
end;

class procedure TAtlasIdeChangesCheck.Uninstall;
begin
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.Close;
    end);
  FState := nil;
end;

class procedure TAtlasIdeChangesCheck.Check(const AProject: string);
var
  mProject: string;
begin
  mProject := AProject;
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.Check(mProject);
    end);
end;

class procedure TAtlasIdeChangesCheck.ShowResults;
begin
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.ShowResults;
    end);
end;

class procedure TAtlasIdeChangesCheck.ApplySettings;
begin
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.ApplySettings;
    end);
end;

class procedure TAtlasIdeChangesCheck.FileSaved(const AFileName: string);
var
  mFileName: string;
begin
  mFileName := AFileName;
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.FileSaved(mFileName);
    end);
end;

class procedure TAtlasIdeChangesCheck.Tick;
begin
  WithState(FState,
    procedure(AState: IChangesCheckState)
    begin
      AState.Tick;
    end);
end;

end.
