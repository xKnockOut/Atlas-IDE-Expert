unit Rules.Internals.Builtin.RoutineScans.Tests;

// Tests der gemeinsamen Suchen in der Routine (#3397, #3398): Prüfung davor, Routine um einen Knoten, try mit except.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineScansTests = class
  public
    [Test]
    procedure AnyBeforeSeesOnlyEarlierNodes;
    [Test]
    procedure AnyBeforeStaysInsideTheRoutine;
    [Test]
    procedure RoutineOfFindsTheEnclosingRoutine;
    [Test]
    procedure TryWithExceptCatches;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TreeCache,
  Rules.Internals.Builtin.RoutineScans;

const
  cSource =
    'unit U;'#10'interface'#10'implementation'#10 +
    'procedure A;'#10'begin'#10'  if Assigned(X) then'#10'    Y := 1;'#10'  Z := 2;'#10 +
    '  try'#10'    P := 1;'#10'  except'#10'    Q := 2;'#10'  end;'#10 +
    '  try'#10'    R := 1;'#10'  finally'#10'    S := 2;'#10'  end;'#10'end;'#10 +
    'procedure B;'#10'begin'#10'  W := 3;'#10'end;'#10'end.';

/// <summary>Erster Bezeichner namens AName im Baum.</summary>
function Ident(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in TSyntaxNodes.OfKinds(ATree.Root, [TSyntaxKind.Identifier]) do
  begin
    if SameText(mNode.Name, AName) then
    begin
      Exit(mNode);
    end;
  end;
end;

{ TRoutineScansTests }

procedure TRoutineScansTests.AnyBeforeSeesOnlyEarlierNodes;
var
  mTree: TSyntaxTree;
  mAssigned, mQ: TRoutineNodeTest;
begin
  mAssigned :=
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.Kind = TSyntaxKind.Call) and SameText(ANode[0].Name, 'Assigned');
    end;
  mQ :=
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, 'Q');
    end;
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    // Z und Y stehen hinter Assigned(X); X ist Argument davon, der Aufruf beginnt vor dem Knoten. Q steht hinter Z.
    Assert.IsTrue(TRoutineScans.AnyBefore(Ident(mTree, 'Z'), mTree.Root, mAssigned));
    Assert.IsTrue(TRoutineScans.AnyBefore(Ident(mTree, 'Y'), mTree.Root, mAssigned));
    Assert.IsTrue(TRoutineScans.AnyBefore(Ident(mTree, 'X'), mTree.Root, mAssigned));
    Assert.IsFalse(TRoutineScans.AnyBefore(Ident(mTree, 'Assigned'), mTree.Root, mAssigned), 'der Aufruf selbst');
    Assert.IsFalse(TRoutineScans.AnyBefore(Ident(mTree, 'Z'), mTree.Root, mQ));
    Assert.IsTrue(TRoutineScans.AnyBefore(Ident(mTree, 'S'), mTree.Root, mQ));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineScansTests.AnyBeforeStaysInsideTheRoutine;
var
  mTree: TSyntaxTree;
  mAssigned: TRoutineNodeTest;
begin
  mAssigned :=
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.Kind = TSyntaxKind.Call) and SameText(ANode[0].Name, 'Assigned');
    end;
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    // W steht in der Routine B: Assigned(X) aus A zählt nicht.
    Assert.IsFalse(TRoutineScans.AnyBefore(Ident(mTree, 'W'), mTree.Root, mAssigned));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineScansTests.RoutineOfFindsTheEnclosingRoutine;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.AreEqual('A', TRoutineScans.RoutineOf(Ident(mTree, 'Z')).Name);
    Assert.AreEqual('B', TRoutineScans.RoutineOf(Ident(mTree, 'W')).Name);
    Assert.IsNull(TRoutineScans.RoutineOf(mTree.Root));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineScansTests.TryWithExceptCatches;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.IsTrue(TRoutineScans.InCatchingTry(Ident(mTree, 'P')), 'try-Teil mit except');
    Assert.IsFalse(TRoutineScans.InCatchingTry(Ident(mTree, 'Q')), 'except-Teil');
    Assert.IsFalse(TRoutineScans.InCatchingTry(Ident(mTree, 'R')), 'try-Teil mit finally');
    Assert.IsFalse(TRoutineScans.InCatchingTry(Ident(mTree, 'S')), 'finally-Teil');
    Assert.IsFalse(TRoutineScans.InCatchingTry(Ident(mTree, 'Z')), 'außerhalb');
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRoutineScansTests);

end.
