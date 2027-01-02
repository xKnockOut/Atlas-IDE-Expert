unit Atlas.Common.History.Internals.GitRegex.Tests;

// Tests der Übersetzung regulärer Ausdrücke (PCRE) für git (POSIX-ERE) in der Suche im Verlauf (#2289).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TGitRegexTests = class
  private
    /// <summary>Übersetzung von APattern mit „CR“ und „TAB“ statt der Zeichen; „!“ mit der Stelle, wenn sie
    /// scheitert.</summary>
    function Translated(const APattern: string): string;
  public
    [Test]
    [TestCase('unverändert', 'Queue\(nil;Queue\(nil', ';')]
    [TestCase('GNU-Erweiterungen', '\bFoo\W\s*\w+\B;\bFoo\W\s*\w+\B', ';')]
    [TestCase('Ziffern', '\d{4};[0-9]{4}', ';')]
    [TestCase('keine Ziffer', '\D+;[^0-9]+', ';')]
    [TestCase('Tabulator', 'a\tb;aTABb', ';')]
    [TestCase('Anfang und Ende', '\AFoo\z;^FooCR?$', ';')]
    [TestCase('wörtliche Satzzeichen', '\.\/\-\"\<;\./-"<', ';')]
    procedure TranslatesEscapes(const APattern, AExpected: string);
    /// <summary>git sieht den Wagenrücklauf am Zeilenende, die Suchleiste nicht.</summary>
    [Test]
    procedure LineEndAllowsCarriageReturn;
    [Test]
    [TestCase('ohne Nummer', '(?:a|b);(a|b)', ';')]
    [TestCase('verschiebt Rückverweise', '(?:a)(b)\1;(a)(b)\2', ';')]
    [TestCase('Rückverweis bleibt', '(a)\1;(a)\1', ';')]
    procedure TranslatesGroups(const APattern, AExpected: string);
    [Test]
    [TestCase('träge', 'a.*?b+?c??;a.*b+c?', ';')]
    [TestCase('träge mit Anzahl', 'a{2,3}?;a{2,3}', ';')]
    [TestCase('Klammer als Zeichen', '{\$IFDEF.*};\{\$IFDEF.*\}', ';')]
    [TestCase('keine Menge', 'a{,b;a\{,b', ';')]
    procedure TranslatesQuantifiersAndBraces(const APattern, AExpected: string);
    [Test]
    [TestCase('Bereich', '[a-z_];[a-z_]', ';')]
    [TestCase('Ziffern', '[\d_]+;[0-9_]+', ';')]
    [TestCase('Mengen', '[\w\s.];[[:alnum:]_[:space:].]', ';')]
    [TestCase('POSIX-Klasse', '[[:alpha:]x];[[:alpha:]x]', ';')]
    [TestCase('Klammern', '[\]\[a];[]a[]', ';')]
    [TestCase('schließende vorn', '[]a];[]a]', ';')]
    [TestCase('Rückstrich', '[\\a];[\a]', ';')]
    [TestCase('Bindestrich', '[\-+a];[+a-]', ';')]
    [TestCase('nur Dach', '[\^];\^', ';')]
    [TestCase('Dach und Bindestrich', '[\^-];[-^]', ';')]
    [TestCase('Dach hinten', '[a^];[a^]', ';')]
    [TestCase('ohne Zeilenende', '[^\r\n,]|[^CR,]', '|')]
    [TestCase('alles außer Zeilenende', '[^\n]*;.*', ';')]
    procedure TranslatesBrackets(const APattern, AExpected: string);
    [Test]
    [TestCase('Vorausschau', 'Queue(?=x);(?=', ';')]
    [TestCase('Rückschau', '(?<!x)Queue;(?<!', ';')]
    [TestCase('benannte Gruppe', '(?P<name>x);(?P<', ';')]
    [TestCase('Schalter', '(?i)queue;(?i', ';')]
    [TestCase('Unicode-Eigenschaft', '\p{L};\p', ';')]
    [TestCase('Zeichennummer', '\x41;\x', ';')]
    [TestCase('Zeilenumbruch', 'a\nb;\n', ';')]
    [TestCase('besitzergreifend', 'a++;++', ';')]
    [TestCase('fehlende Gruppe', '(a)\2;\2', ';')]
    [TestCase('Menge verneint in Klasse', '[\Dx];\D', ';')]
    [TestCase('Bereich mit Klammer', '[Z-\]];Z-\]', ';')]
    [TestCase('nur Zeilenende', '[\n];[\n]', ';')]
    procedure RejectsWhatGitDoesNotKnow(const APattern, ARejected: string);
    [Test]
    procedure EscapesSpecialCharacters;
    /// <summary>„@“ und „#“ stehen für „ä“ und „ü“ (Free Pascal verliert Umlaute in Testfällen), „~“ für ein Zeichen
    /// außerhalb von ASCII in beliebiger Kodierung, „!“ für das letzte Zeichen von ASCII.</summary>
    [Test]
    [TestCase('Zeichen', 'M@rz;M(~)rz', ';')]
    [TestCase('Menge dahinter', '@+x;(~)+x', ';')]
    [TestCase('Klasse', 'M[@#]@r;M(~)(~)r', ';')]
    [TestCase('Klasse mit ASCII', '[ab@-#];([ab]|~)', ';')]
    [TestCase('Bereich weiter als ASCII', '[a-#];([a-!]|~)', ';')]
    [TestCase('verneinte Klasse', '[^@]b;(.|~)b', ';')]
    [TestCase('Bezeichner', '\w+@;(\w|~)+(~)', ';')]
    [TestCase('Punkt', '.@;(.|~)(~)', ';')]
    [TestCase('Punkt mit Menge', '.*@;.*(~)', ';')]
    [TestCase('Wortgrenze', '\b@nderung\b;()(~)nderung()', ';')]
    [TestCase('Gruppe verschiebt Verweis', '@(a)\1;(~)(a)\2', ';')]
    [TestCase('nur ASCII', 'Queue\(nil\d;Queue\(nil[0-9]', ';')]
    procedure BytesMatchAnyEncoding(const APattern, AExpected: string);
    [Test]
    procedure BytesEscapeNonAscii;
    [Test]
    procedure BytesRejectWhatGitDoesNotKnow;
    /// <summary>Muster, die auf Umlaute passen, ohne einen zu nennen.</summary>
    [Test]
    procedure NamesPatternsThatMatchNonAscii;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.Internals.GitRegex;

