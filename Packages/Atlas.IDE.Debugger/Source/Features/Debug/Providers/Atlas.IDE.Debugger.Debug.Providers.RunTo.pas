/// <summary>Logik von „Ausführen bis“ für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.RunTo;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.RunTo;

type
  /// <summary>Setzt IAtlasRunToLogic um.</summary>
  TAtlasRunToLogic = class(TInterfacedObject, IAtlasRunToLogic)
  public
    /// <inheritdoc/>
    function CodeLine(const AText: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function CodeOf(AValue: string): IAtlasRunToCode;
    /// <inheritdoc/>
    function ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
      ALine: Integer): TAtlasBreakpointStates;
    /// <inheritdoc/>
    function AfterRestore(const AState: TAtlasRunToState; const ADone: TAtlasBreakpointStates;
      AFromFile: Boolean): TAtlasRunToState;
    /// <inheritdoc/>
    function ToJson(AValue: TAtlasRunToState): string;
    /// <inheritdoc/>
    function Parse(const AJson: string; out AState: TAtlasRunToState): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.CodeBlocks,
  Atlas.IDE.Debugger.Debug.Internals.RunTo;

{ TAtlasRunToLogic }

function TAtlasRunToLogic.CodeLine(const AText: string; ALine: Integer): Boolean;
begin
  Result := TAtlasCodeBlocks.CodeLine(AText, ALine);
end;

function TAtlasRunToLogic.CodeOf(AValue: string): IAtlasRunToCode;
begin
  Result := TAtlasRunToCode.Create(AValue);
end;

function TAtlasRunToLogic.ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
  ALine: Integer): TAtlasBreakpointStates;
begin
  Result := TAtlasRunTo.ToDisable(AStates, AFileName, ALine);
end;

function TAtlasRunToLogic.AfterRestore(const AState: TAtlasRunToState; const ADone: TAtlasBreakpointStates;
  AFromFile: Boolean): TAtlasRunToState;
begin
  Result := TAtlasRunTo.AfterRestore(AState, ADone, AFromFile);
end;

function TAtlasRunToLogic.ToJson(AValue: TAtlasRunToState): string;
begin
  Result := TAtlasRunTo.ToJson(AValue);
end;

function TAtlasRunToLogic.Parse(const AJson: string; out AState: TAtlasRunToState): Boolean;
begin
  Result := TAtlasRunTo.Parse(AJson, AState);
end;

end.
