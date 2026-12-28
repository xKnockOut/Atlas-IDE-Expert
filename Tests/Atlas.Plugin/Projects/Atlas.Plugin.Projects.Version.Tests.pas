unit Atlas.Plugin.Projects.Version.Tests;

// Tests für die Versionsnummer eines Projekts (#533, #1455) und den Vergleich mit einer Quelle (#2642).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProjectVersionTests = class
  public
    [Test]
    procedure IsOnReadsOptionValues;
    [Test]
    procedure FileVersionFromKeys;
    [Test]
    procedure SinglePartsWithDefaults;
    [Test]
    procedure WithoutVersionInfoEmpty;
    /// <summary>#2642: Die Version steckt in einem Tag oder im Wert einer Konstanten.</summary>
    [Test]
    procedure ExtractFindsTheFirstVersion;
    [Test]
    procedure ExtractWithoutVersionIsEmpty;
    /// <summary>#2642: Verglichen werden nur die Stellen, die beide Versionen haben.</summary>
    [Test]
    procedure SameVersionComparesCommonParts;
    [Test]
    procedure SameVersionDiffersInAPart;
    [Test]
    procedure SameVersionNeedsBothVersions;
  end;

implementation

uses
  Atlas.Plugin.Projects.Version;

{ TAtlasProjectVersionTests }

procedure TAtlasProjectVersionTests.IsOnReadsOptionValues;
begin
  Assert.IsTrue(TAtlasProjectVersion.IsOn('True', False));
  Assert.IsTrue(TAtlasProjectVersion.IsOn(' 2 ', False));
  Assert.IsFalse(TAtlasProjectVersion.IsOn('0', True));
  Assert.IsTrue(TAtlasProjectVersion.IsOn('$(Unbekannt)', True));
  Assert.IsFalse(TAtlasProjectVersion.IsOn('', False));
end;

procedure TAtlasProjectVersionTests.FileVersionFromKeys;
begin
  Assert.AreEqual('1.2.0.0', TAtlasProjectVersion.FromOptions('true', 'CompanyName=;FileVersion=1.2.0.0;ProductName=', '3',
    '4', '5', '6'));
end;

procedure TAtlasProjectVersionTests.SinglePartsWithDefaults;
begin
  // Ohne FileVersion bzw. mit Makro: Einzelwerte, fehlende mit Vorgabe 1.0.0.0.
  Assert.AreEqual('1.4.0.17', TAtlasProjectVersion.FromOptions('true', 'FileVersion=$(MajorVer).$(MinorVer)', '', '4', '',
    '17'));
  Assert.AreEqual('1.0.0.0', TAtlasProjectVersion.FromOptions('1', '', '', '', '', ''));
end;

procedure TAtlasProjectVersionTests.WithoutVersionInfoEmpty;
begin
  Assert.AreEqual('', TAtlasProjectVersion.FromOptions('false', 'FileVersion=1.2.0.0', '1', '2', '0', '0'));
  Assert.AreEqual('', TAtlasProjectVersion.FromOptions('', 'FileVersion=1.2.0.0', '1', '2', '0', '0'));
end;

procedure TAtlasProjectVersionTests.ExtractFindsTheFirstVersion;
begin
  Assert.AreEqual('2.2.1', TAtlasProjectVersion.Extract('2.2.1'));
  Assert.AreEqual('2.2.1', TAtlasProjectVersion.Extract('v2.2.1'));
  Assert.AreEqual('2.2.1', TAtlasProjectVersion.Extract(' Release-2.2.1 '));
  Assert.AreEqual('2.4.0', TAtlasProjectVersion.Extract('2.4.0-rc.3'));
  Assert.AreEqual('1.2.3.4', TAtlasProjectVersion.Extract('Kasse 1.2.3.4 (x64)'));
  Assert.AreEqual('3.10', TAtlasProjectVersion.Extract('tags/3.10/'));
end;

procedure TAtlasProjectVersionTests.ExtractWithoutVersionIsEmpty;
begin
  Assert.AreEqual('', TAtlasProjectVersion.Extract(''));
  Assert.AreEqual('', TAtlasProjectVersion.Extract('stable'));
  // Eine einzelne Zahl ist keine Version.
  Assert.AreEqual('', TAtlasProjectVersion.Extract('build 42'));
end;

procedure TAtlasProjectVersionTests.SameVersionComparesCommonParts;
begin
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.2.1', '2.2.1'));
  // Das Projekt führt vier Stellen, die Quelle drei: die vierte zählt nicht.
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.2.1.0', '2.2.1'));
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.2.1.7', '2.2.1'));
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.2', '2.2.1.0'));
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.02.1', '2.2.1'));
end;

procedure TAtlasProjectVersionTests.SameVersionDiffersInAPart;
begin
  Assert.IsFalse(TAtlasProjectVersion.SameVersion('2.2.0.0', '2.2.1'));
  Assert.IsFalse(TAtlasProjectVersion.SameVersion('2.3.1', '2.2.1'));
  Assert.IsFalse(TAtlasProjectVersion.SameVersion('2.10.1', '2.1.1'));
end;

procedure TAtlasProjectVersionTests.SameVersionNeedsBothVersions;
begin
  // Ohne eine der Versionen gibt es nichts zu vergleichen: kein Unterschied.
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('', '2.2.1'));
  Assert.IsTrue(TAtlasProjectVersion.SameVersion('2.2.1', ''));
end;

end.
