/// <summary>Regel integer-division-to-float: Ganzzahldivision, deren Ergebnis an eine Gleitkommazahl geht.</summary>
/// <remarks>
/// Regel integer-division-to-float aus Rules.Internals.Builtin.Expressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Expressions.IntegerDivisionToFloat;

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Internals.Builtin.Expressions.DuplicateConditions;

const
  cIntegerDivisionToFloatRuleId = 'integer-division-to-float';

type
  TIntegerDivisionToFloatRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gleitkommatyp mit Nachkommastellen (Double, Single, Extended, Real, Currency …), ohne
    /// TDateTime.</summary>
    class function IsFractional(const AType: string): Boolean; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Semantics.ConditionalExpression,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Expressions.Shared,
  Atlas.Common.Severity.Contract;

{ TIntegerDivisionToFloatRule }
function TIntegerDivisionToFloatRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cIntegerDivisionToFloatRuleId, TRuleSeverity.Warning,
    cTexts[TExpressionsText.DivTitle].Text);
end;

type
  /// <summary>Ein Lauf von TIntegerDivisionToFloatRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TIntegerDivisionToFloatScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FTypes: TDeclaredTypes;
    function ResultType(ANode: TSyntaxNode): string;
    function DivToken(ADivision: TSyntaxNode; out AToken: TPascalToken): Boolean;
    function IsExplicitInteger(AOperand: TSyntaxNode): Boolean;
    procedure CheckDiv(ANode: TSyntaxNode; const ATarget, AType: string);
    function PassesThrough(ANode: TSyntaxNode): Boolean;
    procedure Search(AExpression: TSyntaxNode; const ATarget, AType: string);
    procedure CheckAssignment(ANode: TSyntaxNode);
    procedure CheckInlineVar(ANode: TSyntaxNode);
    procedure Walk(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TIntegerDivisionToFloatScan }
constructor TIntegerDivisionToFloatScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

// Typ des Funktionsergebnisses der Routine um ANode; '' ohne Funktion.
function TIntegerDivisionToFloatScan.ResultType(ANode: TSyntaxNode): string;
var
  mHeader, mReference: TSyntaxNode;
begin
  Result := '';
  while (ANode <> nil) and not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) do
  begin
    ANode := ANode.Parent;
  end;
  if (ANode = nil) or (ANode.Kind <> TSyntaxKind.RoutineDecl) then
  begin
    Exit;
  end;
  mHeader := ANode.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  mReference := mHeader.FindChild(TSyntaxKind.TypeReference);
  if mReference <> nil then
  begin
    Result := Trim(Copy(FContext.Text, mReference.StartOffset + 1, mReference.EndOffset - mReference.StartOffset));
  end;
end;

// Steht ANode in einem with-Block? Dann kann der Name ein Feld des with-Objekts sein.
// Das Schlüsselwort div zwischen den Operanden von ADivision.
function TIntegerDivisionToFloatScan.DivToken(ADivision: TSyntaxNode; out AToken: TPascalToken): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := TSyntaxTree.FirstTokenOf(FTokens, ADivision[0].EndOffset) to High(FTokens) do
  begin
    if (FTokens[mIndex].Offset >= ADivision[0].EndOffset) and (FTokens[mIndex].Offset < ADivision[1].StartOffset) and
      FTokens[mIndex].IsKeyword('div') then
    begin
      AToken := FTokens[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

// Trunc(X), Round(X), Floor(X), Ceil(X): Wer Gleitkommazahlen ausdrücklich in Ganzzahlen wandelt und dann
// mit div teilt, will die ganzzahlige Division (Trunc(A) div Trunc(B) im Präprozessor).
function TIntegerDivisionToFloatScan.IsExplicitInteger(AOperand: TSyntaxNode): Boolean;
begin
  while (AOperand.Kind = TSyntaxKind.ParenExpr) and (AOperand.ChildCount = 1) do
  begin
    AOperand := AOperand[0];
  end;
  Result := (AOperand.Kind = TSyntaxKind.Call) and (AOperand.ChildCount > 0) and
    (AOperand[0].Kind = TSyntaxKind.Identifier) and MatchText(AOperand[0].Name, ['Trunc', 'Round', 'Floor', 'Ceil']);
end;

// Meldet die Division ANode, wenn keiner der Operanden ausdrücklich ganzzahlig gewandelt ist.
procedure TIntegerDivisionToFloatScan.CheckDiv(ANode: TSyntaxNode; const ATarget, AType: string);
var
  mToken: TPascalToken;
begin
  if IsExplicitInteger(ANode[0]) or IsExplicitInteger(ANode[1]) or not DivToken(ANode, mToken) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
    cTexts[TExpressionsText.DivLoses].Fmt([ATarget, AType]),
    TRuleConfidence.High, [TRuleFix.Create(cTexts[TExpressionsText.ReplaceDiv].Text,
    [TTextEdit.Create(TTextRange.Create(mToken.StartPos, mToken.EndPos), '/')])]);
