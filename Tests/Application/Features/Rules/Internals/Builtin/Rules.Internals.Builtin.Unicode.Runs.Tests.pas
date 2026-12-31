unit Rules.Internals.Builtin.Unicode.Runs.Tests;

// Tests der Läufe auffälliger Zeichen: Codes ohne Wiederholung, Bereich vom ersten Zeichen bis hinter das letzte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnicodeRunsTests = class
  public
    [Test]
    procedure CodesNameEachCharacterOnce;
    [Test]
    procedure RangeEndsBehindTheLastCharacter;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Rules.Internals.Builtin.Unicode.Runs;

/// <summary>Lauf aus ACodes in Zeile 2 ab Spalte 4, ein Zeichen je Spalte.</summary>
function RunWith(const ACodes: array of Integer): TRun;
var
  mIndex: Integer;
begin
  Result := Default(TRun);
  SetLength(Result.Hits, Length(ACodes));
  for mIndex := 0 to High(ACodes) do
  begin
    Result.Hits[mIndex].Code := ACodes[mIndex];
    Result.Hits[mIndex].Pos := TTextPosition.Create(2, 4 + mIndex);
  end;
  Result.EndPos := TTextPosition.Create(2, 4 + Length(ACodes));
end;

{ TUnicodeRunsTests }

procedure TUnicodeRunsTests.CodesNameEachCharacterOnce;
begin
  Assert.AreEqual('U+200B', RunCodes(RunWith([$200B])));
  Assert.IsTrue(Pos('U+200B, U+200C', RunCodes(RunWith([$200B, $200C, $200B]))) > 0);
end;

procedure TUnicodeRunsTests.RangeEndsBehindTheLastCharacter;
var
  mRange: TTextRange;
begin
  mRange := RunRange(RunWith([$200B, $200C]));
  Assert.AreEqual(2, mRange.StartPos.Line);
  Assert.AreEqual(4, mRange.StartPos.Character);
  Assert.AreEqual(6, mRange.EndPos.Character);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnicodeRunsTests);

end.
