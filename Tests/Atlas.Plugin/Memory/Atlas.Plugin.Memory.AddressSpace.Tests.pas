/// <summary>Adressraum des eigenen Prozesses: belegt, gesamt und größter freier Block am laufenden Testprogramm.</summary>
unit Atlas.Plugin.Memory.AddressSpace.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Messung am Testprozess; nur Beziehungen zwischen den Werten, keine festen Zahlen.</summary>
  [TestFixture]
  TAtlasAddressSpaceTests = class
  public
    /// <summary>Belegt und gesamt sind gemessen, der größte freie Block passt in den freien Rest.</summary>
    [Test]
    procedure MeasureFitsTogether;
    /// <summary>Die schnelle Abfrage lässt den größten freien Block aus.</summary>
    [Test]
    procedure UsageSkipsTheLargestBlock;
  end;

implementation

uses
  Atlas.Plugin.Memory.AddressSpace;

{ TAtlasAddressSpaceTests }

procedure TAtlasAddressSpaceTests.MeasureFitsTogether;
var
  mSpace: TAtlasAddressSpace;
begin
  mSpace := TAtlasAddressSpace.Measure;
  Assert.IsTrue(mSpace.UsedMb > 0, 'belegt');
  Assert.IsTrue(mSpace.TotalMb > mSpace.UsedMb, 'gesamt');
  Assert.IsTrue(mSpace.LargestFreeMb > 0, 'größter freier Block');
  Assert.IsTrue(mSpace.LargestFreeMb <= mSpace.TotalMb, 'größter freier Block höchstens gesamt');
end;

procedure TAtlasAddressSpaceTests.UsageSkipsTheLargestBlock;
var
  mSpace: TAtlasAddressSpace;
begin
  mSpace := TAtlasAddressSpace.Usage;
  Assert.IsTrue(mSpace.TotalMb > 0, 'gesamt');
  Assert.AreEqual(Int64(0), mSpace.LargestFreeMb);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAddressSpaceTests);

end.
