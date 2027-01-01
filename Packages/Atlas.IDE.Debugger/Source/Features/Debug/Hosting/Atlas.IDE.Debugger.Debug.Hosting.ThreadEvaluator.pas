/// <summary>Auswerten und Ändern im angehaltenen Thread der IDE als eigene Auswertung der Debug-Sitzung:
/// Zustandswechsel dabei sind kein Fortsetzen.</summary>
/// <remarks>
/// Auswerten und Ändern im angehaltenen Thread der IDE als eigene Auswertung
/// der Debug-Sitzung (BeginInternal/EndInternal): Zustandswechsel dabei sind
/// kein Fortsetzen.
///   - TAtlasIdeDebugThreadValues: über TAtlasIdeDebugValues
///     (IOTAThread.Evaluate). Bei einem verzögerten Wert (LLDB) endet die eigene
///     Auswertung erst mit ihm oder mit Cancel. Für alle, die beim Halt Werte
///     nachladen (Werte im Editor, Zugriffsverletzung, TAtlasIdeDebugValueRequest).
///     Hält ein erlaubter Aufruf selbst an (Exception, Haltepunkt darin), ist das
///     nach dem Ende der Auswertung ein neuer Halt der Sitzung.
///   - TAtlasIdeDebugSession.NewEvaluator: dasselbe als IAtlasDebugEvaluator für die
///     Auswertung in Zeitscheiben (TAtlasEvalSlices, Fenster „Auswerten“ und
///     „Variablen“) über die Fabrik der Komposition, die
///     TAtlasIdeDebugThreadEvaluator erzeugt; in den Tests ersetzt durch eine
///     Fälschung.
///   - TAtlasIdeInternalEvaluator: die Rückrufe von TAtlasIdeDebugEvaluator, jede
///     Auswertung als eigene. Für alle, die mit Zeitlimit warten und Aufrufe
///     erlauben (Datenmenge als Tabelle, eigene Wertdarstellung, #4571).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

type
  TAtlasIdeDebugThreadValues = class
  private
    FSession: TAtlasIdeDebugSession;
    FValues: TAtlasIdeDebugValues;
    FInternal: Boolean;
    /// <summary>Durfte die letzte Auswertung Funktionen aufrufen?</summary>
    FSideEffects: Boolean;
    /// <summary>Beendet die eigene Auswertung, falls sie läuft.</summary>
    procedure EndInternal;
    /// <summary>Der verzögerte Wert ist da (oder gescheitert): beendet die eigene Auswertung.</summary>
    procedure Arrived;
  public
    /// <summary>Legt die Auswertung an.</summary>
    constructor Create(ASession: TAtlasIdeDebugSession);
    destructor Destroy; override;
    /// <summary>AExpression an AFileName, ALine (1-basiert) auswerten; ein verzögerter Wert kommt über ADone.
    /// </summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Laufende Auswertung verwerfen; ihr Rückruf kommt nicht mehr.</summary>
    procedure Cancel;
    /// <summary>Wie Cancel, weil keine Antwort mehr zu erwarten ist: Steht das Programm noch im erlaubten Aufruf, ist
    /// das ein neuer Halt.</summary>
    procedure GiveUp;
    /// <summary>AExpression auf ANewValue setzen (IOTAThread.Modify); AResult: neuer Wert bzw. Fehlertext.
    /// </summary>
    class function Modify(ASession: TAtlasIdeDebugSession; const AExpression, AFileName: string; ALine: Integer;
      const ANewValue: string;
      out AResult: string): Boolean; static;
  end;

  /// <summary>TAtlasIdeDebugThreadValues als IAtlasDebugEvaluator für die Auswertung in Zeitscheiben.</summary>
  TAtlasIdeDebugThreadEvaluator = class(TInterfacedObject, IAtlasDebugEvaluator)
  private
    FSession: TAtlasIdeDebugSession;
    FValues: TAtlasIdeDebugThreadValues;
  public
    /// <summary>Legt die Auswertung an.</summary>
    constructor Create(ASession: TAtlasIdeDebugSession);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Modify(const AExpression, AFileName: string; ALine: Integer; const ANewValue: string;
      out AResult: string): Boolean;
  end;

  /// <summary>Rückrufe von TAtlasIdeDebugEvaluator als eigene Auswertungen der Debug-Sitzung.</summary>
  TAtlasIdeInternalEvaluator = class
  private
    FSession: TAtlasIdeDebugSession;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ASession: TAtlasIdeDebugSession);
    /// <summary>Wie TAtlasIdeDebugEvaluator.Context (alle Auswertungen zusammen haben ABudgetMs); Zustandswechsel bei
    /// erlaubten Aufrufen gelten nicht als Weiterlaufen. Bleibt das Programm in einem Aufruf stehen (Exception,
    /// Haltepunkt), ist das danach ein neuer Halt.</summary>
    function Context(ABudgetMs: Integer): TAtlasVisualizerContext;
    /// <summary>Wert von AExpression an AFileName, ALine (1-basiert) ohne Nebenwirkungen. Eine verzögerte Antwort
    /// (LLDB) wartet er höchstens ATimeoutMs ab; kommt kein Wert, bleibt es bei Pending.</summary>
    function ValueAt(const AExpression, AFileName: string; ALine, ATimeoutMs: Integer): TAtlasDebugValue;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator;

