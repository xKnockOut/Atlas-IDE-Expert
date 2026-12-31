/// <summary>Werte im angehaltenen Debugger für Base (IAtlasDebugValueSource): Hover und Tooltip der IDE kennen den
/// Debugger nicht.</summary>
/// <remarks>
/// Hover und Tooltip der IDE fragen den Vertrag über die Registry. Beim Abmelden des Moduls gibt der Scope die Quelle
/// frei; eine ausstehende Auswertung erreicht Base danach nicht mehr. Ausgewertet wird über IAtlasDebugValueAccess
/// (Hosting). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.ValueSource;

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess;

type
  /// <summary>Werte im angehaltenen Debugger für Base.</summary>
  TAtlasDebugValueSourceAdapter = class(TInterfacedObject, IAtlasDebugValueSource)
  private
    FAccess: IAtlasDebugValueAccess;
  public
    /// <summary>AAccess wertet aus und gehört nur dieser Quelle.</summary>
    constructor Create(const AAccess: IAtlasDebugValueAccess);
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

{ TAtlasDebugValueSourceAdapter }

constructor TAtlasDebugValueSourceAdapter.Create(const AAccess: IAtlasDebugValueAccess);
begin
  inherited Create;
  FAccess := AAccess;
end;

destructor TAtlasDebugValueSourceAdapter.Destroy;
begin
  if FAccess <> nil then
  begin
    FAccess.Cancel;
  end;
  inherited;
end;

function TAtlasDebugValueSourceAdapter.Stopped: Boolean;
begin
  Result := FAccess.Stopped;
end;

function TAtlasDebugValueSourceAdapter.Evaluate(const AExpression, AFileName: string; ALine: Integer;
  ASideEffects: Boolean; const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FAccess.Evaluate(AExpression, AFileName, ALine, ASideEffects, AOnDone);
end;

function TAtlasDebugValueSourceAdapter.EvaluateNow(const AExpression, AFileName: string;
  ALine: Integer): TAtlasDebugValue;
begin
  Result := FAccess.EvaluateNow(AExpression, AFileName, ALine);
end;

procedure TAtlasDebugValueSourceAdapter.Cancel;
begin
  FAccess.Cancel;
end;

end.
