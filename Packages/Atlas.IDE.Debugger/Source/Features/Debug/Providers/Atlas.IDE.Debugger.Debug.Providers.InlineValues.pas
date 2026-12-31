/// <summary>Logik der Inline-Werte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Inline-Werte für das Hosting (#3093): füllt TAtlasDebugInlineValuesLogic mit TAtlasInlineValues und
/// TAtlasInlineValuesFlow (Root) und legt sie in TAtlasDebugInlineValuesSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.InlineValues;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.InlineValues;

/// <summary>Logik der Inline-Werte aus Root.</summary>
function InlineValuesLogic: TAtlasDebugInlineValuesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseInlineValuesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseInlineValuesLogic;

implementation

uses
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.InlineValues,
  Atlas.IDE.Debugger.Debug.Internals.InlineValuesFlow;

/// <summary>Werte und Namen.</summary>
procedure FillValues(var ALogic: TAtlasDebugInlineValuesLogic);
begin
  ALogic.NewValues :=
    function: IAtlasInlineValues
    begin
      Result := TAtlasInlineValues.Create;
    end;
  ALogic.IsPlainIdentifier :=
    function(const AName: string): Boolean
    begin
      Result := TAtlasInlineValues.IsPlainIdentifier(AName);
    end;
  ALogic.ContextOf :=
    function(const AFileName, ARoutine: string): string
    begin
      Result := TAtlasInlineValuesFlow.ContextOf(AFileName, ARoutine);
    end;
end;

/// <summary>Ablauf der Auswertung und Lage im Editor.</summary>
procedure FillFlow(var ALogic: TAtlasDebugInlineValuesLogic);
begin
  ALogic.RoutineOf :=
    function(const AHeader: string): string
    begin
      Result := TAtlasDebugCallStack.RoutineOf(AHeader);
    end;
  ALogic.StepOf :=
    function(AState: TAtlasDebugValueState): TAtlasInlineStep
    begin
      Result := TAtlasInlineValuesFlow.StepOf(AState);
    end;
  ALogic.DeferredExpired :=
    function(AElapsedMs: UInt64; ATimeoutMs: Integer): Boolean
    begin
      Result := TAtlasInlineValuesFlow.DeferredExpired(AElapsedMs, ATimeoutMs);
    end;
  ALogic.SliceDone :=
    function(const ADeferredName: string; AHasPending: Boolean): Boolean
    begin
      Result := TAtlasInlineValuesFlow.SliceDone(ADeferredName, AHasPending);
    end;
  ALogic.ColumnOf :=
    function(const ALine: string; ACharacter, ATabWidth: Integer): Integer
    begin
      Result := TAtlasInlineValuesFlow.ColumnOf(ALine, ACharacter, ATabWidth);
    end;
  ALogic.SameLine :=
    function(const AEditor, AStored: string; ATabWidth: Integer): Boolean
    begin
      Result := TAtlasInlineValuesFlow.SameLine(AEditor, AStored, ATabWidth);
    end;
end;

function InlineValuesLogic: TAtlasDebugInlineValuesLogic;
begin
  Result := Default(TAtlasDebugInlineValuesLogic);
  FillValues(Result);
  FillFlow(Result);
end;

procedure UseInlineValuesLogic;
begin
  TAtlasDebugInlineValuesSlot.Use(InlineValuesLogic);
end;

procedure ReleaseInlineValuesLogic;
begin
  TAtlasDebugInlineValuesSlot.Release;
end;

end.
