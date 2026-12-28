/// <summary>Vorschläge rund um den Commit im Hintergrund: beginnen, Stand nennen, abbrechen.</summary>
/// <remarks>
/// Host-Rolle Core, hinter atlas.server.commitSplit (#2589) und atlas.server.commitMessage (#2587). Beide lesen und
/// zerlegen jede geänderte Datei; ab einigen Hundert dauert das länger als eine Anfrage darf (requestTimeoutMs). Der
/// Befehl beginnt deshalb einen Auftrag in einem eigenen Thread und wartet kurz (cWaitMs). Ist er dann fertig, kommt
/// die Antwort wie ohne Auftrag, sonst der Stand:
///   {"pending": true, "run": Kennung, "stage": "reading", "symbols" oder "messages", "done": fertige Dateien,
///     "total": alle Dateien}
/// Weitere Aufrufe nehmen nur die Kennung:
///   {"run": Kennung}                  wartet wieder und antwortet genauso
///   {"run": Kennung, "cancel": true}  bricht ab; Antwort {"cancelled": true}
/// Zu einer unbekannten Kennung (schon beantwortet, abgebrochen, Server neu gestartet) heißt die Antwort
/// {"vcs": false, "message": Grund}.
///
/// Der Aufrufer wartet also ohne eigenen Zeitgeber, und jede Anfrage ist weit vor dem Zeitlimit fertig. Es rechnen
/// höchstens cMaxRunning Aufträge; ein weiterer bricht den ältesten ab. Fragt cIdleMs lang niemand, bricht ein Auftrag
/// ebenfalls ab bzw. verfällt seine Antwort. Ein Abbruch beendet auch den laufenden Aufruf von git bzw. svn: Der
/// Prozessläufer fragt TThread.CheckTerminated. Threadsicher.</remarks>
unit Core.CommitJobs;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Common.CommitMessage.Progress;

