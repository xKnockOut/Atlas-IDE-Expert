/// <summary>Logik der Inline-Werte für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.InlineValues;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Setzt IAtlasDebugInlineValuesLogic um.</summary>
  TAtlasDebugInlineValuesLogic = class(TInterfacedObject, IAtlasDebugInlineValuesLogic)
  public
    /// <inheritdoc/>
    function NewValues: IAtlasInlineValues;
    /// <inheritdoc/>
    function IsPlainIdentifier(const AName: string): Boolean;
    /// <inheritdoc/>
    function StepOf(AState: TAtlasDebugValueState): TAtlasInlineStep;
    /// <inheritdoc/>
    function DeferredExpired(AElapsedMs: UInt64; ATimeoutMs: Integer): Boolean;
    /// <inheritdoc/>
    function SliceDone(const ADeferredName: string; AHasPending: Boolean): Boolean;
    /// <inheritdoc/>
    function ContextOf(const AFileName, ARoutine: string): string;
    /// <inheritdoc/>
    function RoutineOf(const AHeader: string): string;
    /// <inheritdoc/>
    function ColumnOf(const ALine: string; ACharacter, ATabWidth: Integer): Integer;
    /// <inheritdoc/>
    function SameLine(const AEditor, AStored: string; ATabWidth: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.InlineValues,
  Atlas.IDE.Debugger.Debug.Internals.InlineValuesFlow;

{ TAtlasDebugInlineValuesLogic }

function TAtlasDebugInlineValuesLogic.NewValues: IAtlasInlineValues;
begin
  Result := TAtlasInlineValues.Create;
end;

function TAtlasDebugInlineValuesLogic.IsPlainIdentifier(const AName: string): Boolean;
begin
  Result := TAtlasInlineValues.IsPlainIdentifier(AName);
end;

function TAtlasDebugInlineValuesLogic.StepOf(AState: TAtlasDebugValueState): TAtlasInlineStep;
begin
  Result := TAtlasInlineValuesFlow.StepOf(AState);
end;

function TAtlasDebugInlineValuesLogic.DeferredExpired(AElapsedMs: UInt64; ATimeoutMs: Integer): Boolean;
begin
  Result := TAtlasInlineValuesFlow.DeferredExpired(AElapsedMs, ATimeoutMs);
end;

function TAtlasDebugInlineValuesLogic.SliceDone(const ADeferredName: string; AHasPending: Boolean): Boolean;
begin
  Result := TAtlasInlineValuesFlow.SliceDone(ADeferredName, AHasPending);
end;

function TAtlasDebugInlineValuesLogic.ContextOf(const AFileName, ARoutine: string): string;
begin
  Result := TAtlasInlineValuesFlow.ContextOf(AFileName, ARoutine);
end;

function TAtlasDebugInlineValuesLogic.RoutineOf(const AHeader: string): string;
begin
  Result := TAtlasDebugCallStack.RoutineOf(AHeader);
end;

function TAtlasDebugInlineValuesLogic.ColumnOf(const ALine: string; ACharacter, ATabWidth: Integer): Integer;
begin
  Result := TAtlasInlineValuesFlow.ColumnOf(ALine, ACharacter, ATabWidth);
end;

function TAtlasDebugInlineValuesLogic.SameLine(const AEditor, AStored: string; ATabWidth: Integer): Boolean;
begin
  Result := TAtlasInlineValuesFlow.SameLine(AEditor, AStored, ATabWidth);
end;

end.
