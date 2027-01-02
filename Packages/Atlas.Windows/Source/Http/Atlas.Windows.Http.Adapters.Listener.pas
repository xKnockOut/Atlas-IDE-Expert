/// <summary>Lauschender TCP-Socket nur an 127.0.0.1 für THttpServer unter Windows über Winsock (Framework-Feature Http,
/// #2429).</summary>
/// <remarks>
/// Framework-Feature "Http" für Windows (#2429): Gegenstück zu Atlas.Linux.Http.Adapters.Listener. Lauschender
/// TCP-Socket nur an 127.0.0.1 für THttpServer (Contract in Atlas.Common.Http.Contract) über Winsock; Warten mit
/// select.</remarks>
unit Atlas.Windows.Http.Adapters.Listener;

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
  Winapi.Winsock2;

const
  cBacklog = 16;
  cChunk = 8192;
  cWinsockVersion = $0202;

type
  TSocketConnection = class(TInterfacedObject, IHttpConnection)
  private
    FSocket: TSocket;
    FCleanup: Boolean;
  public
    constructor Create(ASocket: TSocket; ACleanup: Boolean);
    destructor Destroy; override;
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    procedure Send(const AData: TBytes);
  end;

  TSocketListener = class(TInterfacedObject, IHttpListener)
  private
    FSocket: TSocket;
    FPort: Integer;
  public
    constructor Create(ASocket: TSocket; APort: Integer);
    destructor Destroy; override;
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

/// <summary>True, wenn ASocket binnen ATimeoutMs lesbar wird (Daten oder neue Verbindung).</summary>
function WaitReadable(ASocket: TSocket; ATimeoutMs: Integer): Boolean;
var
  mSet: TFDSet;
  mTime: TTimeVal;
begin
  mSet.fd_count := 1;
  mSet.fd_array[0] := ASocket;
  mTime.tv_sec := ATimeoutMs div 1000;
  mTime.tv_usec := (ATimeoutMs mod 1000) * 1000;
  Result := Winapi.Winsock2.select(0, @mSet, nil, nil, @mTime) > 0;
end;

constructor TSocketConnection.Create(ASocket: TSocket; ACleanup: Boolean);
begin
  inherited Create;
  FSocket := ASocket;
  FCleanup := ACleanup;
end;

destructor TSocketConnection.Destroy;
begin
  closesocket(FSocket);
  if FCleanup then
  begin
    WSACleanup;
  end;
  inherited;
end;

function TSocketConnection.Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
var
  mCount: Integer;
begin
  AData := nil;
  if not WaitReadable(FSocket, ATimeoutMs) then
  begin
    Exit(False);
  end;
  SetLength(AData, cChunk);
  mCount := recv(FSocket, AData[0], cChunk, 0);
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
  mOffset, mCount: Integer;
begin
  mOffset := 0;
  while mOffset < Length(AData) do
  begin
    mCount := Winapi.Winsock2.send(FSocket, AData[mOffset], Length(AData) - mOffset, 0);
    if mCount <= 0 then
    begin
      raise EHttpListenError.CreateFmt('send: %d', [WSAGetLastError]);
    end;
    Inc(mOffset, mCount);
  end;
end;

constructor TSocketListener.Create(ASocket: TSocket; APort: Integer);
begin
  inherited Create;
  FSocket := ASocket;
  FPort := APort;
end;

destructor TSocketListener.Destroy;
begin
  closesocket(FSocket);
  WSACleanup;
  inherited;
end;

function TSocketListener.Port: Integer;
begin
  Result := FPort;
end;

function TSocketListener.Accept(ATimeoutMs: Integer): IHttpConnection;
var
  mClient: TSocket;
begin
  Result := nil;
  if not WaitReadable(FSocket, ATimeoutMs) then
  begin
    Exit;
  end;
  mClient := Winapi.Winsock2.accept(FSocket, nil, nil);
  if mClient <> INVALID_SOCKET then
  begin
    Result := TSocketConnection.Create(mClient, False);
  end;
end;

/// <summary>Winsock gestartet und TCP-Socket mit Adresse 127.0.0.1:APort; mit WSACleanup zu beenden.</summary>
function NewSocket(APort: Integer; out AAddress: TSockAddrIn): TSocket;
var
  mData: TWSAData;
  mError: Integer;
begin
  // WSAStartup meldet seinen Fehler selbst; WSAGetLastError gilt erst danach.
  mError := WSAStartup(cWinsockVersion, mData);
  if mError <> 0 then
  begin
    raise EHttpListenError.CreateFmt('WSAStartup: %d', [mError]);
  end;
  Result := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if Result = INVALID_SOCKET then
  begin
    // Vor dem Aufräumen lesen, es überschreibt den Code.
    mError := WSAGetLastError;
    WSACleanup;
    raise EHttpListenError.CreateFmt('socket: %d', [mError]);
  end;
  FillChar(AAddress, SizeOf(AAddress), 0);
  AAddress.sin_family := AF_INET;
  AAddress.sin_port := htons(Word(APort));
  AAddress.sin_addr.S_addr := htonl(THttpLoopbackAddress.cValue);
end;

class function THttpLoopback.Open(APort: Integer): IHttpListener;
var
  mSocket: TSocket;
  mAddress: TSockAddrIn;
  mLength: Integer;
begin
  mSocket := NewSocket(APort, mAddress);
  // Delphis Winapi.Winsock2 nimmt die Adresse als var-Parameter, FPC als Zeiger (E2197).
  if (bind(mSocket, {$IFDEF FPC}PSockAddr(@mAddress){$ELSE}PSockAddr(@mAddress)^{$ENDIF},
    SizeOf(mAddress)) = SOCKET_ERROR) or
    (listen(mSocket, cBacklog) = SOCKET_ERROR) then
  begin
    closesocket(mSocket);
    WSACleanup;
    raise EHttpListenError.CreateFmt('bind 127.0.0.1:%d', [APort]);
  end;
  mLength := SizeOf(mAddress);
  getsockname(mSocket, {$IFDEF FPC}PSockAddr(@mAddress){$ELSE}PSockAddr(@mAddress)^{$ENDIF}, mLength);
  Result := TSocketListener.Create(mSocket, ntohs(mAddress.sin_port));
end;

class function THttpLoopback.Connect(APort: Integer): IHttpConnection;
var
  mSocket: TSocket;
  mAddress: TSockAddrIn;
  mError: Integer;
begin
  mSocket := NewSocket(APort, mAddress);
  if Winapi.Winsock2.connect(mSocket, {$IFDEF FPC}PSockAddr(@mAddress){$ELSE}PSockAddr(@mAddress)^{$ENDIF},
    SizeOf(mAddress)) = SOCKET_ERROR then
  begin
    // Vor dem Aufräumen lesen, es überschreibt den Code.
    mError := WSAGetLastError;
    closesocket(mSocket);
    WSACleanup;
    raise EHttpListenError.CreateFmt('connect: %d', [mError]);
  end;
  Result := TSocketConnection.Create(mSocket, True);
end;

end.
