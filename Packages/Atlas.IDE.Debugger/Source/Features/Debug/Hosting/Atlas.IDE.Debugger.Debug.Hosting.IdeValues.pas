/// <summary>Werte über den Debugger der IDE auswerten, ohne Nebenwirkungen und auch bei verzögerter Antwort.</summary>
/// <remarks>
/// Variablenwert im Hover beim Debuggen (#891) über den Debugger der IDE:
///   - Nur bei angehaltenem Prozess (psStopped, psFault, psException).
///   - IOTAThread.Evaluate (Überladung aus IOTAThread90) im Kontext von Datei und
///     Zeile, ohne Nebenwirkungen (eseNone): Die Auswertung ruft nichts im
///     Programm auf.
///   - Antwortet der Debugger verzögert (erDeferred, Win64/LLDB), meldet
///     IOTAThreadNotifier.EvaluateComplete den Wert später. Die IDE wartet nie in
///     einer Schleife darauf; das Ergebnis geht über TAtlasMainThread an den
///     Rückruf, der Notifier wird erst danach im Hauptthread abgemeldet.
///   - Eine neue Auswertung oder Cancel verwirft die laufende.
///   - Fenster „Auswerten“ (#784): Auswerten auf Wunsch mit Nebenwirkungen
///     (eseAll, Funktionsaufrufe erlaubt) und Ändern über IOTAThread.Modify,
///     das sich auf den zuletzt ausgewerteten Ausdruck bezieht.
///   - TAtlasIdeThreadNotifier: Notifier an einem Thread des Debuggers, auch für
///     das Auswerten mit Zeitlimit im Modul Debugger. Endet der Thread (die IDE
///     ruft Destroyed), meldet er sich nicht mehr ab: RemoveNotifier an einem
///     abgebauten Thread wirft.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.IdeValues;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Notifier an einem Thread des Debuggers (IOTAThread.AddNotifier), der weiß, ob die IDE den Thread
  /// schon abgebaut hat. Die Ableitung setzt IOTAThreadNotifier um; nur im Hauptthread verwenden.</summary>
  TAtlasIdeThreadNotifier = class(TNotifierObject)
  private
    FThread: IOTAThread;
    FIndex: Integer;
    FThreadGone: Boolean;
  protected
    /// <summary>Die IDE baut den Thread ab (aus Destroyed): Die Ableitung schließt ab, was noch aussteht.</summary>
    procedure ThreadGone; virtual;
  public
    /// <summary>Legt den Empfänger noch nicht angemeldet an.</summary>
    constructor Create;
    /// <summary>An AThread anmelden; ANotifier ist dieses Objekt als IOTAThreadNotifier.</summary>
    procedure Attach(const AThread: IOTAThread; const ANotifier: IOTAThreadNotifier);
    /// <summary>Beim Thread abmelden, solange er besteht; ohne Anmeldung oder nach seinem Ende nichts.</summary>
    procedure Detach;
    { IOTANotifier: Der Thread wird abgebaut. }
    /// <summary>Der Thread ist weg: merkt das und meldet es weiter.</summary>
    procedure Destroyed; reintroduce;
    /// <summary>Hat die IDE den Thread abgebaut?</summary>
    property IsThreadGone: Boolean read FThreadGone;
  end;

  TAtlasIdeDebugValues = class
  private type
    TDeferred = class(TAtlasIdeThreadNotifier, IOTAThreadNotifier, IOTAThreadNotifier160)
    private
      FOwner: TAtlasIdeDebugValues;
      FExpression: string;
      FOnDone: TAtlasDebugValueEvent;
      FDone: Boolean;
      /// <summary>Darf der Ausdruck Funktionen aufrufen?</summary>
      FSideEffects: Boolean;
      /// <summary>Ergebnis AResult mit Rückgabecode AReturnCode: meldet den Wert oder Fehler einmal an
      /// OnDone.</summary>
      procedure Complete(const AResult: string; AReturnCode: Integer);
    protected
      procedure ThreadGone; override;
    public
      /// <summary>Legt den Empfänger der verzögerten Antwort zu AExpression für AOwner an; ASideEffects: Der
      /// Ausdruck darf Funktionen aufrufen. AOnDone bekommt das Ergebnis.</summary>
      constructor Create(AOwner: TAtlasIdeDebugValues; const AExpression: string; ASideEffects: Boolean;
        const AOnDone: TAtlasDebugValueEvent);
      { IOTAThreadNotifier }
      /// <summary>Ereignis des Threads: Eine Exception im Aufruf des Ausdrucks beendet die Auswertung ohne Wert.
      /// </summary>
      procedure ThreadNotify(Reason: TOTANotifyReason);
      /// <summary>Verzögerte Auswertung fertig.</summary>
      procedure EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
        ResultAddress, ResultSize: LongWord; ReturnCode: Integer); overload;
      /// <summary>Ändern fertig; wird nicht gebraucht.</summary>
      procedure ModifyComplete(const ExprStr, ResultStr: string; ReturnCode: Integer);
      { IOTAThreadNotifier160 }
      /// <summary>Verzögerte Auswertung fertig.</summary>
      procedure EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
        ResultAddress: TOTAAddress; ResultSize: LongWord; ReturnCode: Integer); overload;
    end;
  private
    FDeferred: TDeferred;
    FDeferredRef: IOTAThreadNotifier;
    FInterrupted: Boolean;
    /// <summary>Notifier abmelden, wenn er zu ADeferred gehört.</summary>
    procedure Release(ADeferred: TDeferred);
  public
    destructor Destroy; override;
    /// <summary>Thread des angehaltenen Prozesses; nil, wenn kein Prozess angehalten ist.</summary>
    class function StoppedThread: IOTAThread; static;
    /// <summary>Steht ein Thread angehalten?</summary>
    class function Stopped: Boolean; static;
    /// <summary>Wertet AExpression aus (ALine 1-basiert). Sofort fertig: Wert bzw. Fehler; verzögert:
    /// Pending, AOnDone kommt später im Hauptthread. None ohne angehaltenen Prozess.</summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue; overload;
    /// <summary>Wie oben; ASideEffects erlaubt Funktionsaufrufe im Ausdruck (#784).</summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue; overload;
    /// <summary>Setzt AExpression auf ANewValue (#784): erst auswerten, dann IOTAThread.Modify. AResult: neuer Wert
    /// bzw. Fehlertext; leer, wenn der Debugger verzögert antwortet (dann beim nächsten Auswerten sichtbar).
    /// </summary>
    class function Modify(const AExpression, AFileName: string; ALine: Integer; const ANewValue: string;
      out AResult: string): Boolean; static;
    /// <summary>Wie Evaluate, wartet aber nicht auf eine verzögerte Antwort (Tooltip der IDE): Dann bleibt es bei
    /// Pending.</summary>
    class function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue; static;
    /// <summary>Laufende Auswertung verwerfen; ihr Ergebnis kommt nicht mehr.</summary>
    procedure Cancel;
    /// <summary>Endete die letzte verzögerte Auswertung mit einer Exception in ihrem Aufruf? Das Programm steht dann
    /// dort.</summary>
    property Interrupted: Boolean read FInterrupted;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

