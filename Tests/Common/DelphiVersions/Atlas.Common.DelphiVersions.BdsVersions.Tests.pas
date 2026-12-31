unit Atlas.Common.DelphiVersions.BdsVersions.Tests;

// Tests der Umrechnung von delphiVersion in die BDS-Version der Registry (#109).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDelphiVersionsBdsVersionsTests = class
  public
    /// <summary>Nur bei 10 zählt die Nachkommastelle.</summary>
    [Test]
    procedure ProductNumbers;
    /// <summary>BDS-Nummern bekannter Versionen bleiben, wie sie sind.</summary>
    [Test]
    procedure BdsNumbersStay;
    /// <summary>Unbekannte Nummern und Text ergeben einen leeren Wert.</summary>
    [Test]
    procedure InvalidIsEmpty;
  end;

implementation

uses
  Atlas.Common.DelphiVersions.BdsVersions;

{ TDelphiVersionsBdsVersionsTests }

procedure TDelphiVersionsBdsVersionsTests.ProductNumbers;
begin
  Assert.AreEqual('17.0', BdsVersionOf('10'));
  Assert.AreEqual('17.0', BdsVersionOf('10.0'));
  Assert.AreEqual('20.0', BdsVersionOf('10.3'));
  Assert.AreEqual('22.0', BdsVersionOf('11'));
  Assert.AreEqual('23.0', BdsVersionOf(' 12.3 '));
  Assert.AreEqual('37.0', BdsVersionOf('13'));
end;

procedure TDelphiVersionsBdsVersionsTests.BdsNumbersStay;
begin
  Assert.AreEqual('14.0', BdsVersionOf('14.0'));
  Assert.AreEqual('23.0', BdsVersionOf('23.0'));
  Assert.AreEqual('37.0', BdsVersionOf('37.0'));
end;

procedure TDelphiVersionsBdsVersionsTests.InvalidIsEmpty;
begin
  Assert.AreEqual('', BdsVersionOf(''));
  Assert.AreEqual('', BdsVersionOf('Delphi'));
  Assert.AreEqual('', BdsVersionOf('-1'));
  Assert.AreEqual('', BdsVersionOf('9'));
  Assert.AreEqual('', BdsVersionOf('24'));
  Assert.AreEqual('', BdsVersionOf('99'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDelphiVersionsBdsVersionsTests);

end.
