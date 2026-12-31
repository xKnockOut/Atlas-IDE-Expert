/// <summary>Logik der Fenster „Auswerten“ und „Variablen“ für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Evaluate;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Setzt IAtlasDebugEvaluateLogic um.</summary>
  TAtlasDebugEvaluateLogic = class(TInterfacedObject, IAtlasDebugEvaluateLogic)
  public
    /// <inheritdoc/>
    function ExpressionAt(const ALine: string; ACharacter: Integer): string;
    /// <inheritdoc/>
    function ExpressionStartAt(const ALine: string; ACharacter: Integer): Integer;
    /// <inheritdoc/>
    function IsStructured(const AValue: string): Boolean;
    /// <inheritdoc/>
    function IsSimple(const AValue: string): Boolean;
    /// <inheritdoc/>
    function FieldExpression(const AExpression, AField: string): string;
    /// <inheritdoc/>
    function Render(const AValue: string; AView: TAtlasEvalView; out AText: string): Boolean;
    /// <inheritdoc/>
    function FieldsOf(const AResponse: TJSONValue; AWithProperties: Boolean): TArray<string>;
    /// <inheritdoc/>
    function NewList: IAtlasEvalList;
    /// <inheritdoc/>
    function NewStore: IAtlasEvaluateStore;
    /// <inheritdoc/>
    function NewSlices(const AEvaluator: IAtlasDebugEvaluator; ASliceMs, ATimeoutMs: Cardinal): IAtlasEvalSlices;
    /// <inheritdoc/>
    function AcceptFields(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
      const AFields: TArray<string>): Boolean;
    /// <inheritdoc/>
    function IndexFieldKeys(const AList: IAtlasEvalList): TArray<string>;
    /// <inheritdoc/>
    procedure MarkPending(const ANode: IAtlasEvalNode);
    /// <inheritdoc/>
    procedure ReplacePinned(const AList: IAtlasEvalList; const APinned: TArray<string>; AStopped: Boolean);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Evaluate,
  Atlas.IDE.Debugger.Debug.Internals.EvalSlices,
  Atlas.IDE.Debugger.Debug.Internals.EvaluateStore,
  Atlas.IDE.Debugger.Debug.Internals.UserFile,
  Atlas.IDE.Debugger.Debug.Internals.EvaluateRows;

{ TAtlasDebugEvaluateLogic }

function TAtlasDebugEvaluateLogic.ExpressionAt(const ALine: string; ACharacter: Integer): string;
begin
  Result := TAtlasEvalText.ExpressionAt(ALine, ACharacter);
end;

function TAtlasDebugEvaluateLogic.ExpressionStartAt(const ALine: string; ACharacter: Integer): Integer;
begin
  Result := TAtlasEvalText.ExpressionStartAt(ALine, ACharacter);
end;

function TAtlasDebugEvaluateLogic.IsStructured(const AValue: string): Boolean;
begin
  Result := TAtlasEvalText.IsStructured(AValue);
end;

function TAtlasDebugEvaluateLogic.IsSimple(const AValue: string): Boolean;
begin
  Result := TAtlasEvalText.IsSimple(AValue);
end;

function TAtlasDebugEvaluateLogic.FieldExpression(const AExpression, AField: string): string;
begin
  Result := TAtlasEvalText.FieldExpression(AExpression, AField);
end;

function TAtlasDebugEvaluateLogic.Render(const AValue: string; AView: TAtlasEvalView; out AText: string): Boolean;
begin
  Result := TAtlasEvalText.Render(AValue, AView, AText);
end;

function TAtlasDebugEvaluateLogic.FieldsOf(const AResponse: TJSONValue; AWithProperties: Boolean): TArray<string>;
begin
  Result := TAtlasEvalText.FieldsOf(AResponse, AWithProperties);
end;

function TAtlasDebugEvaluateLogic.NewList: IAtlasEvalList;
begin
  Result := TAtlasEvalList.Create;
end;

function TAtlasDebugEvaluateLogic.NewStore: IAtlasEvaluateStore;
begin
  Result := TAtlasEvaluateStore.Create(TAtlasDebugUserFile.UserFolder);
end;

function TAtlasDebugEvaluateLogic.NewSlices(const AEvaluator: IAtlasDebugEvaluator;
  ASliceMs, ATimeoutMs: Cardinal): IAtlasEvalSlices;
begin
  Result := TAtlasEvalSlices.Create(AEvaluator, ASliceMs, ATimeoutMs);
end;

function TAtlasDebugEvaluateLogic.AcceptFields(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
  const AFields: TArray<string>): Boolean;
begin
  Result := TAtlasEvalRows.AcceptFields(AList, ANode, AFields);
end;

function TAtlasDebugEvaluateLogic.IndexFieldKeys(const AList: IAtlasEvalList): TArray<string>;
begin
  Result := TAtlasEvalRows.IndexFieldKeys(AList);
end;

procedure TAtlasDebugEvaluateLogic.MarkPending(const ANode: IAtlasEvalNode);
begin
  TAtlasEvalRows.MarkPending(ANode);
end;

procedure TAtlasDebugEvaluateLogic.ReplacePinned(const AList: IAtlasEvalList; const APinned: TArray<string>;
  AStopped: Boolean);
begin
  TAtlasEvalRows.ReplacePinned(AList, APinned, AStopped);
end;

end.
