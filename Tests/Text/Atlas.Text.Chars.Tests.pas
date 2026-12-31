unit Atlas.Text.Chars.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextCharsTests = class
  public
    [Test]
    procedure IdentCharUnicode;
    [Test]
    procedure AsciiIdentCharRejectsUmlaut;
    [Test]
    procedure IdentStartRejectsDigit;
    [Test]
    procedure CharAtOutsideIsNull;
    [Test]
    procedure IsDigitsNeedsOneDigit;
    [Test]
    procedure PastNextBehindChar;
    [Test]
    procedure RunEndStopsAtOtherChar;
    [Test]
    procedure IdentEndCountsUnicode;
    [Test]
    procedure AsciiIdentEndStopsAtUmlaut;
    [Test]
    procedure HexDigitValueBothCases;
    [Test]
    procedure StringBytesAndBom;
    [Test]
    procedure ReplaceAllInOrder;
    [Test]
    procedure ReplaceAllIgnoresAnUnpairedLastEntry;
    [Test]
    procedure IdentStartIncludesTheLetterBounds;
    [Test]
    procedure IdentCharIncludesTheDigitBounds;
    [Test]
    procedure AsciiIdentCharIncludesTheBounds;
    [Test]
    procedure CharAtFirstAndLast;
    [Test]
    procedure RunEndReachesTheEnd;
    /// <summary>Anfang und Ende mehrzeiliger Strings: Zahl der Hochkommas, Rest der Zeile, Einrückung.</summary>
    [Test]
    procedure MultiLineStringBounds;
    /// <summary>Strg+Rücktaste liefert unter Windows #127: kein Zeichen für ein Suchfeld.</summary>
    [Test]
    procedure TypedCharIsNoControlChar;
  end;

implementation

uses
  Atlas.Text.Chars;

{ TTextCharsTests }

