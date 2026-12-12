unit Rules.Builtin.RtlTypePatterns.Collections.StringListUnsorted;

// Regel string-list-unsorted aus Rules.Builtin.RtlTypePatterns.Collections (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract;

type
  TStringListUnsortedRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TokenCursor,
  Rules.ManagedTypes,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.RtlTypePatterns.Collections.Shared;

const
  cStringListClasses: array[0..1] of string = ('TStringList', 'THashedStringList');
  // Aufrufe, die eine Liste nicht weitergeben: sie bleibt in der Hand der Routine.
  cNonEscapingCalls: array[0..2] of string = ('FreeAndNil', 'Assigned', 'Free');
  // Methoden, die mit Sorted := True eine Ausnahme auslösen: dann keine Korrektur mit Sorted.
  cUnsortedOnlyMethods: array[0..2] of string = ('Insert', 'Move', 'Exchange');

type
  // Was die Regel über eine Liste (lokal je Routine, sonst Feld) gesammelt hat.
  TStringListFacts = record
    Creation: TSyntaxNode;
    Sorted: Boolean;
    UnsortedOnly: Boolean;
    Hits: TArray<TSyntaxNode>;
  end;

/// <summary>Ist AStatement ein if in einem Anweisungsblock mit der Bedingung ACondition?</summary>
function IsIfInBlock(AStatement, ACondition: TSyntaxNode): Boolean;
begin
  Result := (AStatement <> nil) and (AStatement.Kind = TSyntaxKind.IfStatement) and (AStatement.ChildCount > 0);
  Result := Result and (AStatement[0] = ACondition) and (AStatement.Parent <> nil) and
    (AStatement.Parent.Kind = TSyntaxKind.Block);
end;

{ TStringListUnsortedRule }
function TStringListUnsortedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('stringlist-unsorted', TRuleSeverity.Warning,
    cTexts[TRtlTypePatternsCollectionsText.UnsortedTitle].Text);
end;

type
  /// <summary>Ein Lauf von TStringListUnsortedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TStringListUnsortedScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FKeys: TArray<string>;
    FFacts: TArray<TStringListFacts>;
    FRoutines: TArray<TSyntaxNode>;
    FLineBreak: string;
    function Text(ANode: TSyntaxNode): string;
    function KeyOf(ANode: TSyntaxNode; const AName: string): string;
    function FactIndex(const AKey: string): Integer;
    function ListOf(ANode: TSyntaxNode): Integer;
    function IsFalse(ANode: TSyntaxNode): Boolean;
    function IsCreation(AValue: TSyntaxNode; out ASorted: Boolean): Boolean;
    procedure NoteCreation(AStatement: TSyntaxNode; AList: Integer; AValue: TSyntaxNode);
    procedure NoteEscape(ANode: TSyntaxNode);
    procedure VisitAssign(AStatement: TSyntaxNode);
    procedure VisitMember(AMember, ACall: TSyntaxNode);
    procedure VisitInlineVar(ANode: TSyntaxNode);
    procedure VisitCall(ANode: TSyntaxNode);
    procedure VisitWith(ANode: TSyntaxNode);
    procedure VisitNode(ANode: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
    procedure CollectRoutines(ANode: TSyntaxNode);
    function Indent(ANode: TSyntaxNode): string;
    function ListName(const AFacts: TStringListFacts): string;
    function SortedFix(const AFacts: TStringListFacts): TArray<TRuleFix>;
    function IndexOfFix(AFind: TSyntaxNode): TArray<TRuleFix>;
    procedure ReportUses(const AFacts: TStringListFacts);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TStringListUnsortedScan }
constructor TStringListUnsortedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TStringListUnsortedScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

// Name der Liste: X oder Self.X; sonst leer.
// Schlüssel der Liste an ANode: Routine und Name für lokale Variablen, sonst der Feldname.
function TStringListUnsortedScan.KeyOf(ANode: TSyntaxNode; const AName: string): string;
var
  mIndex: Integer;
  mRoutine: TSyntaxNode;
