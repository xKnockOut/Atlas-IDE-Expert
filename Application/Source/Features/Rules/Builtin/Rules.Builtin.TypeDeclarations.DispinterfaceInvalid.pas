/// <summary>Regel dispinterface-invalid: dispinterface-Deklaration unzulässig.</summary>
/// <remarks>
/// Regel dispinterface-invalid aus Rules.Builtin.TypeDeclarations (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Builtin.TypeDeclarations.DispinterfaceInvalid;

interface

uses
  Rules.Contract,
  Rules.Builtin.General;

const
  cDispinterfaceInvalidRuleId = 'dispinterface-invalid';

type
  TDispinterfaceInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Registry,
  Atlas.Common.Pascal.TokenCursor,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Text.Lines,
  Rules.Builtin.TypeDeclarations.Scan,
  Rules.Builtin.TypeDeclarations.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.TypeDeclarations.Shared;

const
  // Direktiven, die an Methoden eines dispinterface sicher nicht erlaubt sind (E2230). Erlaubt sind dispid und die
  // Hinweise; overload und übrige Wörter bleiben ungeprüft still (#1328: nie strenger als dcc).
  cDispForbiddenDirectives: array[0..15] of string = ('register', 'pascal', 'cdecl', 'stdcall', 'safecall', 'winapi',
    'virtual', 'dynamic', 'abstract', 'override', 'reintroduce', 'message', 'static', 'final', 'inline', 'varargs');

{ TDispinterfaceInvalidRule }
function TDispinterfaceInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDispinterfaceInvalidRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.DispTitle].Text);
end;

procedure TDispinterfaceInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDeclarationScan;

  /// <summary>Vorfahr in Klammern (E2228) und fehlende GUID (E2229). AKeyword ist das Token dispinterface.</summary>
  procedure CheckHeader(ADeclaration: TSyntaxNode; AKeyword: Integer);
  var
    mHeaderEnd, mNext, mClose: Integer;
    mIndent: string;
  begin
    mHeaderEnd := AKeyword;
    mNext := NextCode(mScan.Tokens, AKeyword + 1);
    if (mNext < Length(mScan.Tokens)) and mScan.Tokens[mNext].IsSymbol('(') then
    begin
      mClose := MatchingParen(mScan.Tokens, mNext);
      if mClose < 0 then
      begin
        Exit;
      end;
      AReport.Add(TTextRange.Create(mScan.Tokens[mNext].StartPos, mScan.Tokens[mClose].EndPos),
        cTexts[TTypeDeclarationsText.DispAncestor].Text, TRuleConfidence.High,
        [TRuleFix.Create(cTexts[TTypeDeclarationsText.RemoveAncestor].Text,
          [TTextEdit.Create(TTextRange.Create(mScan.Tokens[AKeyword].EndPos,
          mScan.Tokens[mClose].EndPos), '')])]);
      mHeaderEnd := mClose;
      mNext := NextCode(mScan.Tokens, mClose + 1);
    end;
    // Kurzform "D = dispinterface(I);" hat keinen Rumpf; dazu ist nichts belegt.
    if (mNext >= Length(mScan.Tokens)) or mScan.Tokens[mNext].IsSymbol('[') or mScan.Tokens[mNext].IsSymbol(';') then
    begin
      Exit;
    end;
    mIndent := TTextLines.IndentOf(AContext.Text, mScan.Tokens[mScan.FirstToken(ADeclaration)].StartPos.Line);
    AReport.Add(mScan.FirstRange(ADeclaration), cTexts[TTypeDeclarationsText.DispGuid].Fmt(
      [ADeclaration.Name]), TRuleConfidence.High, [TRuleFix.Create(cTexts[TTypeDeclarationsText.InsertGuid].Text,
      [TTextEdit.Create(TTextRange.Create(mScan.Tokens[mHeaderEnd].EndPos, mScan.Tokens[mHeaderEnd].EndPos),
        TTextLines.LineBreakOf(AContext.Text) + mIndent + '  ' + GuidLine)])]);
  end;

  // Direktiven an Methoden eines dispinterface: E2230.
  procedure CheckMethod(AHeader: TSyntaxNode);
  var
    mInner: Integer;
    mDirective: TSyntaxNode;
  begin
    for mInner := 0 to AHeader.ChildCount - 1 do
    begin
      mDirective := AHeader[mInner];
      if (mDirective.Kind = TSyntaxKind.Directive) and MatchText(mDirective.Name, cDispForbiddenDirectives) then
      begin
        AReport.Add(mScan.FirstRange(mDirective),
          cTexts[TTypeDeclarationsText.DispMethodDirective].Fmt([mDirective.Name]), TRuleConfidence.High,
          [TRuleFix.Create(cTexts[TTypeDeclarationsText.RemoveName].Fmt([mDirective.Name]),
            [mScan.DirectiveRemoval(mDirective)])]);
      end;
    end;
  end;

  // read und write an Properties eines dispinterface: E2231.
  procedure CheckProperty(AProperty: TSyntaxNode);
  var
    mInner: Integer;
    mWord: string;
  begin
    for mInner in mScan.ClauseWords(AProperty) do
    begin
      mWord := LowerCase(mScan.Tokens[mInner].Text);
      if (mWord = 'read') or (mWord = 'write') then
      begin
        AReport.Add(mScan.TokenRange(mInner), cTexts[TTypeDeclarationsText.DispDirective].Fmt([mWord]),
          TRuleConfidence.High);
      end;
    end;
  end;

  procedure CheckMembers(AType: TSyntaxNode);
  var
    mIndex: Integer;
    mChild: TSyntaxNode;
  begin
    for mIndex := 0 to AType.ChildCount - 1 do
    begin
      mChild := AType[mIndex];
      if not mScan.Unconditional(mChild) then
      begin
        Continue;
      end;
      if mChild.Kind = TSyntaxKind.RoutineHeader then
      begin
        CheckMethod(mChild);
      end
      else if mChild.Kind = TSyntaxKind.PropertyDecl then
      begin
        CheckProperty(mChild);
      end;
    end;
  end;

  /// <summary>Prüft die Typdeklaration ADecl, wenn sie ein dispinterface ist.</summary>
  procedure CheckDecl(ADecl: TSyntaxNode);
  var
    mBody: TSyntaxNode;
    mKeyword: Integer;
  begin
    mBody := ADecl.FindChild(TSyntaxKind.InterfaceType);
    if mBody = nil then
    begin
      Exit;
    end;
    mKeyword := mScan.DispKeyword(mBody);
    if mKeyword < 0 then
    begin
      Exit;
    end;
    if mScan.Unconditional(ADecl) then
    begin
      CheckHeader(ADecl, mKeyword);
    end;
    CheckMembers(mBody);
  end;

  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  procedure Visit(ARoot: TSyntaxNode);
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
        if mNode.Kind = TSyntaxKind.TypeDecl then
        begin
          CheckDecl(mNode);
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          if mNode[mIndex].Kind in cDeclarationKinds then
          begin
            mPending.Push(mNode[mIndex]);
          end;
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TDeclarationScan.Create(AContext);
  try
    Visit(AContext.Tree.Root);
  finally
    mScan.Free;
  end;
end;

end.