procedure TTextCharsTests.TypedCharIsNoControlChar;
begin
  Assert.IsTrue(TTextChars.IsTyped(' '));
  Assert.IsTrue(TTextChars.IsTyped('~'));
  Assert.IsTrue(TTextChars.IsTyped('ä'));
  Assert.IsFalse(TTextChars.IsTyped(#8));
  Assert.IsFalse(TTextChars.IsTyped(#31));
  Assert.IsFalse(TTextChars.IsTyped(#127));
end;

procedure TTextCharsTests.IdentCharUnicode;
begin
  Assert.IsTrue(TTextChars.IsIdentChar('a'));
  Assert.IsTrue(TTextChars.IsIdentChar('Z'));
  Assert.IsTrue(TTextChars.IsIdentChar('_'));
  Assert.IsTrue(TTextChars.IsIdentChar('7'));
  Assert.IsTrue(TTextChars.IsIdentChar(#$00C4));
  Assert.IsTrue(TTextChars.IsIdentChar(#$0080));
  Assert.IsFalse(TTextChars.IsIdentChar('.'));
  Assert.IsFalse(TTextChars.IsIdentChar(' '));
  Assert.IsFalse(TTextChars.IsIdentChar('$'));
end;

procedure TTextCharsTests.AsciiIdentCharRejectsUmlaut;
begin
  Assert.IsTrue(TTextChars.IsAsciiIdentChar('a'));
  Assert.IsTrue(TTextChars.IsAsciiIdentChar('9'));
  Assert.IsTrue(TTextChars.IsAsciiIdentChar('_'));
  Assert.IsFalse(TTextChars.IsAsciiIdentChar(#$00E4));
  Assert.IsFalse(TTextChars.IsAsciiIdentChar('-'));
end;

procedure TTextCharsTests.IdentStartRejectsDigit;
begin
  Assert.IsFalse(TTextChars.IsIdentStart('1'));
  Assert.IsTrue(TTextChars.IsIdentStart('_'));
  Assert.IsTrue(TTextChars.IsIdentStart(#$00DC));
end;

procedure TTextCharsTests.CharAtOutsideIsNull;
begin
  Assert.AreEqual<Char>('b', TTextChars.CharAt('abc', 2));
  Assert.AreEqual<Char>(#0, TTextChars.CharAt('abc', 0));
  Assert.AreEqual<Char>(#0, TTextChars.CharAt('abc', 4));
  Assert.AreEqual<Char>(#0, TTextChars.CharAt('', 1));
end;

procedure TTextCharsTests.IsDigitsNeedsOneDigit;
begin
  Assert.IsTrue(TTextChars.IsDigits('0123456789'));
  Assert.IsFalse(TTextChars.IsDigits(''));
  Assert.IsFalse(TTextChars.IsDigits('12a'));
  Assert.IsFalse(TTextChars.IsDigits(' 1'));
  Assert.IsFalse(TTextChars.IsDigits('-1'));
end;

procedure TTextCharsTests.PastNextBehindChar;
begin
  Assert.AreEqual(5, TTextChars.PastNext('{ab} c', 1, '}'));
  Assert.AreEqual(5, TTextChars.PastNext('''ab'' c', 2, ''''));
  Assert.AreEqual(2, TTextChars.PastNext('}', 1, '}'));
  // Ohne Abschluss: Length + 2, wie hinter einem gedachten Zeichen hinter dem Text.
  Assert.AreEqual(6, TTextChars.PastNext('{abc', 1, '}'));
end;

procedure TTextCharsTests.RunEndStopsAtOtherChar;
begin
  Assert.AreEqual(3, TTextChars.RunEnd('12a', 1, ['0'..'9']));
  Assert.AreEqual(2, TTextChars.RunEnd('a  b', 2, ['x']));
  Assert.AreEqual(4, TTextChars.RunEnd('a  b', 2, [' ']));
  Assert.AreEqual(5, TTextChars.RunEnd('a  b', 5, [' ']));
end;

procedure TTextCharsTests.IdentEndCountsUnicode;
begin
  Assert.AreEqual(6, TTextChars.IdentEnd('ab'#$00E4'_1.x', 1));
  Assert.AreEqual(1, TTextChars.IdentEnd('.x', 1));
  Assert.AreEqual(5, TTextChars.IdentEnd('x.ab', 3));
end;

procedure TTextCharsTests.AsciiIdentEndStopsAtUmlaut;
begin
  Assert.AreEqual(3, TTextChars.AsciiIdentEnd('ab'#$00E4, 1));
  Assert.AreEqual(5, TTextChars.AsciiIdentEnd('$1_a', 2));
end;

procedure TTextCharsTests.HexDigitValueBothCases;
begin
  Assert.AreEqual(0, TTextChars.HexDigitValue('0'));
  Assert.AreEqual(9, TTextChars.HexDigitValue('9'));
  Assert.AreEqual(10, TTextChars.HexDigitValue('a'));
  Assert.AreEqual(15, TTextChars.HexDigitValue('F'));
  Assert.AreEqual(-1, TTextChars.HexDigitValue('g'));
end;

procedure TTextCharsTests.StringBytesAndBom;
begin
  Assert.AreEqual(Int64(0), TTextChars.StringBytes(''));
  Assert.AreEqual(Int64(12 + 4 * SizeOf(Char)), TTextChars.StringBytes('abc'));
  Assert.AreEqual(1, TTextChars.StartAfterBom('unit'));
  Assert.AreEqual(1, TTextChars.StartAfterBom(''));
  Assert.AreEqual(2, TTextChars.StartAfterBom(#$FEFF'unit'));
end;

procedure TTextCharsTests.ReplaceAllInOrder;
begin
  Assert.AreEqual('a%25b%0D%0Ac', TTextChars.ReplaceAll('a%b'#13#10'c', ['%', '%25', #13, '%0D', #10, '%0A']));
  // Paare gelten nacheinander: CR LF als Ganzes vor den Einzelzeichen.
  Assert.AreEqual('x y z', TTextChars.ReplaceAll('x'#13#10'y'#10'z', [#13#10, ' ', #13, ' ', #10, ' ']));
  Assert.AreEqual('&amp;lt;', TTextChars.ReplaceAll('&lt;', ['&', '&amp;']));
  Assert.AreEqual('abc', TTextChars.ReplaceAll('abc', []));
end;

// Die folgenden Tests schließen Lücken, die der Mutationslauf (Tools/Linux/Mutate-Fpc.py, #3990) gezeigt hat:
// Grenzen der Zeichenbereiche (>= statt >), erster und letzter Index, Lauf bis zum Textende.

procedure TTextCharsTests.ReplaceAllIgnoresAnUnpairedLastEntry;
begin
  Assert.AreEqual('xb', TTextChars.ReplaceAll('ab', ['a', 'x', 'b']));
end;

procedure TTextCharsTests.IdentStartIncludesTheLetterBounds;
begin
  Assert.IsTrue(TTextChars.IsIdentStart('A'));
  Assert.IsTrue(TTextChars.IsIdentStart('Z'));
  Assert.IsTrue(TTextChars.IsIdentStart('a'));
  Assert.IsTrue(TTextChars.IsIdentStart('z'));
  Assert.IsFalse(TTextChars.IsIdentStart('@'));
  Assert.IsFalse(TTextChars.IsIdentStart('['));
  Assert.IsFalse(TTextChars.IsIdentStart('`'));
  Assert.IsFalse(TTextChars.IsIdentStart('{'));
  Assert.IsFalse(TTextChars.IsIdentStart(#127));
end;

procedure TTextCharsTests.IdentCharIncludesTheDigitBounds;
begin
  Assert.IsTrue(TTextChars.IsIdentChar('0'));
  Assert.IsTrue(TTextChars.IsIdentChar('9'));
  Assert.IsFalse(TTextChars.IsIdentChar('/'));
  Assert.IsFalse(TTextChars.IsIdentChar(':'));
end;

procedure TTextCharsTests.AsciiIdentCharIncludesTheBounds;
var
  mChar: Char;
begin
  for mChar in 'AZaz09' do
  begin
    Assert.IsTrue(TTextChars.IsAsciiIdentChar(mChar), mChar);
  end;
  for mChar in '@[`{/:' do
  begin
    Assert.IsFalse(TTextChars.IsAsciiIdentChar(mChar), mChar);
  end;
end;

procedure TTextCharsTests.CharAtFirstAndLast;
begin
  Assert.AreEqual<Char>('a', TTextChars.CharAt('abc', 1));
  Assert.AreEqual<Char>('c', TTextChars.CharAt('abc', 3));
end;

procedure TTextCharsTests.RunEndReachesTheEnd;
begin
  Assert.AreEqual(4, TTextChars.RunEnd('a  ', 2, [' ']));
end;

procedure TTextCharsTests.MultiLineStringBounds;
begin
  Assert.AreEqual(3, TTextChars.MultiLineQuotes('S := '''''''#13#10'x', 6));
  Assert.AreEqual(5, TTextChars.MultiLineQuotes(''''''''''' '#9, 1));
  Assert.AreEqual(0, TTextChars.MultiLineQuotes('''''''a', 1), 'Text dahinter');
  Assert.AreEqual(0, TTextChars.MultiLineQuotes('''''''''', 1), 'gerade Zahl');
  Assert.AreEqual(0, TTextChars.MultiLineQuotes('''', 1));
  Assert.AreEqual(6, TTextChars.MultiLineEnd('  '''''';', 1, 3));
  Assert.AreEqual(7, TTextChars.MultiLineEnd('x'#13#10'''''''', 4, 3));
  Assert.AreEqual(0, TTextChars.MultiLineEnd('''''''', 1, 5));
  Assert.AreEqual(0, TTextChars.MultiLineEnd('a ''''''', 1, 3));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextCharsTests);

end.
