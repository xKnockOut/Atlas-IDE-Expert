unit Rules.Builtin.Style.CaseInsensitiveCompare;

// Regel case-insensitive-compare aus Rules.Builtin.Style (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Style.LineLength,
  Rules.Builtin.Style.Declarations,
  Rules.Builtin.Style.BeginEnd,
  Rules.Builtin.Style.MethodOrder;

type
  TCaseInsensitiveCompareRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Style.Shared;

type
  /// <summary>Eine Seite des Vergleichs: UpperCase(X), X.ToLower …</summary>
  TCaseSide = record
    Argument: TSyntaxNode;
    Name: string;
    Upper: Boolean;
    Locale: Boolean;
  end;

{ TCaseInsensitiveCompareRule }
function TCaseInsensitiveCompareRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('case-insensitive-compare', TRuleSeverity.Hint,
    cTexts[TStyleText.CaseCompareTitle].Text);
end;

procedure TCaseInsensitiveCompareRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);

  function Text(ANode: TSyntaxNode): string;
  begin
    Result := Trim(Copy(AContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
  end;

  function CaseSide(ANode: TSyntaxNode; out ASide: TCaseSide): Boolean;
  var
    mNode, mMember: TSyntaxNode;
  begin
    ASide := Default(TCaseSide);
    mNode := TSyntaxNodes.Unparen(ANode);
    // UpperCase(X), AnsiLowerCase(X), SysUtils.UpperCase(X)
    if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 2) and MatchText(mNode.Name, ['UpperCase', 'LowerCase',
      'AnsiUpperCase', 'AnsiLowerCase']) then
    begin
      ASide.Argument := mNode[1];
      ASide.Name := mNode[0].Name;
      ASide.Upper := ContainsText(mNode.Name, 'Upper');
      ASide.Locale := StartsText('Ansi', mNode.Name);
      Exit(True);
    end;
    // X.ToUpper, X.ToLower() – die Helfer arbeiten mit Unicode wie AnsiSameText.
    mMember := mNode;
    if (mMember.Kind = TSyntaxKind.Call) and (mMember.ChildCount = 1) then
    begin
      mMember := mMember[0];
    end;
    if (mMember.Kind = TSyntaxKind.MemberAccess) and (mMember.ChildCount = 1) and
      MatchText(mMember.Name, ['ToUpper', 'ToLower']) then
    begin
      ASide.Argument := mMember[0];
      ASide.Name := mMember.Name;
      ASide.Upper := SameText(mMember.Name, 'ToUpper');
      ASide.Locale := True;
      Exit(True);
    end;
    Result := False;
  end;

  // String-Literal, das die Umwandlung nicht ändert: 'ABC' bei UpperCase.
  function MatchingLiteral(ANode: TSyntaxNode; AUpper: Boolean): Boolean;
  var
    mNode: TSyntaxNode;
    mValue: string;
  begin
    mNode := TSyntaxNodes.Unparen(ANode);
    mValue := Text(mNode);
    Result := (mNode.Kind = TSyntaxKind.Literal) and StartsStr('''', mValue);
    if not Result then
    begin
      Exit;
    end;
    if AUpper then
    begin
      Result := AnsiUpperCase(mValue) = mValue;
    end
    else
    begin
      Result := AnsiLowerCase(mValue) = mValue;
    end;
  end;

  procedure CheckComparison(ANode: TSyntaxNode);
  var
    mLeft, mRight: TCaseSide;
    mHasLeft, mHasRight, mLocale: Boolean;
    mFirst, mSecond, mName, mSameName, mReplacement: string;
  begin
    if ANode.ChildCount <> 2 then
    begin
      Exit;
    end;
    mHasLeft := CaseSide(ANode[0], mLeft);
    mHasRight := CaseSide(ANode[1], mRight);
    if mHasLeft and mHasRight then
    begin
      // UpperCase(A) = LowerCase(B) ist ein anderer Fehler.
      if mLeft.Upper <> mRight.Upper then
      begin
        Exit;
      end;
      mFirst := Text(mLeft.Argument);
      mSecond := Text(mRight.Argument);
      mName := mLeft.Name;
      mLocale := mLeft.Locale or mRight.Locale;
    end
    else if mHasLeft and MatchingLiteral(ANode[1], mLeft.Upper) then
    begin
      mFirst := Text(mLeft.Argument);
      mSecond := Text(TSyntaxNodes.Unparen(ANode[1]));
      mName := mLeft.Name;
      mLocale := mLeft.Locale;
    end
    else if mHasRight and MatchingLiteral(ANode[0], mRight.Upper) then
    begin
      mFirst := Text(mRight.Argument);
      mSecond := Text(TSyntaxNodes.Unparen(ANode[0]));
      mName := mRight.Name;
      mLocale := mRight.Locale;
    end
    else
    begin
      Exit;
    end;
    if mLocale then
    begin
      mSameName := 'AnsiSameText';
    end
    else
    begin
      mSameName := 'SameText';
    end;
    mReplacement := mSameName + '(' + mFirst + ', ' + mSecond + ')';
    if ANode.Name = '<>' then
    begin
      mReplacement := 'not ' + mReplacement;
    end;
    AReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TStyleText.CaseCompare].Fmt([mName, mSameName]),
      TRuleConfidence.High,
      [TRuleFix.Create(cTexts[TStyleText.ReplaceWith].Fmt([mReplacement]),
        [TTextEdit.Create(TTextRange.Create(ANode.StartPos,
      ANode.EndPos), mReplacement)])]);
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
        if (mNode.Kind = TSyntaxKind.BinaryExpr) and ((mNode.Name = '=') or (mNode.Name = '<>')) then
        begin
          CheckComparison(mNode);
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
  if (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) then
  begin
    Visit(AContext.Tree.Root);
  end;
end;

end.
