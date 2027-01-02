/// <summary>Steuerung hinter dem Dialog „Befehl auf mehrere Issues“ (#3804): prüft und schreibt im Hintergrund.
/// </summary>
/// <remarks>
/// Setzt IAtlasBulkSession für einen geöffneten Dialog um.
/// - Höchstens eine Prüfung läuft; die nächste und CancelCheck brechen sie ab,
///   ihre Antwort zählt nicht mehr (Generation). Entprellt wird im
///   Eingabefeld.
/// - Höchstens ein Lauf; er schreibt ein Issue nach dem anderen
///   (TAtlasBulkRun). Halt lässt das begonnene fertig werden.
/// - Transport je Prüfung und je Lauf mit dem Token aus dem Anmeldespeicher,
///   ohne Dialog.
/// - Geht das Modul, endet der Lauf sofort, und das Fenster erfährt einmal, was
///   bekannt ist. Danach kommt nichts mehr an.
/// - Protokoll anonym: Anbieter, Anzahl und Fehlerart, nie Befehl oder
///   Kennung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeBulkSession;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Internals.BulkProgress,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Prüft und schreibt für einen Dialog; aufrufen nur im Hauptthread.</summary>
  TAtlasIdeBulkSession = class(TInterfacedObject, IAtlasBulkSession)
  public const
    /// <summary>Zeitgrenze einer Prüfung.</summary>
    cCheckTimeoutMs = 10000;
  private type
    /// <summary>Eine Prüfung, wie sie in den Hintergrund geht.</summary>
    TCheckJob = record
      /// <summary>Zählt nur, solange sie der des Objekts gleicht.</summary>
      Generation: Integer;
      /// <summary>Prüft beim Tracker.</summary>
      Commands: IAtlasTrackerBulkCommands;
      /// <summary>Tracker, Transport nur dieser Prüfung und Zeitgrenze.</summary>
      Call: TAtlasTrackerCall;
      /// <summary>Kennungen der Auswahl.</summary>
      Keys: TArray<string>;
      /// <summary>Text des Befehls.</summary>
      Command: string;
      /// <summary>Einfügemarke, ab 0.</summary>
      Caret: Integer;
      /// <summary>Empfänger der Antwort.</summary>
      Done: TAtlasCommandCheckProc;
    end;
    /// <summary>Ein Lauf, wie er in den Hintergrund geht.</summary>
    TRunJob = record
      /// <summary>Schreibt beim Tracker.</summary>
      Commands: IAtlasTrackerBulkCommands;
      /// <summary>Tracker, Transport dieses Laufs und Zeitgrenze je Issue.</summary>
      Call: TAtlasTrackerCall;
      /// <summary>Kennungen in der Reihenfolge des Laufs.</summary>
      Keys: TArray<string>;
      /// <summary>Geprüfter Befehl.</summary>
      Check: TAtlasCommandCheck;
    end;
  private
    /// <summary>Tracker und Projekt aller Issues.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Anbieter, Transport und Start.</summary>
    FHooks: TAtlasQueryAssistHooks;
    /// <summary>Stop war da: Es geht nichts mehr hinaus und kommt nichts mehr an.</summary>
    FStopped: Boolean;
    /// <summary>Generation der laufenden Prüfung.</summary>
    FGeneration: Integer;
    /// <summary>Bricht die laufende Prüfung ab; nil ohne.</summary>
    FCheckCancel: IAtlasCiCancel;
    /// <summary>Bricht den laufenden Schreibzugriff ab; nil ohne.</summary>
    FRunCancel: IAtlasCiCancel;
    /// <summary>Ein Lauf ist unterwegs.</summary>
    FRunning: Boolean;
    /// <summary>Was über den Lauf bekannt ist.</summary>
    FProgress: TAtlasBulkProgress;
    /// <summary>Empfänger der Schritte des Laufs.</summary>
    FOnStep: TAtlasBulkStepProc;
    /// <summary>Empfänger des Ergebnisses des Laufs.</summary>
    FOnDone: TAtlasBulkDoneProc;
    /// <summary>Hintergrundthreads.</summary>
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Befehle des Trackers; nil, wenn er keine kennt oder nach Stop.</summary>
    function Commands: IAtlasTrackerBulkCommands;
    /// <summary>Aufruf mit neuem Transport und Zeitgrenze ATimeoutMs; ACancel bricht ihn ab.</summary>
    function NewCall(ATimeoutMs: Integer; out ACancel: IAtlasCiCancel): TAtlasTrackerCall;
    /// <summary>Führt AWork im Hintergrund aus.</summary>
    procedure Launch(const AWork: TProc);
    /// <summary>Arbeit einer Prüfung; die Antwort geht über den Hauptthread an Checked, solange AKeep das Objekt
    /// hält.</summary>
    function CheckWork(const AKeep: IInterface; const AJob: TCheckJob): TProc;
    /// <summary>Arbeit eines Laufs; Schritte und Ergebnis gehen über den Hauptthread an das Fenster.</summary>
    function RunWork(const AKeep: IInterface; const AJob: TRunJob): TProc;
    /// <summary>Nimmt im Arbeiter-Thread das Ergebnis eines Issues und reicht es weiter.</summary>
    function StepProc(const AKeep: IInterface): TProc<Integer, TAtlasBulkItem>;
    /// <summary>Hört der Lauf vor dem nächsten Issue auf? Sonst gilt es als begonnen.</summary>
    function CancelledFunc: TFunc<Boolean>;
    /// <summary>Gibt ACheck zu AJob weiter, wenn die Prüfung noch zählt.</summary>
    procedure Checked(const AJob: TCheckJob; const ACheck: TAtlasCommandCheck);
    /// <summary>Meldet das Issue an der Stelle AIndex.</summary>
    procedure Stepped(AIndex: Integer; const AItem: TAtlasBulkItem);
    /// <summary>Beendet den Lauf mit AItems; ohne Lauf nichts.</summary>
    procedure Finished(const AItems: TArray<TAtlasBulkItem>);
  public
    /// <summary>Sitzung für den Tracker ATarget über AHooks.</summary>
    constructor Create(const ATarget: TAtlasTrackerTarget; const AHooks: TAtlasQueryAssistHooks);
    /// <summary>Hält an und gibt den Stand frei.</summary>
    destructor Destroy; override;
    { IAtlasBulkSession }
    /// <inheritdoc/>
    procedure Check(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
      const ADone: TAtlasCommandCheckProc);
    /// <inheritdoc/>
    procedure CancelCheck;
    /// <inheritdoc/>
    procedure Run(const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck; const AStep: TAtlasBulkStepProc;
      const ADone: TAtlasBulkDoneProc);
    /// <inheritdoc/>
    procedure Halt;
    /// <inheritdoc/>
    function Reason(const AItem: TAtlasBulkItem): string;
    /// <summary>Beim Abmelden des Moduls: abbrechen, kurz auf Threads warten, einen laufenden Befehl als beendet
    /// melden, Haken lösen; danach wirkungslos.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.BulkRun,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Internals.RequestCancel,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

