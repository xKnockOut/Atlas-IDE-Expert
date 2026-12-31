unit Atlas.Common.Pascal.LocalVariables.Tests;

// Typ lokaler Variablen und innerste Routine um eine Zeile (#42, #489).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLocalVariablesTests = class
  public
    [Test]
    procedure FindsVarSectionAndInlineVariable;
    [Test]
    procedure IgnoresFieldsLaterAndNestedDeclarations;
    [Test]
    procedure FindsInnermostRoutine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.LocalVariables;

const
  cSource =
    'procedure Aussen;'#10 +            // 0
    'var'#10 +
    '  Liste, Zweite: TStringList;'#10 + // 2
    '  procedure Innen;'#10 +
    '  var'#10 +
    '    Eigene: TBitmap;'#10 +          // 5
    '  begin'#10 +
    '    Eigene := nil;'#10 +            // 7
    '  end;'#10 +
    'begin'#10 +
    '  Liste := nil;'#10 +               // 10
    '  var Spaet: TObject := nil;'#10 +
    '  Spaet := nil;'#10 +               // 12
    'end;'#10;

/// <summary>Typ von AName, gesucht aus Zeile ALine; „-“, wenn AName dort nicht lokal ist.</summary>
function TypeAt(const AName: string; ALine: Integer): string;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    if not TLocalVariables.TypeOf(mTree, cSource, AName, ALine, Result) then
    begin
      Result := '-';
    end;
  finally
    mTree.Free;
  end;
end;

{ TLocalVariablesTests }

procedure TLocalVariablesTests.FindsVarSectionAndInlineVariable;
begin
  Assert.AreEqual('TStringList', TypeAt('Liste', 10));
  Assert.AreEqual('TStringList', TypeAt('zweite', 10));
  Assert.AreEqual('TObject', TypeAt('Spaet', 12));
  Assert.AreEqual('TBitmap', TypeAt('Eigene', 7));
end;

procedure TLocalVariablesTests.IgnoresFieldsLaterAndNestedDeclarations;
begin
  Assert.AreEqual('-', TypeAt('FListe', 10));
  Assert.AreEqual('-', TypeAt('Spaet', 10));
  Assert.AreEqual('-', TypeAt('Eigene', 10));
  Assert.AreEqual('-', TypeAt('Liste', 2));
end;

procedure TLocalVariablesTests.FindsInnermostRoutine;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.AreEqual(3, TLocalVariables.RoutineAt(mTree.Root, 7).StartPos.Line);
    Assert.AreEqual(0, TLocalVariables.RoutineAt(mTree.Root, 10).StartPos.Line);
    Assert.IsTrue(TLocalVariables.RoutineAt(mTree.Root, 2) = nil);
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLocalVariablesTests);

end.
