unit Atlas.Text.Glob.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.Glob;

type
  [TestFixture]
  TTextGlobTests = class
  public
    [Test]
    [TestCase('Doppelstern über Ordner', '**/*.pas,Source\Deep\A.pas,true')]
    [TestCase('Doppelstern ohne Ordner', '**/*.pas,A.pas,true')]
    [TestCase('Stern bleibt im Ordner', '*.pas,Source/A.pas,false')]
    [TestCase('Stern im Ordner', '*.pas,A.pas,true')]
    [TestCase('Fragezeichen ein Zeichen', 'A?.pas,Ab.pas,true')]
    [TestCase('Fragezeichen nicht über Trenner', 'A?B.pas,A/B.pas,false')]
    [TestCase('Groß und klein', 'SOURCE/*.PAS,source/a.pas,true')]
    [TestCase('Rückstrich im Muster', 'Source\*.pas,Source/A.pas,true')]
    [TestCase('Führender Schrägstrich', '/Source/*.pas,Source/A.pas,true')]
    [TestCase('Punkt-Schrägstrich', './Source/*.pas,Source/A.pas,true')]
    [TestCase('Ordner mit Schrägstrich', 'Packages/,Packages/A/B.pas,true')]
    [TestCase('Ordner ohne Platzhalter', 'Packages,Packages/A/B.pas,true')]
    [TestCase('Anderer Ordner', 'Packages/**,Tools/A.pas,false')]
    [TestCase('Dateiendung falsch', '**/*.pas,A.dproj,false')]
    [TestCase('Zwei Doppelsterne, der zweite ohne Ordner', 'a**b**/c,aXbYbc,true')]
    [TestCase('Zwei Sterne, erst die spätere Stelle passt', '*a*b,aXaYb,true')]
    procedure MatchesPatterns(const APattern, APath: string; AExpected: Boolean);
    /// <summary>Acht Sterne, die erst am Ende nicht passen: sofort False. Ohne Gedächtnis kehrte der Vergleich
    /// praktisch nicht zurück.</summary>
    [Test]
    procedure ManyStarsReturnAtOnce;
    [Test]
    procedure NormalizeLowersAndUnifiesSeparators;
  end;

implementation

{ TTextGlobTests }

procedure TTextGlobTests.MatchesPatterns(const APattern, APath: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TTextGlob.Matches(APattern, APath));
end;

procedure TTextGlobTests.ManyStarsReturnAtOnce;
begin
  Assert.IsFalse(TTextGlob.Matches('*a*a*a*a*a*a*a*a*b', StringOfChar('a', 60)));
  Assert.IsTrue(TTextGlob.Matches('*a*a*a*a*a*a*a*a*b', StringOfChar('a', 60) + 'b'));
end;

procedure TTextGlobTests.NormalizeLowersAndUnifiesSeparators;
begin
  Assert.AreEqual('a/b/c.pas', TTextGlob.Normalize('.\A\B/C.PAS'));
  Assert.AreEqual('a/b', TTextGlob.Normalize('/A/B'));
  Assert.AreEqual('', TTextGlob.Normalize(''));
end;

end.
