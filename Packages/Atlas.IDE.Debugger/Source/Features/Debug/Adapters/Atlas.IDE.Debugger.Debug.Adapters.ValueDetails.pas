/// <summary>Ergänzungen des Debuggers zum Wert im Hover für die Editor-Funktionen (IAtlasDebugValueDetails,
/// #2929).</summary>
/// <remarks>
/// Fasst die Teile des Debuggers zusammen (IAtlasDebugHoverPart: Baum, Pins, Ändern, markierte Objekte): Ihre
/// Aktionen stehen in der Reihenfolge der Teile unter dem Wert, eine Aktion geht an den Teil, dem sie gehört, und
/// jeder ergänzt den Wert des vorigen. Was nicht läuft, liefert den Wert unverändert bzw. nichts. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.ValueDetails;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess;

type
  /// <summary>Ergänzungen des Debuggers zum Wert im Hover.</summary>
  TAtlasDebugValueDetailsAdapter = class(TInterfacedObject, IAtlasDebugValueDetails)
  private
    FAccess: IAtlasDebugHoverAccess;
    FParts: TArray<IAtlasDebugHoverPart>;
  public
    /// <summary>AAccess: Erklärung, Zeilen und Erlaubnis; AParts: Teile in der Reihenfolge ihrer Aktionen.</summary>
    constructor Create(const AAccess: IAtlasDebugHoverAccess; const AParts: TArray<IAtlasDebugHoverPart>);
    /// <inheritdoc/>
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    /// <inheritdoc/>
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    /// <inheritdoc/>
    procedure Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
    /// <inheritdoc/>
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
    /// <inheritdoc/>
    procedure Row(const AValue: TAtlasDebugValue; ARow: Integer);
    /// <inheritdoc/>
    function SideEffectsAllowed: Boolean;
  end;

implementation

{ TAtlasDebugValueDetailsAdapter }

constructor TAtlasDebugValueDetailsAdapter.Create(const AAccess: IAtlasDebugHoverAccess;
  const AParts: TArray<IAtlasDebugHoverPart>);
begin
  inherited Create;
  FAccess := AAccess;
  FParts := Copy(AParts);
end;

function TAtlasDebugValueDetailsAdapter.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := FAccess.Explain(AValue, ADone);
end;

procedure TAtlasDebugValueDetailsAdapter.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  FAccess.Fix(AValue, AFix);
end;

function TAtlasDebugValueDetailsAdapter.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
var
  mPart: IAtlasDebugHoverPart;
begin
  Result := nil;
  for mPart in FParts do
  begin
    Result := Result + mPart.Actions(AValue);
  end;
end;

procedure TAtlasDebugValueDetailsAdapter.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer);
var
  mPart: IAtlasDebugHoverPart;
begin
  for mPart in FParts do
  begin
    if mPart.Act(AValue, AFileName, ALine, AAction) then
    begin
      Exit;
    end;
  end;
end;

function TAtlasDebugValueDetailsAdapter.Decorate(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine: Integer; const ARefresh: TProc): TAtlasDebugValue;
var
  mPart: IAtlasDebugHoverPart;
begin
  Result := AValue;
  for mPart in FParts do
  begin
    Result := mPart.Decorate(Result, AFileName, ALine, ARefresh);
  end;
end;

procedure TAtlasDebugValueDetailsAdapter.Row(const AValue: TAtlasDebugValue; ARow: Integer);
begin
  FAccess.Row(ARow);
end;

function TAtlasDebugValueDetailsAdapter.SideEffectsAllowed: Boolean;
begin
  Result := FAccess.SideEffectsAllowed;
end;

end.
