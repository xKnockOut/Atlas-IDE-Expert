/// <summary>Regeln dataset-edit-without-post und transaction-without-rollback: Edit ohne Post, Transaktion ohne
/// Rollback.</summary>
/// <remarks>
///   dataset-edit-without-post
///                     Q.Edit, Q.Append bzw. Q.Insert ohne folgendes Post, Cancel oder CheckBrowseMode in der Routine
///                     (#964); still, wenn eine andere Routine der Unit Q postet oder Q weitergegeben wird, und wenn
///                     Q sicher nicht von TDataSet abstammt (#1326: Insert und Edit eines ActiveRecord, eines Records
///                     oder einer Liste); ein Typparameter hat den Typ seiner Klassen-Einschränkung
///                     (TMVCRepository&lt;T: TMVCActiveRecord>).
///   transaction-without-rollback
///                     StartTransaction (BeginTransaction, BeginTrans) ohne Rollback im except des unmittelbar
///                     folgenden try (#965); still auch, wenn eine andere Routine der Unit den Rollback ruft. Paare
///                     aus der Option pairs (start, commit, rollback) ersetzen die eingebauten.
/// Gehören zu Rules.Internals.Builtin.Statements; angemeldet werden sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Statements.Datasets.DatasetWrites;

interface

uses
  Rules.Contract;

type
  TDatasetEditWithoutPostRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;
  /// <summary>Methoden einer Transaktion für transaction-without-rollback (#965).</summary>
  TTransactionPair = record
    Start: string;
    Commit: string;
    Rollback: string;
  end;
  TTransactionWithoutRollbackRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Paare aus "pairs" in AOptions, ohne Option die eingebauten (FireDAC, IBX, dbExpress, ADO).</summary>
    class function Pairs(const AOptions: string): TArray<TTransactionPair>; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Fixes.Shared,
  Rules.Internals.Builtin.Statements.Datasets.Shared,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract;

const
  cDatasetEditMethods: array[0..2] of string = ('Edit', 'Append', 'Insert');
  // Methoden, die den Bearbeitungsmodus beenden.
  cDatasetPostMethods: array[0..2] of string = ('Post', 'Cancel', 'CheckBrowseMode');

{ TDatasetEditWithoutPostRule }
function TDatasetEditWithoutPostRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('dataset-edit-without-post', TRuleSeverity.Warning,
    cTexts[TStatementsDatasetsText.PostTitle].Text);
end;

type
  /// <summary>Ein Lauf von TDatasetEditWithoutPostRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TDatasetEditWithoutPostScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FLines: TArray<string>;
    FLineBreak: string;
    FRoutines: TArray<TSyntaxNode>;
    FReceivers: TDataSetReceivers;
    function MayBeDataSet(AStatement, ARoutine: TSyntaxNode): Boolean;
    function NodeText(ANode: TSyntaxNode): string;
    function Ends(ANode: TSyntaxNode; const ADataSet: string; AFrom: Integer): Boolean;
    function IsReceiver(ANode, AParent: TSyntaxNode): Boolean;
    function Escapes(ANode: TSyntaxNode; const ADataSet: string; AFrom: Integer): Boolean;
    function UsesDataSet(ANode: TSyntaxNode; const ADataSet: string): Boolean;
    function PostFix(AStatement: TSyntaxNode; const ADataSet: string): TArray<TRuleFix>;
    function EndedElsewhere(ARoutine: TSyntaxNode; const ADataSet: string): Boolean;
    function IsOpenEdit(ANode, ARoutine: TSyntaxNode; out AName, AReceiver: string): Boolean;
    procedure CheckCall(ANode, ARoutine: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TDatasetEditWithoutPostScan }
constructor TDatasetEditWithoutPostScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Kann der Empfänger des Aufrufs AStatement eine Datenmenge sein (TDataSetReceivers.MayBeDataSet)?
/// </summary>
function TDatasetEditWithoutPostScan.MayBeDataSet(AStatement, ARoutine: TSyntaxNode): Boolean;
var
  mTarget: TSyntaxNode;
begin
  Result := True;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    mTarget := mTarget[0];
  end;
  if (mTarget.Kind <> TSyntaxKind.MemberAccess) or (mTarget.ChildCount = 0) then
  begin
    Exit;
  end;
  Result := FReceivers.MayBeDataSetIn(mTarget[0], ARoutine);