function TGitRegexTests.Translated(const APattern: string): string;
var
  mRejected: string;
begin
  if not TGitRegex.TryTranslate(APattern, Result, mRejected) then
  begin
    Exit('!' + mRejected);
  end;
  Result := Result.Replace(#13, 'CR').Replace(#9, 'TAB');
end;

procedure TGitRegexTests.TranslatesEscapes(const APattern, AExpected: string);
begin
  Assert.AreEqual(AExpected, Translated(APattern));
end;

procedure TGitRegexTests.LineEndAllowsCarriageReturn;
begin
  Assert.AreEqual('Queue;CR?$', Translated('Queue;$'));
  Assert.AreEqual('(aCR?$|bCR?$)', Translated('(a$|b$)'));
  Assert.AreEqual('\$F0', Translated('\$F0'), 'maskiert ist es das Zeichen');
  Assert.AreEqual('[$]', Translated('[$]'), 'in einer Klasse auch');
end;

procedure TGitRegexTests.TranslatesGroups(const APattern, AExpected: string);
begin
  Assert.AreEqual(AExpected, Translated(APattern));
end;

procedure TGitRegexTests.TranslatesQuantifiersAndBraces(const APattern, AExpected: string);
begin
  Assert.AreEqual(AExpected, Translated(APattern));
end;

procedure TGitRegexTests.TranslatesBrackets(const APattern, AExpected: string);
begin
  Assert.AreEqual(AExpected, Translated(APattern));
end;

procedure TGitRegexTests.RejectsWhatGitDoesNotKnow(const APattern, ARejected: string);
begin
  Assert.AreEqual('!' + ARejected, Translated(APattern));
end;

procedure TGitRegexTests.EscapesSpecialCharacters;
begin
  Assert.AreEqual('a\.b\(c\)\[\$F0\]\{\\\}', TGitRegex.Escape('a.b(c)[$F0]{\}'));
  Assert.AreEqual('Größe', TGitRegex.Escape('Größe'));
end;

procedure TGitRegexTests.BytesMatchAnyEncoding(const APattern, AExpected: string);
var
  mPattern: string;
begin
  Assert.IsTrue(TGitRegex.TryTranslateBytes(APattern.Replace('@', 'ä').Replace('#', 'ü'), mPattern));
  Assert.AreEqual(AExpected.Replace('~', TGitRegex.cAnyBytes).Replace('!', '~'), mPattern);
end;

procedure TGitRegexTests.BytesEscapeNonAscii;
begin
  Assert.AreEqual('Gr' + TGitRegex.cAnyBytes + TGitRegex.cAnyBytes + 'e\(', TGitRegex.EscapeBytes('Größe('));
  Assert.AreEqual('a\.b', TGitRegex.EscapeBytes('a.b'));
  Assert.IsTrue(TGitRegex.HasNonAscii('Größe'));
  Assert.IsFalse(TGitRegex.HasNonAscii('a~b'));
end;

procedure TGitRegexTests.BytesRejectWhatGitDoesNotKnow;
var
  mPattern: string;
begin
  Assert.IsFalse(TGitRegex.TryTranslateBytes('ä(?=x)', mPattern));
end;

procedure TGitRegexTests.NamesPatternsThatMatchNonAscii;
var
  mPattern: string;
begin
  for mPattern in TArray<string>.Create('a.b', '.*', '[^;]', '[^;]*', '\w', '\W+', '\S', '\D', '\H',
    '[[:alpha:]]', 'ä') do
  begin
    Assert.IsTrue(TGitRegex.MatchesNonAscii(mPattern), mPattern);
  end;
  for mPattern in TArray<string>.Create('ab', 'a\.b', '[a-z]+', '\d', '\s', '^x$', '\bab\b', '.(?=x)') do
  begin
    Assert.IsFalse(TGitRegex.MatchesNonAscii(mPattern), mPattern);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TGitRegexTests);

end.
