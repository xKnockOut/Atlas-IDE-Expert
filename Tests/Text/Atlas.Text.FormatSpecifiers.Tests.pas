unit Atlas.Text.FormatSpecifiers.Tests;

// Tests des angefangenen Platzhalters an der Cursorstelle (#2579): Erkennung im Literal und Beispielausgabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFormatSpecifiersTests = class
  public
    /// <summary>Stelle im Literal hinter "%", nicht bei "%%", nicht im Kommentar, nicht außerhalb.</summary>
    [Test]
    procedure SiteInLiteral;
    /// <summary>Beispielausgabe je Typbuchstabe, keine bei "*" und Zeigern; Zeile mit und ohne Typnamen.</summary>
    [Test]
    procedure SampleOutput;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.FormatSpecifiers;

procedure TFormatSpecifiersTests.SiteInLiteral;
var
  mSite: TFormatSpecifierSite;
begin
  Assert.IsTrue(TFormatSpecifierSites.SiteAt('  S := Format(''Lauf %s: %.', 26, mSite));
  Assert.AreEqual(24, mSite.Percent);
  Assert.AreEqual('.', mSite.Typed);
  Assert.AreEqual('Lauf %s: ', mSite.Prefix);
  Assert.IsFalse(mSite.Closed);
  Assert.IsTrue(TFormatSpecifierSites.SiteAt('  S := Format(''It''''s %'', [A]);', 22, mSite));
  Assert.AreEqual('It''s ', mSite.Prefix);
  Assert.IsTrue(mSite.Closed);
  // "%%" ist ein Prozentzeichen, "%%%" beginnt wieder einen Platzhalter.
  Assert.IsFalse(TFormatSpecifierSites.SiteAt('  S := Format(''100%%', 20, mSite));
  Assert.IsTrue(TFormatSpecifierSites.SiteAt('  S := Format(''100%%%', 21, mSite));
  // Außerhalb des Literals, im Kommentar, Kommentar davor geschlossen.
  Assert.IsFalse(TFormatSpecifierSites.SiteAt('  X := A % B', 11, mSite));
  Assert.IsFalse(TFormatSpecifierSites.SiteAt('  // Format(''%', 15, mSite));
  Assert.IsTrue(TFormatSpecifierSites.SiteAt('  { a } S := Format(''%', 22, mSite));
  Assert.IsFalse(TFormatSpecifierSites.SiteAt('  S := Format(''abc', 18, mSite));
end;

procedure TFormatSpecifiersTests.SampleOutput;
begin
  Assert.AreEqual('42', TFormatSpecifierSites.Sample('%d'));
  Assert.AreEqual('   42', TFormatSpecifierSites.Sample('%5d'));
  Assert.AreEqual('2A', TFormatSpecifierSites.Sample('%x'));
  Assert.AreEqual('Text  ', TFormatSpecifierSites.Sample('%-6s'));
  Assert.AreEqual(Format('%.2f', [1234.5]), TFormatSpecifierSites.Sample('%.2f'));
  Assert.AreEqual('', TFormatSpecifierSites.Sample('%*d'));
  Assert.AreEqual('', TFormatSpecifierSites.Sample('%p'));
  Assert.AreEqual('Integer → ''42''', TFormatSpecifierSites.SampleDetail('Integer', '%d'));
  Assert.AreEqual('''Text''', TFormatSpecifierSites.SampleDetail('', '%s'));
  Assert.AreEqual('Pointer', TFormatSpecifierSites.SampleDetail('Pointer', '%p'));
end;

end.
