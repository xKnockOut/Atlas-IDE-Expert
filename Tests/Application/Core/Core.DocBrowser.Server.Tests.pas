unit Core.DocBrowser.Server.Tests;

// atlas/docServe (#2430): Adresse der Webseiten, einmal gestartet; ohne Port keine.

interface

uses
  DUnitX.TestFramework,
  Core.DocBrowser.TestSupport;

type
  [TestFixture]
  TCoreDocServerTests = class
  private
    FBench: TDocBrowserBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Webseiten: Adresse mit dem Port des Listeners, nur einmal geöffnet.</summary>
    [Test]
    procedure ServeOpensListenerOnce;
    /// <summary>Webseiten ohne Listener bzw. mit belegtem Port: keine Adresse.</summary>
    [Test]
    procedure ServeWithoutPortGivesNoUrl;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Http.Contract,
  Core.DocBrowser.Server;

const
  cPort = 47123;

type
  /// <summary>Listener ohne Verbindungen mit festem Port.</summary>
  TIdleListener = class(TInterfacedObject, IHttpListener)
  public
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

function TIdleListener.Port: Integer;
begin
  Result := cPort;
end;

function TIdleListener.Accept(ATimeoutMs: Integer): IHttpConnection;
begin
  Sleep(1);
  Result := nil;
end;

{ TCoreDocServerTests }

procedure TCoreDocServerTests.Setup;
begin
  FBench := TDocBrowserBench.Create;
end;

procedure TCoreDocServerTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TCoreDocServerTests.ServeOpensListenerOnce;
var
  mServer: TCoreDocServer;
  mOpened: Integer;
  mFactory: THttpListenerFactory;
begin
  mOpened := 0;
  mFactory :=
    function(APort: Integer): IHttpListener
    begin
      Inc(mOpened);
      Result := TIdleListener.Create;
    end;
  mServer := TCoreDocServer.Create(FBench.Source, mFactory, nil);
  try
    Assert.AreEqual('http://127.0.0.1:47123/', mServer.Url);
    Assert.AreEqual('http://127.0.0.1:47123/', mServer.Url);
    Assert.AreEqual(1, mOpened);
  finally
    mServer.Free;
  end;
end;

procedure TCoreDocServerTests.ServeWithoutPortGivesNoUrl;
var
  mServer: TCoreDocServer;
  mFactory: THttpListenerFactory;
begin
  mServer := TCoreDocServer.Create(FBench.Source, nil, nil);
  try
    Assert.AreEqual('', mServer.Url);
  finally
    mServer.Free;
  end;
  mFactory :=
    function(APort: Integer): IHttpListener
    begin
      raise EHttpListenError.Create('belegt');
    end;
  mServer := TCoreDocServer.Create(FBench.Source, mFactory, nil);
  try
    Assert.AreEqual('', mServer.Url);
  finally
    mServer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreDocServerTests);

end.