end;

function TDatasetEditWithoutPostScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

// Beendet ANode (oder ein Nachfahr ab AFrom) den Bearbeitungsmodus von ADataSet?
function TDatasetEditWithoutPostScan.Ends(ANode: TSyntaxNode; const ADataSet: string; AFrom: Integer): Boolean;
var
  mIndex, mArguments: Integer;
  mReceiver, mName: string;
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
      if mNode.StartOffset >= AFrom then
      begin
        mName := StatementCall(FContext.Text, mNode, mReceiver, mArguments);
        if SameText(mReceiver, ADataSet) and MatchText(mName, cDatasetPostMethods) then
        begin
          Exit(True);
        end;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].EndOffset > AFrom then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Steht ANode als Empfänger links in seinem Elternknoten (Q.X, Q['X'])?
function TDatasetEditWithoutPostScan.IsReceiver(ANode, AParent: TSyntaxNode): Boolean;
begin
  Result := (AParent <> nil) and (AParent.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess]) and
    (AParent[0] = ANode);
end;

// Kommt ADataSet ab AFrom als Wert vor (Argument, Zuweisung), nicht nur als Empfänger (Q.X, Q['X'])?
function TDatasetEditWithoutPostScan.Escapes(ANode: TSyntaxNode; const ADataSet: string; AFrom: Integer): Boolean;
var
  mIndex: Integer;
  mNode, mParent: TSyntaxNode;
  mPending, mParents: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): zu jedem Knoten auf dem Stapel sein Elternknoten (nil an der
  // Wurzel). Eine Nennung der Datenmenge als Empfänger beendet nur ihren Zweig, wie in der Rekursion.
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
      if (mNode.StartOffset >= AFrom) and (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
        SameText(NodeText(mNode), ADataSet) then
      begin
        Result := not IsReceiver(mNode, mParent);
        if Result then
        begin
          Exit;
        end;
        Continue;
      end;
      if (mNode.StartOffset >= AFrom) and (mNode.Kind = TSyntaxKind.WithStatement) then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].EndOffset > AFrom then
        begin
          mPending.Push(mNode[mIndex]);
          mParents.Push(mNode);
        end;
      end;
    end;
  finally
    mParents.Free;
    mPending.Free;
  end;
end;

function TDatasetEditWithoutPostScan.UsesDataSet(ANode: TSyntaxNode; const ADataSet: string): Boolean;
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
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
        SameText(NodeText(mNode), ADataSet) then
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

// Korrektur: die folgenden Anweisungen, die die Datenmenge benutzen, in try … Post … except Cancel; raise; end.
function TDatasetEditWithoutPostScan.PostFix(AStatement: TSyntaxNode; const ADataSet: string): TArray<TRuleFix>;
var
  mList: TSyntaxNode;
  mIndex, mPosition, mLast, mLine: Integer;
  mIndent, mStep, mText: string;
begin
  Result := nil;
  mList := AStatement.Parent;
  if (mList = nil) or not StatementOnOwnLines(FLines, AStatement) then
  begin
    Exit;
  end;
  mPosition := -1;
  for mIndex := 0 to mList.ChildCount - 1 do
  begin
    if mList[mIndex] = AStatement then
    begin
      mPosition := mIndex;
    end;
  end;
  mLast := mPosition;
  while (mLast + 1 < mList.ChildCount) and (mList[mLast + 1].Kind in [TSyntaxKind.AssignStatement,
    TSyntaxKind.CallStatement]) and UsesDataSet(mList[mLast + 1], ADataSet) and
    StatementOnOwnLines(FLines, mList[mLast + 1]) do
  begin
    Inc(mLast);
  end;
  if (mPosition < 0) or (mLast = mPosition) then
  begin
    Exit;
  end;
  mIndent := TTextLines.IndentOf(FLines[AStatement.StartPos.Line]);
  mStep := TRoutineBody.IndentUnit(FContext.Formatting);
  mText := mIndent + 'try' + FLineBreak;
  for mLine := mList[mPosition + 1].StartPos.Line to mList[mLast].EndPos.Line do
  begin
    mText := mText + mStep + FLines[mLine] + FLineBreak;
  end;
  mText := mText + mIndent + mStep + ADataSet + '.Post;' + FLineBreak + mIndent + 'except' + FLineBreak + mIndent + mStep +
    ADataSet + '.Cancel;' + FLineBreak + mIndent + mStep + 'raise;' + FLineBreak + mIndent + 'end;' + FLineBreak;
  Result := [TRuleFix.Create(cTexts[TStatementsDatasetsText.AddPost].Fmt([ADataSet]), [TTextEdit.Create(
    TTextRange.Create(mList[mPosition + 1].StartPos.Line, 0, mList[mLast].EndPos.Line + 1, 0), mText)])];
end;

// Beendet eine andere Routine der Unit den Bearbeitungsmodus (Bearbeiten-/Speichern-Knopf)?
function TDatasetEditWithoutPostScan.EndedElsewhere(ARoutine: TSyntaxNode; const ADataSet: string): Boolean;
var
  mOther: TSyntaxNode;
begin
  for mOther in FRoutines do
  begin
    if (mOther <> ARoutine) and Ends(mOther, ADataSet, 0) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Q.Edit, Q.Append bzw. Q.Insert ohne Argumente, das in ARoutine offen bleibt?
function TDatasetEditWithoutPostScan.IsOpenEdit(ANode, ARoutine: TSyntaxNode; out AName, AReceiver: string): Boolean;
var
  mArguments: Integer;
begin
  AName := StatementCall(FContext.Text, ANode, AReceiver, mArguments);
  Result := (AReceiver <> '') and (mArguments = 0) and MatchText(AName, cDatasetEditMethods);
  Result := Result and not Ends(ARoutine, AReceiver, ANode.EndOffset) and
    not Escapes(ARoutine, AReceiver, ANode.EndOffset);
  Result := Result and not EndedElsewhere(ARoutine, AReceiver) and MayBeDataSet(ANode, ARoutine);
end;

procedure TDatasetEditWithoutPostScan.CheckCall(ANode, ARoutine: TSyntaxNode);
var
  mName, mReceiver: string;
begin
  if IsOpenEdit(ANode, ARoutine, mName, mReceiver) then
  begin
    FReport.Add(TTextRange.Create(ANode[0].EndPos.Line, ANode[0].EndPos.Character - Length(mName),
      ANode[0].EndPos.Line, ANode[0].EndPos.Character), cTexts[TStatementsDatasetsText.PostMissing].Fmt([mName]),
        TRuleConfidence.Medium, PostFix(ANode, mReceiver));
  end;
end;

procedure TDatasetEditWithoutPostScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode, mRoutine: TSyntaxNode;
  mPending, mPendingRoutines: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): zu jedem Knoten auf dem Stapel die umgebende Routine.
  mPending := TStack<TSyntaxNode>.Create;
  mPendingRoutines := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    mPendingRoutines.Push(nil);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mRoutine := mPendingRoutines.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        mRoutine := mNode;
      end;
      if (mRoutine <> nil) and (mNode.Kind = TSyntaxKind.CallStatement) then
      begin
        CheckCall(mNode, mRoutine);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mPendingRoutines.Push(mRoutine);
      end;
    end;
  finally
    mPendingRoutines.Free;
    mPending.Free;
  end;
