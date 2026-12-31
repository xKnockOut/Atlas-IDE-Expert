unit Shell.Composition.ClientStart.Tests;

// Start nach initialized auf allen Teilen: Clientname aus initialize, ohne gemeldete Ordner werden Arbeitsbereiche
// aus den geöffneten Dateien abgeleitet.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Parts;

type
  [TestFixture]
  TShellClientStartTests = class
  private
    FParts: TShellParts;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Name aus clientInfo gilt für die Sitzung.</summary>
    [Test]
    procedure TakesClientName;
    /// <summary>Ohne gemeldete Ordner leitet der Server Arbeitsbereiche aus den Dateien ab.</summary>
    [Test]
    procedure NoFoldersDerivesWorkspaces;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  System.JSON,
  Shell.Composition.ClientStart,
  Shell.Composition.TestSupport;

function NewParts: TShellParts;
begin
  Result := TShellParts.Create;
  Result.Channel.Logger := TLogger.Create;
  Result.Channel.Transport := TJsonRpcStreamTransport.Create(TMemoryStream.Create, TMemoryStream.Create, True);
end;

/// <summary>Schickt initialize mit Clientname an den Verteiler.</summary>
procedure Initialize(AParts: TShellParts; const AClient: string);
var
  mMessage: TJSONObject;
  mParams: TJSONObject;
  mInfo: TJSONObject;
  mAnswer: TJSONObject;
begin
  mInfo := TJSONObject.Create;
  mInfo.AddPair('name', AClient);
  mParams := TJSONObject.Create;
  mParams.AddPair('clientInfo', mInfo);
  mParams.AddPair('capabilities', TJSONObject.Create);
  mMessage := TJSONObject.Create;
  try
    mMessage.AddPair('jsonrpc', '2.0');
    mMessage.AddPair('id', TJSONNumber.Create(1));
    mMessage.AddPair('method', 'initialize');
    mMessage.AddPair('params', mParams);
    mAnswer := AParts.Protocol.Dispatcher.DispatchMessage(mMessage);
    mAnswer.Free;
  finally
    mMessage.Free;
  end;
end;

{ TShellClientStartTests }

procedure TShellClientStartTests.Setup;
begin
  FParts := NewParts;
  TShellTest.WireAll(FParts);
end;

procedure TShellClientStartTests.TearDown;
begin
  FreeAndNil(FParts);
end;

procedure TShellClientStartTests.TakesClientName;
begin
  Initialize(FParts, 'Testclient');
  TShellClientStart.Initialized(FParts);
  Assert.AreEqual('Testclient', FParts.Session.ClientName);
end;

procedure TShellClientStartTests.NoFoldersDerivesWorkspaces;
begin
  Initialize(FParts, 'Testclient');
  TShellClientStart.Initialized(FParts);
  Assert.IsTrue(FParts.DeriveWorkspaces);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellClientStartTests);

end.
