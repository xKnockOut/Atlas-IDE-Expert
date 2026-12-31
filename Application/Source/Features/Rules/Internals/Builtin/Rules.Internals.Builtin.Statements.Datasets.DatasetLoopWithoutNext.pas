/// <summary>Regel dataset-loop-without-next: Schleife über eine Datenmenge ohne Next.</summary>
/// <remarks>
/// while not Q.Eof do ohne Q.Next auf jedem Weg durch den Rumpf, der die Schleife fortsetzt (#963); Delete, MoveBy,
/// Last, Close und FindNext zählen mit. Wird Q im Rumpf weitergegeben oder stammt Q sicher nicht von TDataSet ab
/// (Stream mit ReadLine), bleibt die Regel still.
/// Gehört zu Rules.Internals.Builtin.Statements; angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Statements.Datasets.DatasetLoopWithoutNext;

interface

uses
  Rules.Contract;

type
  TDatasetLoopWithoutNextRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Statements.Datasets.Shared,
  Atlas.Common.Severity.Contract;

const
  // Methoden, die den Datensatzzeiger weiterbewegen oder die Schleife über Eof beenden.
  cDatasetAdvancing: array[0..6] of string = ('Next', 'Delete', 'MoveBy', 'Last', 'Close', 'FindNext', 'Free');

{ TDatasetLoopWithoutNextRule }
function TDatasetLoopWithoutNextRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('dataset-loop-without-next', TRuleSeverity.Error,
    cTexts[TStatementsDatasetsText.NextTitle].Text);
end;