end;

procedure TDatasetEditWithoutPostScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FContext.Text, FLineBreak);
  FRoutines := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.RoutineDecl then
      begin
        FRoutines := FRoutines + [ANode];
      end;
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
    end);
  FReceivers := TDataSetReceivers.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FReceivers.Free;
  end;
end;

procedure TDatasetEditWithoutPostRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDatasetEditWithoutPostScan;
begin
  mScan := TDatasetEditWithoutPostScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

const
  // FireDAC, IBX und dbExpress (StartTransaction), dbExpress ab XE (BeginTransaction), ADO (BeginTrans).
  cBuiltinTransactionPairs: array[0..2, 0..2] of string = (('StartTransaction', 'Commit', 'Rollback'),
    ('BeginTransaction', 'CommitFreeAndNil', 'RollbackFreeAndNil'), ('BeginTrans', 'CommitTrans', 'RollbackTrans'));

{ TTransactionWithoutRollbackRule }
function TTransactionWithoutRollbackRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('transaction-without-rollback', TRuleSeverity.Warning,
    cTexts[TStatementsDatasetsText.RollbackTitle].Text);
end;

/// <summary>Paar aus einem Eintrag von "pairs"; False ohne start oder rollback.</summary>
function PairFromJson(AItem: TJSONValue; out APair: TTransactionPair): Boolean;
var
  mObject: TJSONObject;