type
  /// <summary>Rechnung eines Auftrags in seinem Thread; meldet den Fortschritt an AStep. Die Antwort übernimmt der
  /// Auftrag.</summary>
  TCommitJobWork = reference to function(const AStep: TCommitStep): TJSONObject;

  /// <summary>Macht aus den Argumenten eines Befehls die Rechnung; die Argumente leben nur bis zur Rückkehr.</summary>
  TCommitJobStart = reference to function(AArgument: TJSONObject): TCommitJobWork;

  /// <summary>Zustand eines Auftrags, nur für TCommitJobs; alle Felder außer FThread und FEnded nur unter der Sperre
  /// von TCommitJobs.</summary>
  TCommitJob = class
  private
    FRun: string;
    FThread: TThread;
    /// <summary>Gesetzt, sobald der Thread nichts mehr tut.</summary>
    FEnded: TEvent;
    /// <summary>Der Thread ist angelaufen: Erst dann darf Terminate kommen, vorher überspränge es Execute.</summary>
    FBegun: Boolean;
    FFinished: Boolean;
    FStopped: Boolean;
    /// <summary>Anfragen, die gerade auf FEnded warten.</summary>
    FWaiting: Integer;
    /// <summary>Zeit der letzten Anfrage.</summary>
    FAsked: UInt64;
    FStage: TCommitStage;
    FDone: Integer;
    FTotal: Integer;
    FAnswer: TJSONObject;
    FError: string;
    /// <summary>Stand als JSON.</summary>
    function Pending: TJSONObject;
    /// <summary>Hat seit AIdleMs niemand gefragt?</summary>
    function IsIdle(AIdleMs: Integer): Boolean;
    /// <summary>Der Auftrag soll enden, auch mitten in einem Aufruf von git bzw. svn.</summary>
    procedure Stop;
    /// <summary>Merkt, dass der Thread läuft; False, wenn der Auftrag schon enden soll.</summary>
    function Enter: Boolean;
  public
    /// <summary>Auftrag mit neuer Kennung, noch ohne Thread.</summary>
    constructor Create;
    /// <summary>Wartet auf den Thread.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Die Aufträge eines Befehls.</summary>
  ICommitJobs = interface
    ['{5B0B5A0E-7C0B-4E57-9C56-0C2B6A7E1D34}']
    /// <summary>Beantwortet einen Aufruf mit AArguments: beginnt mit AStart einen Auftrag, führt den genannten fort
    /// oder bricht ihn ab. EJsonRpcError, wenn die Rechnung gescheitert ist. Die Antwort gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray; const AStart: TCommitJobStart): TJSONValue;
    /// <summary>Zahl der Aufträge, deren Thread noch läuft (Tests).</summary>
    [TestSeam]
    function Running: Integer;
  end;

  /// <summary>Die Aufträge eines Befehls; wer die letzte Referenz löst, wartet auf ihre Threads.</summary>
  TCommitJobs = class(TInterfacedObject, ICommitJobs)
  public const
    /// <summary>So lange wartet eine Anfrage auf das Ende, bevor sie den Stand nennt; das kleinste erlaubte
    /// requestTimeoutMs ist 1000.</summary>
    cWaitMs = 700;
    /// <summary>So lange lebt ein Auftrag, nach dem niemand mehr fragt. Das Plugin fragt aus dem Hauptthread der IDE;
    /// den kann ein Build länger belegen.</summary>
    cIdleMs = 120000;
    /// <summary>So viele Aufträge rechnen höchstens zugleich.</summary>
    cMaxRunning = 2;
  private
    /// <summary>Schützt FJobs und die Felder der Aufträge.</summary>
    FLock: TObject;
    /// <summary>Alle Aufträge, der älteste zuerst; auch abgebrochene, bis ihr Thread endet.</summary>
    FJobs: TObjectList<TCommitJob>;
    FWaitMs: Integer;
    FIdleMs: Integer;
    /// <summary>Beginnt einen Auftrag mit AWork; der Aufrufer wartet danach mit Outcome.</summary>
    function Start(const AWork: TCommitJobWork): TCommitJob;
    /// <summary>Auftrag ARun zum Warten; nil, wenn es ihn nicht gibt oder er abgebrochen ist.</summary>
    function Find(const ARun: string): TCommitJob;
    /// <summary>Wartet kurz auf AJob: Antwort oder Stand.</summary>
    function Outcome(AJob: TCommitJob): TJSONObject;
    /// <summary>Bricht den Auftrag ARun ab, wenn es ihn gibt.</summary>
    procedure Cancel(const ARun: string);
    /// <summary>Thread von AJob mit der Rechnung AWork.</summary>
    function ThreadProc(AJob: TCommitJob; const AWork: TCommitJobWork): TProc;
    /// <summary>Übernimmt den Stand eines Auftrags; ECommitJobStopped, wenn er enden soll.</summary>
    function StepOf(AJob: TCommitJob): TCommitStep;
    /// <summary>Gibt beendete Aufträge frei, auf die niemand mehr wartet. Der Aufrufer hält die Sperre.</summary>
    procedure Sweep;
    /// <summary>Bricht die ältesten Aufträge ab, bis noch einer dazu darf. Der Aufrufer hält die Sperre.</summary>
    procedure MakeRoom;
  public
    /// <summary>Aufträge mit den Vorgaben cWaitMs und cIdleMs; andere Werte für Tests.</summary>
    constructor Create(AWaitMs: Integer = cWaitMs; AIdleMs: Integer = cIdleMs);
    /// <summary>Bricht alle ab und wartet, bis ihre Threads enden.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Execute(const AArguments: TJSONArray; const AStart: TCommitJobStart): TJSONValue;
    /// <inheritdoc/>
    function Running: Integer;
  end;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Locked;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit in beiden Sprachen.</summary>
  TCommitJobsText = (Expired);
{$SCOPEDENUMS OFF}

  /// <summary>Der Auftrag soll enden; verlässt nie seinen Thread.</summary>
  ECommitJobStopped = class(EAbort);

const
  cTexts: array[TCommitJobsText] of TAtlasText = (
    (De: 'Der Vorschlag wurde abgebrochen oder ist abgelaufen; bitte noch einmal anfordern';
     En: 'The suggestion was cancelled or has expired; please request it again'));
  cStageNames: array[TCommitStage] of string = ('reading', 'symbols', 'messages');

