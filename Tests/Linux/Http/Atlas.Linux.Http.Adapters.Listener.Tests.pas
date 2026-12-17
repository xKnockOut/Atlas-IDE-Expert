unit Atlas.Linux.Http.Adapters.Listener.Tests;

// Tests für THttpLoopback unter Linux (#3990): freier Port, belegter Port und fehlende Gegenseite als
// EHttpListenError, Warten mit Zeitlimit ohne Verbindung oder Daten, Hin und Zurück über eine Verbindung, und eine
// geschlossene Gegenseite beim Lesen und Senden. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter
// Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxHttpLoopbackTests = class
  public
    /// <summary>Port 0 heißt: das System wählt; Port nennt den gewählten.</summary>
    [Test]
    procedure PortZeroPicksFreePort;
    [Test]
    procedure BusyPortRaises;
    [Test]
    procedure ConnectWithoutListenerRaises;
    /// <summary>Accept ohne Client und Receive ohne Daten enden nach dem Zeitlimit leer.</summary>
    [Test]
    procedure WaitingTimesOut;
    [Test]
    procedure SendsBothWays;
    /// <summary>Hat die Gegenseite geschlossen, liefert Receive False und keine Daten.</summary>
    [Test]
    procedure ReceiveAfterPeerClosed;
    /// <summary>Senden an eine geschlossene Gegenseite ist EHttpListenError, kein SIGPIPE.</summary>
    [Test]
    procedure SendToClosedPeerRaises;
    /// <summary>Ohne freien Deskriptor scheitert schon socket: EHttpListenError, kein Listener mit Deskriptor -1.
    /// </summary>
    [Test]
    procedure NoFreeDescriptorRaises;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  Atlas.Common.Http.Contract,
  Atlas.Linux.Http.Adapters.Listener,
  Atlas.Linux.Tests.Descriptors;

const
  cWaitMs = 2000;

function AsText(const ABytes: TBytes): string;
begin
  Result := TEncoding.ASCII.GetString(ABytes);
end;

function AsBytes(const AText: string): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes(AText);
end;

{ TLinuxHttpLoopbackTests }

procedure TLinuxHttpLoopbackTests.PortZeroPicksFreePort;
var
  mListener: IHttpListener;
begin
  mListener := THttpLoopback.Open(0);
  Assert.IsTrue((mListener.Port > 0) and (mListener.Port < 65536), IntToStr(mListener.Port));
end;

procedure TLinuxHttpLoopbackTests.BusyPortRaises;
var
  mListener: IHttpListener;
  mPort: Integer;
begin
  mListener := THttpLoopback.Open(0);
  mPort := mListener.Port;
  Assert.WillRaise(
    procedure
    begin
      THttpLoopback.Open(mPort);
    end, EHttpListenError);
end;

procedure TLinuxHttpLoopbackTests.ConnectWithoutListenerRaises;
var
  mListener: IHttpListener;
  mPort: Integer;
begin
  mListener := THttpLoopback.Open(0);
  mPort := mListener.Port;
  mListener := nil;
  Assert.WillRaise(
    procedure
    begin
      THttpLoopback.Connect(mPort);
    end, EHttpListenError);
end;

procedure TLinuxHttpLoopbackTests.WaitingTimesOut;
var
  mListener: IHttpListener;
  mClient, mServer: IHttpConnection;
  mData: TBytes;
begin
  mListener := THttpLoopback.Open(0);
  Assert.IsNull(mListener.Accept(50));
  mClient := THttpLoopback.Connect(mListener.Port);
  mServer := mListener.Accept(cWaitMs);
  Assert.IsNotNull(mServer);
  mData := AsBytes('alt');
  Assert.IsFalse(mServer.Receive(mData, 50));
  Assert.AreEqual(0, Integer(Length(mData)));
end;

procedure TLinuxHttpLoopbackTests.SendsBothWays;
var
  mListener: IHttpListener;
  mClient, mServer: IHttpConnection;
  mData: TBytes;
begin
  mListener := THttpLoopback.Open(0);
  mClient := THttpLoopback.Connect(mListener.Port);
  mServer := mListener.Accept(cWaitMs);
  mClient.Send(AsBytes('GET / HTTP/1.1'));
  Assert.IsTrue(mServer.Receive(mData, cWaitMs));
  Assert.AreEqual('GET / HTTP/1.1', AsText(mData));
  mServer.Send(AsBytes('HTTP/1.1 200 OK'));
  Assert.IsTrue(mClient.Receive(mData, cWaitMs));
  Assert.AreEqual('HTTP/1.1 200 OK', AsText(mData));
end;

procedure TLinuxHttpLoopbackTests.ReceiveAfterPeerClosed;
var
  mListener: IHttpListener;
  mClient, mServer: IHttpConnection;
  mData: TBytes;
begin
  mListener := THttpLoopback.Open(0);
  mClient := THttpLoopback.Connect(mListener.Port);
  mServer := mListener.Accept(cWaitMs);
  mClient := nil;
  Assert.IsFalse(mServer.Receive(mData, cWaitMs));
  Assert.AreEqual(0, Integer(Length(mData)));
end;

procedure TLinuxHttpLoopbackTests.SendToClosedPeerRaises;
var
  mListener: IHttpListener;
  mClient, mServer: IHttpConnection;
  mBlock: TBytes;
  mRound: Integer;
  mRaised: Boolean;
begin
  mListener := THttpLoopback.Open(0);
  mClient := THttpLoopback.Connect(mListener.Port);
  mServer := mListener.Accept(cWaitMs);
  mClient := nil;
  SetLength(mBlock, 65536);
  FillChar(mBlock[0], Length(mBlock), Ord('x'));
  mRaised := False;
  // Der erste Block kann noch im Puffer landen; spätestens nach der Antwort RST schlägt send fehl.
  for mRound := 1 to 50 do
  begin
    try
      mServer.Send(mBlock);
    except
      on EHttpListenError do
      begin
        mRaised := True;
        Break;
      end;
    end;
    Sleep(10);
  end;
  Assert.IsTrue(mRaised);
end;

procedure TLinuxHttpLoopbackTests.NoFreeDescriptorRaises;
var
  mListener: IHttpListener;
  mPort: Integer;
  mNoFds: TNoFreeDescriptors;
  mOpenError, mConnectError: string;
begin
  mListener := THttpLoopback.Open(0);
  mPort := mListener.Port;
  mOpenError := '';
  mConnectError := '';
  mNoFds := TNoFreeDescriptors.Take;
  try
    try
      THttpLoopback.Open(0);
    except
      on E: EHttpListenError do
        mOpenError := E.Message;
    end;
    try
      THttpLoopback.Connect(mPort);
    except
      on E: EHttpListenError do
        mConnectError := E.Message;
    end;
  finally
    mNoFds.Restore;
  end;
  Assert.IsTrue(mOpenError.StartsWith('socket:'), mOpenError);
  Assert.IsTrue(mConnectError.StartsWith('socket:'), mConnectError);
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxHttpLoopbackTests);
{$ENDIF}

end.