const
  cBufferSize = 4096;
  cDetachFailed = 'Debugger: thread notifier not removed';

type
  TOutcome = record
    Code: TOTAEvaluateResult;
    Text: string;
  end;

function RunEvaluate(const AThread: IOTAThread; const AExpression, AFileName: string;
  ALine: Integer; ASideEffects: Boolean): TOutcome;
var
  mBuffer: array[0..cBufferSize - 1] of Char;
  mCanModify: Boolean;
  mResultAddr, mResultSize, mResultVal: LongWord;
begin
  FillChar(mBuffer, SizeOf(mBuffer), 0);
  if ASideEffects then
  begin
    Result.Code := AThread.Evaluate(AExpression, @mBuffer[0], Length(mBuffer), mCanModify, eseAll, '', mResultAddr,
      mResultSize, mResultVal, AFileName, ALine);
  end
  else
  begin
    Result.Code := AThread.Evaluate(AExpression, @mBuffer[0], Length(mBuffer), mCanModify, eseNone, '', mResultAddr,
      mResultSize, mResultVal, AFileName, ALine);
  end;
  Result.Text := mBuffer;
end;

{ TAtlasIdeThreadNotifier }

constructor TAtlasIdeThreadNotifier.Create;
begin
  inherited Create;
  FIndex := -1;
end;

procedure TAtlasIdeThreadNotifier.Attach(const AThread: IOTAThread; const ANotifier: IOTAThreadNotifier);
begin
  FThread := AThread;
  FThreadGone := False;
  FIndex := AThread.AddNotifier(ANotifier);