end;

// Führt das Ergebnis von ANode ungekürzt weiter: Klammern, Vorzeichen und + - * /?
function TIntegerDivisionToFloatScan.PassesThrough(ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.ParenExpr:
      Result := True;
    TSyntaxKind.UnaryExpr:
      Result := (ANode.Name = '-') or (ANode.Name = '+');
    TSyntaxKind.BinaryExpr:
      Result := MatchStr(ANode.Name, ['+', '-', '*', '/']);
  else
    Result := False;
  end;
end;

// div in AExpression, deren Ergebnis ungekürzt in die Gleitkommazahl fließt: durch Klammern, Vorzeichen und
// + - * / hindurch, nicht in Aufrufe, Indizes, mod oder Vergleiche.
// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TIntegerDivisionToFloatScan.Search(AExpression: TSyntaxNode; const ATarget, AType: string);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AExpression);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.BinaryExpr) and SameText(mNode.Name, 'div') and (mNode.ChildCount = 2) then
      begin
        CheckDiv(mNode, ATarget, AType);
      end
      else if PassesThrough(mNode) then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TIntegerDivisionToFloatScan.CheckAssignment(ANode: TSyntaxNode);
var
  mTarget: TSyntaxNode;
  mName, mTypeName: string;
begin
  if (ANode.ChildCount <> 2) or (TSyntaxNodes.Nearest(ANode, [TSyntaxKind.WithStatement]) <> nil) then
  begin
    Exit;
  end;
  mTarget := ANode[0];
  // Self.X wie X.
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount = 1) and
    (mTarget[0].Kind = TSyntaxKind.Identifier) and SameText(mTarget[0].Name, 'Self') then
  begin
    mName := mTarget.Name;
  end
  else if mTarget.Kind = TSyntaxKind.Identifier then
  begin
    mName := mTarget.Name;
  end
  else
  begin
    Exit;
  end;
  if SameText(mName, 'Result') then
  begin
    mTypeName := FTypes.DeclaredType(mName, mTarget.StartPos);
    if mTypeName = '' then
    begin
      mTypeName := ResultType(ANode);
    end;
  end
  else
  begin
    mTypeName := FTypes.DeclaredType(mName, mTarget.StartPos);
  end;
  if TIntegerDivisionToFloatRule.IsFractional(mTypeName) then
  begin
    Search(ANode[1], mName, mTypeName);
  end;
end;

// var Schnitt: Double := Summe div Anzahl;
procedure TIntegerDivisionToFloatScan.CheckInlineVar(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mTypeName: string;
begin
  if (ANode.ChildCount <> 2) or (Pos(',', ANode.Name) > 0) or (ANode[0].Kind <> TSyntaxKind.TypeReference) then
  begin
    Exit;
  end;
  mTypeName := Trim(Copy(FContext.Text, ANode[0].StartOffset + 1, ANode[0].EndOffset - ANode[0].StartOffset));
  if TIntegerDivisionToFloatRule.IsFractional(mTypeName) then
  begin
    for mIndex := 1 to ANode.ChildCount - 1 do
    begin
      Search(ANode[mIndex], Trim(ANode.Name), mTypeName);
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TIntegerDivisionToFloatScan.Walk(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AssignStatement then
      begin
        CheckAssignment(mNode);
      end
      else if mNode.Kind = TSyntaxKind.InlineVar then
      begin
        CheckInlineVar(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TIntegerDivisionToFloatScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  try
    Walk(FContext.Tree.Root);
  finally
    FTypes.Free;
  end;
end;

procedure TIntegerDivisionToFloatRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TIntegerDivisionToFloatScan;
begin
  mScan := TIntegerDivisionToFloatScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TIntegerDivisionToFloatRule.IsFractional(const AType: string): Boolean;
begin
  // TDateTime, TDate und TTime nicht: A div B als ganze Tage ist dort meist gewollt; Comp ist ganzzahlig.
  Result := MatchText(Trim(AType), ['Single', 'Double', 'Extended', 'Real', 'Real48', 'Float32', 'Float64',
    'Currency', 'System.Single', 'System.Double', 'System.Extended', 'System.Currency']);
end;

end.
