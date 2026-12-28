unit Atlas.Vcl.Controls.ListView.Sort.Tests;

// Vergleich beim Sortieren per Spaltenkopf (#3878): Ziffernfolgen als Zahlen,
// Zahlen mit Einheit als Werte (Größen in Bytes), Zahlen vor Text, stabile
// Reihenfolge der Zeilen einer Datenquelle (virtuelle Listen).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasListSortTests = class
  public
    [Test]
    procedure CompareNaturalTreatsDigitsAsNumbers;
    [Test]
    procedure TryParseQuantityReadsNumbersWithUnits;
    [Test]
    procedure CompareCellTextsSortsSizesByBytes;
    [Test]
    procedure SortedOrderForVirtualSources;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Vcl.Controls.ListView.Sort;

procedure TAtlasListSortTests.CompareNaturalTreatsDigitsAsNumbers;
begin
  Assert.IsTrue(TAtlasListSort.CompareNatural('9 %', '15 %') < 0, '9 vor 15');
  Assert.IsTrue(TAtlasListSort.CompareNatural('2533 / 16000', '1245 / 16000') > 0, '2533 nach 1245');
  Assert.IsTrue(TAtlasListSort.CompareNatural('Datei2', 'datei10') < 0, 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual(0, TAtlasListSort.CompareNatural('007', '7'), 'führende Nullen');
  Assert.IsTrue(TAtlasListSort.CompareNatural('abc', 'abcd') < 0, 'kürzer zuerst');
  Assert.IsTrue(TAtlasListSort.CompareNatural('', 'a') < 0, 'leer zuerst');
end;

procedure TAtlasListSortTests.TryParseQuantityReadsNumbersWithUnits;
var
  mValue: Double;
begin
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('1,7 MB', mValue), 'MB');
  Assert.AreEqual(Double(1.7 * 1048576), mValue, 1, 'MB in Bytes');
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('454 KB', mValue), 'KB');
  Assert.AreEqual(Double(454 * 1024), mValue, 0.5);
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('12 ms', mValue), 'ms');
  Assert.AreEqual(Double(0.012), mValue, 0.0000001);
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('-3', mValue), 'negativ');
  Assert.AreEqual(Double(-3), mValue, 0);
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('9 %', mValue), 'Prozent');
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('1.5', mValue), 'Punkt');
  Assert.AreEqual(Double(1.5), mValue, 0);
  Assert.IsFalse(TAtlasListSort.TryParseQuantity('Datei2', mValue), 'Text');
  Assert.IsFalse(TAtlasListSort.TryParseQuantity('2533 / 16000', mValue), 'Bruch');
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('1.234.567', mValue), 'Tausenderpunkte');
  Assert.AreEqual(Double(1234567), mValue, 0);
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('1.234,5 KB', mValue), 'deutsch mit Tausenderpunkt');
  Assert.AreEqual(Double(1234.5 * 1024), mValue, 0.001);
  Assert.IsTrue(TAtlasListSort.TryParseQuantity('1,234.5 KB', mValue), 'englisch mit Tausenderkomma');
  Assert.AreEqual(Double(1234.5 * 1024), mValue, 0.001);
  Assert.IsFalse(TAtlasListSort.TryParseQuantity('1,2,3.4.5', mValue), 'Dezimaltrenner doppelt');
  Assert.IsFalse(TAtlasListSort.TryParseQuantity('', mValue), 'leer');
  Assert.IsFalse(TAtlasListSort.TryParseQuantity('3,', mValue), 'endet auf Trennzeichen');
end;

procedure TAtlasListSortTests.CompareCellTextsSortsSizesByBytes;
begin
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('454 KB', '1,7 MB') < 0, 'KB vor MB');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('1,15', '1,7') < 0, 'Dezimalstellen als Wert');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('-5', '3') < 0, 'negativ zuerst');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('Beta', 'alpha') > 0, 'Text ohne Groß-/Kleinschreibung');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('Datei2', 'Datei10') < 0, 'natürlich');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('1.234,5 KB', '999,0 KB') > 0, 'Tausenderpunkt (de)');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('1,234.5 KB', '999.0 KB') > 0, 'Tausenderkomma (en)');
  // Zahlen vor Text, auch wenn der Text natürlich davor käme: transitiv.
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('10', '1a') < 0, 'Zahl vor Text');
  Assert.IsTrue(TAtlasListSort.CompareCellTexts('1a', '2') > 0, 'Text nach Zahl');
end;

procedure TAtlasListSortTests.SortedOrderForVirtualSources;
const
  cCells: array[0..3] of string = ('1,7 MB', '454 KB', '454 KB', '2 KB');
var
  mOrder: TArray<Integer>;
  mCell: TAtlasCellText;
begin
  mCell :=
    function(ARow, AColumn: Integer): string
    begin
      Result := cCells[ARow];
    end;
  mOrder := TAtlasListSort.SortedOrder(4, mCell, 0, False);
  Assert.AreEqual('3,1,2,0', Format('%d,%d,%d,%d', [mOrder[0], mOrder[1], mOrder[2], mOrder[3]]), 'aufsteigend');
  mOrder := TAtlasListSort.SortedOrder(4, mCell, 0, True);
  Assert.AreEqual('0,1,2,3', Format('%d,%d,%d,%d', [mOrder[0], mOrder[1], mOrder[2], mOrder[3]]),
    'absteigend, Gleichstand stabil');
  Assert.AreEqual(0, Integer(Length(TAtlasListSort.SortedOrder(0, mCell, 0, False))), 'leer');
  mOrder := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListSortTests);

end.