const
  /// <summary>Protokollzeile zu einer Ausnahme beim Prüfen; nur die Klasse.</summary>
  cLogCheckFailed = 'Issues: Prüfung eines Befehls mit %s abgebrochen'; // german-ok: Protokoll
  /// <summary>Protokollzeile zu einer gescheiterten Prüfung.</summary>
  cLogCheckError = 'Issues: Befehl bei %s nicht geprüft (%s)'; // german-ok: Protokoll
  /// <summary>Protokollzeile zu einem beendeten Lauf.</summary>
  cLogRun = 'Issues: Befehl auf %d Issues, %d geändert'; // german-ok: Protokoll

/// <summary>Ergebnisse zu AKeys, von denen keines begonnen ist.</summary>
function NothingBegun(const AKeys: TArray<string>): TArray<TAtlasBulkItem>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    Result[mIndex] := TAtlasBulkItem.Create(AKeys[mIndex]);
  end;
end;

/// <summary>So viele Issues von AItems sind geändert.</summary>
function ChangedCount(const AItems: TArray<TAtlasBulkItem>): Integer;
var
  mItem: TAtlasBulkItem;
begin
  Result := 0;
  for mItem in AItems do
  begin
    if mItem.Outcome = TAtlasBulkOutcome.Changed then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Prüfung von ACommand mit Einfügemarke ACaret, die an AError gescheitert ist; AReason ist der Text des
/// Trackers dazu, '' ohne.</summary>
function FailedCheck(const ACommand: string; ACaret: Integer; AError: TAtlasCiFetchError;
  const AReason: string): TAtlasCommandCheck;
begin
  Result := TAtlasCommandCheck.None(ACommand, ACaret);
  Result.Problem := AReason;
  if AReason = '' then
  begin
    Result.Problem := TAtlasBulkMessages.CheckProblem(AError);
  end;
end;

