unit Atlas.ToolsApi.Environment.Registry.Tests;

// Registrierungsschlüssel der IDE (Atlas.ToolsApi.Environment.Registry, #3536): Das Testprogramm läuft außerhalb der
// IDE, BorlandIDEServices ist nil. Ohne IDE gibt es keinen Schlüssel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeRegistryTests = class
  public
    [Test]
    procedure BaseKeyIsEmptyWithoutIde;
    [Test]
    procedure BaseKeyIsStable;
  end;

implementation

uses
  Atlas.ToolsApi.Environment.Registry;

{ TIdeRegistryTests }

procedure TIdeRegistryTests.BaseKeyIsEmptyWithoutIde;
begin
  Assert.AreEqual('', TAtlasIdeRegistry.BaseKey);
end;

procedure TIdeRegistryTests.BaseKeyIsStable;
begin
  Assert.AreEqual(TAtlasIdeRegistry.BaseKey, TAtlasIdeRegistry.BaseKey);
end;

end.
