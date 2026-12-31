unit Atlas.Common.JsonRpc.SilentTransport.Tests;

// Transport ohne Gegenstelle: Schreiben bleibt ohne Wirkung und lässt die Nachricht beim Aufrufer, Lesen meldet das
// Ende der Eingabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TJsonRpcSilentTransportTests = class
  public
    [Test]
    procedure WriteKeepsMessage;
    [Test]
    procedure ReadReportsClosed;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.SilentTransport;

{ TJsonRpcSilentTransportTests }

procedure TJsonRpcSilentTransportTests.WriteKeepsMessage;
var
  mTransport: IJsonRpcTransport;
  mMessage: TJSONObject;
begin
  mTransport := TJsonRpcSilentTransport.Create;
  mMessage := TJSONObject.Create;
  try
    mMessage.AddPair('method', 'window/logMessage');
    mTransport.WriteMessage(mMessage);
    Assert.AreEqual('window/logMessage', mMessage.GetValue('method').Value);
  finally
    mMessage.Free;
  end;
end;

procedure TJsonRpcSilentTransportTests.ReadReportsClosed;
var
  mTransport: IJsonRpcTransport;
begin
  mTransport := TJsonRpcSilentTransport.Create;
  Assert.WillRaise(
    procedure
    begin
      mTransport.ReadMessage.Free;
    end, EJsonRpcTransportClosed);
end;

initialization
  TDUnitX.RegisterTestFixture(TJsonRpcSilentTransportTests);

end.
