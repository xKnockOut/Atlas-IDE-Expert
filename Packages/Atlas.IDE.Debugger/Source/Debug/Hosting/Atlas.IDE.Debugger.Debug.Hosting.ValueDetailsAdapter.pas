/// <summary>Ergänzungen des Debuggers zum Wert im Hover für die Editor-Funktionen (IAtlasDebugValueDetails,
/// #2929).</summary>
/// <remarks>
/// Ergänzungen des Debuggers zum Wert im Hover für die Editor-Funktionen (IAtlasDebugValueDetails, #2929):
/// Erklärung bei „kein Zugriff“ (#840), Aktionen „Kopieren“, „Anheften“ und „Ändern …“ (#895, #526, #868), Baum
/// und Etiketten markierter Objekte (#895, #839) und Auswertung mit Aufrufen (#3110). Jeder Teil prüft selbst, ob
/// er läuft; was nicht läuft, liefert den Wert unverändert bzw. nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValueDetailsAdapter;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.DebugValues;

type
  TAtlasIdeDebugValueDetails = class(TInterfacedObject, IAtlasDebugValueDetails)
  public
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

uses
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate;

function TAtlasIdeDebugValueDetails.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := TAtlasIdeDebugUnavailable.Explain(AValue, ADone);
end;

procedure TAtlasIdeDebugValueDetails.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  TAtlasIdeDebugUnavailable.Fix(AValue, AFix);
end;

function TAtlasIdeDebugValueDetails.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := TAtlasIdeDebugHoverTree.Actions(AValue) + TAtlasIdeDebugPins.Actions(AValue) +
    TAtlasIdeDebugEditValue.Actions(AValue);
end;

procedure TAtlasIdeDebugValueDetails.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer);
begin
  if not TAtlasIdeDebugEditValue.Act(AValue, AFileName, ALine, AAction) and
    not TAtlasIdeDebugHoverTree.Act(AValue, AAction) then
  begin
    TAtlasIdeDebugPins.Act(AValue, AFileName, ALine, AAction);
  end;
end;

function TAtlasIdeDebugValueDetails.Decorate(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine: Integer; const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  if TAtlasIdeDebugHoverTree.Started then
  begin
    Result := TAtlasIdeDebugHoverTree.Decorate(Result, AFileName, ALine, ARefresh);
  end;
  if TAtlasIdeDebugObjectMarks.Started then
  begin
    Result := TAtlasIdeDebugObjectMarks.DecorateHover(Result, AFileName, ALine);
  end;
end;

procedure TAtlasIdeDebugValueDetails.Row(const AValue: TAtlasDebugValue; ARow: Integer);
begin
  TAtlasIdeDebugHoverTree.Row(ARow);
end;

function TAtlasIdeDebugValueDetails.SideEffectsAllowed: Boolean;
begin
  Result := TAtlasIdeEvaluateDecoration.SideEffectsAllowed;
end;

end.
