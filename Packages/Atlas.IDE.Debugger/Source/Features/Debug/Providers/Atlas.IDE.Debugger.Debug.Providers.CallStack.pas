/// <summary>Logik des Aufrufstapels für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Aufrufstapels für das Hosting (#3093): füllt TAtlasDebugCallStackLogic mit
/// TAtlasDebugCallStack (Root) und legt sie in TAtlasDebugLogic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.CallStack;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

/// <summary>Logik des Aufrufstapels aus Root.</summary>
function CallStackLogic: TAtlasDebugCallStackLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseCallStackLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseCallStackLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.CallStackParams,
  Atlas.IDE.Debugger.Debug.Internals.CallStackView,
  Atlas.IDE.Debugger.Debug.Internals.CallStackFlow,
  Atlas.IDE.Debugger.Debug.Internals.OwnCode;

procedure FillCallStackLogicPart1(var ALogic: TAtlasDebugCallStackLogic);
begin
  ALogic.NewStackHistory :=
    function: IAtlasDebugStackHistory
    begin
      Result := TAtlasDebugStackHistory.Create;
    end;
  ALogic.RoutineOf :=
    function(const AHeader: string): string
    begin
      Result := TAtlasDebugCallStack.RoutineOf(AHeader);
    end;
  ALogic.FirstWithSource :=
    function(const AFrames: TAtlasDebugFrames): Integer
    begin
      Result := TAtlasDebugCallStack.FirstWithSource(AFrames);
    end;
  ALogic.ParseOwnFolders :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugOwnCode.ParseFolders(AText);
    end;
  ALogic.NewOwnCode :=
    function(const AFolders: TArray<string>): TAtlasDebugOwnCode
    begin
      Result := TAtlasDebugOwnCode.Create(AFolders);
    end;
  ALogic.AddOwnFolder :=
    procedure(var AOwnCode: TAtlasDebugOwnCode; const AFolder: string)
    begin
      AOwnCode.AddFolder(AFolder);
    end;
  ALogic.IsOwnFile :=
    function(const AOwnCode: TAtlasDebugOwnCode; const APath: string): Boolean
    begin
      Result := AOwnCode.IsOwnFile(APath);
    end;
  ALogic.LocationIndex :=
    function(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer
    begin
      Result := TAtlasDebugOwnCode.LocationIndex(AFrames, AJustMyCode);
    end;
  ALogic.JumpIndex :=
    function(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer
    begin
      Result := TAtlasDebugOwnCode.JumpIndex(AFrames, AJustMyCode);
    end;
end;

procedure FillCallStackLogicPart2(var ALogic: TAtlasDebugCallStackLogic);
begin
  ALogic.ShouldReturn :=
    function(AJustMyCode, AStepping: Boolean; const AFrames: TAtlasDebugFrames; AReturns: Integer): Boolean
    begin
      Result := TAtlasDebugOwnCode.ShouldReturn(AJustMyCode, AStepping, AFrames, AReturns);
    end;
  ALogic.OwnRows :=
    function(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean;
      const AExpanded: TArray<Integer>): TAtlasDebugStackRows
    begin
      Result := TAtlasDebugOwnCode.Rows(AFrames, AJustMyCode, AExpanded);
    end;
  ALogic.ParamArguments :=
    function(const AUri: string; ALine: Integer): string
    begin
      Result := TAtlasCallStackParams.Arguments(AUri, ALine);
    end;
  ALogic.ReadParamAnswer :=
    function(const AText: string; out ARoutine: string; out ADeclared: TAtlasCallStackDeclaredList): Boolean
    begin
      Result := TAtlasCallStackParams.ReadAnswer(AText, ARoutine, ADeclared);
    end;
  ALogic.CombineParams :=
    function(var AParams: TAtlasCallStackParamList; const ADeclared: TAtlasCallStackDeclaredList;
      AMethod: Boolean): Boolean
    begin
      Result := TAtlasCallStackParams.Combine(AParams, ADeclared, AMethod);
    end;
  ALogic.ParamExpression :=
    function(const AParam: TAtlasCallStackParam; ATop: Boolean): string
    begin
      Result := TAtlasCallStackParams.ExpressionFor(AParam, ATop);
    end;
  ALogic.ParamValueText :=
    function(const AValue: string; AStringType: Boolean): string
    begin
      Result := TAtlasCallStackParams.ValueText(AValue, AStringType);
    end;
  ALogic.ParamObjectText :=
    function(const AClassName, ANameValue, AAddress: string): string
    begin
      Result := TAtlasCallStackParams.ObjectText(AClassName, ANameValue, AAddress);
    end;
end;

procedure FillCallStackLogicPart3(var ALogic: TAtlasDebugCallStackLogic);
begin
  ALogic.IsStringType :=
    function(const ATypeName: string): Boolean
    begin
      Result := TAtlasCallStackParams.IsStringType(ATypeName);
    end;
  ALogic.IsStructure :=
    function(const AValue: string): Boolean
    begin
      Result := TAtlasCallStackParams.IsStructure(AValue);
    end;
  ALogic.EntryText :=
    function(const AEntry: TAtlasDebugStackEntry): string
    begin
      Result := AEntry.Text;
    end;
  ALogic.EntryLocation :=
    function(const AEntry: TAtlasDebugStackEntry): string
    begin
      Result := AEntry.Location;
    end;
  ALogic.EntryParamsChanged :=
    function(const AEntry: TAtlasDebugStackEntry): Boolean
    begin
      Result := AEntry.ParamsChanged;
    end;
  ALogic.StackFromFrames :=
    function(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView
    begin
      Result := TAtlasDebugStackView.FromFrames(AFrames);
    end;
  ALogic.StackKey :=
    function(const AStack: TAtlasDebugStackView): string
    begin
      Result := AStack.Key;
    end;
  ALogic.StackRows :=
    function(const AStack: TAtlasDebugStackView; const AExpanded: TArray<Integer>): TAtlasDebugStackRows
    begin
      Result := AStack.Rows(AExpanded);
    end;
  ALogic.StackHits :=
    function(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow; const AQuery: string): Integer
    begin
      Result := AStack.Hits(ARow, AQuery);
    end;
end;

procedure FillCallStackLogicPart4(var ALogic: TAtlasDebugCallStackLogic);
begin
  ALogic.StackArea :=
    function(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string
    begin
      Result := AStack.Area(ARow);
    end;
  ALogic.StackHint :=
    function(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string
    begin
      Result := AStack.Hint(ARow);
    end;
  ALogic.StackCopyText :=
    function(const AStack: TAtlasDebugStackView; AMarkdown, AOwnOnly: Boolean): string
    begin
      Result := AStack.CopyText(AMarkdown, AOwnOnly);
    end;
  ALogic.StackUnnamed :=
    function(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows): TArray<Integer>
    begin
      Result := AStack.Unnamed(ARows);
    end;
  ALogic.CompareStacks :=
    procedure(var AStack: TAtlasDebugStackView; const APrevious: TAtlasDebugStackView)
    begin
      AStack.CompareWith(APrevious);
    end;
  ALogic.InsertOrigin :=
    procedure(var AStack: TAtlasDebugStackView; AAfter: Integer; const ACaption: string;
      const AFrames: TAtlasDebugFrames)
    begin
      AStack.InsertOrigin(AAfter, ACaption, AFrames);
    end;
  ALogic.RetryRead :=
    function(var ARetries: Integer; AMax: Integer): Boolean
    begin
      Result := TAtlasCallStackFlow.Retry(ARetries, AMax);
    end;
  ALogic.AcceptsParam :=
    function(ARequest, ACurrent: Integer; AWaiting: Boolean; AFrame: Integer;
      const AStack: TAtlasDebugStackView): Boolean
    begin
      Result := TAtlasCallStackFlow.Accepts(ARequest, ACurrent, AWaiting, AFrame, AStack);
    end;
end;

procedure FillCallStackLogicPart5(var ALogic: TAtlasDebugCallStackLogic);
begin
  ALogic.NextParam :=
    function(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows; out AFrame,
      AParam: Integer): Boolean
    begin
      Result := TAtlasCallStackFlow.NextParam(AStack, ARows, AFrame, AParam);
    end;
  ALogic.AsksName :=
    function(const ARaw: string; AFrame: Integer): Boolean
    begin
      Result := TAtlasCallStackFlow.AsksName(ARaw, AFrame);
    end;
  ALogic.NameOf :=
    function(AOk: Boolean; const AName: string): string
    begin
      Result := TAtlasCallStackFlow.NameOf(AOk, AName);
    end;
  ALogic.CanOpenFrame :=
    function(const AStack: TAtlasDebugStackView; AIndex: Integer): Boolean
    begin
      Result := TAtlasCallStackFlow.CanOpen(AStack, AIndex);
    end;
  ALogic.StackFrames :=
    function(const AStack: TAtlasDebugStackView): TAtlasDebugFrames
    begin
      Result := AStack.Frames;
    end;
end;

function CallStackLogic: TAtlasDebugCallStackLogic;
begin
  Result := Default(TAtlasDebugCallStackLogic);
  FillCallStackLogicPart1(Result);
  FillCallStackLogicPart2(Result);
  FillCallStackLogicPart3(Result);
  FillCallStackLogicPart4(Result);
  FillCallStackLogicPart5(Result);
end;

procedure UseCallStackLogic;
begin
  TAtlasDebugCallStackSlot.Use(CallStackLogic);
end;

procedure ReleaseCallStackLogic;
begin
  TAtlasDebugCallStackSlot.Release;
end;

end.
