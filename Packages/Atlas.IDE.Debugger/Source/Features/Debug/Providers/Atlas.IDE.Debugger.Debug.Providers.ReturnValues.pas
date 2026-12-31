/// <summary>Logik der Rückgabewerte für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ReturnValues;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues,
  Atlas.IDE.Debugger.Debug.Contract.StepInto;

type
  /// <summary>Setzt IAtlasDebugReturnValuesLogic um.</summary>
  TAtlasDebugReturnValuesLogic = class(TInterfacedObject, IAtlasDebugReturnValuesLogic)
  public
    /// <inheritdoc/>
    function NewValues: IAtlasReturnValues;
    /// <inheritdoc/>
    function NewFlow: IAtlasReturnFlow;
    /// <inheritdoc/>
    function FunctionAt(const AText, AFileName: string; ALine: Integer; out AWatch: TAtlasReturnWatch): Boolean;
    /// <inheritdoc/>
    function Watches(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
      const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>;
    /// <inheritdoc/>
    function HistoryLine(const AEntry: TAtlasReturnEntry): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ReturnValues,
  Atlas.IDE.Debugger.Debug.Internals.ReturnFlow;

{ TAtlasDebugReturnValuesLogic }

function TAtlasDebugReturnValuesLogic.NewValues: IAtlasReturnValues;
begin
  Result := TAtlasReturnValues.Create;
end;

function TAtlasDebugReturnValuesLogic.NewFlow: IAtlasReturnFlow;
begin
  Result := TAtlasReturnFlow.Create;
end;

function TAtlasDebugReturnValuesLogic.FunctionAt(const AText, AFileName: string; ALine: Integer;
  out AWatch: TAtlasReturnWatch): Boolean;
begin
  Result := TAtlasReturnValues.FunctionAt(AText, AFileName, ALine, AWatch);
end;

function TAtlasDebugReturnValuesLogic.Watches(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
  const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>;
begin
  Result := TAtlasReturnValues.Watches(AAnswer, ASource, AOwnFile);
end;

function TAtlasDebugReturnValuesLogic.HistoryLine(const AEntry: TAtlasReturnEntry): string;
begin
  Result := TAtlasReturnValues.HistoryLine(AEntry);
end;

end.
