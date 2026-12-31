/// <summary>Regel comparison-always-constant: Vergleich immer wahr oder immer falsch.</summary>
/// <remarks>
/// Regel comparison-always-constant aus Rules.Internals.Builtin.TypedExpressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.ComparisonAlwaysConstant;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Constants;

const
  cComparisonAlwaysConstantRuleId = 'comparison-always-constant';

type
  TComparisonAlwaysConstantRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ergebnis von "X AOperator AValue" für X im Bereich ALow..AHigh: 1 immer wahr, 0 immer falsch,
    /// -1 abhängig von X. AOperator ist = &lt;&gt; &lt; &lt;= &gt; &gt;=.</summary>
    class function Outcome(const AOperator: string; AValue, ALow, AHigh: Int64): Integer; overload; static;
    /// <summary>Wie oben; AHighKnown False: Die Obergrenze liegt über High(Int64) (UInt64, #1324), kein Wert
    /// erreicht sie.</summary>
    class function Outcome(const AOperator: string; AValue, ALow, AHigh: Int64; AHighKnown: Boolean): Integer;
      overload; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.TypedScope,
  Rules.Internals.Builtin.Comparisons,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypedExpressions.Shared,
  Atlas.Common.Semantics.ConstantValues,
  Rules.Internals.Builtin.Constants.ConstantExpressionError,
  Atlas.Common.Severity.Contract;

{ TComparisonAlwaysConstantRule }
function TComparisonAlwaysConstantRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cComparisonAlwaysConstantRuleId, TRuleSeverity.Warning,
    cTexts[TTypedExpressionsText.AlwaysTitle].Text);
end;

class function TComparisonAlwaysConstantRule.Outcome(const AOperator: string; AValue, ALow, AHigh: Int64): Integer;
begin
  Result := Outcome(AOperator, AValue, ALow, AHigh, True);
end;

class function TComparisonAlwaysConstantRule.Outcome(const AOperator: string; AValue, ALow, AHigh: Int64;
  AHighKnown: Boolean): Integer;
var
  mAbove, mAtHigh, mBelow, mAtLow, mTrue, mFalse: Boolean;
begin
  // Ohne bekannte Obergrenze liegt kein Int64-Wert auf oder über ihr.
  mAbove := AHighKnown and (AValue > AHigh);
  mAtHigh := AHighKnown and (AValue >= AHigh);
  mBelow := AValue < ALow;
  mAtLow := AValue <= ALow;
  mTrue := False;
  mFalse := False;
  case IndexStr(AOperator, ['=', '<>', '<', '<=', '>', '>=']) of
    0:
      mFalse := mBelow or mAbove;
    1:
      mTrue := mBelow or mAbove;
    2:
      begin
        mTrue := mAbove;
        mFalse := mAtLow;
      end;
    3:
      begin
        mTrue := mAtHigh;
        mFalse := mBelow;
      end;
    4:
      begin
        mTrue := mBelow;
        mFalse := mAtHigh;
      end;
    5:
      begin
        mTrue := mAtLow;
        mFalse := mAbove;
      end;
  else
    // Andere Operatoren: kein Urteil.
  end;
  Result := -1;
  if mTrue then
  begin
    Result := 1;
  end
  else if mFalse then
  begin
    Result := 0;
  end;
end;