{ TCommitJob }

constructor TCommitJob.Create;
begin
  inherited Create;
  FRun := TGUID.NewGuid.ToString.Substring(1, 36).ToLower;
  FEnded := TEvent.Create(nil, True, False, '');
  FAsked := TThread.GetTickCount64;
end;

destructor TCommitJob.Destroy;
begin
  if FThread <> nil then
  begin
    FThread.WaitFor;
    FThread.Free;
  end;
  FEnded.Free;
  FAnswer.Free;
  inherited Destroy;
end;

function TCommitJob.Pending: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('pending', TJSONBool.Create(True));
  Result.AddPair('run', FRun);
  Result.AddPair('stage', cStageNames[FStage]);
  Result.AddPair('done', TJSONNumber.Create(FDone));
  Result.AddPair('total', TJSONNumber.Create(FTotal));
end;

function TCommitJob.IsIdle(AIdleMs: Integer): Boolean;
begin
  Result := (FWaiting = 0) and (TThread.GetTickCount64 - FAsked > UInt64(AIdleMs));
end;

procedure TCommitJob.Stop;
begin
  FStopped := True;
  if FBegun and not FFinished then
  begin
    FThread.Terminate;
  end;
end;

function TCommitJob.Enter: Boolean;
begin
  FBegun := True;
  Result := not FStopped;
end;

/// <summary>Antwort zu einer unbekannten Kennung.</summary>
function ExpiredAnswer: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('vcs', TJSONBool.Create(False));
  Result.AddPair('message', cTexts[TCommitJobsText.Expired].Text);
end;

{ TCommitJobs }

constructor TCommitJobs.Create(AWaitMs, AIdleMs: Integer);
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FJobs := TObjectList<TCommitJob>.Create(True);
  FWaitMs := AWaitMs;
  FIdleMs := AIdleMs;
end;

destructor TCommitJobs.Destroy;
var
  mJob: TCommitJob;
begin
  System.TMonitor.Enter(FLock);
  try
    for mJob in FJobs do
    begin
      mJob.Stop;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  // Ohne Sperre: Die Threads brauchen sie für ihren letzten Schritt.
  FJobs.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TCommitJobs.Sweep;
var
  mIndex: Integer;
  mJob: TCommitJob;
begin
  for mIndex := FJobs.Count - 1 downto 0 do
  begin
    mJob := FJobs[mIndex];
    // Eine Antwort, die niemand mehr abholt, belegt bei vielen Dateien Megabyte.
    if mJob.FFinished and (mJob.FWaiting = 0) and (mJob.FStopped or mJob.IsIdle(FIdleMs)) then
    begin
      FJobs.Delete(mIndex);
    end;
  end;
end;

procedure TCommitJobs.MakeRoom;
var
  mIndex, mRunning: Integer;
begin
  mRunning := 0;
  for mIndex := FJobs.Count - 1 downto 0 do
  begin
    if not FJobs[mIndex].FFinished and not FJobs[mIndex].FStopped then
    begin
      Inc(mRunning);
      if mRunning >= cMaxRunning then
      begin
        FJobs[mIndex].Stop;
      end;
    end;
  end;
end;

function TCommitJobs.StepOf(AJob: TCommitJob): TCommitStep;
begin
  Result :=
    procedure(AStage: TCommitStage; ADone, ATotal: Integer)
    begin
      System.TMonitor.Enter(FLock);
      try
        AJob.FStopped := AJob.FStopped or AJob.IsIdle(FIdleMs);
        if AJob.FStopped then
        begin
          raise ECommitJobStopped.Create(AJob.FRun);
        end;
        AJob.FStage := AStage;
        AJob.FDone := ADone;
        AJob.FTotal := ATotal;
      finally
        System.TMonitor.Exit(FLock);
      end;
    end;
end;

function TCommitJobs.ThreadProc(AJob: TCommitJob; const AWork: TCommitJobWork): TProc;
var
  mWork: TCommitJobWork;