/// <summary>Verzögerten Wert an ADone, nachdem die eigene Auswertung von AOwner geendet hat; eigene Routine:
/// fängt nur, was sie braucht.</summary>
function Forwarded(AOwner: TAtlasIdeDebugThreadValues; const ADone: TAtlasDebugValueEvent): TAtlasDebugValueEvent;
var
  mDone: TAtlasDebugValueEvent;
begin
  mDone := ADone;
  Result :=
    procedure(const AValue: TAtlasDebugValue)
    begin
      AOwner.Arrived;
      if Assigned(mDone) then
      begin
        mDone(AValue);
      end;
    end;
end;

/// <summary>Stelle des angehaltenen Threads als Text; '' ohne.</summary>
function StoppedPlace: string;
var
  mThread: IOTAThread;
begin
  Result := '';
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread <> nil then
  begin
    Result := mThread.CurrentFile + '|' + IntToStr(Int64(mThread.CurrentLine));
  end;
end;

/// <summary>AExpression über AEval als eigene Auswertung der Sitzung; hält ein Aufruf woanders an, wird dieser Halt
/// nachgeholt.</summary>
function EvaluateInternal(ASession: TAtlasIdeDebugSession; const AEval: TAtlasVisualizerEval; const AExpression: string;
  AEvaluation: TAtlasVisualizerEvaluation; out AText: string): Boolean;
var
  mCalls: Boolean;
  mPlace: string;
begin
  mCalls := AEvaluation = TAtlasVisualizerEvaluation.Calls;
  mPlace := '';
  if mCalls then
  begin
    mPlace := StoppedPlace;
  end;
  ASession.BeginInternal;
  try
    Result := AEval(AExpression, AEvaluation, AText);
  finally
    ASession.EndInternal;
  end;
  // Ein Aufruf ohne Wert scheitert auch, ohne dass das Programm in ihm stehen bleibt: Dann steht es wieder hier.
  if mCalls and not Result and (StoppedPlace <> mPlace) then
  begin
    ASession.CatchUpStop;
  end;
end;

/// <summary>AEval als Rückruf über EvaluateInternal; eigene Routine: fängt nur, was sie braucht.</summary>
function InternalEval(ASession: TAtlasIdeDebugSession; const AEval: TAtlasVisualizerEval): TAtlasVisualizerEval;
var
  mEval: TAtlasVisualizerEval;
begin
  mEval := AEval;
  Result :=
    function(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation; out AText: string): Boolean
    begin
      Result := EvaluateInternal(ASession, mEval, AExpression, AEvaluation, AText);
    end;
end;

{ TAtlasIdeInternalEvaluator }

constructor TAtlasIdeInternalEvaluator.Create(ASession: TAtlasIdeDebugSession);
begin
  inherited Create;
  FSession := ASession;
end;

function TAtlasIdeInternalEvaluator.Context(ABudgetMs: Integer): TAtlasVisualizerContext;
begin
  Result := TAtlasIdeDebugEvaluator.Context(ABudgetMs);
  Result.Eval := InternalEval(FSession, Result.Eval);
end;