begin
  APair := Default(TTransactionPair);
  if not (AItem is TJSONObject) then
  begin
    Exit(False);
  end;
  mObject := TJSONObject(AItem);
  Result := mObject.TryGetValue<string>('start', APair.Start) and mObject.TryGetValue<string>('commit', APair.Commit);
  Result := Result and mObject.TryGetValue<string>('rollback', APair.Rollback);
  Result := Result and (Trim(APair.Start) <> '') and (Trim(APair.Rollback) <> '');
  APair.Start := Trim(APair.Start);
  APair.Commit := Trim(APair.Commit);
  APair.Rollback := Trim(APair.Rollback);
end;

/// <summary>Eigene Paare aus der Option "pairs"; False ohne Liste.</summary>
function PairsFromOptions(const AOptions: string; out APairs: TArray<TTransactionPair>): Boolean;
var
  mValue, mList, mItem: TJSONValue;
  mPair: TTransactionPair;
begin
  Result := False;
  APairs := nil;
  if Trim(AOptions) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AOptions);
  try
    mList := nil;
    if mValue is TJSONObject then
    begin
      mList := TJSONObject(mValue).GetValue('pairs');
    end;
    Result := mList is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mList) do
    begin
      if PairFromJson(mItem, mPair) then
      begin
        APairs := APairs + [mPair];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

type
  /// <summary>Ein Lauf von TTransactionWithoutRollbackRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TTransactionWithoutRollbackScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FLines: TArray<string>;
    FLineBreak: string;
    FRoutines: TArray<TSyntaxNode>;
    FKnown: TArray<TTransactionPair>;
    function NodeText(ANode: TSyntaxNode): string;
    function CallIn(ANode: TSyntaxNode; out AReceiver: string; out ACall, AMember: TSyntaxNode): string;
    function Calls(ANode: TSyntaxNode; const AReceiver, AMethod: string; AInExcept: Boolean): Boolean;
    function RollbackFix(AList: TSyntaxNode; APosition: Integer; const AReceiver: string;
      const APair: TTransactionPair): TArray<TRuleFix>;
    function PositionInList(AStatement: TSyntaxNode): Integer;
    function RolledBackElsewhere(ARoutine: TSyntaxNode; const AReceiver, ARollback: string): Boolean;
    function RolledBackAfter(AList: TSyntaxNode; APosition: Integer; const AReceiver, ARollback: string): Boolean;
    procedure CheckStart(AStatement, ARoutine, AMember: TSyntaxNode; const AReceiver: string;
      const APair: TTransactionPair);
    procedure CheckStatement(AStatement, ARoutine: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TTransactionWithoutRollbackScan }
constructor TTransactionWithoutRollbackScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TTransactionWithoutRollbackScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

// Aufruf X.M bzw. X.M(…) in ANode selbst (Anweisung oder rechte Seite einer Zuweisung).
function TTransactionWithoutRollbackScan.CallIn(ANode: TSyntaxNode; out AReceiver: string; out ACall,
  AMember: TSyntaxNode): string;
var
  mTarget: TSyntaxNode;
begin
  Result := '';
  AReceiver := '';
  ACall := nil;
  AMember := nil;
  if (ANode.Kind = TSyntaxKind.CallStatement) and (ANode.ChildCount > 0) then
  begin
    mTarget := ANode[0];
  end
  else if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) then
  begin
    mTarget := ANode[1];
  end
  else if (ANode.Kind = TSyntaxKind.InlineVar) and (ANode.ChildCount > 0) then
  begin
    mTarget := ANode[ANode.ChildCount - 1];
  end
  else
  begin
    Exit;
  end;
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    ACall := mTarget;
    mTarget := mTarget[0];
  end;
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount > 0) then
  begin
    AReceiver := NodeText(mTarget[0]);
    AMember := mTarget;
    Result := mTarget.Name;
  end;
end;

// Ruft ANode (auch verschachtelt) AReceiver.AMethod auf? Nur in except-Teilen, wenn AInExcept.
function TTransactionWithoutRollbackScan.Calls(ANode: TSyntaxNode; const AReceiver, AMethod: string;
  AInExcept: Boolean): Boolean;
