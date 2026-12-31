unit Atlas.Plugin.Lsp.Session.Json.Tests;

// Lesen der Antworten des Servers ohne Sitzung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSessionJsonTests = class
  public
    /// <summary>atlasAccess (#2994): Art je Verwendung; ohne Feld oder bei fremdem Namen None.</summary>
    [Test]
    procedure AccessFromJson;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session.Json;

{ TLspSessionJsonTests }

procedure TLspSessionJsonTests.AccessFromJson;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas","atlasAccess":"write"}');
  try
    Assert.AreEqual(Ord(TAtlasAccess.Write), Ord(TAtlasAccesses.FromJson(mJson)));
  finally
    mJson.Free;
  end;
  mJson := TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/a.pas"}');
  try
    Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.FromJson(mJson)));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(Ord(TAtlasAccess.TypeRef), Ord(TAtlasAccesses.Parse('type')));
  Assert.AreEqual(Ord(TAtlasAccess.Address), Ord(TAtlasAccesses.Parse('Address')));
  Assert.AreEqual(Ord(TAtlasAccess.Unknown), Ord(TAtlasAccesses.Parse('unknown')));
  Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.Parse('später')));
  Assert.AreEqual(Ord(TAtlasAccess.None), Ord(TAtlasAccesses.FromJson(nil)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSessionJsonTests);

end.
