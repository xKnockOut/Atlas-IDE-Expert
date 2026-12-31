unit Rules.Internals.Builtin.Ownership.NewObjects.Tests;

// Tests der Erkennung neuer Objekte ohne Besitzer: Konstruktoraufruf, bekannte Klassen, Records und Komponenten mit
// und ohne Owner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TNewObjectsTests = class
  public
    [Test]
    procedure ReadsConstructorCall;
    [Test]
    procedure OtherValuesAreNoConstructorCall;
    [Test]
    procedure ReadsDeclaredTypeAndInlineValue;
    [Test]
    procedure KnownClassesWithoutOwnerAreLost;
    [Test]
    procedure RecordsAndUnknownTypesAreNotLost;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.Ownership.NewObjects;

const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TRec = record'#10'  end;'#10'implementation'#10 +
    'procedure A;'#10'begin'#10'  B := TStringList.Create;'#10'  C := TButton.Create(Self);'#10'  D := Load(1);'#10 +
    '  E := TRec.Create;'#10'  F := TUnknown.Create;'#10'  G := TStringList.Create(Owner);'#10 +
    '  var V: TStringList := TStringList.Create;'#10'  var W: Integer;'#10'end;'#10'end.';

/// <summary>Wert der Zuweisung an AName; nil ohne.</summary>
function ValueOf(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and SameText(ANode[0].Name, AName) then
      begin
        mFound := ANode[1];
      end;
      Result := mFound = nil;
    end);
  Result := mFound;
end;

/// <summary>Inline-Variable AName; nil ohne.</summary>
function InlineVar(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind = TSyntaxKind.InlineVar) and SameText(ANode.Name, AName) then
      begin
        mFound := ANode;
      end;
      Result := mFound = nil;
    end);
  Result := mFound;
end;

/// <summary>Bleibt das Objekt aus der Zuweisung an AName ohne Besitzer (ohne Symbolindex)?</summary>
function IsLost(const AName: string): Boolean;
var
  mTree: TSyntaxTree;
  mAncestry: TAncestry;
  mCall: TConstructorCall;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    mAncestry := TAncestry.Create(nil, Default(TUnitIndex));
    try
      Result := ConstructorCall(ValueOf(mTree, AName), mCall) and
        TOwnerlessObjects.Create(mTree.Root, mAncestry).IsLost(mCall);
    finally
      mAncestry.Free;
    end;
  finally
    mTree.Free;
  end;
end;

{ TNewObjectsTests }

procedure TNewObjectsTests.ReadsConstructorCall;
var
  mTree: TSyntaxTree;
  mCall: TConstructorCall;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.IsTrue(ConstructorCall(ValueOf(mTree, 'B'), mCall));
    Assert.AreEqual('TStringList', mCall.ClassName);
    Assert.IsFalse(mCall.HasArguments);
    Assert.IsTrue(ConstructorCall(ValueOf(mTree, 'C'), mCall));
    Assert.AreEqual('TButton', mCall.ClassName);
    Assert.IsTrue(mCall.HasArguments);
    Assert.AreEqual('Self', mCall.FirstArgument);
  finally
    mTree.Free;
  end;
end;

procedure TNewObjectsTests.OtherValuesAreNoConstructorCall;
var
  mTree: TSyntaxTree;
  mCall: TConstructorCall;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.IsFalse(ConstructorCall(ValueOf(mTree, 'D'), mCall));
    Assert.IsFalse(ConstructorCall(nil, mCall));
  finally
    mTree.Free;
  end;
end;

procedure TNewObjectsTests.ReadsDeclaredTypeAndInlineValue;
var
  mTree: TSyntaxTree;
  mCall: TConstructorCall;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    Assert.AreEqual('TStringList', DeclaredType(InlineVar(mTree, 'V')));
    Assert.IsTrue(ConstructorCall(InlineValue(InlineVar(mTree, 'V')), mCall));
    Assert.IsNull(InlineValue(InlineVar(mTree, 'W')));
  finally
    mTree.Free;
  end;
end;

procedure TNewObjectsTests.KnownClassesWithoutOwnerAreLost;
begin
  Assert.IsTrue(IsLost('B'));
  Assert.IsFalse(IsLost('G'), 'Owner als Argument');
end;

procedure TNewObjectsTests.RecordsAndUnknownTypesAreNotLost;
begin
  Assert.IsFalse(IsLost('E'), 'Record der Datei');
  Assert.IsFalse(IsLost('F'), 'unbekannte Klasse');
end;

initialization
  TDUnitX.RegisterTestFixture(TNewObjectsTests);

end.
