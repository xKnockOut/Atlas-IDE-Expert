/// <summary>Logik des Schrittfilters für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Schrittfilters (#850) für das Hosting (#3093): füllt TAtlasDebugStepFilterLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.StepFilter und .StepFilterEdit (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.StepFilter;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepFilter;

/// <summary>Logik aus Root.</summary>
function StepFilterLogic: TAtlasDebugStepFilterLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseStepFilterLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseStepFilterLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Internals.StepFilter,
  Atlas.IDE.Debugger.Debug.Internals.StepFilterEdit;

procedure AddStepFilter(var ALogic: TAtlasDebugStepFilterLogic);
begin
  ALogic.OptionsOf :=
    function(AEnabled: Boolean; const AKinds, APatterns: string): TAtlasStepFilterOptions
    begin
      Result := TAtlasStepFilter.OptionsOf(AEnabled, AKinds, APatterns);
    end;
  ALogic.Arguments :=
    function(const AUri: string; ALine: Integer): string
    begin
      Result := TAtlasStepFilter.Arguments(AUri, ALine);
    end;
  ALogic.CountsArguments :=
    function(const APatterns: TArray<string>): string
    begin
      Result := TAtlasStepFilter.CountsArguments(APatterns);
    end;
  ALogic.ReadRoutine :=
    function(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean
    begin
      Result := TAtlasStepFilter.ReadRoutine(AJson, ARoutine);
    end;
  ALogic.ReadCounts :=
    function(AJson: TJSONValue; APatternCount: Integer; out ACounts: TAtlasStepCounts): Boolean
    begin
      Result := TAtlasStepFilter.ReadCounts(AJson, APatternCount, ACounts);
    end;
  ALogic.Verdict :=
    function(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict
    begin
      Result := TAtlasStepFilter.Verdict(AOptions, ARoutine);
    end;
  ALogic.NewRun :=
    function: IAtlasStepFilterRun
    begin
      Result := TAtlasStepFilterRunner.Create;
    end;
  ALogic.NewCache :=
    function: IAtlasStepRoutineCache
    begin
      Result := TAtlasStepRoutineCache.Create;
    end;
end;

procedure AddStepFilterEdit(var ALogic: TAtlasDebugStepFilterLogic);
begin
  ALogic.Trace :=
    function(AToSource, ABypass, AFromAtlas: Boolean): TAtlasStepTrace
    begin
      Result := TAtlasStepFilterEdit.Trace(AToSource, ABypass, AFromAtlas);
    end;
  ALogic.BelongsToRun :=
    function(AStopCount, AStepStop: Integer): Boolean
    begin
      Result := TAtlasStepFilterEdit.BelongsToRun(AStopCount, AStepStop);
    end;
  ALogic.BreakpointAt :=
    function(const ABreakpoints: TArray<TAtlasStepBreakpoint>; const AFileName, AResolved: string;
      ALine: Integer): Boolean
    begin
      Result := TAtlasStepFilterEdit.BreakpointAt(ABreakpoints, AFileName, AResolved, ALine);
    end;
  ALogic.Skip :=
    function(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepSkipEdit
    begin
      Result := TAtlasStepFilterEdit.Skip(AOptions, ARoutine);
    end;
  ALogic.Unskip :=
    function(const AOptions: TAtlasStepFilterOptions; const ARoutine: TAtlasStepRoutine): TAtlasStepUnskipEdit
    begin
      Result := TAtlasStepFilterEdit.Unskip(AOptions, ARoutine);
    end;
  ALogic.CanAddPattern :=
    function(const APatterns: TArray<string>; const AText: string): Boolean
    begin
      Result := TAtlasStepFilterEdit.CanAddPattern(APatterns, AText);
    end;
  ALogic.CanReplacePattern :=
    function(const APatterns: TArray<string>; AIndex: Integer; const AText: string): Boolean
    begin
      Result := TAtlasStepFilterEdit.CanReplacePattern(APatterns, AIndex, AText);
    end;
end;

function StepFilterLogic: TAtlasDebugStepFilterLogic;
begin
  Result := Default(TAtlasDebugStepFilterLogic);
  AddStepFilter(Result);
  AddStepFilterEdit(Result);
end;

procedure UseStepFilterLogic;
begin
  TAtlasDebugStepFilterSlot.Use(StepFilterLogic);
end;

procedure ReleaseStepFilterLogic;
begin
  TAtlasDebugStepFilterSlot.Release;
end;

end.
