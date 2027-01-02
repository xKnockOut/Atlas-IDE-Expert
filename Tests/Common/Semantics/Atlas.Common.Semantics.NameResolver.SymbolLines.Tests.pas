unit Atlas.Common.Semantics.NameResolver.SymbolLines.Tests;

// Tests von TSymbolLines (#4336): Symbole je Zeile in Reihenfolge, mit Verzeichnis und ohne dasselbe Ergebnis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSymbolLinesTests = class
  public
    /// <summary>Mehrere Symbole einer Zeile aufsteigend, ein Name über zwei Zeilen in beiden; außerhalb nichts.
    /// </summary>
    [Test]
    procedure FindsSymbolsOfALine;
    /// <summary>Unit ohne Symbole und nicht gebautes Verzeichnis: nichts.</summary>
    [Test]
    procedure EmptyUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.SymbolLines,
  Atlas.Tests.RecordText;

procedure TSymbolLinesTests.FindsSymbolsOfALine;
var
  mUnit: TUnitIndex;
  mLines: TSymbolLines;
  mLine: Integer;
  mText: string;
begin
  mUnit := Default(TUnitIndex);
  SetLength(mUnit.Symbols, 4);
  mUnit.Symbols[0].SelectionRange := TTextRange.Create(3, 0, 3, 4);
  mUnit.Symbols[1].SelectionRange := TTextRange.Create(1, 2, 1, 5);
  mUnit.Symbols[2].SelectionRange := TTextRange.Create(3, 6, 3, 9);
  mUnit.Symbols[3].SelectionRange := TTextRange.Create(3, 11, 4, 2);
  mLines := TSymbolLines.Build(mUnit);
  Assert.IsTrue(mLines.Built);
  mText := '';
  for mLine := -1 to 6 do
  begin
    mText := mText + TRecordText.Ints(mLines.OnLine(mLine)) + '|';
    Assert.AreEqual(TRecordText.Ints(mLines.OnLine(mLine)), TRecordText.Ints(TSymbolLines.Scan(mUnit, mLine)),
      IntToStr(mLine));
  end;
  Assert.AreEqual('||1||0,2,3|3|||', mText);
end;

procedure TSymbolLinesTests.EmptyUnit;
var
  mLines: TSymbolLines;
begin
  mLines := Default(TSymbolLines);
  Assert.IsFalse(mLines.Built);
  Assert.AreEqual('', TRecordText.Ints(mLines.OnLine(0)));
  mLines := TSymbolLines.Build(Default(TUnitIndex));
  Assert.IsTrue(mLines.Built);
  Assert.AreEqual('', TRecordText.Ints(mLines.OnLine(0)));
end;

initialization
  TDUnitX.RegisterTestFixture(TSymbolLinesTests);

end.