type
  /// <summary>Ein Lauf von TComparisonAlwaysConstantRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TComparisonAlwaysConstantScan = class(TTypedScopeRun)
  private
    function IntegerOperand(ANode: TSyntaxNode; out ATypeName: string; out ALow, AHigh: Int64): Boolean;
    function LoopNote(ANode: TSyntaxNode; AAlways: Boolean): string;
    function IsLengthCall(ANode: TSyntaxNode): Boolean;
    function ConstantSide(ANode: TSyntaxNode; out AOperand: TSyntaxNode; out AValue: Int64;
      out AOperation: string): Boolean;
    procedure ReportLength(ANode, AOperand: TSyntaxNode; AVerdict: Integer);
    procedure ReportRange(ANode, AOperand: TSyntaxNode; const ATypeName: string; AVerdict: Integer);
    procedure CheckComparison(ANode: TSyntaxNode);
    procedure CheckCase(ANode: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    procedure Run;
  end;

{ TComparisonAlwaysConstantScan }
/// <summary>Wertebereich von ANode, wenn sein Typ sicher ein eingebauter Ganzzahltyp ist.</summary>
function TComparisonAlwaysConstantScan.IntegerOperand(ANode: TSyntaxNode; out ATypeName: string; out ALow,
  AHigh: Int64): Boolean;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
begin
  Result := FScope.SureType(ANode, mSymbol, mTypeInfo) and (mTypeInfo.Builtin or SameText(mTypeInfo.UnitName,
    'System')) and TConstantValues.IntegerRange(mTypeInfo.Name, ALow, AHigh);
  if Result then
  begin
    ATypeName := mTypeInfo.Name;
  end;
end;

/// <summary>", die Schleife endet nie" bzw. "läuft nie", wenn ANode die ganze Bedingung einer Schleife ist.
/// </summary>
function TComparisonAlwaysConstantScan.LoopNote(ANode: TSyntaxNode; AAlways: Boolean): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  mNode := ANode;
  while (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.ParenExpr) do
  begin
    mNode := mNode.Parent;
  end;
  if mNode.Parent = nil then
  begin
    Exit;
  end;
  if (mNode.Parent.Kind = TSyntaxKind.WhileStatement) and (mNode.Parent[0] = mNode) then
  begin
    if AAlways then
    begin
      Result := cTexts[TTypedExpressionsText.NeverEnds].Text;
    end
    else
    begin
      Result := cTexts[TTypedExpressionsText.NeverRuns].Text;
    end;
  end
  else if (mNode.Parent.Kind = TSyntaxKind.RepeatStatement) and
    (mNode.Parent[mNode.Parent.ChildCount - 1] = mNode) and
    not AAlways then
  begin
    Result := cTexts[TTypedExpressionsText.NeverEnds].Text;
  end;
end;

/// <summary>Ist ANode ein Aufruf von Length aus System (nie negativ)?</summary>
function TComparisonAlwaysConstantScan.IsLengthCall(ANode: TSyntaxNode): Boolean;
var
  mCallee: TResolvedSymbol;
begin
  Result := (ANode <> nil) and (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
    (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Length');
  if not Result then
  begin
    Exit;
  end;
  // Eine eigene Funktion Length kann negativ werden.
  mCallee := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode[0].StartPos);
  Result := not mCallee.Found or SameText(mCallee.UnitName, 'System');
end;

/// <summary>Operand und Wert eines Vergleichs mit einer Konstanten; AOperation gilt danach mit dem Operanden
/// links.</summary>
function TComparisonAlwaysConstantScan.ConstantSide(ANode: TSyntaxNode; out AOperand: TSyntaxNode; out AValue: Int64;
  out AOperation: string): Boolean;
begin
  Result := True;
  AOperation := ANode.Name;
  if FScope.Values.EvaluateNode(TSyntaxNodes.Unparen(ANode[1]), AValue) then
  begin
    AOperand := TSyntaxNodes.Unparen(ANode[0]);
  end
  else if FScope.Values.EvaluateNode(TSyntaxNodes.Unparen(ANode[0]), AValue) then
  begin
    AOperand := TSyntaxNodes.Unparen(ANode[1]);
    AOperation := MirroredComparison(AOperation);
  end
  else
  begin
    Result := False;
  end;
end;

procedure TComparisonAlwaysConstantScan.ReportLength(ANode, AOperand: TSyntaxNode; AVerdict: Integer);
var
  mNote: string;
begin
  mNote := LoopNote(ANode, AVerdict = 1);
  if AVerdict = 1 then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
      cTexts[TTypedExpressionsText.NeverNegativeTrue].Fmt([FScope.Text(AOperand), FScope.Text(ANode),
      mNote]), TRuleConfidence.High);
  end
  else
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
      cTexts[TTypedExpressionsText.NeverNegativeFalse].Fmt([FScope.Text(AOperand), FScope.Text(ANode),
      mNote]), TRuleConfidence.High);
  end;
end;

procedure TComparisonAlwaysConstantScan.ReportRange(ANode, AOperand: TSyntaxNode; const ATypeName: string;
  AVerdict: Integer);
var
  mNote: string;
begin
  mNote := LoopNote(ANode, AVerdict = 1);
  if AVerdict = 1 then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TTypedExpressionsText.AlwaysTrue].Fmt(
      [FScope.Text(AOperand), ATypeName, FScope.Text(ANode), mNote]), TRuleConfidence.High);
  end
  else
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TTypedExpressionsText.AlwaysFalse].Fmt(
      [FScope.Text(AOperand), ATypeName, FScope.Text(ANode), mNote]), TRuleConfidence.High);
  end;