begin
  // Routines ist nach Start sortiert; die innerste umgebende Routine liegt hinten.
  for mIndex := High(FRoutines) downto 0 do
  begin
    mRoutine := FRoutines[mIndex];
    if (mRoutine.StartOffset <= ANode.StartOffset) and (mRoutine.EndOffset >= ANode.EndOffset) and
      RoutineDeclares(mRoutine, AName, [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar]) then
    begin
      Exit(IntToStr(mRoutine.StartOffset) + ':' + LowerCase(AName));
    end;
  end;
  Result := 'F:' + LowerCase(AName);
end;

function TStringListUnsortedScan.FactIndex(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FKeys) do
  begin
    if FKeys[mIndex] = AKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := Length(FKeys);
  SetLength(FKeys, Result + 1);
  SetLength(FFacts, Result + 1);
  FKeys[Result] := AKey;
  FFacts[Result].Creation := nil;
  FFacts[Result].Sorted := False;
  FFacts[Result].UnsortedOnly := False;
  FFacts[Result].Hits := nil;
end;

// Index der Liste, auf die ANode (X oder Self.X) zeigt; -1 ohne Namen.
function TStringListUnsortedScan.ListOf(ANode: TSyntaxNode): Integer;
var
  mName: string;
begin
  mName := TSyntaxNodes.FieldName(ANode);
  if mName = '' then
  begin
    Exit(-1);
  end;
  Result := FactIndex(KeyOf(ANode, mName));
end;

function TStringListUnsortedScan.IsFalse(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, 'False');
end;

// TStringList.Create(...); ASorted, wenn Create(Duplicates, Sorted, CaseSensitive) sortiert.
function TStringListUnsortedScan.IsCreation(AValue: TSyntaxNode; out ASorted: Boolean): Boolean;
var
  mCallee: TSyntaxNode;
begin
  ASorted := False;
  mCallee := AValue;
  if (AValue <> nil) and (AValue.Kind = TSyntaxKind.Call) and (AValue.ChildCount > 0) then
  begin
    mCallee := AValue[0];
  end;
  Result := (mCallee <> nil) and (mCallee.Kind = TSyntaxKind.MemberAccess) and SameText(mCallee.Name, 'Create') and
    (mCallee.ChildCount = 1) and (mCallee[0].Kind = TSyntaxKind.Identifier) and
    MatchText(mCallee[0].Name, cStringListClasses);
  if Result and (AValue.Kind = TSyntaxKind.Call) and (AValue.ChildCount = 4) then
  begin
    ASorted := not IsFalse(AValue[2]);
  end;
end;

procedure TStringListUnsortedScan.NoteCreation(AStatement: TSyntaxNode; AList: Integer; AValue: TSyntaxNode);
var
  mConstructorSorted: Boolean;
begin
  if (AList < 0) or not IsCreation(AValue, mConstructorSorted) then
  begin
    Exit;
  end;
  if FFacts[AList].Creation = nil then
  begin
    FFacts[AList].Creation := AStatement;
  end;
  if mConstructorSorted then
  begin
    FFacts[AList].Sorted := True;
  end;
end;

// Die Liste wird weitergegeben: was der Empfänger damit macht, ist unbekannt.
procedure TStringListUnsortedScan.NoteEscape(ANode: TSyntaxNode);
var
  mList: Integer;
begin
  mList := ListOf(ANode);
  if mList >= 0 then
  begin
    FFacts[mList].Sorted := True;
  end;
end;

procedure TStringListUnsortedScan.VisitAssign(AStatement: TSyntaxNode);
var
  mTarget, mValue: TSyntaxNode;
  mList: Integer;
