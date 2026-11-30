unit Atlas.Common.Pascal.Parser.BranchVariants.Tests;

// Tests zu Fassungen einer Routine in Zweigen der bedingten Übersetzung (#3136): Im Baum aus allen Zweigen
// steht ein zweiter Rumpf oder Kopf in einem ausschließenden {$IFDEF}-Zweig als BranchVariant an derselben
// Routine statt als Fehlerknoten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TParserBranchVariantTests = class
  public
    [Test]
    procedure TwoAsmBodiesAreOneRoutine;
    [Test]
    procedure BodiesWithOwnLocalsAreOneRoutine;
    [Test]
    procedure CommonLocalsThenTwoBodies;
    [Test]
    procedure ThreeBodiesWithElseIf;
    [Test]
    procedure NestedConditionsAreVariants;
    [Test]
    procedure TwoHeadersShareOneBody;
    [Test]
    procedure HeadersWithOwnLocals;
    [Test]
    procedure SecondBodyWithoutElseStaysError;
    [Test]
    procedure RoutineInsideBranchKeepsOtherBranchApart;
    [Test]
    procedure LocalRoutineWithOtherNameStaysLocal;
    [Test]
    procedure ActiveTreeHasNoVariant;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser;

/// <summary>Art und Name von ANode mit allen Kindern, z. B. "RoutineDecl:P(RoutineHeader:P,Block)".</summary>
function Shape(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  Result := SyntaxKindName(ANode.Kind);
  if ANode.Name <> '' then
  begin
    Result := Result + ':' + ANode.Name;
  end;
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  Result := Result + '(';
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + Shape(ANode[mIndex]);
  end;
  Result := Result + ')';
end;

/// <summary>Kinder des implementation-Abschnitts von ATree, nur Art und Name, durch Komma getrennt.</summary>
function ImplementationKinds(ATree: TSyntaxTree): string;
var
  mSection: TSyntaxNode;
  mIndex: Integer;
begin
  Result := '';
  mSection := ATree.Root.FindChild(TSyntaxKind.ImplementationSection);
  for mIndex := 0 to mSection.ChildCount - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + SyntaxKindName(mSection[mIndex].Kind) + ':' + mSection[mIndex].Name;
  end;
end;

/// <summary>Erste Routine des implementation-Abschnitts von ATree.</summary>
function FirstRoutine(ATree: TSyntaxTree): TSyntaxNode;
begin
  Result := ATree.Root.FindChild(TSyntaxKind.ImplementationSection).FindChild(TSyntaxKind.RoutineDecl);
end;

function UnitText(const AImplementation: string): string;
begin
  Result := 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + AImplementation +
    sLineBreak + 'end.';
end;

{ TParserBranchVariantTests }

procedure TParserBranchVariantTests.TwoAsmBodiesAreOneRoutine;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'function F: Integer;' + sLineBreak +
    '{$IFDEF CPUX64}' + sLineBreak + 'asm' + sLineBreak + '  mov rax, 1' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'asm' + sLineBreak + '  mov eax, 1' + sLineBreak + 'end;' + sLineBreak +
    '{$ENDIF}' + sLineBreak +
    'procedure G;' + sLineBreak + 'begin' + sLineBreak + 'end;'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:F,RoutineDecl:G', ImplementationKinds(mTree));
    Assert.AreEqual('RoutineDecl:F(RoutineHeader:F(TypeReference:Integer),AsmBlock,BranchVariant:0.1(AsmBlock))',
      Shape(FirstRoutine(mTree)));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.BodiesWithOwnLocalsAreOneRoutine;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak +
    '{$IFDEF X}' + sLineBreak + 'var A: Integer;' + sLineBreak + 'begin' + sLineBreak + '  A := 1;' + sLineBreak +
    'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'const B = 2;' + sLineBreak + 'begin' + sLineBreak + '  Q(B);' + sLineBreak + 'end;' +
    sLineBreak + '{$ENDIF}'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P', ImplementationKinds(mTree));
    Assert.AreEqual('BranchVariant:0.1(ConstSection:const(ConstDecl:B(Literal:2)),' +
      'Block(CallStatement:Q(Call:Q(Identifier:Q,Identifier:B))))', Shape(FirstRoutine(mTree).FindChild(TSyntaxKind.BranchVariant)));
    Assert.IsNotNull(FirstRoutine(mTree).FindChild(TSyntaxKind.VarSection));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.CommonLocalsThenTwoBodies;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak + 'var A: Integer;' + sLineBreak +
    '{$IFDEF X}' + sLineBreak + 'begin' + sLineBreak + '  A := 1;' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'begin' + sLineBreak + '  A := 2;' + sLineBreak + 'end;' + sLineBreak + '{$ENDIF}'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P', ImplementationKinds(mTree));
    Assert.IsNotNull(FirstRoutine(mTree).FindChild(TSyntaxKind.BranchVariant));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.ThreeBodiesWithElseIf;
var
  mTree: TSyntaxTree;
  mRoutine: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak +
    '{$IF Defined(A)}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSEIF Defined(B)}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'asm' + sLineBreak + 'end;' + sLineBreak + '{$IFEND}'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    mRoutine := FirstRoutine(mTree);
    Assert.AreEqual('RoutineDecl:P(RoutineHeader:P,Block,BranchVariant:0.1(Block),BranchVariant:0.2(AsmBlock))',
      Shape(mRoutine));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.NestedConditionsAreVariants;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak +
    '{$IFDEF A}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + '{$IFDEF B}' + sLineBreak + 'asm' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + '{$ENDIF}' + sLineBreak + '{$ENDIF}'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P(RoutineHeader:P,Block,BranchVariant:0.1/1.0(AsmBlock),' +
      'BranchVariant:0.1/1.1(Block))', Shape(FirstRoutine(mTree)));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.TwoHeadersShareOneBody;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    '{$IFDEF X}' + sLineBreak + 'procedure P(A: Integer);' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'procedure P(A: Int64);' + sLineBreak + '{$ENDIF}' + sLineBreak +
    'begin' + sLineBreak + 'end;'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P', ImplementationKinds(mTree));
    Assert.AreEqual('RoutineDecl:P(RoutineHeader:P(Parameters(Parameter:A(TypeReference:Integer))),' +
      'BranchVariant:0.1(RoutineHeader:P(Parameters(Parameter:A(TypeReference:Int64)))),Block)',
      Shape(FirstRoutine(mTree)));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.HeadersWithOwnLocals;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    '{$IFDEF X}' + sLineBreak + 'procedure P(A: Integer);' + sLineBreak + 'var B: Integer;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'procedure P(A: Int64);' + sLineBreak + 'var B: Int64;' + sLineBreak + '{$ENDIF}' +
    sLineBreak + 'begin' + sLineBreak + '  B := A;' + sLineBreak + 'end;'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P', ImplementationKinds(mTree));
    Assert.AreEqual('BranchVariant:0.1(RoutineHeader:P(Parameters(Parameter:A(TypeReference:Int64))),' +
      'VarSection:var(VarDecl:B(TypeReference:Int64)))',
      Shape(FirstRoutine(mTree).FindChild(TSyntaxKind.BranchVariant)));
    Assert.IsNotNull(FirstRoutine(mTree).FindChild(TSyntaxKind.Block));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.SecondBodyWithoutElseStaysError;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$IFDEF X}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + '{$ENDIF}'));
  try
    Assert.IsTrue(Length(mTree.Diagnostics) > 0);
    Assert.IsNull(FirstRoutine(mTree).FindChild(TSyntaxKind.BranchVariant));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.RoutineInsideBranchKeepsOtherBranchApart;
