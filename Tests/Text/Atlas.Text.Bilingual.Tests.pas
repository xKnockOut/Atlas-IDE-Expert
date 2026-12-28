unit Atlas.Text.Bilingual.Tests;

// Tests für den Grundtyp der Texttabellen: Auswahl der Sprache, Platzhalter und Prüfung auf Übersetzungsfehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBilingualTextTests = class
  public
    [Test]
    procedure PickChoosesTheLanguage;
    [Test]
    procedure PickFmtFillsThePlaceholders;
    /// <summary>Indizierte und nicht indizierte Platzhalter ergeben dieselbe Signatur.</summary>
    [Test]
    procedure PlaceholdersAreComparable;
    /// <summary>Ein % am Ende oder ein %% ist kein Platzhalter.</summary>
    [Test]
    procedure PercentSignIsNoPlaceholder;
    [Test]
    procedure MatchingTextsAreComplete;
    [Test]
    procedure MissingTextIsIncomplete;
    [Test]
    procedure DifferentPlaceholdersAreIncomplete;
  end;

implementation

uses
  Atlas.Text.Bilingual;

function Pair(const ADe, AEn: string): TBilingualText;
begin
  Result.De := ADe;
  Result.En := AEn;
end;

{ TBilingualTextTests }

procedure TBilingualTextTests.PickChoosesTheLanguage;
const
  cText: TBilingualText = (De: 'Datei'; En: 'File');
begin
  Assert.AreEqual('Datei', cText.Pick(False));
  Assert.AreEqual('File', cText.Pick(True));
end;

procedure TBilingualTextTests.PickFmtFillsThePlaceholders;
const
  cText: TBilingualText = (De: '%d in %s'; En: '%1:s: %0:d');
begin
  Assert.AreEqual('3 in Main', cText.PickFmt(False, [3, 'Main']));
  Assert.AreEqual('Main: 3', cText.PickFmt(True, [3, 'Main']));
end;

procedure TBilingualTextTests.PlaceholdersAreComparable;
begin
  Assert.AreEqual('0:s 1:d', TBilingualText.Placeholders('%s hat %d'));
  Assert.AreEqual('0:s 1:d', TBilingualText.Placeholders('%1:d in %0:s'));
  Assert.AreEqual('0:s', TBilingualText.Placeholders('%s oder %0:s'));
  Assert.AreEqual('0:d', TBilingualText.Placeholders('%-5d'));
  Assert.AreEqual('0:f', TBilingualText.Placeholders('%.2f'));
end;

procedure TBilingualTextTests.PercentSignIsNoPlaceholder;
begin
  Assert.AreEqual('', TBilingualText.Placeholders('100 %% sicher'));
  Assert.AreEqual('0:d', TBilingualText.Placeholders('%d %'));
end;

procedure TBilingualTextTests.MatchingTextsAreComplete;
begin
  Assert.IsTrue(Pair('%s in %d', '%1:d with %0:s').IsComplete);
end;

procedure TBilingualTextTests.MissingTextIsIncomplete;
begin
  Assert.IsFalse(Pair('Datei', ' ').IsComplete);
  Assert.IsFalse(Pair('', 'File').IsComplete);
end;

procedure TBilingualTextTests.DifferentPlaceholdersAreIncomplete;
begin
  Assert.IsFalse(Pair('Datei %s', 'File %d').IsComplete);
end;

initialization
  TDUnitX.RegisterTestFixture(TBilingualTextTests);

end.
