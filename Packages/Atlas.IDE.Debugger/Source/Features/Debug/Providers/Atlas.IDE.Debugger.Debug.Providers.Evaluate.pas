/// <summary>Logik der Fenster „Auswerten“ und „Variablen“ für das Hosting: setzt die Logik aus der Root und nimmt sie
/// beim Abmelden zurück.</summary>
/// <remarks>
/// Logik der Fenster „Auswerten“ und „Variablen“ für das Hosting (#3093): füllt TAtlasDebugEvaluateLogic mit
/// TAtlasEvalText, TAtlasEvalList, TAtlasEvalSlices und TAtlasEvalRows (Root) und legt sie in TAtlasDebugEvaluateSlot
/// ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Evaluate;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

/// <summary>Logik der Fenster „Auswerten“ und „Variablen“ aus Root.</summary>
function EvaluateLogic: TAtlasDebugEvaluateLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseEvaluateLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseEvaluateLogic;

implementation

uses
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Evaluate,
  Atlas.IDE.Debugger.Debug.Internals.EvalSlices,
  Atlas.IDE.Debugger.Debug.Internals.EvaluateRows;

/// <summary>Zerlegen und Darstellen von Ergebnis-Strings.</summary>
procedure FillText(var ALogic: TAtlasDebugEvaluateLogic);
begin
  ALogic.ExpressionAt :=
    function(const ALine: string; ACharacter: Integer): string
    begin
      Result := TAtlasEvalText.ExpressionAt(ALine, ACharacter);
    end;
  ALogic.ExpressionStartAt :=
    function(const ALine: string; ACharacter: Integer): Integer
    begin
      Result := TAtlasEvalText.ExpressionStartAt(ALine, ACharacter);
    end;
  ALogic.IsStructured :=
    function(const AValue: string): Boolean
    begin
      Result := TAtlasEvalText.IsStructured(AValue);
    end;
  ALogic.IsSimple :=
    function(const AValue: string): Boolean
    begin
      Result := TAtlasEvalText.IsSimple(AValue);
    end;
  ALogic.FieldExpression :=
    function(const AExpression, AField: string): string
    begin
      Result := TAtlasEvalText.FieldExpression(AExpression, AField);
    end;
  ALogic.Render :=
    function(const AValue: string; AView: TAtlasEvalView; out AText: string): Boolean
    begin
      Result := TAtlasEvalText.Render(AValue, AView, AText);
    end;
  ALogic.FieldsOf :=
    function(const AResponse: TJSONValue; AWithProperties: Boolean): TArray<string>
    begin
      Result := TAtlasEvalText.FieldsOf(AResponse, AWithProperties);
    end;
end;

/// <summary>Listen, Zeitscheiben und Entscheidungen über die Zeilen.</summary>
procedure FillRows(var ALogic: TAtlasDebugEvaluateLogic);
begin
  ALogic.NewList :=
    function: IAtlasEvalList
    begin
      Result := TAtlasEvalList.Create;
    end;
  ALogic.NewSlices :=
    function(const AEvaluator: IAtlasDebugEvaluator; ASliceMs, ATimeoutMs: Cardinal): IAtlasEvalSlices
    begin
      Result := TAtlasEvalSlices.Create(AEvaluator, ASliceMs, ATimeoutMs);
    end;
  ALogic.AcceptFields :=
    function(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode; const AFields: TArray<string>): Boolean
    begin
      Result := TAtlasEvalRows.AcceptFields(AList, ANode, AFields);
    end;
  ALogic.IndexFieldKeys :=
    function(const AList: IAtlasEvalList): TArray<string>
    begin
      Result := TAtlasEvalRows.IndexFieldKeys(AList);
    end;
  ALogic.MarkPending :=
    procedure(const ANode: IAtlasEvalNode)
    begin
      TAtlasEvalRows.MarkPending(ANode);
    end;
  ALogic.ReplacePinned :=
    procedure(const AList: IAtlasEvalList; const APinned: TArray<string>; AStopped: Boolean)
    begin
      TAtlasEvalRows.ReplacePinned(AList, APinned, AStopped);
    end;
end;

function EvaluateLogic: TAtlasDebugEvaluateLogic;
begin
  Result := Default(TAtlasDebugEvaluateLogic);
  FillText(Result);
  FillRows(Result);
end;

procedure UseEvaluateLogic;
begin
  TAtlasDebugEvaluateSlot.Use(EvaluateLogic);
end;

procedure ReleaseEvaluateLogic;
begin
  TAtlasDebugEvaluateSlot.Release;
end;

end.
