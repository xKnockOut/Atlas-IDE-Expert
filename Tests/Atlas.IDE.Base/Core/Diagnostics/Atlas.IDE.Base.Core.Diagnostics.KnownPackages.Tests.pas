unit Atlas.IDE.Base.Core.Diagnostics.KnownPackages.Tests;

// Prüfung der „Known Packages“ beim Start: Schlüssel je IDE und Lesen eines fehlenden Schlüssels.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeKnownPackagesTests = class
  public
    [Test]
    procedure KeysLieBelowRegistryKey;
    [Test]
    procedure MissingKeyHasNoValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Diagnostics.KnownPackages;

const
  cRoot = 'Software\Embarcadero\BDS\37.0';

procedure TAtlasIdeKnownPackagesTests.KeysLieBelowRegistryKey;
var
  mKnown: string;
  mDisabled: string;
begin
  mKnown := TAtlasIdeKnownPackages.KnownKey(cRoot);
  mDisabled := TAtlasIdeKnownPackages.DisabledKey(cRoot);
  Assert.IsTrue(mKnown.StartsWith(cRoot + '\Known Packages'), mKnown);
  Assert.IsTrue(mDisabled.StartsWith(cRoot + '\Disabled Packages'), mDisabled);
  Assert.AreEqual(mKnown.EndsWith(' x64'), mDisabled.EndsWith(' x64'), 'beide Schlüssel für dieselbe IDE');
end;

procedure TAtlasIdeKnownPackagesTests.MissingKeyHasNoValues;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeKnownPackages.ValuesOf('Software\Atlas\Tests\' +
    TGUID.NewGuid.ToString))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeKnownPackagesTests);

end.