end;

procedure TAtlasIdeThreadNotifier.Detach;
var
  mThread: IOTAThread;
  mIndex: Integer;
begin
  mThread := FThread;
  mIndex := FIndex;
  FThread := nil;
  FIndex := -1;
  if (mThread = nil) or (mIndex < 0) or FThreadGone then
  begin
    Exit;
  end;
  try
    mThread.RemoveNotifier(mIndex);
  except
    // Bekannter Umgang mit der Open Tools API: Endet der Prozess mitten in einer Auswertung, kann die IDE den
    // Thread abbauen, bevor Destroyed hier ankommt; RemoveNotifier wirft dann, abzumelden ist nichts mehr.
    // Ins Protokoll, damit der Fall sichtbar bleibt.
    on E: Exception do
      TAtlasGuard.Log(cDetachFailed + ': ' + TAtlasGuard.ErrorText(E));
  end;
end;

procedure TAtlasIdeThreadNotifier.Destroyed;
begin
  // Thread beendet: nicht mehr abmelden.
  FThreadGone := True;
  ThreadGone;
end;

procedure TAtlasIdeThreadNotifier.ThreadGone;
begin
end;

{ TAtlasIdeDebugValues.TDeferred }

constructor TAtlasIdeDebugValues.TDeferred.Create(AOwner: TAtlasIdeDebugValues; const AExpression: string;
  ASideEffects: Boolean; const AOnDone: TAtlasDebugValueEvent);
begin
  inherited Create;
  FSideEffects := ASideEffects;
  FOwner := AOwner;
  FExpression := AExpression;
  FOnDone := AOnDone;
end;

procedure TAtlasIdeDebugValues.TDeferred.Complete(const AResult: string; AReturnCode: Integer);
var
  mKeep: IOTAThreadNotifier;
  mDeferred: TDeferred;
  mValue: TAtlasDebugValue;
begin
  if FDone then
  begin
    Exit;
  end;
  FDone := True;
  if AReturnCode = 0 then
  begin
    mValue := TAtlasDebugValue.Evaluated(FExpression, AResult);
  end
  else
  begin
    mValue := TAtlasDebugValue.Failed(FExpression, AResult);
  end;
  // Der Debugger ruft aus seiner Benachrichtigung; abmelden und anzeigen erst danach im Hauptthread.
  // Keep hält den Notifier bis dahin am Leben.
  mKeep := Self;
  mDeferred := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Hover,
    procedure
    begin
      if mKeep <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.Hover,
        procedure
        begin
          if mDeferred.FOwner = nil then
          begin
            Exit;
          end;
          mDeferred.FOwner.Release(mDeferred);
          if Assigned(mDeferred.FOnDone) then
          begin
            mDeferred.FOnDone(mValue);
          end;
        end);
      end;
    end);
end;

procedure TAtlasIdeDebugValues.TDeferred.ThreadNotify(Reason: TOTANotifyReason);
begin
  // Ob der Debugger zum Auswerten kurz weiterläuft, ist nicht festgelegt. Läuft das Programm wirklich weiter,
  // verwirft der Tooltip die Auswertung beim Schließen (Taste, Klick) über Cancel. Löst der Aufruf im Ausdruck
  // eine Exception aus, kommt keine Antwort mehr.
  if FSideEffects and not FDone and (FOwner <> nil) and (Reason in [nrFault, nrException]) then
  begin
    FOwner.FInterrupted := True;
    Complete('', -1);
  end;
end;

procedure TAtlasIdeDebugValues.TDeferred.EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
  ResultAddress, ResultSize: LongWord; ReturnCode: Integer);
begin
  Complete(ResultStr, ReturnCode);
end;

procedure TAtlasIdeDebugValues.TDeferred.ModifyComplete(const ExprStr, ResultStr: string; ReturnCode: Integer);
begin
end;

procedure TAtlasIdeDebugValues.TDeferred.EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
  ResultAddress: TOTAAddress; ResultSize: LongWord; ReturnCode: Integer);
begin
  Complete(ResultStr, ReturnCode);
end;

procedure TAtlasIdeDebugValues.TDeferred.ThreadGone;
begin
  // Kein Wert mehr; abgemeldet wird nicht (TAtlasIdeThreadNotifier.Detach).
  Complete('', -1);
end;

{ TAtlasIdeDebugValues }