begin
  mWork := AWork;
  Result :=
    procedure
    var
      mAnswer: TJSONObject;
      mError: string;
      mWanted: Boolean;
    begin
      mAnswer := nil;
      mError := '';
      System.TMonitor.Enter(FLock);
      try
        mWanted := AJob.Enter;
      finally
        System.TMonitor.Exit(FLock);
      end;
      try
        if mWanted then
        begin
          mAnswer := mWork(StepOf(AJob));
        end;
      except
        on E: Exception do
        begin
          // Nach ECommitJobStopped fragt niemand mehr.
          mError := E.ClassName + ': ' + E.Message;
        end;
      end;
      System.TMonitor.Enter(FLock);
      try
        AJob.FAnswer := mAnswer;
        AJob.FError := mError;
        AJob.FFinished := True;
      finally
        System.TMonitor.Exit(FLock);
      end;
      AJob.FEnded.SetEvent;
    end;
end;

function TCommitJobs.Start(const AWork: TCommitJobWork): TCommitJob;
begin
  System.TMonitor.Enter(FLock);
  try
    Sweep;
    MakeRoom;
    Result := TCommitJob.Create;
    FJobs.Add(Result);
    Result.FWaiting := 1;
    Result.FThread := TThread.CreateAnonymousThread(ThreadProc(Result, AWork));
    Result.FThread.FreeOnTerminate := False;
    Result.FThread.Start;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCommitJobs.Find(const ARun: string): TCommitJob;
var
  mJob: TCommitJob;
begin
  Result := nil;
  System.TMonitor.Enter(FLock);
  try
    Sweep;
    for mJob in FJobs do
    begin
      if (mJob.FRun = ARun) and not mJob.FStopped then
      begin
        Result := mJob;
      end;
    end;
    if Result <> nil then
    begin
      Inc(Result.FWaiting);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCommitJobs.Outcome(AJob: TCommitJob): TJSONObject;
var
  mError: string;
begin
  AJob.FEnded.WaitFor(FWaitMs);
  System.TMonitor.Enter(FLock);
  try
    Dec(AJob.FWaiting);
    AJob.FAsked := TThread.GetTickCount64;
    mError := '';
    if AJob.FStopped then
    begin
      Result := ExpiredAnswer;
    end
    else if not AJob.FFinished then
    begin
      Result := AJob.Pending;
    end
    else
    begin
      // Abgeholt: Die Antwort gehört jetzt dem Aufrufer.
      Result := AJob.FAnswer;
      mError := AJob.FError;
      AJob.FAnswer := nil;
      AJob.FStopped := True;
    end;
    Sweep;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if mError <> '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, mError);
  end;
end;

procedure TCommitJobs.Cancel(const ARun: string);
var
  mJob: TCommitJob;
begin
  System.TMonitor.Enter(FLock);
  try
    for mJob in FJobs do
    begin
      if mJob.FRun = ARun then
      begin
        mJob.Stop;
      end;
    end;
    Sweep;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCommitJobs.Execute(const AArguments: TJSONArray; const AStart: TCommitJobStart): TJSONValue;
var
  mArgument, mAnswer: TJSONObject;
  mJob: TCommitJob;
  mRun: string;
begin
  mArgument := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mArgument := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mRun := TJsonRead.Text(mArgument, 'run');
  if mRun = '' then
  begin
    Exit(Outcome(Start(AStart(mArgument))));
  end;
  if TJsonRead.Flag(mArgument, 'cancel') then
  begin
    Cancel(mRun);
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('cancelled', TJSONBool.Create(True));
    Exit(mAnswer);
  end;
  mJob := Find(mRun);
  if mJob = nil then
  begin
    Exit(ExpiredAnswer);
  end;
  Result := Outcome(mJob);
end;

function TCommitJobs.Running: Integer;
var
  mJob: TCommitJob;
begin
  Result := 0;
  System.TMonitor.Enter(FLock);
  try
    for mJob in FJobs do
    begin
      if not mJob.FFinished then
      begin
        Inc(Result);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.CommitJobs', cTexts);

end.
