unit Atlas.Text.Words.Tests;

// Tests der Wörter für Server und Plugin: Zerlegung an CamelCase und Umlauten, Umschreibung, Füllwörter und
// Stammbildung in Deutsch und Englisch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextWordsTests = class
  public
    [Test]
    procedure WordsSplitCamelCaseAndFoldUmlauts;
    [Test]
    procedure WordsKeepOrderInLongText;
    [Test]
    procedure FoldedKeepsOneWord;
    [Test]
    procedure StopWordsInBothLanguages;
    [Test]
    procedure StemJoinsPluralForms;
    [Test]
    procedure TermsDropStopWords;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Words;

procedure TTextWordsTests.WordsSplitCamelCaseAndFoldUmlauts;
begin
  Assert.AreEqual('t kunde laden', string.Join(' ', TTextWords.Words('TKunde.Laden')));
  Assert.AreEqual('http server 2 groesse', string.Join(' ', TTextWords.Words('HTTPServer2 – Größe')));
  Assert.AreEqual('', string.Join(' ', TTextWords.Words(' „“ ')));
end;

procedure TTextWordsTests.WordsKeepOrderInLongText;
begin
  // Mehr Wörter als der erste Block des Ergebnisses fasst; das letzte endet mit dem Text.
  Assert.AreEqual('a b c d e f g h i j k 12 ueber', string.Join(' ', TTextWords.Words('a b c d e f g h i j k12Über')),
    False);
  Assert.AreEqual('a b', string.Join(' ', TTextWords.Words('a--b.')), False);
end;

procedure TTextWordsTests.FoldedKeepsOneWord;
begin
  Assert.AreEqual('groesse', TTextWords.Folded('Größe'), False);
  Assert.AreEqual('ueberaeoe', TTextWords.Folded('ÜberÄÖ'), False);
  // Anders als Words zerlegt Folded nicht.
  Assert.AreEqual('tkunde_neu', TTextWords.Folded('TKunde_Neu'), False);
  Assert.AreEqual('', TTextWords.Folded(''), False);
end;

procedure TTextWordsTests.StopWordsInBothLanguages;
begin
  Assert.IsTrue(TTextWords.IsStopWord('beim'));
  Assert.IsTrue(TTextWords.IsStopWord('the'));
  Assert.IsTrue(TTextWords.IsStopWord('x'), 'ein Zeichen trägt keinen Inhalt');
  Assert.IsFalse(TTextWords.IsStopWord('speicherleck'));
end;

procedure TTextWordsTests.StemJoinsPluralForms;
begin
  Assert.AreEqual(TTextWords.Stem('rechnung'), TTextWords.Stem('rechnungen'));
  Assert.AreEqual('entry', TTextWords.Stem('entries'));
  Assert.AreEqual('class', TTextWords.Stem('classes'));
end;

procedure TTextWordsTests.TermsDropStopWords;
begin
  Assert.AreEqual('rabatt berechn', string.Join(' ', TTextWords.Terms('Wo wird der Rabatt berechnet?')));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextWordsTests);

end.
