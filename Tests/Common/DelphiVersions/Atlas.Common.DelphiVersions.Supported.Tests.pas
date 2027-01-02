unit Atlas.Common.DelphiVersions.Supported.Tests;

// Unterstützte Delphi-Versionen (versions.minimum, #574): Namen, Compilerversionen und versionsabhängige Symbole.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSupportedVersionsTests = class
  public
    [Test]
    procedure ParsesProductNamesAndCompilerVersions;
    [Test]
    procedure EmptyMeansDefaultAndUnknownIsRejected;
    [Test]
    procedure SamplesStartAtMinimumAndEndInTheFuture;
    [Test]
    procedure NamesAndSymbolsOfAVersion;
    [Test]
    procedure VersionDependentSymbols;
    /// <summary>#4620: Delphi 2007 setzt VER185 und VER180.</summary>
    [Test]
    procedure Delphi2007DefinesVer180Too;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.DelphiVersions.Supported;

const
  cDelta = 0.0001;

procedure TSupportedVersionsTests.ParsesProductNamesAndCompilerVersions;
var
  mVersion: Double;
begin
  Assert.IsTrue(TSupportedVersions.TryParse('12', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, 'Delphi 12');
  Assert.IsTrue(TSupportedVersions.TryParse(' Delphi 10.4 ', mVersion));
  Assert.AreEqual(34.0, mVersion, cDelta, 'Delphi 10.4');
  Assert.IsTrue(TSupportedVersions.TryParse('10.4 Sydney', mVersion));
  Assert.AreEqual(34.0, mVersion, cDelta, 'mit Namen');
  Assert.IsTrue(TSupportedVersions.TryParse('xe7', mVersion));
  Assert.AreEqual(28.0, mVersion, cDelta, 'XE7');
  Assert.IsTrue(TSupportedVersions.TryParse('2009', mVersion));
  Assert.AreEqual(20.0, mVersion, cDelta, 'Delphi 2009');
  Assert.IsTrue(TSupportedVersions.TryParse('13', mVersion));
  Assert.AreEqual(37.0, mVersion, cDelta, 'Delphi 13');
  Assert.IsTrue(TSupportedVersions.TryParse('12.0', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, '12.0 ist Delphi 12');
  // BDS-Version der Registry wie bei delphiVersion.
  Assert.IsTrue(TSupportedVersions.TryParse('23.0', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, 'BDS 23.0 = Delphi 12');
  Assert.IsTrue(TSupportedVersions.TryParse('22.0', mVersion));
  Assert.AreEqual(35.0, mVersion, cDelta, 'BDS 22.0 = Delphi 11');
  Assert.IsTrue(TSupportedVersions.TryParse('17.0', mVersion));
  Assert.AreEqual(30.0, mVersion, cDelta, 'BDS 17.0 = Delphi 10 Seattle');
  Assert.IsTrue(TSupportedVersions.TryParse('37.0', mVersion));
  Assert.AreEqual(37.0, mVersion, cDelta, 'ab Delphi 13 sind BDS- und Compilerversion gleich');
  Assert.IsTrue(TSupportedVersions.TryParse('36.0', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, 'Compilerversion');
  Assert.IsTrue(TSupportedVersions.TryParse('38.0', mVersion));
  Assert.AreEqual(38.0, mVersion, cDelta, 'künftige Version');
end;

procedure TSupportedVersionsTests.EmptyMeansDefaultAndUnknownIsRejected;
var
  mVersion: Double;
begin
  Assert.IsTrue(TSupportedVersions.TryParse('', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, 'leer = Vorgabe');
  Assert.IsFalse(TSupportedVersions.TryParse('Turbo Pascal', mVersion));
  Assert.AreEqual(36.0, mVersion, cDelta, 'Unbekanntes bleibt bei der Vorgabe');
  Assert.IsFalse(TSupportedVersions.TryParse('3.5', mVersion), 'unter der ältesten bekannten Version');
  Assert.IsFalse(TSupportedVersions.TryParse('13.5', mVersion), 'zwischen Delphi 12 und XE6');
  Assert.AreEqual(36.0, TSupportedVersions.CompilerVersionOf('quatsch'), cDelta);
  Assert.AreEqual(34.0, TSupportedVersions.CompilerVersionOf('10.4'), cDelta);
end;

procedure TSupportedVersionsTests.SamplesStartAtMinimumAndEndInTheFuture;
var
  mSamples: TArray<Double>;
begin
  mSamples := TSupportedVersions.Samples(35.0);
  Assert.AreEqual(35.0, mSamples[0], cDelta, 'beginnt bei der ältesten');
  Assert.AreEqual(36.0, mSamples[1], cDelta);
  Assert.AreEqual(37.0, mSamples[2], cDelta);
  Assert.AreEqual(TSupportedVersions.cFuture, mSamples[High(mSamples)], cDelta, 'endet in der Zukunft');
  Assert.AreEqual(4, Integer(Length(mSamples)));
  // Eine Version zwischen den bekannten (Compilerversion 35.5) steht vorn, ohne Doppelte.
  mSamples := TSupportedVersions.Samples(35.5);
  Assert.AreEqual(35.5, mSamples[0], cDelta);
  Assert.AreEqual(36.0, mSamples[1], cDelta);
  // Jenseits der letzten bekannten Version bleibt der Stellvertreter.
  mSamples := TSupportedVersions.Samples(40.0);
  Assert.AreEqual(2, Integer(Length(mSamples)));
  Assert.AreEqual(TSupportedVersions.cFuture, mSamples[1], cDelta);
end;

procedure TSupportedVersionsTests.NamesAndSymbolsOfAVersion;
begin
  Assert.AreEqual('Delphi 12', TSupportedVersions.DisplayName(36.0));
  Assert.AreEqual('Delphi 10.4', TSupportedVersions.DisplayName(34.0));
  Assert.AreEqual('Delphi 2007', TSupportedVersions.DisplayName(18.5));
  Assert.AreEqual('CompilerVersion 38', TSupportedVersions.DisplayName(38.0));
  Assert.AreEqual('VER360', TSupportedVersions.VersionSymbol(36.0));
  Assert.AreEqual('VER185', TSupportedVersions.VersionSymbol(18.5));
  Assert.AreEqual('VER150', TSupportedVersions.VersionSymbol(15.0));
end;

procedure TSupportedVersionsTests.VersionDependentSymbols;
var
  mValue: Boolean;
begin
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER360', 36.0, mValue));
  Assert.IsTrue(mValue, 'VER360 in Delphi 12');
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER360', 35.0, mValue));
  Assert.IsFalse(mValue, 'VER360 nicht in Delphi 11');
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER150', 36.0, mValue));
  Assert.IsFalse(mValue, 'VER150 nicht in Delphi 12');
  Assert.IsTrue(TSupportedVersions.SymbolValue('UNICODE', 20.0, mValue));
  Assert.IsTrue(mValue, 'UNICODE seit 2009');
  Assert.IsTrue(TSupportedVersions.SymbolValue('UNICODE', 18.5, mValue));
  Assert.IsFalse(mValue, 'UNICODE nicht vor 2009');
  Assert.IsTrue(TSupportedVersions.SymbolValue('CONDITIONALEXPRESSIONS', 14.0, mValue));
  Assert.IsTrue(mValue);
  // Alles andere hängt nicht von der Version ab.
  Assert.IsFalse(TSupportedVersions.SymbolValue('MSWINDOWS', 36.0, mValue));
  Assert.IsFalse(TSupportedVersions.SymbolValue('VERSION_X', 36.0, mValue), 'kein VER + Ziffern');
  Assert.IsFalse(TSupportedVersions.SymbolValue('VER', 36.0, mValue));
  Assert.IsFalse(TSupportedVersions.SymbolValue('MYLIB', 36.0, mValue));
end;

procedure TSupportedVersionsTests.Delphi2007DefinesVer180Too;
var
  mValue: Boolean;
begin
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER180', 18.5, mValue));
  Assert.IsTrue(mValue, 'VER180 in Delphi 2007');
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER185', 18.5, mValue));
  Assert.IsTrue(mValue, 'VER185 in Delphi 2007');
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER185', 18.0, mValue));
  Assert.IsFalse(mValue, 'VER185 nicht in Delphi 2006');
  Assert.IsTrue(TSupportedVersions.SymbolValue('VER180', 20.0, mValue));
  Assert.IsFalse(mValue, 'VER180 nicht in Delphi 2009');
end;

initialization
  TDUnitX.RegisterTestFixture(TSupportedVersionsTests);

end.