var
  mTree: TSyntaxTree;
begin
  // Die Routine liegt ganz im ersten Zweig; der var-Abschnitt des zweiten Zweigs ist eine eigene Deklaration.
  mTree := TPascalParser.Parse(UnitText(
    '{$IFDEF X}' + sLineBreak + 'procedure P;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'var G: Integer;' + sLineBreak + '{$ENDIF}'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P,VarSection:var', ImplementationKinds(mTree));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.LocalRoutineWithOtherNameStaysLocal;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(UnitText(
    'procedure P;' + sLineBreak +
    '{$IFDEF X}' + sLineBreak + 'procedure Local;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ENDIF}' + sLineBreak + 'begin' + sLineBreak + 'end;'));
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P(RoutineHeader:P,RoutineDecl:Local(RoutineHeader:Local,Block),Block)',
      Shape(FirstRoutine(mTree)));
  finally
    mTree.Free;
  end;
end;

procedure TParserBranchVariantTests.ActiveTreeHasNoVariant;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.ParseActive(UnitText(
    'procedure P;' + sLineBreak +
    '{$IFDEF X}' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak +
    '{$ELSE}' + sLineBreak + 'asm' + sLineBreak + 'end;' + sLineBreak + '{$ENDIF}'), nil);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    Assert.AreEqual('RoutineDecl:P(RoutineHeader:P,AsmBlock)', Shape(FirstRoutine(mTree)));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TParserBranchVariantTests);

end.
