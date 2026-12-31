unit Rules.Internals.Builtin.Fixes.Shared.Tests;

// Tests der gemeinsamen Hilfen für zeilenweise Korrekturen mehrerer Regelfamilien (#3986).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFixesSharedTests = class
  public
    [Test]
    procedure StatementAloneOnItsLines;
    [Test]
    procedure StatementSharingALineIsNotAlone;
    [Test]
    procedure StatementOnLastLineIsNotAlone;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.Parser,
  Rules.Internals.Builtin.Fixes.Shared;

/// <summary>Steht die AIndex-te Zuweisung in AText allein auf ihren Zeilen? ALastLine: die Zeilen enden mit der
/// letzten Zeile der Zuweisung.</summary>
function AloneAt(const AText: string; AIndex: Integer; ALastLine: Boolean = False): Boolean;
var
  mTree: TSyntaxTree;
  mStatement: TSyntaxNode;
  mLines: TArray<string>;
begin
  mTree := TPascalParser.Parse(AText);
  try
    mStatement := TSyntaxNodes.OfKind(mTree.Root, TSyntaxKind.AssignStatement)[AIndex];
    mLines := AText.Split([#10]);
    if ALastLine then
    begin
      SetLength(mLines, mStatement.EndPos.Line + 1);
    end;
    Result := StatementOnOwnLines(mLines, mStatement);
  finally
    mTree.Free;
  end;
end;

/// <summary>Unit mit "procedure P" und dem Rumpf ABody.</summary>
function Body(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

{ TFixesSharedTests }

procedure TFixesSharedTests.StatementAloneOnItsLines;
begin
  Assert.IsTrue(AloneAt(Body('  X := 1;'#10'  Y :='#10'    2;'), 0));
  Assert.IsTrue(AloneAt(Body('  X := 1;'#10'  Y :='#10'    2;'), 1));
  Assert.IsTrue(AloneAt(Body('  X := 1 ;  '), 0));
end;

procedure TFixesSharedTests.StatementSharingALineIsNotAlone;
begin
  Assert.IsFalse(AloneAt(Body('  X := 1; Y := 2;'), 0));
  Assert.IsFalse(AloneAt(Body('  X := 1; Y := 2;'), 1));
  Assert.IsFalse(AloneAt(Body('  X := 1; // eins'), 0));
end;

procedure TFixesSharedTests.StatementOnLastLineIsNotAlone;
begin
  Assert.IsTrue(AloneAt(Body('  X := 1;'), 0));
  Assert.IsFalse(AloneAt(Body('  X := 1;'), 0, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TFixesSharedTests);

end.