end;

procedure TComparisonAlwaysConstantScan.CheckComparison(ANode: TSyntaxNode);
var
  mOperand: TSyntaxNode;
  mValue, mLow, mHigh: Int64;
  mOperation, mTypeName: string;
  mVerdict: Integer;
begin
  if (ANode.ChildCount <> 2) or not ConstantSide(ANode, mOperand, mValue, mOperation) then
  begin
    Exit;
  end;
  if IsLengthCall(mOperand) then
  begin
    mVerdict := TComparisonAlwaysConstantRule.Outcome(mOperation, mValue, 0, High(Int64));
    if mVerdict >= 0 then
    begin
      ReportLength(ANode, mOperand, mVerdict);
    end;
    Exit;
  end;
  if not IntegerOperand(mOperand, mTypeName, mLow, mHigh) then
  begin
    Exit;
  end;
  // UInt64, NativeUInt und LongWord (64 Bit je Plattform) reichen über High(Int64) hinaus (#1324).
  mVerdict := TComparisonAlwaysConstantRule.Outcome(mOperation, mValue, mLow, mHigh,
    not MatchText(mTypeName, ['UInt64', 'NativeUInt', 'LongWord']));
  if mVerdict >= 0 then
  begin
    ReportRange(ANode, mOperand, mTypeName, mVerdict);
  end;
end;

procedure TComparisonAlwaysConstantScan.CheckCase(ANode: TSyntaxNode);
var
  mItem, mLabeled: TSyntaxNode;
  mItemIndex, mLabelIndex: Integer;
  mLowValue, mHighValue, mFirst, mLast: Int64;
  mTypeName: string;
  mOutside: Boolean;
begin
  if (ANode.ChildCount = 0) or not IntegerOperand(TSyntaxNodes.Unparen(ANode[0]), mTypeName, mLowValue, mHighValue) then
  begin
    Exit;
  end;
  for mItemIndex := 1 to ANode.ChildCount - 1 do
  begin
    mItem := ANode[mItemIndex];
    if mItem.Kind <> TSyntaxKind.CaseItem then
    begin
      Continue;
    end;
    // Das letzte Kind ist die Anweisung, davor stehen die Marken.
    for mLabelIndex := 0 to mItem.ChildCount - 2 do
    begin
      mLabeled := mItem[mLabelIndex];
      if (mLabeled.Kind = TSyntaxKind.RangeExpr) and (mLabeled.ChildCount = 2) then
      begin
        mOutside := FScope.Values.EvaluateNode(mLabeled[0], mFirst) and
          FScope.Values.EvaluateNode(mLabeled[1], mLast) and
          (mFirst <= mLast) and ((mLast < mLowValue) or (mFirst > mHighValue));
      end
      else
      begin
        // Einzelne Marken, die auch als Zahl mit anderem Vorzeichen nicht passen, sind für dcc ein Fehler; sie
        // meldet constant-expression-error (wie E1012, #1372).
        mOutside := FScope.Values.EvaluateNode(mLabeled, mFirst) and
          ((mFirst < mLowValue) or (mFirst > mHighValue)) and
          not TConstantExpressionErrorRule.OutsideIsError(mFirst, mTypeName);
      end;
      if mOutside then
      begin
        FReport.Add(TTextRange.Create(mLabeled.StartPos, mLabeled.EndPos),
          cTexts[TTypedExpressionsText.OutOfRange].Fmt(
          [FScope.Text(mLabeled), mTypeName]), TRuleConfidence.High);
      end;
    end;
  end;
end;

procedure TComparisonAlwaysConstantScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.BinaryExpr) and MatchStr(mNode.Name, ['=', '<>', '<', '<=', '>', '>=']) then
      begin
        CheckComparison(mNode);
      end
      else if mNode.Kind = TSyntaxKind.CaseStatement then
      begin
        CheckCase(mNode);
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

procedure TComparisonAlwaysConstantScan.Run;
begin
  Visit(FContext.Tree.Root);
end;

procedure TComparisonAlwaysConstantRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TComparisonAlwaysConstantScan;
begin
  // Ohne Baum gibt es nichts zu prüfen; der Lauf legt im Konstruktor den Typbereich an.
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TComparisonAlwaysConstantScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
