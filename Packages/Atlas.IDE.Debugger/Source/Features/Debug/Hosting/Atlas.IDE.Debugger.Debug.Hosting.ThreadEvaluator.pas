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
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues;

type
  TAtlasIdeDebugThreadValues = class
  private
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
    constructor Create;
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
    class function Modify(const AExpression, AFileName: string; ALine: Integer; const ANewValue: string;
      out AResult: string): Boolean; static;
  end;

  /// <summary>TAtlasIdeDebugThreadValues als IAtlasDebugEvaluator für die Auswertung in Zeitscheiben.</summary>
  TAtlasIdeDebugThreadEvaluator = class(TInterfacedObject, IAtlasDebugEvaluator)
  private
    FValues: TAtlasIdeDebugThreadValues;
  public
    /// <summary>Legt die Auswertung an.</summary>
    constructor Create;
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

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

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

{ TAtlasIdeDebugThreadValues }

constructor TAtlasIdeDebugThreadValues.Create;
begin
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
    TAtlasIdeDebugSession.EndInternal;
  end;
end;

procedure TAtlasIdeDebugThreadValues.Arrived;
begin
  EndInternal;
  if FValues.Interrupted then
  begin
    TAtlasIdeDebugSession.CatchUpStop;
  end;
end;

function TAtlasIdeDebugThreadValues.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Cancel;
  FSideEffects := ASideEffects;
  Result := Default(TAtlasDebugValue);
  TAtlasIdeDebugSession.BeginInternal;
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
    TAtlasIdeDebugSession.CatchUpStop;
  end;
end;

class function TAtlasIdeDebugThreadValues.Modify(const AExpression, AFileName: string; ALine: Integer;
  const ANewValue: string; out AResult: string): Boolean;
begin
  TAtlasIdeDebugSession.BeginInternal;
  try
    Result := TAtlasIdeDebugValues.Modify(AExpression, AFileName, ALine, ANewValue, AResult);
  finally
    TAtlasIdeDebugSession.EndInternal;
  end;
end;

{ TAtlasIdeDebugThreadEvaluator }

constructor TAtlasIdeDebugThreadEvaluator.Create;
begin
  inherited Create;
  FValues := TAtlasIdeDebugThreadValues.Create;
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
  Result := TAtlasIdeDebugThreadValues.Modify(AExpression, AFileName, ALine, ANewValue, AResult);
end;

end.