begin
  mTarget := AStatement[0];
  mValue := AStatement[1];
  NoteCreation(AStatement, ListOf(mTarget), mValue);
  NoteEscape(mValue);
  if (mTarget.Kind <> TSyntaxKind.MemberAccess) or (mTarget.ChildCount <> 1) then
  begin
    Exit;
  end;
  mList := ListOf(mTarget[0]);
  if mList < 0 then
  begin
    Exit;
  end;
  if SameText(mTarget.Name, 'Sorted') and not IsFalse(mValue) then
  begin
    FFacts[mList].Sorted := True;
  end
  else if SameText(mTarget.Name, 'Duplicates') and (mValue.Kind = TSyntaxKind.Identifier) and
    MatchText(mValue.Name, ['dupIgnore', 'dupError']) then
  begin
    FFacts[mList].Hits := FFacts[mList].Hits + [AStatement];
  end;
end;

// X.Methode oder X.Methode(...): Sortieren, Find und Methoden, die nur unsortiert gehen.
procedure TStringListUnsortedScan.VisitMember(AMember, ACall: TSyntaxNode);
var
  mList: Integer;
begin
  if AMember.ChildCount <> 1 then
  begin
    Exit;
  end;
  mList := ListOf(AMember[0]);
  if mList < 0 then
  begin
    Exit;
  end;
  if SameText(AMember.Name, 'Sort') or SameText(AMember.Name, 'CustomSort') then
  begin
    FFacts[mList].Sorted := True;
  end;
  if MatchText(AMember.Name, cUnsortedOnlyMethods) then
  begin
    FFacts[mList].UnsortedOnly := True;
  end;
  if SameText(AMember.Name, 'Find') and (ACall <> nil) and (ACall.ChildCount = 3) then
  begin
    FFacts[mList].Hits := FFacts[mList].Hits + [ACall];
  end;
end;

procedure TStringListUnsortedScan.VisitInlineVar(ANode: TSyntaxNode);
var
  mValue: TSyntaxNode;
begin
  if (ANode.ChildCount > 0) and (Pos(',', ANode.Name) = 0) then
  begin
    mValue := ANode[ANode.ChildCount - 1];
    NoteEscape(mValue);
    NoteCreation(ANode, FactIndex(KeyOf(ANode, Trim(ANode.Name))), mValue);
  end;
end;