destructor TAtlasIdeDebugValues.Destroy;
begin
  Cancel;
  inherited Destroy;
end;

procedure TAtlasIdeDebugValues.Release(ADeferred: TDeferred);
begin
  if (ADeferred = nil) or (ADeferred <> FDeferred) then
  begin
    Exit;
  end;
  FDeferred.Detach;
  FDeferred.FOwner := nil;
  FDeferred := nil;
  FDeferredRef := nil;
end;

class function TAtlasIdeDebugValues.StoppedThread: IOTAThread;
var
  mDebugger: IOTADebuggerServices;
  mProcess: IOTAProcess;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    Exit;
  end;
  mProcess := mDebugger.CurrentProcess;
  if (mProcess = nil) or not (mProcess.ProcessState in [psStopped, psFault, psException]) then
  begin
    Exit;
  end;
  Result := mProcess.CurrentThread;
end;

class function TAtlasIdeDebugValues.Stopped: Boolean;
begin
  Result := StoppedThread <> nil;
end;

function TAtlasIdeDebugValues.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := Evaluate(AExpression, AFileName, ALine, False, AOnDone);
end;

function TAtlasIdeDebugValues.Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
  const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
var
  mThread: IOTAThread;
  mOutcome: TOutcome;
begin
  Cancel;
  FInterrupted := False;
  Result := Default(TAtlasDebugValue);
  mThread := StoppedThread;
  if (mThread = nil) or (AExpression = '') then
  begin
    Exit;
  end;
  mOutcome := RunEvaluate(mThread, AExpression, AFileName, ALine, ASideEffects);
  case mOutcome.Code of
    erOK:
      Result := TAtlasDebugValue.Evaluated(AExpression, mOutcome.Text);
    erDeferred:
      begin
        // Antwort kommt über den Notifier des Threads.
        FDeferred := TDeferred.Create(Self, AExpression, ASideEffects, AOnDone);
        FDeferredRef := FDeferred;
        FDeferred.Attach(mThread, FDeferredRef);
        Result := TAtlasDebugValue.Pending(AExpression);
      end;
  else
    // erError, erBusy: kein Wert.
    Result := TAtlasDebugValue.Failed(AExpression, mOutcome.Text);
  end;
end;

class function TAtlasIdeDebugValues.Modify(const AExpression, AFileName: string; ALine: Integer;
  const ANewValue: string; out AResult: string): Boolean;
var
  mThread: IOTAThread;
  mOutcome: TOutcome;
  mBuffer: array[0..cBufferSize - 1] of Char;
  mResultVal: Integer;
  mCode: TOTAEvaluateResult;
begin
  AResult := '';
  mThread := StoppedThread;
  if (mThread = nil) or (AExpression = '') then
  begin
    Exit(False);
  end;
  // Modify ändert den zuletzt ausgewerteten Ausdruck: erst auswerten, ohne Nebenwirkungen.
  mOutcome := RunEvaluate(mThread, AExpression, AFileName, ALine, False);
  if mOutcome.Code <> erOK then
  begin
    AResult := mOutcome.Text;
    Exit(False);
  end;
  FillChar(mBuffer, SizeOf(mBuffer), 0);
  mResultVal := 0;
  mCode := mThread.Modify(ANewValue, @mBuffer[0], Length(mBuffer), mResultVal);
  AResult := mBuffer;
  Result := mCode in [erOK, erDeferred];
end;

class function TAtlasIdeDebugValues.EvaluateNow(const AExpression, AFileName: string;
  ALine: Integer): TAtlasDebugValue;
var
  mThread: IOTAThread;
  mOutcome: TOutcome;
begin
  Result := Default(TAtlasDebugValue);
  mThread := StoppedThread;
  if (mThread = nil) or (AExpression = '') then
  begin
    Exit;
  end;
  mOutcome := RunEvaluate(mThread, AExpression, AFileName, ALine, False);
  case mOutcome.Code of
    erOK:
      Result := TAtlasDebugValue.Evaluated(AExpression, mOutcome.Text);
    erDeferred:
      Result := TAtlasDebugValue.Pending(AExpression);
  else
    Result := TAtlasDebugValue.Failed(AExpression, mOutcome.Text);
  end;
end;

procedure TAtlasIdeDebugValues.Cancel;
begin
  if FDeferred <> nil then
  begin
    FDeferred.FDone := True;
    Release(FDeferred);
  end;
end;

end.
