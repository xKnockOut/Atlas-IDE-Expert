/// <summary>Regel threadvar-managed: verwalteter Typ in einer threadvar.</summary>
/// <remarks>
/// threadvar mit verwaltetem Typ: Delphi finalisiert ihn am Thread-Ende nicht (#922).
/// Gehört zu Rules.Internals.Builtin.RtlTypePatterns; angemeldet wird sie dort in RegisterRtlTypePatternRules.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory.ThreadvarManaged;

interface

uses
  Rules.Contract;

type
  TThreadvarManagedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Rules.Internals.ManagedTypes,
  Rules.Internals.Builtin.RtlTypePatterns.Tokens,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared;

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
