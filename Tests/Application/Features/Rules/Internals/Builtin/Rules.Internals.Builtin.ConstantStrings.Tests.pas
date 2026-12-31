unit Rules.Internals.Builtin.ConstantStrings.Tests;

// Tests von TConstantStrings (#3399, #3400): Literale, Zeichencodes, +, Klammern, Konstanten ohne Typ der Unit, sLineBreak;
// nicht ausgewertet werden Variablen, typisierte Konstanten, Aufrufe und sich selbst enthaltende Konstanten. Eine
// Probe-Regel meldet an jedem Aufruf von Probe(X) den Text von X oder "-".

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConstantStringsTests = class
  public
    [Test]
    procedure LiteralsAndCharacterCodes;
    [Test]
    procedure ConcatenationAndParentheses;
    [Test]
    procedure ConstantsOfTheUnit;
    [Test]
    procedure LineBreakConstant;
    [Test]
    procedure NothingElseHasAValue;
    [Test]
    procedure NilHasNoValue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Documents.Contract,
  Rules.Contract,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.ConstantStrings,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

type
  TStringProbeRun = class(TTypedScopeRun)
  public
    procedure Run;
  end;

  TStringProbeRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

{ TStringProbeRun }

procedure TStringProbeRun.Run;
var
  mStrings: TConstantStrings;
  mNode: TSyntaxNode;
  mText: string;
begin
  mStrings := TConstantStrings.Create(FScope, FContext.Tree);
  try
    for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call]) do
    begin
      if SameText(mNode.Name, 'Probe') and (mNode.ChildCount = 2) then
      begin
        if mStrings.TextOf(mNode[1], mText) then
        begin
          mText := '=' + mText;
        end
        else
        begin
          mText := '-';
        end;
        FReport.Add(TTextRange.Create(mNode.StartPos, mNode.EndPos), mText, TRuleConfidence.High);
      end;
    end;
  finally
    mStrings.Free;
  end;
end;

{ TStringProbeRule }

function TStringProbeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('constant-strings-probe', TRuleSeverity.Hint, 'Probe');
end;

procedure TStringProbeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRun: TStringProbeRun;
begin
  mRun := TStringProbeRun.Create(AContext, AReport);
  try
    mRun.Run;
  finally
    mRun.Free;
  end;
end;

/// <summary>Unit mit Konstanten und den Aufrufen Probe(X) für die Ausdrücke AExpressions; die Texte der Aufrufe in
/// Quelltextreihenfolge, durch " | " getrennt.</summary>
function Texts(const AExpressions: array of string): string;
var
  mBody: string;
  mExpression: string;
  mFinding: TRuleFinding;
begin
  mBody := '';
  for mExpression in AExpressions do
  begin
    mBody := mBody + '  Probe(' + mExpression + ');'#10;
  end;
  Result := '';
  for mFinding in TRuleAssert.Findings(TStringProbeRule.Create, 'unit U;'#10'interface'#10'implementation'#10'const'#10 +
    '  cName = ''Atlas'';'#10'  cBoth = cName + ''-IDE'';'#10'  cLoopA = cLoopB;'#10'  cLoopB = cLoopA;'#10 +
    '  cTyped: string = ''x'';'#10'procedure Run;'#10'var'#10'  mText: string;'#10'begin'#10 + mBody + 'end;'#10'end.') do
  begin
    if Result <> '' then
    begin
      Result := Result + ' | ';
    end;
    Result := Result + mFinding.Message;
  end;
end;

{ TConstantStringsTests }

procedure TConstantStringsTests.LiteralsAndCharacterCodes;
begin
  Assert.AreEqual('=abc | = | =it''s | =a' + #10 + 'b', Texts(['''abc''', '''''', '''it''''s''', '''a''#10''b''']));
end;

procedure TConstantStringsTests.ConcatenationAndParentheses;
begin
  Assert.AreEqual('=ab | =ab | =abc', Texts(['''a'' + ''b''', '(''a'' + ''b'')', '''a'' + (''b'' + ''c'')']));
end;

procedure TConstantStringsTests.ConstantsOfTheUnit;
begin
  Assert.AreEqual('=Atlas | =Atlas-IDE | =Atlas! | =Atlas-IDE', Texts(['cName', 'cBoth', 'cName + ''!''', 'U.cBoth']));
end;

procedure TConstantStringsTests.LineBreakConstant;
begin
  Assert.AreEqual('=a'#13#10'b | ='#13#10' | =Atlas'#13#10, Texts(['''a'' + sLineBreak + ''b''', 'sLineBreak',
    'cName + sLineBreak']));
end;

procedure TConstantStringsTests.NothingElseHasAValue;
begin
  Assert.AreEqual('- | - | - | - | - | -', Texts(['mText', '''a'' + mText', 'cTyped', 'Trim(''a'')', 'cLoopA', 'cMissing']));
end;

procedure TConstantStringsTests.NilHasNoValue;
var
  mStrings: TConstantStrings;
  mText: string;
begin
  mStrings := TConstantStrings.Create(nil, nil);
  try
    Assert.IsFalse(mStrings.TextOf(nil, mText));
    Assert.AreEqual('', mText);
  finally
    mStrings.Free;
  end;
end;

end.