{ TAtlasIdeBulkSession }

constructor TAtlasIdeBulkSession.Create(const ATarget: TAtlasTrackerTarget; const AHooks: TAtlasQueryAssistHooks);
begin
  inherited Create;
  FTarget := ATarget;
  FHooks := AHooks;
  FProgress := TAtlasBulkProgress.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasIdeBulkSession.Destroy;
begin
  Stop;
  FWorkers.Free;
  FProgress.Free;
  inherited;
end;

function TAtlasIdeBulkSession.Commands: IAtlasTrackerBulkCommands;
var
  mProvider: IAtlasTrackerProvider;
begin
  mProvider := nil;
  if Assigned(FHooks.Provider) then
  begin
    mProvider := FHooks.Provider(FTarget.Provider);
  end;
  if not Supports(mProvider, IAtlasTrackerBulkCommands, Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasIdeBulkSession.NewCall(ATimeoutMs: Integer; out ACancel: IAtlasCiCancel): TAtlasTrackerCall;
var
  mTransport: IAtlasCiTransport;
begin
  // Der Transport entsteht hier, damit ihn der Hauptthread abbrechen kann; das Token liest er ohne Dialog.
  mTransport := nil;
  if Assigned(FHooks.Transport) then
  begin
    mTransport := FHooks.Transport(FHooks.Provider(FTarget.Provider), FTarget);
  end;
  if not Supports(mTransport, IAtlasCiCancel, ACancel) then
  begin
    ACancel := nil;
  end;
  Result := TAtlasTrackerCall.Create(FTarget, mTransport, ATimeoutMs);
end;

procedure TAtlasIdeBulkSession.Launch(const AWork: TProc);
begin
  FWorkers.Release(False);
  if Assigned(FHooks.Start) then
  begin
    FHooks.Start(AWork);
  end
  else
  begin
    FWorkers.Start(TThread.CreateAnonymousThread(AWork));
  end;
end;

procedure TAtlasIdeBulkSession.Check(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
  const ADone: TAtlasCommandCheckProc);
var
  mJob: TCheckJob;
begin
  CancelCheck;
  if not Assigned(ADone) then
  begin
    Exit;
  end;
  if FStopped then
  begin
    ADone(FailedCheck(ACommand, ACaret, TAtlasCiFetchError.Network, ''));
    Exit;
  end;
  mJob := Default(TCheckJob);
  mJob.Commands := Commands;
  if mJob.Commands = nil then
  begin
    ADone(FailedCheck(ACommand, ACaret, TAtlasCiFetchError.UnknownProvider, ''));
    Exit;
  end;
  mJob.Generation := FGeneration;
  mJob.Call := NewCall(cCheckTimeoutMs, FCheckCancel);
  mJob.Keys := AKeys;
  mJob.Command := ACommand;
  mJob.Caret := ACaret;
  mJob.Done := ADone;
  Launch(CheckWork(Self, mJob));
end;

function TAtlasIdeBulkSession.CheckWork(const AKeep: IInterface; const AJob: TCheckJob): TProc;
var
  mJob: TCheckJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeBulkSession;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mJob := AJob;
  mKeep := AKeep;
  mOwner := Self;
  Result :=
    procedure
    var
      mCheck: TAtlasCommandCheck;
      mError: TAtlasCiFetchError;
    begin
      try
        if not mJob.Commands.CheckCommand(mJob.Call, mJob.Keys, mJob.Command, mJob.Caret, mCheck, mError) then
        begin
          TAtlasGuard.Log(Format(cLogCheckError, [mJob.Call.Target.Provider, TAtlasCiBuild.ErrorKey(mError)]));
          mCheck := FailedCheck(mJob.Command, mJob.Caret, mError, mCheck.Problem);
        end;
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          TAtlasGuard.Log(Format(cLogCheckFailed, [E.ClassName]));
          mCheck := FailedCheck(mJob.Command, mJob.Caret, TAtlasCiFetchError.Network, '');
        end;
      end;
      mJob.Call.Transport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Checked(mJob, mCheck);
          end;
        end);
    end;
end;

procedure TAtlasIdeBulkSession.Checked(const AJob: TCheckJob; const ACheck: TAtlasCommandCheck);
var
  mCheck: TAtlasCommandCheck;
begin
  FWorkers.Release(False);
  // Neuere Prüfung, abgebrochen oder angehalten: Diese Antwort zählt nicht.
  if FStopped or (AJob.Generation <> FGeneration) then
  begin
    Exit;
  end;
  FCheckCancel := nil;
  mCheck := ACheck;
  if not TAtlasTrackerIssuesSettings.Current.IssuesQueryAssist then
  begin
    mCheck.Answer.Suggestions := nil;
  end;
  AJob.Done(mCheck);
