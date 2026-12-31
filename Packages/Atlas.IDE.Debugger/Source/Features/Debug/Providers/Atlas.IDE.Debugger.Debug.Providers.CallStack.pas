/// <summary>Logik des Aufrufstapels für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.CallStack;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugCallStackLogic um.</summary>
  TAtlasDebugCallStackLogic = class(TInterfacedObject, IAtlasDebugCallStackLogic)
  public
    /// <inheritdoc/>
    function NewStackHistory: IAtlasDebugStackHistory;
    /// <inheritdoc/>
    function NewSourceCache: IAtlasDebugSourceCache;
    /// <inheritdoc/>
    function RoutineOf(const AHeader: string): string;
    /// <inheritdoc/>
    function FirstWithSource(const AFrames: TAtlasDebugFrames): Integer;
    /// <inheritdoc/>
    function ParseOwnFolders(const AText: string): TArray<string>;
    /// <inheritdoc/>
    procedure AddOwnFolder(var AOwnCode: TAtlasDebugOwnCode; const AFolder: string);
    /// <inheritdoc/>
    function NewOwnCode(const AFolders: TArray<string>): TAtlasDebugOwnCode;
    /// <inheritdoc/>
    function IsOwnFile(const AOwnCode: TAtlasDebugOwnCode; const APath: string): Boolean;
    /// <inheritdoc/>
    function LocationIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
    /// <inheritdoc/>
    function JumpIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
    /// <inheritdoc/>
    function ShouldReturn(AJustMyCode, AStepping: Boolean; const AFrames: TAtlasDebugFrames;
      AReturns: Integer): Boolean;
    /// <inheritdoc/>
    function OwnRows(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean;
      const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
    /// <inheritdoc/>
    function ParamArguments(const AUri: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ReadParamAnswer(const AText: string; out ARoutine: string;
      out ADeclared: TAtlasCallStackDeclaredList): Boolean;
    /// <inheritdoc/>
    function CombineParams(var AParams: TAtlasCallStackParamList; const ADeclared: TAtlasCallStackDeclaredList;
      AMethod: Boolean): Boolean;
    /// <inheritdoc/>
    function ParamExpression(const AParam: TAtlasCallStackParam; ATop: Boolean): string;
    /// <inheritdoc/>
    function ParamValueText(const AValue: string; AStringType: Boolean): string;
    /// <inheritdoc/>
    function ParamObjectText(const AClassName, ANameValue, AAddress: string): string;
    /// <inheritdoc/>
    function IsStringType(const ATypeName: string): Boolean;
    /// <inheritdoc/>
    function IsStructure(const AValue: string): Boolean;
    /// <inheritdoc/>
    function EntryText(const AEntry: TAtlasDebugStackEntry): string;
    /// <inheritdoc/>
    function EntryLocation(const AEntry: TAtlasDebugStackEntry): string;
    /// <inheritdoc/>
    function EntryParamsChanged(const AEntry: TAtlasDebugStackEntry): Boolean;
    /// <inheritdoc/>
    function StackFromFrames(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView;
    /// <inheritdoc/>
    function StackKey(const AStack: TAtlasDebugStackView): string;
    /// <inheritdoc/>
    function StackRows(const AStack: TAtlasDebugStackView; const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
    /// <inheritdoc/>
    function StackHits(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow;
      const AQuery: string): Integer;
    /// <inheritdoc/>
    function StackArea(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string;
    /// <inheritdoc/>
    function StackHint(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string;
    /// <inheritdoc/>
    function StackCopyText(const AStack: TAtlasDebugStackView; AMarkdown, AOwnOnly: Boolean): string;
    /// <inheritdoc/>
    function StackUnnamed(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows): TArray<Integer>;
    /// <inheritdoc/>
    procedure CompareStacks(var AStack: TAtlasDebugStackView; const APrevious: TAtlasDebugStackView);
    /// <inheritdoc/>
    procedure InsertOrigin(var AStack: TAtlasDebugStackView; AAfter: Integer; const ACaption: string;
      const AFrames: TAtlasDebugFrames);
    /// <inheritdoc/>
    function RetryRead(var ARetries: Integer; AMax: Integer): Boolean;
    /// <inheritdoc/>
    function AcceptsParam(ARequest, ACurrent: Integer; AWaiting: Boolean; AFrame: Integer;
      const AStack: TAtlasDebugStackView): Boolean;
    /// <inheritdoc/>
    function NextParam(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows;
      out AFrame, AParam: Integer): Boolean;
    /// <inheritdoc/>
    function AsksName(const ARaw: string; AFrame: Integer): Boolean;
    /// <inheritdoc/>
    function NameOf(AOk: Boolean; const AName: string): string;
    /// <inheritdoc/>
    function CanOpenFrame(const AStack: TAtlasDebugStackView; AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function StackFrames(const AStack: TAtlasDebugStackView): TAtlasDebugFrames;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.CallStackParams,
  Atlas.IDE.Debugger.Debug.Internals.CallStackView,
  Atlas.IDE.Debugger.Debug.Internals.CallStackFlow,
  Atlas.IDE.Debugger.Debug.Internals.OwnCode,
  Atlas.IDE.Debugger.Debug.Internals.SourceCache;

{ TAtlasDebugCallStackLogic }

function TAtlasDebugCallStackLogic.NewStackHistory: IAtlasDebugStackHistory;
begin
  Result := TAtlasDebugStackHistory.Create;
end;

function TAtlasDebugCallStackLogic.NewSourceCache: IAtlasDebugSourceCache;
begin
  Result := TAtlasDebugSourceCache.Create;
end;

function TAtlasDebugCallStackLogic.RoutineOf(const AHeader: string): string;
begin
  Result := TAtlasDebugCallStack.RoutineOf(AHeader);
end;

function TAtlasDebugCallStackLogic.FirstWithSource(const AFrames: TAtlasDebugFrames): Integer;
begin
  Result := TAtlasDebugCallStack.FirstWithSource(AFrames);
end;

function TAtlasDebugCallStackLogic.ParseOwnFolders(const AText: string): TArray<string>;
begin
  Result := TAtlasDebugOwnCode.ParseFolders(AText);
end;

procedure TAtlasDebugCallStackLogic.AddOwnFolder(var AOwnCode: TAtlasDebugOwnCode; const AFolder: string);
begin
  AOwnCode.AddFolder(AFolder);
end;

function TAtlasDebugCallStackLogic.NewOwnCode(const AFolders: TArray<string>): TAtlasDebugOwnCode;
begin
  Result := TAtlasDebugOwnCode.Create(AFolders);
end;

function TAtlasDebugCallStackLogic.IsOwnFile(const AOwnCode: TAtlasDebugOwnCode; const APath: string): Boolean;
begin
  Result := AOwnCode.IsOwnFile(APath);
end;

function TAtlasDebugCallStackLogic.LocationIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
begin
  Result := TAtlasDebugOwnCode.LocationIndex(AFrames, AJustMyCode);
end;

function TAtlasDebugCallStackLogic.JumpIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
begin
  Result := TAtlasDebugOwnCode.JumpIndex(AFrames, AJustMyCode);
end;

function TAtlasDebugCallStackLogic.ShouldReturn(AJustMyCode, AStepping: Boolean; const AFrames: TAtlasDebugFrames;
  AReturns: Integer): Boolean;
begin
  Result := TAtlasDebugOwnCode.ShouldReturn(AJustMyCode, AStepping, AFrames, AReturns);
end;

function TAtlasDebugCallStackLogic.OwnRows(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean;
  const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
begin
  Result := TAtlasDebugOwnCode.Rows(AFrames, AJustMyCode, AExpanded);
end;

function TAtlasDebugCallStackLogic.ParamArguments(const AUri: string; ALine: Integer): string;
begin
  Result := TAtlasCallStackParams.Arguments(AUri, ALine);
end;

function TAtlasDebugCallStackLogic.ReadParamAnswer(const AText: string; out ARoutine: string;
  out ADeclared: TAtlasCallStackDeclaredList): Boolean;
begin
  Result := TAtlasCallStackParams.ReadAnswer(AText, ARoutine, ADeclared);
end;

function TAtlasDebugCallStackLogic.CombineParams(var AParams: TAtlasCallStackParamList;
  const ADeclared: TAtlasCallStackDeclaredList; AMethod: Boolean): Boolean;
begin
  Result := TAtlasCallStackParams.Combine(AParams, ADeclared, AMethod);
end;

function TAtlasDebugCallStackLogic.ParamExpression(const AParam: TAtlasCallStackParam; ATop: Boolean): string;
begin
  Result := TAtlasCallStackParams.ExpressionFor(AParam, ATop);
end;

function TAtlasDebugCallStackLogic.ParamValueText(const AValue: string; AStringType: Boolean): string;
begin
  Result := TAtlasCallStackParams.ValueText(AValue, AStringType);
end;

function TAtlasDebugCallStackLogic.ParamObjectText(const AClassName, ANameValue, AAddress: string): string;
begin
  Result := TAtlasCallStackParams.ObjectText(AClassName, ANameValue, AAddress);
end;

function TAtlasDebugCallStackLogic.IsStringType(const ATypeName: string): Boolean;
begin
  Result := TAtlasCallStackParams.IsStringType(ATypeName);
end;

function TAtlasDebugCallStackLogic.IsStructure(const AValue: string): Boolean;
begin
  Result := TAtlasCallStackParams.IsStructure(AValue);
end;

function TAtlasDebugCallStackLogic.EntryText(const AEntry: TAtlasDebugStackEntry): string;
begin
  Result := AEntry.Text;
end;

function TAtlasDebugCallStackLogic.EntryLocation(const AEntry: TAtlasDebugStackEntry): string;
begin
  Result := AEntry.Location;
end;

function TAtlasDebugCallStackLogic.EntryParamsChanged(const AEntry: TAtlasDebugStackEntry): Boolean;
begin
  Result := AEntry.ParamsChanged;
end;

function TAtlasDebugCallStackLogic.StackFromFrames(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView;
begin
  Result := TAtlasDebugStackView.FromFrames(AFrames);
end;

function TAtlasDebugCallStackLogic.StackKey(const AStack: TAtlasDebugStackView): string;
begin
  Result := AStack.Key;
end;

function TAtlasDebugCallStackLogic.StackRows(const AStack: TAtlasDebugStackView;
  const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
begin
  Result := AStack.Rows(AExpanded);
end;

function TAtlasDebugCallStackLogic.StackHits(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow;
  const AQuery: string): Integer;
begin
  Result := AStack.Hits(ARow, AQuery);
end;

function TAtlasDebugCallStackLogic.StackArea(const AStack: TAtlasDebugStackView;
  const ARow: TAtlasDebugStackRow): string;
begin
  Result := AStack.Area(ARow);
end;

function TAtlasDebugCallStackLogic.StackHint(const AStack: TAtlasDebugStackView;
  const ARow: TAtlasDebugStackRow): string;
begin
  Result := AStack.Hint(ARow);
end;

function TAtlasDebugCallStackLogic.StackCopyText(const AStack: TAtlasDebugStackView;
  AMarkdown, AOwnOnly: Boolean): string;
begin
  Result := AStack.CopyText(AMarkdown, AOwnOnly);
end;

function TAtlasDebugCallStackLogic.StackUnnamed(const AStack: TAtlasDebugStackView;
  const ARows: TAtlasDebugStackRows): TArray<Integer>;
begin
  Result := AStack.Unnamed(ARows);
end;

procedure TAtlasDebugCallStackLogic.CompareStacks(var AStack: TAtlasDebugStackView;
  const APrevious: TAtlasDebugStackView);
begin
  AStack.CompareWith(APrevious);
end;

procedure TAtlasDebugCallStackLogic.InsertOrigin(var AStack: TAtlasDebugStackView; AAfter: Integer;
  const ACaption: string; const AFrames: TAtlasDebugFrames);
begin
  AStack.InsertOrigin(AAfter, ACaption, AFrames);
end;

function TAtlasDebugCallStackLogic.RetryRead(var ARetries: Integer; AMax: Integer): Boolean;
begin
  Result := TAtlasCallStackFlow.Retry(ARetries, AMax);
end;

function TAtlasDebugCallStackLogic.AcceptsParam(ARequest, ACurrent: Integer; AWaiting: Boolean; AFrame: Integer;
  const AStack: TAtlasDebugStackView): Boolean;
begin
  Result := TAtlasCallStackFlow.Accepts(ARequest, ACurrent, AWaiting, AFrame, AStack);
end;

function TAtlasDebugCallStackLogic.NextParam(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows;
  out AFrame, AParam: Integer): Boolean;
begin
  Result := TAtlasCallStackFlow.NextParam(AStack, ARows, AFrame, AParam);
end;

function TAtlasDebugCallStackLogic.AsksName(const ARaw: string; AFrame: Integer): Boolean;
begin
  Result := TAtlasCallStackFlow.AsksName(ARaw, AFrame);
end;

function TAtlasDebugCallStackLogic.NameOf(AOk: Boolean; const AName: string): string;
begin
  Result := TAtlasCallStackFlow.NameOf(AOk, AName);
end;

function TAtlasDebugCallStackLogic.CanOpenFrame(const AStack: TAtlasDebugStackView; AIndex: Integer): Boolean;
begin
  Result := TAtlasCallStackFlow.CanOpen(AStack, AIndex);
end;

function TAtlasDebugCallStackLogic.StackFrames(const AStack: TAtlasDebugStackView): TAtlasDebugFrames;
begin
  Result := AStack.Frames;
end;

end.
