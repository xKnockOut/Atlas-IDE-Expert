unit Mcp.Internals.Arguments.Tests;

// Tests für Eingabeschema und Argumente der MCP-Werkzeuge: Pflichtparameter
// im Schema, fehlende und leere Pflichtargumente, fehlende optionale.

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpArgumentsTests = class
  private
    FArguments: TJSONObject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SchemaRequiresAllByDefault;
    [Test]
    procedure SchemaRequiresOnlyTheFirst;
    [Test]
    procedure ReadsOptionalAndRequired;
    [Test]
    procedure RejectsMissingAndEmpty;
  end;

implementation

uses
  System.SysUtils,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments;

{ TMcpArgumentsTests }

procedure TMcpArgumentsTests.Setup;
begin
  FArguments := TJSONObject.Create;
  FArguments.AddPair('name', 'Farben');
  FArguments.AddPair('leer', '');
end;

procedure TMcpArgumentsTests.TearDown;
begin
  FreeAndNil(FArguments);
end;

procedure TMcpArgumentsTests.SchemaRequiresAllByDefault;
begin
  Assert.AreEqual('{"type":"object","properties":{"a":{"type":"string","description":"A \"x\""},' +
    '"b":{"type":"string","description":"B"}},"required":["a","b"]}',
    TMcpArgs.StringSchema(['a', 'b'], ['A "x"', 'B']));
end;

procedure TMcpArgumentsTests.SchemaRequiresOnlyTheFirst;
begin
  Assert.IsTrue(TMcpArgs.StringSchema(['a', 'b'], ['A', 'B'], 1).EndsWith('"required":["a"]}'));
  Assert.IsTrue(TMcpArgs.StringSchema(['a'], ['A'], 0).EndsWith('"required":[]}'));
end;

procedure TMcpArgumentsTests.ReadsOptionalAndRequired;
begin
  Assert.AreEqual('Farben', TMcpArgs.RequiredString(FArguments, 'name'));
  Assert.AreEqual('Farben', TMcpArgs.OptionalString(FArguments, 'name'));
  Assert.AreEqual('', TMcpArgs.OptionalString(FArguments, 'fehlt'));
  Assert.AreEqual('', TMcpArgs.OptionalString(nil, 'name'));
end;

procedure TMcpArgumentsTests.RejectsMissingAndEmpty;
var
  mName: string;
begin
  for mName in TArray<string>.Create('fehlt', 'leer') do
  begin
    try
      TMcpArgs.RequiredString(FArguments, mName);
      Assert.Fail('Ausnahme erwartet: ' + mName);
    except
      on E: EMcpToolError do
      begin
        Assert.Contains(E.Message, '"' + mName + '"');
      end;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpArgumentsTests);

end.