procedure TStringListUnsortedScan.VisitCall(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  if (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.MemberAccess) then
  begin
    VisitMember(ANode[0], ANode);
  end;
  // Als Argument übergeben: der Aufgerufene kann sortieren.
  if not MatchText(ANode.Name, cNonEscapingCalls) then
  begin
    for mIndex := 1 to ANode.ChildCount - 1 do
    begin
      NoteEscape(ANode[mIndex]);
    end;
  end;
end;

// with X do Sorted := True ist nicht nachvollziehbar: als sortiert betrachten.
procedure TStringListUnsortedScan.VisitWith(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 2 do
  begin
    NoteEscape(ANode[mIndex]);
  end;
end;

procedure TStringListUnsortedScan.VisitNode(ANode: TSyntaxNode);
begin
  case ANode.Kind of
    TSyntaxKind.AssignStatement:
      if ANode.ChildCount = 2 then
      begin
        VisitAssign(ANode);
      end;
    TSyntaxKind.InlineVar:
      VisitInlineVar(ANode);
    TSyntaxKind.Call:
      VisitCall(ANode);
    TSyntaxKind.CallStatement:
      if (ANode.ChildCount = 1) and (ANode[0].Kind = TSyntaxKind.MemberAccess) then
      begin
        VisitMember(ANode[0], nil);
      end;
    TSyntaxKind.WithStatement:
      VisitWith(ANode);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TStringListUnsortedScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Reihenfolge wie die frühere Rekursion.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      VisitNode(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TStringListUnsortedScan.CollectRoutines(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Reihenfolge wie die frühere Rekursion (nach Start sortiert).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        FRoutines := FRoutines + [mNode];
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

function TStringListUnsortedScan.Indent(ANode: TSyntaxNode): string;
begin
  Result := StringOfChar(' ', ANode.StartPos.Character);
end;

function TStringListUnsortedScan.ListName(const AFacts: TStringListFacts): string;
begin
  if AFacts.Creation.Kind = TSyntaxKind.InlineVar then
  begin
    Result := Trim(AFacts.Creation.Name);
  end
  else
  begin
    Result := Text(AFacts.Creation[0]);
  end;
end;

// Sorted := True direkt nach dem Erzeugen; nur in einem Anweisungsblock.
function TStringListUnsortedScan.SortedFix(const AFacts: TStringListFacts): TArray<TRuleFix>;
var
  mCreation: TSyntaxNode;
begin
  Result := nil;
  mCreation := AFacts.Creation;
  if AFacts.UnsortedOnly or (mCreation.Parent = nil) or (mCreation.Parent.Kind <> TSyntaxKind.Block) then
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(cTexts[TRtlTypePatternsCollectionsText.AddSorted].Text,
    [TTextEdit.Create(TTextRange.Create(mCreation.EndPos, mCreation.EndPos),
    ';' + FLineBreak + Indent(mCreation) + ListName(AFacts) + '.Sorted := True')])];
end;

// if X.Find(S, I) then: vorher I := X.IndexOf(S), im if I >= 0.
function TStringListUnsortedScan.IndexOfFix(AFind: TSyntaxNode): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mIndexText: string;
begin
  Result := nil;
  mStatement := AFind.Parent;
  if not IsIfInBlock(mStatement, AFind) then
  begin
    Exit;
  end;
  mIndexText := Text(AFind[2]);
  Result := [TRuleFix.Create(cTexts[TRtlTypePatternsCollectionsText.UseIndexOf].Text,
    [TTextEdit.Create(TTextRange.Create(mStatement.StartPos, mStatement.StartPos),
    Format('%s := %s.IndexOf(%s);', [mIndexText, Text(AFind[0][0]), Text(AFind[1])]) + FLineBreak +
    Indent(mStatement)),
    TTextEdit.Create(TTextRange.Create(AFind.StartPos, AFind.EndPos), mIndexText + ' >= 0')])];
end;

procedure TStringListUnsortedScan.ReportUses(const AFacts: TStringListFacts);
var
  mUse: TSyntaxNode;
  mName: string;
  mFixes: TArray<TRuleFix>;
begin
  mName := ListName(AFacts);
  for mUse in AFacts.Hits do
  begin
    if mUse.Kind = TSyntaxKind.Call then
    begin
      mFixes := SortedFix(AFacts);
      mFixes := mFixes + IndexOfFix(mUse);
      FReport.Add(TTextRange.Create(mUse.StartPos, mUse.EndPos),
        cTexts[TRtlTypePatternsCollectionsText.FindUnsorted].Fmt([mName]), TRuleConfidence.Medium, mFixes);
    end
    else
    begin
      FReport.Add(TTextRange.Create(mUse.StartPos, mUse.EndPos),
        cTexts[TRtlTypePatternsCollectionsText.DuplicatesUnsorted].Fmt([mName]), TRuleConfidence.Medium,
        SortedFix(AFacts));
    end;
  end;
end;

procedure TStringListUnsortedScan.Run;
var
  mIndex: Integer;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  FKeys := nil;
  FFacts := nil;
  FRoutines := nil;
  CollectRoutines(FContext.Tree.Root);
  Visit(FContext.Tree.Root);
  for mIndex := 0 to High(FFacts) do
  begin
    if (FFacts[mIndex].Creation <> nil) and not FFacts[mIndex].Sorted then
    begin
      ReportUses(FFacts[mIndex]);
    end;
  end;
end;

procedure TStringListUnsortedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TStringListUnsortedScan;
begin
  mScan := TStringListUnsortedScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
