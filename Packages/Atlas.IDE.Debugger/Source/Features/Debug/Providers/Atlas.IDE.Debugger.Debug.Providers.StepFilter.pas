/// <summary>Logik des Schrittfilters für das Hosting, umgesetzt mit den Internals des Features (#850, #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.StepFilter;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  System.JSON;

type
  /// <summary>Setzt IAtlasDebugStepFilterLogic um.</summary>
  TAtlasDebugStepFilterLogic = class(TInterfacedObject, IAtlasDebugStepFilterLogic)
  public
    /// <inheritdoc/>
    function NewRun: IAtlasStepFilterRun;
    /// <inheritdoc/>
    function NewCache: IAtlasStepRoutineCache;
    /// <inheritdoc/>
    function OptionsOf(AEnabled: Boolean; const AKinds, APatterns: string): TAtlasStepFilterOptions;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine: Integer): string;
    /// <inheritdoc/>
    function CountsArguments(const APatterns: TArray<string>): string;
    /// <inheritdoc/>
    function ReadRoutine(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean;
    /// <inheritdoc/>
    function ReadCounts(AJson: TJSONValue; APatternCount: Integer; out ACounts: TAtlasStepCounts): Boolean;
    /// <inheritdoc/>
    function Verdict(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
    /// <inheritdoc/>
    function Trace(AToSource, ABypass, AFromAtlas: Boolean): TAtlasStepTrace;
    /// <inheritdoc/>
    function BelongsToRun(AStopCount, AStepStop: Integer): Boolean;
    /// <inheritdoc/>
    function BreakpointAt(const ABreakpoints: TArray<TAtlasStepBreakpoint>; const AFileName, AResolved: string;
      ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Skip(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepSkipEdit;
    /// <inheritdoc/>
    function Unskip(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepUnskipEdit;
    /// <inheritdoc/>
    function CanAddPattern(const APatterns: TArray<string>; const AText: string): Boolean;
    /// <inheritdoc/>
    function CanReplacePattern(const APatterns: TArray<string>; AIndex: Integer; const AText: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.StepFilter,
  Atlas.IDE.Debugger.Debug.Internals.StepFilterEdit;

{ TAtlasDebugStepFilterLogic }

function TAtlasDebugStepFilterLogic.NewRun: IAtlasStepFilterRun;
begin
  Result := TAtlasStepFilterRunner.Create;
end;

function TAtlasDebugStepFilterLogic.NewCache: IAtlasStepRoutineCache;
begin
  Result := TAtlasStepRoutineCache.Create;
end;

function TAtlasDebugStepFilterLogic.OptionsOf(AEnabled: Boolean;
  const AKinds, APatterns: string): TAtlasStepFilterOptions;
begin
  Result := TAtlasStepFilter.OptionsOf(AEnabled, AKinds, APatterns);
end;

function TAtlasDebugStepFilterLogic.Arguments(const AUri: string; ALine: Integer): string;
begin
  Result := TAtlasStepFilter.Arguments(AUri, ALine);
end;

function TAtlasDebugStepFilterLogic.CountsArguments(const APatterns: TArray<string>): string;
begin
  Result := TAtlasStepFilter.CountsArguments(APatterns);
end;

function TAtlasDebugStepFilterLogic.ReadRoutine(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean;
begin
  Result := TAtlasStepFilter.ReadRoutine(AJson, ARoutine);
end;

function TAtlasDebugStepFilterLogic.ReadCounts(AJson: TJSONValue; APatternCount: Integer;
  out ACounts: TAtlasStepCounts): Boolean;
begin
  Result := TAtlasStepFilter.ReadCounts(AJson, APatternCount, ACounts);
end;

function TAtlasDebugStepFilterLogic.Verdict(const AOptions: TAtlasStepFilterOptions;
  const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
begin
  Result := TAtlasStepFilter.Verdict(AOptions, ARoutine);
end;

function TAtlasDebugStepFilterLogic.Trace(AToSource, ABypass, AFromAtlas: Boolean): TAtlasStepTrace;
begin
  Result := TAtlasStepFilterEdit.Trace(AToSource, ABypass, AFromAtlas);
end;

function TAtlasDebugStepFilterLogic.BelongsToRun(AStopCount, AStepStop: Integer): Boolean;
begin
  Result := TAtlasStepFilterEdit.BelongsToRun(AStopCount, AStepStop);
end;

function TAtlasDebugStepFilterLogic.BreakpointAt(const ABreakpoints: TArray<TAtlasStepBreakpoint>;
  const AFileName, AResolved: string; ALine: Integer): Boolean;
begin
  Result := TAtlasStepFilterEdit.BreakpointAt(ABreakpoints, AFileName, AResolved, ALine);
end;

function TAtlasDebugStepFilterLogic.Skip(const AOptions: TAtlasStepFilterOptions;
  const ARoutine: TAtlasStepRoutine): TAtlasStepSkipEdit;
begin
  Result := TAtlasStepFilterEdit.Skip(AOptions, ARoutine);
end;

function TAtlasDebugStepFilterLogic.Unskip(const AOptions: TAtlasStepFilterOptions;
  const ARoutine: TAtlasStepRoutine): TAtlasStepUnskipEdit;
begin
  Result := TAtlasStepFilterEdit.Unskip(AOptions, ARoutine);
end;

function TAtlasDebugStepFilterLogic.CanAddPattern(const APatterns: TArray<string>; const AText: string): Boolean;
begin
  Result := TAtlasStepFilterEdit.CanAddPattern(APatterns, AText);
end;

function TAtlasDebugStepFilterLogic.CanReplacePattern(const APatterns: TArray<string>; AIndex: Integer;
  const AText: string): Boolean;
begin
  Result := TAtlasStepFilterEdit.CanReplacePattern(APatterns, AIndex, AText);
end;

end.
