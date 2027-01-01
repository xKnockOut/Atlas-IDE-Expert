/// <summary>Eine Auswertung nach der anderen für Funktionen, die beim Halt Werte nachladen (#1878, #526).</summary>
/// <remarks>
/// Eine Auswertung nach der anderen für Funktionen, die beim Halt Werte
/// nachladen („Warum bin ich hier?“ #1878, angeheftete Werte #526):
///   - Evaluate über TAtlasIdeDebugThreadValues im Kontext von Datei und
///     Zeile, als eigene Auswertung der Debug-Sitzung geklammert: Zustandswechsel
///     dabei sind kein Fortsetzen.
///   - Antwortet der Debugger verzögert (erDeferred, LLDB), meldet Busy das
///     Warten, höchstens ATimeoutMs lang; danach gilt der Wert als nicht
///     auswertbar und der Rückruf kommt mit AOk = False.
///   - Cancel verwirft die laufende Auswertung; ihr Rückruf kommt nicht mehr.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValueRequest;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Ergebnis einer Auswertung; AOk = False: nicht auswertbar.</summary>
  TAtlasDebugValueResult = reference to procedure(const AText: string; AOk: Boolean);

  {$SCOPEDENUMS ON}
  /// <summary>Done: Rückruf ist schon gekommen; Waiting: verzögert, Rückruf folgt; NoProcess: kein Halt mehr.
  /// </summary>
  TAtlasDebugRequestState = (Done, Waiting, NoProcess);
  {$SCOPEDENUMS OFF}

  TAtlasIdeDebugValueRequest = class
  private
    FDebug: TAtlasDebugContext;
    FEvaluator: TAtlasIdeDebugThreadValues;
    FTimeoutMs: Cardinal;
    FWaiting: Boolean;
    FSince: UInt64;
    FDone: TAtlasDebugValueResult;
    /// <summary>Nachgereichter Wert AValue: beendet die wartende Auswertung.</summary>
    procedure Deferred(const AValue: TAtlasDebugValue);
    /// <summary>Beendet die Auswertung und ruft den Wartenden mit AText und AOk.</summary>
    procedure Finish(const AText: string; AOk: Boolean);
  public
    /// <summary>Legt die Anfrage an; ATimeoutMs begrenzt die Wartezeit auf nachgereichte Werte.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ATimeoutMs: Cardinal);
    destructor Destroy; override;
    /// <summary>AExpression an AFileName, ALine (1-basiert) auswerten; ASideEffects erlaubt Aufrufe.</summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const ADone: TAtlasDebugValueResult): TAtlasDebugRequestState;
    /// <summary>Wartet eine verzögerte Antwort noch? Nach dem Zeitlimit: verwerfen, Rückruf mit AOk = False,
    /// Ergebnis False.</summary>
    function Busy: Boolean;
    /// <summary>Bricht die laufende Auswertung ab; der Wartende wird nicht mehr gerufen.</summary>
    procedure Cancel;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline;

{ TAtlasIdeDebugValueRequest }

constructor TAtlasIdeDebugValueRequest.Create(ADebug: TAtlasDebugContext; ATimeoutMs: Cardinal);
begin
  FDebug := ADebug;
  inherited Create;
  FTimeoutMs := ATimeoutMs;
  FEvaluator := TAtlasIdeDebugThreadValues.Create(FDebug.Session);
end;

destructor TAtlasIdeDebugValueRequest.Destroy;
begin
  Cancel;
  FreeAndNil(FEvaluator);
  inherited Destroy;
end;

procedure TAtlasIdeDebugValueRequest.Deferred(const AValue: TAtlasDebugValue);
begin
  if FWaiting then
  begin
    Finish(AValue.Text, AValue.State = TAtlasDebugValueState.Value);
  end;
end;

procedure TAtlasIdeDebugValueRequest.Finish(const AText: string; AOk: Boolean);
var
  mDone: TAtlasDebugValueResult;
begin
  FWaiting := False;
  mDone := FDone;
  FDone := nil;
  if Assigned(mDone) then
  begin
    mDone(AText, AOk);
  end;
end;

function TAtlasIdeDebugValueRequest.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const ADone: TAtlasDebugValueResult): TAtlasDebugRequestState;
var
  mValue: TAtlasDebugValue;
begin
  Cancel;
  FDone := ADone;
  mValue := FEvaluator.Evaluate(AExpression, AFileName, ALine, ASideEffects, Deferred);
  case mValue.State of
    TAtlasDebugValueState.Pending:
      begin
        FWaiting := True;
        FSince := TAtlasTicks.Now;
        Result := TAtlasDebugRequestState.Waiting;
      end;
    TAtlasDebugValueState.Value, TAtlasDebugValueState.Failed:
      begin
        Finish(mValue.Text, mValue.State = TAtlasDebugValueState.Value);
        Result := TAtlasDebugRequestState.Done;
      end;
  else
    FDone := nil;
    Result := TAtlasDebugRequestState.NoProcess;
  end;
end;

function TAtlasIdeDebugValueRequest.Busy: Boolean;
begin
  Result := FWaiting and (TAtlasTicks.Since(FSince) < FTimeoutMs);
  if FWaiting and not Result then
  begin
    FEvaluator.GiveUp;
    Finish('', False);
  end;
end;

procedure TAtlasIdeDebugValueRequest.Cancel;
begin
  if FEvaluator <> nil then
  begin
    FEvaluator.Cancel;
  end;
  FWaiting := False;
  FDone := nil;
end;

end.
