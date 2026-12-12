unit Rules.Builtin.RtlTypePatterns.Memory.ThreadvarManaged;

// Regel threadvar-managed aus Rules.Builtin.RtlTypePatterns.Memory (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract;

type
  TThreadvarManagedRule = class(TInterfacedObject, IRule)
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
  Rules.Derived,
  Rules.ManagedTypes,
  Atlas.Common.Semantics.NameResolver,
  Rules.Builtin.RtlTypePatterns.Tokens,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.RtlTypePatterns.Memory.Shared;

{ TThreadvarManagedRule }
function TThreadvarManagedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('threadvar-managed', TRuleSeverity.Warning,
    cTexts[TRtlTypePatternsMemoryText.ThreadvarTitle].Text);
end;

procedure TThreadvarManagedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mManaged: TManagedTypes;

  procedure CheckDecl(ADecl: TSyntaxNode);
  var
    mTypeName, mKind, mName, mShown: string;
    mIndex: Integer;
  begin
    mTypeName := mManaged.NodeTypeText(ADecl);
    mKind := mManaged.Managed(mTypeName, 0);
    if mKind = '' then
    begin
      Exit;
    end;
    mShown := mTypeName;
    if not mManaged.IsPrimitive(mTypeName) then
    begin
      mShown := cTexts[TRtlTypePatternsMemoryText.ContainsParen].Fmt([mTypeName, mKind]);
    end;
    for mName in SplitString(ADecl.Name, ',') do
    begin
      for mIndex := TSyntaxTree.FirstTokenOf(mTokens, ADecl.StartOffset) to High(mTokens) do
      begin
        if mTokens[mIndex].Offset >= ADecl.EndOffset then
        begin
          Break;
        end;
        if (mTokens[mIndex].Offset >= ADecl.StartOffset) and (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) and
          SameText(mTokens[mIndex].Text, Trim(mName)) then
        begin
          AReport.Add(RangeOf(mTokens, mIndex, mIndex), cTexts[TRtlTypePatternsMemoryText.ThreadvarLeak].Fmt([mShown]),
            TRuleConfidence.High);
          Break;
        end;
      end;
    end;
  end;

  procedure CheckSection(ASection: TSyntaxNode);
  var
    mIndex: Integer;
  begin
    for mIndex := 0 to ASection.ChildCount - 1 do
    begin
      if ASection[mIndex].Kind = TSyntaxKind.VarDecl then
      begin
        CheckDecl(ASection[mIndex]);
      end;
    end;
  end;

  procedure Visit(ANode: TSyntaxNode);
  var
    mPending: TStack<TSyntaxNode>;
    mNode: TSyntaxNode;
    mIndex: Integer;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ANode);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if (mNode.Kind = TSyntaxKind.VarSection) and SameText(mNode.Name, 'threadvar') then
        begin
          CheckSection(mNode);
          Continue;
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

begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mManaged := TManagedTypes.Create(AContext.Tree, AContext.Text, AContext.Index);
  try
    Visit(AContext.Tree.Root);
  finally
    mManaged.Free;
  end;
end;

end.
