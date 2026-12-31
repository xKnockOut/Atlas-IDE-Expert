unit Atlas.Common.Index.Internals.Meaning.Terms.Tests;

// Tests der Wörter und Terme der Suche nach Bedeutung (#2294): Zerlegung nach CamelCase, Ziffern und
// Großbuchstabenfolgen, Umlaute, Stämme deutsch und englisch, Füllwörter, Synonyme in beide Richtungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMeaningTermsTests = class
  public
    [Test]
    procedure SplitsCamelCaseAndUnderscore;
    [Test]
    procedure SplitsAcronymsAndDigits;
    [Test]
    procedure FoldsUmlauts;
    [Test]
    procedure StemsGermanForms;
    [Test]
    procedure StemsEnglishForms;
    [Test]
    procedure KeepsShortStemsAndDoubleS;
    [Test]
    procedure TermsDropStopWords;
    [Test]
    procedure SynonymsWorkBothWays;
    [Test]
    procedure SynonymsIgnoreInvalidEntries;
    [Test]
    procedure BuiltInSynonymsTranslateCommonWords;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Internals.Meaning.Terms;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join(' ', AItems);
end;

procedure TMeaningTermsTests.SplitsCamelCaseAndUnderscore;
begin
  Assert.AreEqual('nachlass anwenden', Joined(TMeaningTerms.Words('NachlassAnwenden')));
  Assert.AreEqual('f skonto satz', Joined(TMeaningTerms.Words('FSkonto_Satz')));
end;

procedure TMeaningTermsTests.SplitsAcronymsAndDigits;
begin
  Assert.AreEqual('http server', Joined(TMeaningTerms.Words('HTTPServer')));
  Assert.AreEqual('utf 8 decode', Joined(TMeaningTerms.Words('Utf8Decode')));
end;

procedure TMeaningTermsTests.FoldsUmlauts;
begin
  Assert.AreEqual('groesse pruefen', Joined(TMeaningTerms.Words('Größe prüfen')));
  Assert.AreEqual('strasse', Joined(TMeaningTerms.Words('Straße')));
end;

procedure TMeaningTermsTests.StemsGermanForms;
begin
  Assert.AreEqual(TMeaningTerms.Stem('pruefen'), TMeaningTerms.Stem('pruefung'));
  Assert.AreEqual(TMeaningTerms.Stem('rechnungen'), TMeaningTerms.Stem('rechnung'));
  Assert.AreEqual('rabatt', TMeaningTerms.Stem('rabatte'));
end;

procedure TMeaningTermsTests.StemsEnglishForms;
begin
  Assert.AreEqual('load', TMeaningTerms.Stem('loading'));
  Assert.AreEqual('load', TMeaningTerms.Stem('loads'));
  Assert.AreEqual('entry', TMeaningTerms.Stem('entries'));
  Assert.AreEqual(TMeaningTerms.Stem('string'), TMeaningTerms.Stem('strings'));
  Assert.AreEqual(TMeaningTerms.Stem('test'), TMeaningTerms.Stem('tests'));
end;

procedure TMeaningTermsTests.KeepsShortStemsAndDoubleS;
begin
  Assert.AreEqual('class', TMeaningTerms.Stem('class'));
  Assert.AreEqual('class', TMeaningTerms.Stem('classes'));
  Assert.AreEqual('use', TMeaningTerms.Stem('use'));
end;

procedure TMeaningTermsTests.TermsDropStopWords;
begin
  Assert.AreEqual('rabatt berechn', Joined(TMeaningTerms.Terms('Wo wird der Rabatt berechnet?')));
  Assert.AreEqual('', Joined(TMeaningTerms.Terms('<summary> the </summary>')));
end;

procedure TMeaningTermsTests.SynonymsWorkBothWays;
var
  mSynonyms: TMeaningSynonyms;
begin
  mSynonyms := TMeaningSynonyms.Create;
  try
    mSynonyms.AddEntries(TArray<string>.Create('Rabatt=Nachlass, Skonto, discount'));
    Assert.AreEqual('discount nachlass skonto', Joined(mSynonyms.Expand('rabatt')));
    Assert.AreEqual('rabatt', Joined(mSynonyms.Expand('nachlass')));
    Assert.AreEqual('', Joined(mSynonyms.Expand('preis')));
    Assert.AreEqual('nachlass', mSynonyms.Shown('nachlass'));
    Assert.AreEqual('discount', mSynonyms.Shown(TMeaningTerms.Stem('discount')));
    Assert.AreEqual('preis', mSynonyms.Shown('preis'), 'ohne Eintrag der Term selbst');
  finally
    mSynonyms.Free;
  end;
end;

procedure TMeaningTermsTests.SynonymsIgnoreInvalidEntries;
var
  mSynonyms: TMeaningSynonyms;
begin
  mSynonyms := TMeaningSynonyms.Create;
  try
    mSynonyms.AddEntries(TArray<string>.Create('ohneGleich', 'leer=', '=nurRechts', 'a=a'));
    Assert.AreEqual('', Joined(mSynonyms.Expand('leer')));
    Assert.AreEqual('', Joined(mSynonyms.Expand('rechts')));
  finally
    mSynonyms.Free;
  end;
end;

procedure TMeaningTermsTests.BuiltInSynonymsTranslateCommonWords;
var
  mSynonyms: TMeaningSynonyms;
begin
  mSynonyms := TMeaningSynonyms.Create;
  try
    mSynonyms.AddEntries(TMeaningTerms.BuiltInSynonyms);
    Assert.IsTrue(Joined(mSynonyms.Expand(TMeaningTerms.Stem('laden'))).Contains('load'));
    Assert.IsTrue(Joined(mSynonyms.Expand(TMeaningTerms.Stem('pruefen'))).Contains('check'));
  finally
    mSynonyms.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMeaningTermsTests);

end.