var
  mIndex: Integer;
  mReceiver: string;
  mNode, mCall, mMember: TSyntaxNode;
  mInside: Boolean;
  mPending: TStack<TSyntaxNode>;
  mPendingInside: TStack<Boolean>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): zu jedem Knoten auf dem Stapel, ob er in einem except-Teil
  // liegt.
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  mPendingInside := TStack<Boolean>.Create;
  try
    mPending.Push(ANode);
    mPendingInside.Push(False);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mInside := mPendingInside.Pop;
      if mNode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
      begin
        Continue;
      end;
      if mNode.Kind = TSyntaxKind.ExceptBlock then
      begin
        mInside := True;
      end;
      if (mInside or not AInExcept) and SameText(CallIn(mNode, mReceiver, mCall, mMember), AMethod) and
        SameText(mReceiver, AReceiver) then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mPendingInside.Push(mInside);
      end;
    end;
  finally
    mPendingInside.Free;
    mPending.Free;
  end;
end;

// Korrektur: Anweisungen bis zum Commit in try … except Rollback; raise; end.
function TTransactionWithoutRollbackScan.RollbackFix(AList: TSyntaxNode; APosition: Integer; const AReceiver: string;
  const APair: TTransactionPair): TArray<TRuleFix>;
var
  mIndex, mLast, mLine: Integer;
  mReceiver, mIndent, mStep, mText, mArguments: string;
  mCall, mMember: TSyntaxNode;
begin
  Result := nil;
  mLast := -1;
  mArguments := '';
  for mIndex := APosition + 1 to AList.ChildCount - 1 do
  begin
    if SameText(CallIn(AList[mIndex], mReceiver, mCall, mMember), APair.Commit) and
      SameText(mReceiver, AReceiver) then
    begin
      mLast := mIndex;
      // Commit(TD) bzw. CommitFreeAndNil(T): dieselben Argumente für Rollback.
      if (mCall <> nil) and (mCall.ChildCount > 1) then
      begin
        mArguments := Copy(NodeText(mCall), Length(NodeText(mCall[0])) + 1, MaxInt);
      end;
      Break;
    end;
  end;
  if (mLast < 0) or not StatementOnOwnLines(FLines, AList[APosition]) then
  begin
    Exit;
  end;
  for mIndex := APosition + 1 to mLast do
  begin
    if not StatementOnOwnLines(FLines, AList[mIndex]) then
    begin
      Exit;
    end;
  end;
  mIndent := TTextLines.IndentOf(FLines[AList[APosition].StartPos.Line]);
  mStep := TRoutineBody.IndentUnit(FContext.Formatting);
  mText := mIndent + 'try' + FLineBreak;
  for mLine := AList[APosition + 1].StartPos.Line to AList[mLast].EndPos.Line do
  begin
    mText := mText + mStep + FLines[mLine] + FLineBreak;
  end;
  mText := mText + mIndent + 'except' + FLineBreak + mIndent + mStep + AReceiver + '.' + APair.Rollback + mArguments +
    ';' + FLineBreak + mIndent + mStep + 'raise;' + FLineBreak + mIndent + 'end;' + FLineBreak;
  Result := [TRuleFix.Create(cTexts[TStatementsDatasetsText.CreateTry].Fmt([AReceiver, APair.Rollback]),
    [TTextEdit.Create(TTextRange.Create(AList[APosition + 1].StartPos.Line, 0, AList[mLast].EndPos.Line + 1, 0),
    mText)])];
end;

// Stelle von AStatement in der Anweisungsliste darüber; -1 ohne.
function TTransactionWithoutRollbackScan.PositionInList(AStatement: TSyntaxNode): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if AStatement.Parent = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AStatement.Parent.ChildCount - 1 do
  begin
    if AStatement.Parent[mIndex] = AStatement then
    begin
      Result := mIndex;
    end;
  end;
end;

// Rollback in einer anderen Routine der Unit (Transaktion über mehrere Ereignisse).
function TTransactionWithoutRollbackScan.RolledBackElsewhere(ARoutine: TSyntaxNode; const AReceiver,
  ARollback: string): Boolean;
