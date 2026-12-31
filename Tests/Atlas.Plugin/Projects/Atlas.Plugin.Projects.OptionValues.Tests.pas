unit Atlas.Plugin.Projects.OptionValues.Tests;

// Tests für die rohen Werte der Projektoptionen (#396).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProjectOptionValuesTests = class
  public
    [Test]
    procedure SplitsOptionLists;
    [Test]
    procedure ReadsVersionFromRegistryKey;
    [Test]
    procedure InheritsReferencedParentValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.OptionValues;

{ TAtlasProjectOptionValuesTests }

procedure TAtlasProjectOptionValuesTests.SplitsOptionLists;
begin
  Assert.AreEqual('DEBUG|$(DCC_Define)', string.Join('|', TAtlasProjectOptionValues.List(' DEBUG ;;$(DCC_Define);')));
  Assert.AreEqual(0, Integer(Length(TAtlasProjectOptionValues.List(''))));
end;

procedure TAtlasProjectOptionValuesTests.ReadsVersionFromRegistryKey;
begin
  Assert.AreEqual('23.0', TAtlasProjectOptionValues.VersionOfRegistryKey('Software\Embarcadero\BDS\23.0'));
  Assert.AreEqual('37.0', TAtlasProjectOptionValues.VersionOfRegistryKey('Software\Embarcadero\BDS\37.0\'));
  // Schlüssel ohne Versionsnummer am Ende: Der Server wählt die Version selbst.
  Assert.AreEqual('', TAtlasProjectOptionValues.VersionOfRegistryKey('Software\Embarcadero\Profil'));
  Assert.AreEqual('', TAtlasProjectOptionValues.VersionOfRegistryKey(''));
end;

procedure TAtlasProjectOptionValuesTests.InheritsReferencedParentValues;
begin
  Assert.AreEqual('DEBUG;FRAMEWORK_VCL;MSWINDOWS',
    TAtlasProjectOptionValues.Inherit('DEBUG;$(DCC_Define)', 'DCC_Define', 'FRAMEWORK_VCL;MSWINDOWS'));
  // Groß-/Kleinschreibung wie bei MSBuild egal; leere Elternliste hinterlässt keinen leeren Eintrag.
  Assert.AreEqual('DEBUG', TAtlasProjectOptionValues.Inherit('DEBUG;$(dcc_define)', 'DCC_Define', ''));
  // Ohne Verweis ersetzt der eigene Wert den geerbten.
  Assert.AreEqual('RELEASE', TAtlasProjectOptionValues.Inherit('RELEASE', 'DCC_Define', 'DEBUG'));
  Assert.IsTrue(TAtlasProjectOptionValues.RefersToItself('..\Lib;$(DCC_UnitSearchPath)', 'DCC_UnitSearchPath'));
  Assert.IsFalse(TAtlasProjectOptionValues.RefersToItself('$(BDS)\Lib', 'DCC_UnitSearchPath'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectOptionValuesTests);

end.
