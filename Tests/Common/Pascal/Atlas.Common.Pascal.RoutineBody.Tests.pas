unit Atlas.Common.Pascal.RoutineBody.Tests;

// Gemeinsame Bausteine der Refactorings im Rumpf einer Routine: Zeile, vor der eine neue Routine entsteht (#4538).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineBodyTests = class
  public
    [Test]
    procedure InsertLineIsAboveTheComments;
    [Test]
    procedure InsertLineIsNeverInsideAComment;
    [Test]
    procedure InsertLineStopsAtCodeAndDirectives;
  end;

implementation

uses
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.SyntaxTree;

const
  cRoutine = 'procedure Lauf;'#10'begin'#10'end;'#10'end.'#10;

/// <summary>Einfügezeile vor cRoutine, wenn AAbove direkt darüber steht (ab Zeile 3).</summary>
function InsertLine(const AAbove: string): Integer;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  mText := 'unit U;'#10'interface'#10'implementation'#10 + AAbove + cRoutine;
  mTree := TPascalParser.Parse(mText);
  try
    Result := TRoutineBody.RoutineInsertLine(mText, TRoutineBody.RoutineAt(mTree, Pos('begin', mText)));
  finally
    mTree.Free;
  end;
end;

{ TRoutineBodyTests }

procedure TRoutineBodyTests.InsertLineIsAboveTheComments;
begin
  Assert.AreEqual(3, InsertLine(''));
  Assert.AreEqual(3, InsertLine('/// <summary>Kurz.</summary>'#10'// mehr'#10));
  Assert.AreEqual(3, InsertLine('{ eine Zeile }'#10));
  Assert.AreEqual(3, InsertLine('{ zwei'#10'  Zeilen }'#10));
  // Eine Leerzeile trennt.
  Assert.AreEqual(5, InsertLine('// für etwas anderes'#10#10));
end;

procedure TRoutineBodyTests.InsertLineIsNeverInsideAComment;
begin
  Assert.AreEqual(3, InsertLine('{ drei'#10'  oder mehr'#10'  Zeilen }'#10));
  Assert.AreEqual(3, InsertLine('{'#10'  mit { und'#10#10'  Leerzeile'#10'}'#10));
  Assert.AreEqual(3, InsertLine('(* drei'#10'  oder mehr'#10'  Zeilen *)'#10));
  Assert.AreEqual(3, InsertLine('// davor'#10'{ drei'#10'  oder mehr'#10'  Zeilen }'#10'// danach'#10));
end;

procedure TRoutineBodyTests.InsertLineStopsAtCodeAndDirectives;
begin
  Assert.AreEqual(4, InsertLine('{$R+}'#10));
  Assert.AreEqual(4, InsertLine('{ x } var A: Integer;'#10));
  Assert.AreEqual(4, InsertLine('var A: Integer; // Feld'#10));
  // Der Kommentar beginnt hinter Code: Davor passt keine Routine, darin auch nicht.
  Assert.AreEqual(6, InsertLine('var A: Integer; { drei'#10'  oder mehr'#10'  Zeilen }'#10));
end;

initialization
  TDUnitX.RegisterTestFixture(TRoutineBodyTests);

end.
