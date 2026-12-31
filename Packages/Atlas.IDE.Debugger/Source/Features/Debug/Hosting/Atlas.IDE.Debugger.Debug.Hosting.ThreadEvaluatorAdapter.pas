/// <summary>Auswertung im angehaltenen Thread der IDE als IAtlasDebugEvaluator für die Auswertung in
/// Zeitscheiben.</summary>
/// <remarks>
/// Auswertung im angehaltenen Thread der IDE als IAtlasDebugEvaluator
/// (Atlas.IDE.Debugger.Debug.Contract) für die Auswertung in Zeitscheiben: über
/// TAtlasIdeDebugThreadValues (Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator). Erzeugt nur die
/// Komposition des Moduls; die Fenster holen neue Auswertungen über
/// TAtlasIdeDebugSession.NewEvaluator. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluatorAdapter;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator;

type
  TAtlasIdeDebugThreadEvaluator = class(TInterfacedObject, IAtlasDebugEvaluator)
  private
    FValues: TAtlasIdeDebugThreadValues;
  public
    /// <summary>Legt die Auswertung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const ADone: TAtlasDebugValueDone): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Modify(const AExpression, AFileName: string; ALine: Integer; const ANewValue: string;
      out AResult: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

/// <summary>ADone als Rückruf von TAtlasIdeDebugValues (eigener Typ des Vertrags).</summary>
function AsEvent(const ADone: TAtlasDebugValueDone): TAtlasDebugValueEvent;
var
  mDone: TAtlasDebugValueDone;
begin
  mDone := ADone;
  Result :=
    procedure(const AValue: TAtlasDebugValue)
    begin
      if Assigned(mDone) then
      begin
        mDone(AValue);
      end;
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
  ASideEffects: Boolean; const ADone: TAtlasDebugValueDone): TAtlasDebugValue;
begin
  Result := FValues.Evaluate(AExpression, AFileName, ALine, ASideEffects, AsEvent(ADone));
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
