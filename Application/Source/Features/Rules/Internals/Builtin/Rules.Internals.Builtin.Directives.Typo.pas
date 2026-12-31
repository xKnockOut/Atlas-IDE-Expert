/// <summary>Regel directive-typo: unbekannte Direktive, vermutlich ein Tippfehler.</summary>
/// <remarks>
/// Regel directive-typo aus Rules.Internals.Builtin.Directives (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Directives.Typo;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures;

const
  cDirectiveTypoRuleId = 'directive-typo';

type
  TDirectiveTypoRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Text.Fuzzy,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Directives.Shared,
  Atlas.Common.Severity.Contract;

{ TDirectiveTypoRule }
function TDirectiveTypoRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDirectiveTypoRuleId, TRuleSeverity.Error, cTexts[TDirectivesText.TypoTitle].Text);
end;

/// <summary>Offsets der Token in Zweigen, deren Bedingung (auch umschließend) FPC abfragt.</summary>
function FpcOffsets(const ATokens: TArray<TPascalToken>): TArray<Integer>;
var
  mToken: TPascalToken;
  mStack: TArray<Boolean>;
  mBody, mName, mRest: string;
  mFpc: Boolean;
begin
  Result := nil;
  mStack := nil;
  for mToken in ATokens do
  begin
    mFpc := (mStack <> nil) and mStack[High(mStack)];
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      if mFpc then
      begin
        Result := Result + [mToken.Offset];
      end;
      Continue;
    end;
    mBody := TDirectiveNames.Body(mToken.Text);
    mName := UpperCase(TDirectiveNames.LeadingName(mBody));
    mRest := Copy(mBody, Length(mName) + 1, MaxInt);
    if (mName = 'IF') or (mName = 'IFDEF') or (mName = 'IFNDEF') or (mName = 'IFOPT') then
    begin
      mStack := mStack + [mFpc or MentionsFpc(mRest)];
    end
    else if (mName = 'ELSEIF') and (mStack <> nil) then
    begin
      mStack[High(mStack)] := mStack[High(mStack)] or MentionsFpc(mRest);
    end
    else if ((mName = 'ENDIF') or (mName = 'IFEND')) and (mStack <> nil) then
    begin
      SetLength(mStack, Length(mStack) - 1);
    end;
  end;
end;

/// <summary>Erlaubte Direktiven am Knoten ANode: nach einer Property nur default, nach Routinenköpfen eine der
/// Direktiven. False, wenn der Knoten nicht zu prüfen ist.</summary>
function DirectiveCandidates(ANode: TSyntaxNode; out ACandidates: TArray<string>): Boolean;
begin
  ACandidates := nil;
  Result := (ANode.Kind = TSyntaxKind.Directive) and (ANode.Parent <> nil);
  if not Result then
  begin
    Exit;
  end;
  if ANode.Parent.Kind = TSyntaxKind.PropertyDecl then
  begin
    ACandidates := TArray<string>.Create('default');
  end
  // Methodenzuordnung "function IFoo.GetX = MyGetX;": "= MyGetX" ist keine Direktive (#1325).
  else if (ANode.Parent.Kind = TSyntaxKind.RoutineHeader) and not ANode.Parent.IsMethodResolution then
  begin
    ACandidates := TDirectiveNames.RoutineDirectives;
  end
  else
  begin
    Result := False;
  end;
end;

procedure ReportTypo(const AContext: TRuleContext; const AReport: IRuleReport; ANode: TSyntaxNode;
  const ACandidates: TArray<string>);
var
  mWord, mClosest: string;
  mRange: TTextRange;
begin
  mWord := Copy(AContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  mRange := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  mClosest := TTextFuzzy.Closest(mWord, ACandidates);
  if mClosest <> '' then
  begin
    mClosest := LikeOriginal(mWord, mClosest);
    AReport.Add(mRange, cTexts[TDirectivesText.UnknownMeant].Fmt([mWord, mClosest]),
      TRuleConfidence.High, [TRuleFix.Create(cTexts[TDirectivesText.ReplaceWith].Fmt([mClosest]),
      [TTextEdit.Create(mRange, mClosest)])]);
  end
  else
  begin
    AReport.Add(mRange, cTexts[TDirectivesText.UnknownDirective].Fmt([mWord]), TRuleConfidence.High);
  end;
end;

procedure TDirectiveTypoRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mFpc: TArray<Integer>;
  mContext: TRuleContext;
  mReport: IRuleReport;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mFpc := nil;
  if Pos('{$', AContext.Text) > 0 then
  begin
    mFpc := FpcOffsets(AContext.Tree.Tokens);
  end;
  mContext := AContext;
  mReport := AReport;
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mCandidates: TArray<string>;
    begin
      Result := True;
      if DirectiveCandidates(ANode, mCandidates) and not MatchText(ANode.Name, mCandidates) and
        not InFpcBranch(mFpc, ANode) then
      begin
        ReportTypo(mContext, mReport, ANode, mCandidates);
      end;
    end);
end;

end.
