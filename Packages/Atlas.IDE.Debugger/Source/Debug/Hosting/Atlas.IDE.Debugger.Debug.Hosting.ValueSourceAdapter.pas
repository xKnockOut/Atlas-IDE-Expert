/// <summary>Werte im angehaltenen Debugger für Base (IAtlasDebugValueSource): Hover und Tooltip der IDE kennen den
/// Debugger nicht.</summary>
/// <remarks>
/// Werte im angehaltenen Debugger für Base (IAtlasDebugValueSource): Hover und Tooltip der IDE fragen den Vertrag
/// über die Registry und kennen den Debugger nicht. Die Quelle führt eine eigene TAtlasIdeDebugValues; beim
/// Abmelden des Moduls gibt der Scope sie frei, eine ausstehende Auswertung erreicht Base danach nicht mehr.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValueSourceAdapter;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues;

type
  TAtlasIdeDebugValueSource = class(TInterfacedObject, IAtlasDebugValueSource)
  private
    FValues: TAtlasIdeDebugValues;
  public
    /// <summary>Legt die Quelle mit eigener Auswertung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Stopped: Boolean;
    /// <inheritdoc/>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <inheritdoc/>
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

{ TAtlasIdeDebugValueSource }

constructor TAtlasIdeDebugValueSource.Create;
begin
  inherited Create;
  FValues := TAtlasIdeDebugValues.Create;
end;

destructor TAtlasIdeDebugValueSource.Destroy;
begin
  FValues.Cancel;
  FValues.Free;
  inherited;
end;

function TAtlasIdeDebugValueSource.Stopped: Boolean;
begin
  Result := TAtlasIdeDebugValues.Stopped;
end;

function TAtlasIdeDebugValueSource.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FValues.Evaluate(AExpression, AFileName, ALine, ASideEffects, AOnDone);
end;

function TAtlasIdeDebugValueSource.EvaluateNow(const AExpression, AFileName: string;
  ALine: Integer): TAtlasDebugValue;
begin
  Result := TAtlasIdeDebugValues.EvaluateNow(AExpression, AFileName, ALine);
end;

procedure TAtlasIdeDebugValueSource.Cancel;
begin
  FValues.Cancel;
end;

end.
