/// <summary>Framework-Feature "Http" für Linux (#2429): Gegenstück zu Atlas.Windows.Http.Adapters.Listener. Lauschender
/// TCP-Socket nur an 127.0.0.1 für THttpServer (Contract in Atlas.Common.Http.Contract); Warten mit poll, Senden ohne
/// SIGPIPE.</summary>
unit Atlas.Linux.Http.Adapters.Listener;

interface

uses
  System.SysUtils,
  Atlas.Common.Http.Contract,
  Atlas.Text.TestSeam;

type
  THttpLoopback = class
  public
    /// <summary>Lauscht an 127.0.0.1:APort (0 = freier Port); EHttpListenError, wenn der Port belegt ist.</summary>
    class function Open(APort: Integer): IHttpListener; static;
    /// <summary>Verbindung zu 127.0.0.1:APort (Gegenseite, für Tests); EHttpListenError, wenn niemand
    /// lauscht.</summary>
    [TestSeam]
    class function Connect(APort: Integer): IHttpConnection; static;
  end;

implementation

uses
  BaseUnix,
  Sockets;

const
  cMsgNoSignal = $4000;
  cBacklog = 16;
  cChunk = 8192;

type
  TSocketConnection = class(TInterfacedObject, IHttpConnection)
  private
    FSocket: cint;
  public
    constructor Create(ASocket: cint);
    destructor Destroy; override;
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    procedure Send(const AData: TBytes);
  end;

  TSocketListener = class(TInterfacedObject, IHttpListener)
  private
    FSocket: cint;
    FPort: Integer;
  public
    constructor Create(ASocket: cint; APort: Integer);
    destructor Destroy; override;
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

/// <summary>True, wenn ASocket binnen ATimeoutMs lesbar wird (Daten oder neue Verbindung).</summary>
function WaitReadable(ASocket: cint; ATimeoutMs: Integer): Boolean;
var
  mPoll: pollfd;
begin
  mPoll.fd := ASocket;
  mPoll.events := POLLIN;
  mPoll.revents := 0;
  Result := FpPoll(@mPoll, 1, ATimeoutMs) > 0;
end;

constructor TSocketConnection.Create(ASocket: cint);
begin
  inherited Create;
  FSocket := ASocket;
end;

destructor TSocketConnection.Destroy;
begin
  CloseSocket(FSocket);
  inherited;
end;

function TSocketConnection.Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
var
  mCount: ssize_t;
begin
  AData := nil;
  if not WaitReadable(FSocket, ATimeoutMs) then
  begin
    Exit(False);
  end;
  SetLength(AData, cChunk);
  mCount := fpRecv(FSocket, @AData[0], cChunk, 0);
  Result := mCount > 0;
  if Result then
  begin
    SetLength(AData, mCount);
  end
  else
  begin
    AData := nil;
  end;
end;

procedure TSocketConnection.Send(const AData: TBytes);
var
  mOffset: Integer;
  mCount: ssize_t;
begin
  mOffset := 0;
  while mOffset < Length(AData) do
  begin
    mCount := fpSend(FSocket, @AData[mOffset], Length(AData) - mOffset, cMsgNoSignal);
    if mCount <= 0 then
    begin
      raise EHttpListenError.CreateFmt('send: %d', [SocketError]);
    end;
    Inc(mOffset, mCount);
  end;
end;

constructor TSocketListener.Create(ASocket: cint; APort: Integer);
begin
  inherited Create;
  FSocket := ASocket;
  FPort := APort;
end;

destructor TSocketListener.Destroy;
begin
  CloseSocket(FSocket);
  inherited;
end;

function TSocketListener.Port: Integer;
begin
  Result := FPort;
end;

function TSocketListener.Accept(ATimeoutMs: Integer): IHttpConnection;
var
  mClient: cint;
begin
  Result := nil;
  if not WaitReadable(FSocket, ATimeoutMs) then
  begin
    Exit;
  end;
  mClient := fpAccept(FSocket, nil, nil);
  if mClient >= 0 then
  begin
    Result := TSocketConnection.Create(mClient);
  end;
end;

class function THttpLoopback.Open(APort: Integer): IHttpListener;
var
  mSocket: cint;
  mAddress: TInetSockAddr;
  mLength: TSockLen;
  mOne: cint;
begin
  mSocket := fpSocket(AF_INET, SOCK_STREAM, 0);
  if mSocket < 0 then
  begin
    raise EHttpListenError.CreateFmt('socket: %d', [SocketError]);
  end;
  mOne := 1;
  fpSetSockOpt(mSocket, SOL_SOCKET, SO_REUSEADDR, @mOne, SizeOf(mOne));
  FillChar(mAddress, SizeOf(mAddress), 0);
  mAddress.sin_family := AF_INET;
  mAddress.sin_port := htons(Word(APort));
  mAddress.sin_addr.s_addr := htonl(THttpLoopbackAddress.cValue);
  if (fpBind(mSocket, @mAddress, SizeOf(mAddress)) <> 0) or (fpListen(mSocket, cBacklog) <> 0) then
  begin
    CloseSocket(mSocket);
    raise EHttpListenError.CreateFmt('bind 127.0.0.1:%d', [APort]);
  end;
  mLength := SizeOf(mAddress);
  fpGetSockName(mSocket, @mAddress, @mLength);
  Result := TSocketListener.Create(mSocket, ntohs(mAddress.sin_port));
end;

class function THttpLoopback.Connect(APort: Integer): IHttpConnection;
var
  mSocket: cint;
  mAddress: TInetSockAddr;
begin
  mSocket := fpSocket(AF_INET, SOCK_STREAM, 0);
  if mSocket < 0 then
  begin
    raise EHttpListenError.CreateFmt('socket: %d', [SocketError]);
  end;
  FillChar(mAddress, SizeOf(mAddress), 0);
  mAddress.sin_family := AF_INET;
  mAddress.sin_port := htons(Word(APort));
  mAddress.sin_addr.s_addr := htonl(THttpLoopbackAddress.cValue);
  if fpConnect(mSocket, @mAddress, SizeOf(mAddress)) <> 0 then
  begin
    CloseSocket(mSocket);
    raise EHttpListenError.CreateFmt('connect: %d', [SocketError]);
  end;
  Result := TSocketConnection.Create(mSocket);
end;

end.