function TAtlasIdeInternalEvaluator.ValueAt(const AExpression, AFileName: string;
  ALine, ATimeoutMs: Integer): TAtlasDebugValue;
var
  mText: string;
begin
  FSession.BeginInternal;
  try
    Result := TAtlasIdeDebugValues.EvaluateNow(AExpression, AFileName, ALine);
    if Result.State <> TAtlasDebugValueState.Pending then
    begin
      Exit;
    end;
    if TAtlasIdeDebugEvaluator.EvaluateIn(TAtlasIdeDebugValues.StoppedThread, AExpression,
      TAtlasIdeEvaluatePlace.Create(AFileName, ALine), TAtlasVisualizerEvaluation.Fields, ATimeoutMs, mText) then
    begin
      Result := TAtlasDebugValue.Evaluated(AExpression, mText);
    end
    else if mText <> '' then
    begin
      Result := TAtlasDebugValue.Failed(AExpression, mText);
    end;
  finally
    FSession.EndInternal;
  end;
end;

{ TAtlasIdeDebugThreadValues }

constructor TAtlasIdeDebugThreadValues.Create(ASession: TAtlasIdeDebugSession);
begin
  FSession := ASession;
  inherited Create;
  FValues := TAtlasIdeDebugValues.Create;
end;

destructor TAtlasIdeDebugThreadValues.Destroy;
begin
  // Zuerst verwerfen: Ein verzögerter Wert kommt danach nicht mehr.
  Cancel;
  FreeAndNil(FValues);
  inherited Destroy;
end;

procedure TAtlasIdeDebugThreadValues.EndInternal;
begin
  if FInternal then
  begin
    FInternal := False;
    FSession.EndInternal;
  end;
end;

procedure TAtlasIdeDebugThreadValues.Arrived;
begin
  EndInternal;
  if FValues.Interrupted then
  begin
    FSession.CatchUpStop;
  end;
end;

function TAtlasIdeDebugThreadValues.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Cancel;
  FSideEffects := ASideEffects;
  Result := Default(TAtlasDebugValue);
  FSession.BeginInternal;
  FInternal := True;
  try
    Result := FValues.Evaluate(AExpression, AFileName, ALine, ASideEffects, Forwarded(Self, ADone));
  finally
    // Verzögerter Wert: Die eigene Auswertung endet erst mit ihm.
    if Result.State <> TAtlasDebugValueState.Pending then
    begin
      EndInternal;
    end;
  end;
end;

procedure TAtlasIdeDebugThreadValues.Cancel;
begin
  if FValues <> nil then
  begin
    FValues.Cancel;
  end;
  EndInternal;
end;

procedure TAtlasIdeDebugThreadValues.GiveUp;
begin
  Cancel;
  if FSideEffects then
  begin
    FSession.CatchUpStop;
  end;
end;

class function TAtlasIdeDebugThreadValues.Modify(ASession: TAtlasIdeDebugSession; const AExpression, AFileName: string;
  ALine: Integer;
  const ANewValue: string; out AResult: string): Boolean;
begin
  ASession.BeginInternal;
  try
    Result := TAtlasIdeDebugValues.Modify(AExpression, AFileName, ALine, ANewValue, AResult);
  finally
    ASession.EndInternal;
  end;
end;

{ TAtlasIdeDebugThreadEvaluator }

constructor TAtlasIdeDebugThreadEvaluator.Create(ASession: TAtlasIdeDebugSession);
begin
  FSession := ASession;
  inherited Create;
  FValues := TAtlasIdeDebugThreadValues.Create(FSession);
end;

destructor TAtlasIdeDebugThreadEvaluator.Destroy;
begin
  FreeAndNil(FValues);
  inherited Destroy;
end;

function TAtlasIdeDebugThreadEvaluator.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FValues.Evaluate(AExpression, AFileName, ALine, ASideEffects, ADone);
end;

procedure TAtlasIdeDebugThreadEvaluator.Cancel;
begin
  FValues.Cancel;
end;

function TAtlasIdeDebugThreadEvaluator.Modify(const AExpression, AFileName: string; ALine: Integer;
  const ANewValue: string; out AResult: string): Boolean;
begin
  Result := TAtlasIdeDebugThreadValues.Modify(FSession, AExpression, AFileName, ALine, ANewValue, AResult);
end;

end.
