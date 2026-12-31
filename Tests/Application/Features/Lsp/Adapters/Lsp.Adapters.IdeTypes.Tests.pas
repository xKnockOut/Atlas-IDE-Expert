unit Lsp.Adapters.IdeTypes.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Annahme der Meldung atlas/ideTypes.</summary>
  [TestFixture]
  TLspIdeTypesTests = class
  public
    [Test]
    procedure NotificationReplacesAndReports;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Contract,
  Lsp.Adapters.IdeTypes,
  Lsp.Providers.IdeTypes;

{ TLspIdeTypesTests }

procedure TLspIdeTypesTests.NotificationReplacesAndReports;
var
  mCatalog: ILspIdeTypeCatalog;
  mTypes: TLspIdeTypes;
  mDispatcher: TJsonRpcDispatcher;
  mMessage: TJSONObject;
  mReported: Integer;
begin
  mReported := -1;
  mTypes := nil;
  mDispatcher := nil;
  try
    mCatalog := TIdeTypeCatalog.Create;
    mTypes := TLspIdeTypes.Create(mCatalog);
    mDispatcher := TJsonRpcDispatcher.Create;
    mTypes.OnChanged :=
      procedure(ACount: Integer)
      begin
        mReported := ACount;
      end;
    mTypes.Attach(mDispatcher);
    mMessage := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","method":"' + TLspIdeTypes.cMethod +
      '","params":{"units":[{"unit":"Vendor.Grid","types":["TVendorGrid","TVendorColumn"]}]}}') as TJSONObject;
    try
      mDispatcher.DispatchMessage(mMessage).Free;
    finally
      mMessage.Free;
    end;
    Assert.AreEqual(2, mReported);
    Assert.AreEqual('Vendor.Grid', mTypes.Catalog.UnitsOf('TVendorColumn')[0]);
  finally
    mDispatcher.Free;
    mTypes.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspIdeTypesTests);

end.
