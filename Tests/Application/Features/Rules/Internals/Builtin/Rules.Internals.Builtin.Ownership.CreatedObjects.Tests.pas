unit Rules.Internals.Builtin.Ownership.CreatedObjects.Tests;

// Tests der gemeinsamen Bausteine für neu erzeugte Objekte in Sammlungen (#3837): Erzeugung ohne Owner, Weitergabe,
// lokale Variablen, Freigaben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCreatedObjectsTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CreateAccessNeedsTypeName;
    [Test]
    procedure PassedOnForms;
    [Test]
    procedure LocalVariablesAndFrees;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Rules.Internals.Builtin.Ownership.CreatedObjects;

/// <summary>Findet in ANode den ersten Knoten der Art AKind mit dem Namen AName (leer: jeder).</summary>
function Find(ANode: TSyntaxNode; AKind: TSyntaxKind; const AName: string): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  if (ANode.Kind = AKind) and ((AName = '') or SameText(ANode.Name, AName)) then
  begin
    Exit(ANode);
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    Result := Find(ANode[mIndex], AKind, AName);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
end;

var
  GTrees: TObjectList<TSyntaxTree>;

/// <summary>Wurzel des Beispiels; der Baum gehört der Liste und wird im TearDown freigegeben.</summary>
function Tree(const ABody: string): TSyntaxNode;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse('unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10 +
    '  Liste: TList;'#10'begin'#10 + ABody + 'end;'#10'end.');
  if GTrees = nil then
  begin
    GTrees := TObjectList<TSyntaxTree>.Create(True);
  end;
  GTrees.Add(mTree);
  Result := mTree.Root;
end;

{ TCreatedObjectsTests }

procedure TCreatedObjectsTests.TearDown;
begin
  FreeAndNil(GTrees);
end;

procedure TCreatedObjectsTests.CreateAccessNeedsTypeName;
var
  mRoot: TSyntaxNode;
begin
  mRoot := Tree('  Liste := TList.Create;'#10'  Liste.Clear;'#10);
  Assert.IsTrue(TCreatedObjects.IsCreateAccess(Find(mRoot, TSyntaxKind.MemberAccess, 'Create')));
  Assert.IsFalse(TCreatedObjects.IsCreateAccess(Find(mRoot, TSyntaxKind.MemberAccess, 'Clear')));
end;

procedure TCreatedObjectsTests.PassedOnForms;
var
  mRoot, mList: TSyntaxNode;
begin
  mRoot := Tree('  Uebergeben(Liste);'#10);
  mList := Find(Find(mRoot, TSyntaxKind.Call, 'Uebergeben'), TSyntaxKind.Identifier, 'Liste');
  Assert.IsTrue(TCreatedObjects.IsPassedOn(mList));
  mRoot := Tree('  Andere := Liste;'#10);
  Assert.IsTrue(TCreatedObjects.IsPassedOn(Find(Find(mRoot, TSyntaxKind.AssignStatement, ''), TSyntaxKind.Identifier,
    'Liste')));
  mRoot := Tree('  Liste := Fabrik;'#10);
  Assert.IsFalse(TCreatedObjects.IsPassedOn(Find(Find(mRoot, TSyntaxKind.AssignStatement, ''), TSyntaxKind.Identifier,
    'Liste')));
  mRoot := Tree('  FreeAndNil(Liste);'#10);
  Assert.IsFalse(TCreatedObjects.IsPassedOn(Find(mRoot, TSyntaxKind.Identifier, 'Liste')));
end;

procedure TCreatedObjectsTests.LocalVariablesAndFrees;
var
  mRoutine: TSyntaxNode;
begin
  mRoutine := Find(Tree('  Liste.Free;'#10), TSyntaxKind.RoutineDecl, '');
  Assert.IsTrue(TCreatedObjects.IsLocalVariable(mRoutine, 'liste'));
  Assert.IsFalse(TCreatedObjects.IsLocalVariable(mRoutine, 'Andere'));
  Assert.IsTrue(TCreatedObjects.ContainsFree(mRoutine));
  Assert.IsFalse(TCreatedObjects.ContainsFree(Find(Tree('  Liste.Clear;'#10), TSyntaxKind.RoutineDecl, '')));
end;

end.