type
  /// <summary>Ein Lauf von TDatasetLoopWithoutNextRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TDatasetLoopWithoutNextScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FLines: TArray<string>;
    FLineBreak: string;
    FDataSet: string;
    FReceivers: TDataSetReceivers;
    function NodeText(ANode: TSyntaxNode): string;
    function StatementName(ANode: TSyntaxNode; out AReceiver: string): string;
    function IsAdvance(ANode: TSyntaxNode): Boolean;
    function HasContinue(ANode: TSyntaxNode): Boolean;
    function ChildRange(ANode: TSyntaxNode; AFrom, ATo: Integer): TArray<TSyntaxNode>;
    function CaseParts(ANode: TSyntaxNode): TArray<TSyntaxNode>;
    function AdvanceParts(ANode: TSyntaxNode): TArray<TSyntaxNode>;
    function CallAdvances(ANode: TSyntaxNode): Boolean;
    function PartAdvances(AValues: TDictionary<TSyntaxNode, Boolean>; APart: TSyntaxNode): Boolean;
    function BlockAdvances(const AParts: TArray<TSyntaxNode>; AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
    function AnyAdvances(const AParts: TArray<TSyntaxNode>; AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
    function AllAdvance(const AParts: TArray<TSyntaxNode>; AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
    function NodeAdvances(ANode: TSyntaxNode; const AParts: TArray<TSyntaxNode>;
      AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
    function Advances(ANode: TSyntaxNode): Boolean;
    function Escapes(ANode: TSyntaxNode): Boolean;
    function MentionsAdvance(ANode: TSyntaxNode): Boolean;
    function NextFix(ABody: TSyntaxNode): TArray<TRuleFix>;
    function IsNotEof(ACondition: TSyntaxNode): Boolean;
    procedure InspectLoop(ACondition, ABody: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TDatasetLoopWithoutNextScan }
constructor TDatasetLoopWithoutNextScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TDatasetLoopWithoutNextScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TDatasetLoopWithoutNextScan.StatementName(ANode: TSyntaxNode; out AReceiver: string): string;
var
  mArguments: Integer;
begin
  Result := StatementCall(FContext.Text, ANode, AReceiver, mArguments);
end;

function TDatasetLoopWithoutNextScan.IsAdvance(ANode: TSyntaxNode): Boolean;
var
  mReceiver, mName: string;
begin
  mName := StatementName(ANode, mReceiver);
  Result := SameText(mReceiver, FDataSet) and MatchText(mName, cDatasetAdvancing);
end;

// Continue in ANode, außer in inneren Schleifen?
function TDatasetLoopWithoutNextScan.HasContinue(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mReceiver: string;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
        TSyntaxKind.ForInStatement, TSyntaxKind.AnonymousMethod] then
      begin
        Continue;
      end;
      if SameText(StatementName(mNode, mReceiver), 'Continue') and (mReceiver = '') then
      begin
        Exit(True);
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

// Kinder AFrom..ATo von ANode, ohne except-Teile.
function TDatasetLoopWithoutNextScan.ChildRange(ANode: TSyntaxNode; AFrom, ATo: Integer): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := AFrom to ATo do
  begin
    if ANode[mIndex].Kind <> TSyntaxKind.ExceptBlock then
    begin
      Result := Result + [ANode[mIndex]];
    end;
  end;
end;

// Zweige einer case-Anweisung: Anweisung jedes Zweigs und else.
function TDatasetLoopWithoutNextScan.CaseParts(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if ANode[mIndex].Kind = TSyntaxKind.CaseItem then
    begin
      Result := Result + [ANode[mIndex][ANode[mIndex].ChildCount - 1]];
    end
    else if ANode[mIndex].Kind = TSyntaxKind.CaseElse then
    begin
      Result := Result + [ANode[mIndex]];
    end;
  end;
end;

// Teile von ANode, von deren Advances das Ergebnis für ANode abhängt (in Quelltextreihenfolge).
function TDatasetLoopWithoutNextScan.AdvanceParts(ANode: TSyntaxNode): TArray<TSyntaxNode>;
begin
  Result := nil;
  case ANode.Kind of
    TSyntaxKind.Block, TSyntaxKind.FinallyBlock, TSyntaxKind.CaseElse, TSyntaxKind.TryStatement:
      Result := ChildRange(ANode, 0, ANode.ChildCount - 1);
    TSyntaxKind.IfStatement:
      if ANode.ChildCount = 3 then
      begin
        Result := [ANode[1], ANode[2]];
      end;
    TSyntaxKind.CaseStatement:
      Result := CaseParts(ANode);
    TSyntaxKind.WithStatement:
      Result := [ANode[ANode.ChildCount - 1]];
    // repeat läuft mindestens einmal; while und for vielleicht nie.
    TSyntaxKind.RepeatStatement:
      Result := ChildRange(ANode, 0, ANode.ChildCount - 2);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

// Bewegt die Anweisung ANode weiter oder verlässt sie die Schleife?
function TDatasetLoopWithoutNextScan.CallAdvances(ANode: TSyntaxNode): Boolean;
var
  mReceiver, mName: string;
begin
  mName := StatementName(ANode, mReceiver);
  // Break, Exit und Halt verlassen die Schleife; Continue setzt sie ohne Weiterbewegen fort.
  Result := IsAdvance(ANode) or ((mReceiver = '') and MatchText(mName, ['Break', 'Exit', 'Halt', 'Abort']));
end;

/// <summary>Ergebnis des Teils APart; jeder Teil steht in AValues, bevor sein Knoten zusammengefasst wird.</summary>
function TDatasetLoopWithoutNextScan.PartAdvances(AValues: TDictionary<TSyntaxNode, Boolean>;
  APart: TSyntaxNode): Boolean;
begin
  if not AValues.TryGetValue(APart, Result) then
  begin
    Result := False;
  end;
end;

// Bewegt ein Teil eines Blocks weiter, bevor ein Continue die Schleife auf demselben Datensatz fortsetzt?
function TDatasetLoopWithoutNextScan.BlockAdvances(const AParts: TArray<TSyntaxNode>;
  AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := 0;
  while (mIndex <= High(AParts)) and not Result do
  begin
    Result := PartAdvances(AValues, AParts[mIndex]);
    if not Result and HasContinue(AParts[mIndex]) then
    begin
      Break;
    end;
    Inc(mIndex);
  end;
end;

function TDatasetLoopWithoutNextScan.AnyAdvances(const AParts: TArray<TSyntaxNode>;
  AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
var
  mPart: TSyntaxNode;
begin
  Result := False;
  for mPart in AParts do
  begin
    Result := Result or PartAdvances(AValues, mPart);
  end;
end;

function TDatasetLoopWithoutNextScan.AllAdvance(const AParts: TArray<TSyntaxNode>;
  AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
var
  mPart: TSyntaxNode;
begin
  Result := True;
  for mPart in AParts do
  begin
    Result := Result and PartAdvances(AValues, mPart);
  end;
end;

// Ergebnis für ANode aus den Ergebnissen seiner Teile AParts.
function TDatasetLoopWithoutNextScan.NodeAdvances(ANode: TSyntaxNode; const AParts: TArray<TSyntaxNode>;
  AValues: TDictionary<TSyntaxNode, Boolean>): Boolean;
begin
  Result := False;
  case ANode.Kind of
    TSyntaxKind.CallStatement:
      Result := CallAdvances(ANode);
    TSyntaxKind.RaiseStatement:
      Result := True;
    TSyntaxKind.Block, TSyntaxKind.FinallyBlock, TSyntaxKind.CaseElse:
      Result := BlockAdvances(AParts, AValues);
    TSyntaxKind.IfStatement:
      Result := (Length(AParts) = 2) and AllAdvance(AParts, AValues);
    TSyntaxKind.CaseStatement:
      Result := (ANode.FindChild(TSyntaxKind.CaseElse) <> nil) and AllAdvance(AParts, AValues);
    TSyntaxKind.TryStatement, TSyntaxKind.WithStatement, TSyntaxKind.RepeatStatement:
      Result := AnyAdvances(AParts, AValues);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

// Endet jeder Weg durch ANode, der die Schleife fortsetzt, mit einem Weiterbewegen?
function TDatasetLoopWithoutNextScan.Advances(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mParts: TArray<TSyntaxNode>;
  mEntry: TSyntaxPostOrderEntry;
  mPending: TStack<TSyntaxPostOrderEntry>;
  mValues: TDictionary<TSyntaxNode, Boolean>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Nachordnung, die Teile zuerst; lange else-if-Ketten ergeben
  // sehr tiefe Bäume.
  Result := False;
  if ANode = nil then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxPostOrderEntry>.Create;
  mValues := TDictionary<TSyntaxNode, Boolean>.Create;
  try
    mPending.Push(TSyntaxPostOrderEntry.Create(ANode, False));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      mParts := AdvanceParts(mEntry.Node);
      if mEntry.Done then
      begin
        mValues.AddOrSetValue(mEntry.Node, NodeAdvances(mEntry.Node, mParts, mValues));
        Continue;
      end;
      mPending.Push(TSyntaxPostOrderEntry.Create(mEntry.Node, True));
      for mIndex := High(mParts) downto 0 do
      begin
        mPending.Push(TSyntaxPostOrderEntry.Create(mParts[mIndex], False));
      end;
    end;
    Result := mValues[ANode];
  finally
    mValues.Free;
    mPending.Free;
  end;
end;

// Kommt die Datenmenge im Rumpf vor, außer als Empfänger (Argument, Zuweisung, with)?
// Dann bewegt vielleicht der Aufgerufene den Zeiger.
function TDatasetLoopWithoutNextScan.Escapes(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode, mParent: TSyntaxNode;
  mPending, mParents: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): zu jedem Knoten auf dem Stapel sein Elternknoten (nil an der
  // Wurzel).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  mParents := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    mParents.Push(nil);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mParent := mParents.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
        SameText(NodeText(mNode), FDataSet) and
        not ((mParent <> nil) and (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = mNode)) then
      begin
        Exit(True);
      end;
      if mNode.Kind = TSyntaxKind.WithStatement then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mParents.Push(mNode);
      end;
    end;
  finally
    mParents.Free;
    mPending.Free;
  end;
end;

function TDatasetLoopWithoutNextScan.MentionsAdvance(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if IsAdvance(mNode) then
      begin
        Exit(True);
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

// Korrektur: Q.Next; vor dem end des Rumpfs.
function TDatasetLoopWithoutNextScan.NextFix(ABody: TSyntaxNode): TArray<TRuleFix>;
var
  mEndLine: Integer;
begin
  Result := nil;
  if ABody.Kind <> TSyntaxKind.Block then
  begin
    Exit;
  end;
  mEndLine := ABody.EndPos.Line;
  if (mEndLine <= ABody.StartPos.Line) or (Trim(Copy(FLines[mEndLine], 1, ABody.EndPos.Character -
    Length('end'))) <> '') then
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(cTexts[TStatementsDatasetsText.InsertNext].Fmt([FDataSet]), [TTextEdit.Create(
    TTextRange.Create(mEndLine, 0, mEndLine, 0), TTextLines.IndentOf(FLines[mEndLine]) +
    TRoutineBody.IndentUnit(FContext.Formatting) + FDataSet + '.Next;' + FLineBreak)])];
end;

// not Q.Eof
function TDatasetLoopWithoutNextScan.IsNotEof(ACondition: TSyntaxNode): Boolean;
begin
  Result := (ACondition.Kind = TSyntaxKind.UnaryExpr) and SameText(ACondition.Name, 'not') and
    (ACondition.ChildCount = 1);
  Result := Result and (ACondition[0].Kind = TSyntaxKind.MemberAccess) and SameText(ACondition[0].Name, 'Eof') and
    (ACondition[0].ChildCount = 1);
end;

procedure TDatasetLoopWithoutNextScan.InspectLoop(ACondition, ABody: TSyntaxNode);
begin
  FDataSet := NodeText(ACondition[0][0]);
  // Eof eines Lesers, der kein TDataSet ist (Stream mit ReadLine), rückt anders vor.
  if Escapes(ABody) or Advances(ABody) or not FReceivers.MayBeDataSet(ACondition[0][0]) then
  begin
    Exit;
  end;
  if not MentionsAdvance(ABody) then
  begin
    FReport.Add(TTextRange.Create(ACondition.StartPos, ACondition.EndPos),
      cTexts[TStatementsDatasetsText.NextMissing].Fmt([FDataSet]), TRuleConfidence.High,
      NextFix(ABody));
  end
  else
  begin
    FReport.Add(TTextRange.Create(ACondition.StartPos, ACondition.EndPos),
      cTexts[TStatementsDatasetsText.NextNotAlways].Fmt([FDataSet]), TRuleConfidence.Medium);
  end;
end;

procedure TDatasetLoopWithoutNextScan.Visit(ARoot: TSyntaxNode);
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
      // while not Q.Eof do …
      if (mNode.Kind = TSyntaxKind.WhileStatement) and (mNode.ChildCount = 2) and IsNotEof(mNode[0]) then
      begin
        InspectLoop(mNode[0], mNode[1]);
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

procedure TDatasetLoopWithoutNextScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not ContainsText(FContext.Text, 'Eof') then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FContext.Text, FLineBreak);
  FReceivers := TDataSetReceivers.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FReceivers.Free;
  end;
end;

procedure TDatasetLoopWithoutNextRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDatasetLoopWithoutNextScan;
begin
  mScan := TDatasetLoopWithoutNextScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
