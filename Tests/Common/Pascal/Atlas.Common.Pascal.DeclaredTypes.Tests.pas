unit Atlas.Common.Pascal.DeclaredTypes.Tests;

// Deklarierte Typen ohne Namensauflösung: Felder einer Klasse, auch hinter var und class var (#4631).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDeclaredTypesTests = class
  public
    /// <summary>Felder hinter "var" und "class var" gehören zur Klasse wie die übrigen.</summary>
    [Test]
    procedure FieldsBehindVarBelongToTheClass;
    /// <summary>In einer Methode gelten sie ohne Qualifizierung.</summary>
    [Test]
    procedure FieldsBehindVarApplyInMethods;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.SyntaxTree;

const
  cSource =
    'unit U;'#10 +                       // 0
    'interface'#10 +                     // 1
    'type'#10 +                          // 2
    '  TKunde = class'#10 +              // 3
    '    FAlt: string;'#10 +             // 4
    '  private'#10 +                     // 5
    '    var'#10 +                       // 6
    '      FZahl, FMenge: Int64;'#10 +   // 7
    '    class var'#10 +                 // 8
    '      FAnzahl: Word;'#10 +          // 9
    '    procedure Run;'#10 +            // 10
    '  end;'#10 +                        // 11
    'implementation'#10 +                // 12
    'procedure TKunde.Run;'#10 +         // 13
    'begin'#10 +                         // 14
    '  FZahl := 1;'#10 +                 // 15
    'end;'#10 +                          // 16
    'end.'#10;

{ TDeclaredTypesTests }

procedure TDeclaredTypesTests.FieldsBehindVarBelongToTheClass;
var
  mTree: TSyntaxTree;
  mTypes: TDeclaredTypes;
  mType: string;
begin
  mTypes := nil;
  mTree := TPascalParser.Parse(cSource);
  try
    mTypes := TDeclaredTypes.Create(mTree, cSource);
    Assert.IsTrue(mTypes.FieldType('TKunde', 'FAlt', mType));
    Assert.AreEqual('string', mType);
    Assert.IsTrue(mTypes.FieldType('TKunde', 'FMenge', mType));
    Assert.AreEqual('Int64', mType);
    Assert.IsTrue(mTypes.FieldType('TKunde', 'FAnzahl', mType));
    Assert.AreEqual('Word', mType);
  finally
    mTypes.Free;
    mTree.Free;
  end;
end;

procedure TDeclaredTypesTests.FieldsBehindVarApplyInMethods;
var
  mTree: TSyntaxTree;
  mTypes: TDeclaredTypes;
begin
  mTypes := nil;
  mTree := TPascalParser.Parse(cSource);
  try
    mTypes := TDeclaredTypes.Create(mTree, cSource);
    Assert.AreEqual('Int64', mTypes.DeclaredType('FZahl', TTextPosition.Create(15, 2)));
    Assert.AreEqual('string', mTypes.DeclaredType('FAlt', TTextPosition.Create(15, 2)));
  finally
    mTypes.Free;
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDeclaredTypesTests);

end.