end;

procedure TAtlasIdeBulkSession.CancelCheck;
begin
  // Die Antwort einer abgebrochenen Prüfung zählt nicht mehr (Generation).
  Inc(FGeneration);
  TAtlasRequestCancel.Drop(FCheckCancel);
end;

procedure TAtlasIdeBulkSession.Run(const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck;
  const AStep: TAtlasBulkStepProc; const ADone: TAtlasBulkDoneProc);
var
  mJob: TRunJob;
begin
  mJob := Default(TRunJob);
  if ACheck.Valid and not FRunning then
  begin
    mJob.Commands := Commands;
  end;
  if mJob.Commands = nil then
  begin
    ADone(NothingBegun(AKeys));
    Exit;
  end;
  mJob.Call := NewCall(TAtlasTrackerWorkflow.cWriteTimeoutMs, FRunCancel);
  mJob.Keys := AKeys;
  mJob.Check := ACheck;
  FProgress.Start(AKeys);
  FOnStep := AStep;
  FOnDone := ADone;
  FRunning := True;
  Launch(RunWork(Self, mJob));
end;

function TAtlasIdeBulkSession.StepProc(const AKeep: IInterface): TProc<Integer, TAtlasBulkItem>;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeBulkSession;
begin
  mKeep := AKeep;
  mOwner := Self;
  Result :=
    procedure(AIndex: Integer; AItem: TAtlasBulkItem)
    begin
      mOwner.FProgress.Take(AIndex, AItem);
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Stepped(AIndex, AItem);
          end;
        end);
    end;
end;

function TAtlasIdeBulkSession.CancelledFunc: TFunc<Boolean>;
var
  mOwner: TAtlasIdeBulkSession;
begin
  mOwner := Self;
  Result :=
    function: Boolean
    begin
      Result := TAtlasShutdown.Signalled or not mOwner.FProgress.Next;
    end;
end;

function TAtlasIdeBulkSession.RunWork(const AKeep: IInterface; const AJob: TRunJob): TProc;
var
  mJob: TRunJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeBulkSession;
  mStep: TProc<Integer, TAtlasBulkItem>;
  mCancelled: TFunc<Boolean>;
begin
  mJob := AJob;
  mKeep := AKeep;
  mOwner := Self;
  mStep := StepProc(AKeep);
  mCancelled := CancelledFunc();
  Result :=
    procedure
    var
      mItems: TArray<TAtlasBulkItem>;
    begin
      mItems := TAtlasBulkRun.Run(mJob.Commands, mJob.Call, mJob.Keys, mJob.Check, mStep, mCancelled);
      mJob.Call.Transport := nil;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Finished(mItems);
          end;
        end);
    end;
end;

procedure TAtlasIdeBulkSession.Stepped(AIndex: Integer; const AItem: TAtlasBulkItem);
begin
  // Nach dem Ende ist FOnStep leer: Ein verspäteter Schritt zählt nicht mehr.
  if Assigned(FOnStep) then
  begin
    FOnStep(AIndex, AItem);
  end;
end;

procedure TAtlasIdeBulkSession.Finished(const AItems: TArray<TAtlasBulkItem>);
var
  mDone: TAtlasBulkDoneProc;
begin
  FWorkers.Release(False);
  if not FRunning then
  begin
    Exit;
  end;
  TAtlasGuard.Log(Format(cLogRun, [Length(AItems), ChangedCount(AItems)]));
  // Erst den Lauf vergessen: Der Empfänger darf gleich den nächsten beginnen.
  mDone := FOnDone;
  FOnDone := nil;
  FOnStep := nil;
  FRunCancel := nil;
  FRunning := False;
  mDone(AItems);
end;

procedure TAtlasIdeBulkSession.Halt;
begin
  FProgress.Halt;
end;

function TAtlasIdeBulkSession.Reason(const AItem: TAtlasBulkItem): string;
begin
  Result := TAtlasBulkMessages.Reason(AItem);
end;

procedure TAtlasIdeBulkSession.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  FHooks := Default(TAtlasQueryAssistHooks);
  CancelCheck;
  FProgress.Halt;
  TAtlasRequestCancel.Drop(FRunCancel);
  FWorkers.Release(True);
  Finished(FProgress.Items);
end;

end.