var
  mOther: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  for mOther in FRoutines do
  begin
    if mOther = ARoutine then
    begin
      Continue;
    end;
    for mIndex := 0 to mOther.ChildCount - 1 do
    begin
      Result := Result or Calls(mOther[mIndex], AReceiver, ARollback, False);
    end;
  end;
end;

// Rollback im except des unmittelbar folgenden try (auch in einem try … finally darum).
function TTransactionWithoutRollbackScan.RolledBackAfter(AList: TSyntaxNode; APosition: Integer; const AReceiver,
  ARollback: string): Boolean;
begin
  Result := (APosition >= 0) and (APosition + 1 < AList.ChildCount);
  Result := Result and (AList[APosition + 1].Kind = TSyntaxKind.TryStatement) and
    Calls(AList[APosition + 1], AReceiver, ARollback, True);
end;

procedure TTransactionWithoutRollbackScan.CheckStart(AStatement, ARoutine, AMember: TSyntaxNode;
  const AReceiver: string;
  const APair: TTransactionPair);
var
  mList: TSyntaxNode;
  mPosition: Integer;
begin
  mList := AStatement.Parent;
  mPosition := PositionInList(AStatement);
  if RolledBackAfter(mList, mPosition, AReceiver, APair.Rollback) or
    RolledBackElsewhere(ARoutine, AReceiver, APair.Rollback) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(AMember.EndPos.Line, AMember.EndPos.Character - Length(AMember.Name),
    AMember.EndPos.Line, AMember.EndPos.Character), cTexts[TStatementsDatasetsText.Rollback].Text,
      TRuleConfidence.High, RollbackFix(mList, mPosition, AReceiver, APair));
end;

procedure TTransactionWithoutRollbackScan.CheckStatement(AStatement, ARoutine: TSyntaxNode);
var
  mPair: TTransactionPair;
  mReceiver, mName: string;
  mCall, mMember: TSyntaxNode;
begin
  mName := CallIn(AStatement, mReceiver, mCall, mMember);
  if mReceiver = '' then
  begin
    Exit;
  end;
  for mPair in FKnown do
  begin
    if SameText(mName, mPair.Start) then
    begin
      CheckStart(AStatement, ARoutine, mMember, mReceiver, mPair);
      Exit;
    end;
  end;
end;

procedure TTransactionWithoutRollbackScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode, mRoutine: TSyntaxNode;
  mPending, mPendingRoutines: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): zu jedem Knoten auf dem Stapel die umgebende Routine.
  mPending := TStack<TSyntaxNode>.Create;
  mPendingRoutines := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    mPendingRoutines.Push(nil);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mRoutine := mPendingRoutines.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        mRoutine := mNode;
      end;
      if (mRoutine <> nil) and (mNode.Kind in [TSyntaxKind.CallStatement, TSyntaxKind.AssignStatement,
        TSyntaxKind.InlineVar]) then
      begin
        CheckStatement(mNode, mRoutine);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mPendingRoutines.Push(mRoutine);
      end;
    end;
  finally
    mPendingRoutines.Free;
    mPending.Free;
  end;
end;

procedure TTransactionWithoutRollbackScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FKnown := TTransactionWithoutRollbackRule.Pairs(FContext.Options);
  FLines := TTextLines.SplitLines(FContext.Text, FLineBreak);
  FRoutines := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.RoutineDecl then
      begin
        FRoutines := FRoutines + [ANode];
      end;
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
    end);
  Visit(FContext.Tree.Root);
end;

procedure TTransactionWithoutRollbackRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TTransactionWithoutRollbackScan;
begin
  mScan := TTransactionWithoutRollbackScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TTransactionWithoutRollbackRule.Pairs(const AOptions: string): TArray<TTransactionPair>;
var
  mIndex: Integer;
  mPair: TTransactionPair;
begin
  // Eine eigene Liste ersetzt die eingebauten Paare.
  if PairsFromOptions(AOptions, Result) then
  begin
    Exit;
  end;
  for mIndex := Low(cBuiltinTransactionPairs) to High(cBuiltinTransactionPairs) do
  begin
    mPair.Start := cBuiltinTransactionPairs[mIndex, 0];
    mPair.Commit := cBuiltinTransactionPairs[mIndex, 1];
    mPair.Rollback := cBuiltinTransactionPairs[mIndex, 2];
    Result := Result + [mPair];
  end;
end;

end.
