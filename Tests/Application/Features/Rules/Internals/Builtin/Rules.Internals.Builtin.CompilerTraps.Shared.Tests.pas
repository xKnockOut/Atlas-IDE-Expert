unit Rules.Internals.Builtin.CompilerTraps.Shared.Tests;

// Tests der Bausteine für Compilerfallen: Name ohne Unit-Vorsatz, Ergebnistyp einer Routine, dynamische Arrays und die
// Routine um einen Knoten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCompilerTrapHelperTests = class
  public
    [Test]
    procedure WithoutUnitKeepsTypeArguments;
    [Test]
    procedure ResultTypeTextReadsTheHeader;
    [Test]
    procedure KnownArrayTypesAreDynamic;
    [Test]
    procedure ArrayTypesOfTheFileAreDynamic;
    [Test]
    procedure EnclosingRoutineStopsAtAnonymousMethod;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.CompilerTraps.Shared;

const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TRow = array of Integer;'#10'  TNames = TArray<string>;'#10 +
    '  TFixed = array[0..1] of Integer;'#10'implementation'#10 +
    'function A: TArray<string>;'#10'begin'#10'  X := 1;'#10'end;'#10 +
    'procedure B;'#10'begin'#10'  Run(procedure begin Y := 2; end);'#10'end;'#10'end.';

/// <summary>Erster Bezeichner AName im Baum; nil ohne.</summary>
function Ident(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (mFound = nil) and (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, AName) then
      begin
        mFound := ANode;
      end;
      Result := mFound = nil;
    end);
  Result := mFound;
end;

/// <summary>Gilt ATypeText über cSource als dynamisches Array?</summary>
function IsDynamic(const ATypeText: string): Boolean;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    mContext := Default(TRuleContext);
    mContext.Text := cSource;
    mContext.Tree := mTree;
    Result := IsDynamicArrayType(mContext, ATypeText);
  finally
    mTree.Free;
  end;
end;

{ TCompilerTrapHelperTests }

procedure TCompilerTrapHelperTests.WithoutUnitKeepsTypeArguments;
begin
  Assert.AreEqual('TBytes', WithoutUnit('System.SysUtils.TBytes'));
  Assert.AreEqual('TArray<System.TObject>', WithoutUnit('System.TArray<System.TObject>'));
  Assert.AreEqual('Integer', WithoutUnit('Integer'));
end;

procedure TCompilerTrapHelperTests.ResultTypeTextReadsTheHeader;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.AreEqual('TArray<string>', ResultTypeText(cSource, EnclosingRoutine(Ident(mTree, 'X'))));
    Assert.AreEqual('', ResultTypeText(cSource, EnclosingRoutine(Ident(mTree, 'Run'))));
  finally
    mTree.Free;
  end;
end;

procedure TCompilerTrapHelperTests.KnownArrayTypesAreDynamic;
begin
  Assert.IsTrue(IsDynamic('TArray<Integer>'));
  Assert.IsTrue(IsDynamic('array of string'));
  Assert.IsTrue(IsDynamic('System.SysUtils.TBytes'));
  Assert.IsFalse(IsDynamic('string'));
end;

procedure TCompilerTrapHelperTests.ArrayTypesOfTheFileAreDynamic;
begin
  Assert.IsTrue(IsDynamic('TRow'));
  Assert.IsTrue(IsDynamic('TNames'));
  Assert.IsFalse(IsDynamic('TFixed'), 'statisches Array');
  Assert.IsFalse(IsDynamic('TUnknown'));
end;

procedure TCompilerTrapHelperTests.EnclosingRoutineStopsAtAnonymousMethod;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.AreEqual('B', EnclosingRoutine(Ident(mTree, 'Run')).Name);
    Assert.IsNull(EnclosingRoutine(Ident(mTree, 'Y')));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCompilerTrapHelperTests);

end.
