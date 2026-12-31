unit Atlas.IDE.Assistants.Access.Internals.LinkServer.Tests;

// WebSocket-Server der Assistenten-Kopplung (#2377) über echte Verbindungen auf 127.0.0.1: Handschlag, Text an den
// Client, und ein Client, der nicht mehr liest, hält weder das Senden noch das Freigeben des Servers auf (#4558).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Assistants.Access.Internals.LinkServer;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasLinkServerTests = class
  private
    FServer: TAtlasLinkServer;
    FClient: NativeUInt;
    FConnection: Integer;
    /// <summary>Client verbinden und anmelden; FConnection ist danach seine Nummer.</summary>
    procedure Connect;
    /// <summary>Wartet auf ein Ereignis der Art AKind; False nach der Frist.</summary>
    function Await(AKind: TAtlasLinkServerEventKind): Boolean;
    /// <summary>Trennt den Client.</summary>
    procedure CloseClient;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TextReachesTheClient;
    /// <summary>Der Sendepuffer läuft voll: Senden endet mit False und die Verbindung ist getrennt.</summary>
    [Test]
    procedure ClientThatStopsReadingIsDisconnected;
    /// <summary>Trennen und Freigeben warten nicht auf einen Client, der nicht liest.</summary>
    [Test]
    procedure DropAndFreeDoNotWaitForTheClient;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.SysUtils;

const
  cWinsock = 'ws2_32.dll';
  cToken = 'geheim';
  cTokenHeader = 'x-test-token';
  cAfInet = 2;
  cSockStream = 1;
  cIpProtoTcp = 6;
  cLoopback = $7F000001;
  /// <summary>So lange darf ein Schritt höchstens dauern, bevor er als hängend gilt.</summary>
  cHangMs = 20000;
  /// <summary>Genug Text, um jeden Sendepuffer zu füllen: cChunks Nachrichten zu cChunkChars Zeichen.</summary>
  cChunkChars = 1024 * 1024;
  cChunks = 64;

type
  TClientAddress = record
    Family: Word;
    Port: Word;
    Address: Cardinal;
    Zero: array[0..7] of Byte;
  end;

  /// <summary>Führt AProc in einem eigenen Thread aus, damit ein hängender Schritt den Test scheitern lässt.</summary>
  TStep = class(TThread)
  private
    FProc: TProc;
    FDone: TEvent;
  protected
    procedure Execute; override;
  public
    constructor Create(const AProc: TProc);
    destructor Destroy; override;
    /// <summary>True, wenn der Schritt innerhalb von cHangMs fertig wird.</summary>
    function Finishes: Boolean;
  end;

function WsSocket(AFamily, AType, AProtocol: Integer): NativeUInt; stdcall; external cWinsock name 'socket';
function WsConnect(ASocket: NativeUInt; AAddress: Pointer; ALength: Integer): Integer; stdcall;
  external cWinsock name 'connect';
function WsRecv(ASocket: NativeUInt; ABuffer: Pointer; ALength, AFlags: Integer): Integer; stdcall;
  external cWinsock name 'recv';
function WsSend(ASocket: NativeUInt; ABuffer: Pointer; ALength, AFlags: Integer): Integer; stdcall;
  external cWinsock name 'send';
function WsClose(ASocket: NativeUInt): Integer; stdcall; external cWinsock name 'closesocket';
function WsHostToNet16(AValue: Word): Word; stdcall; external cWinsock name 'htons';
function WsHostToNet32(AValue: Cardinal): Cardinal; stdcall; external cWinsock name 'htonl';

{ TStep }

constructor TStep.Create(const AProc: TProc);
begin
  FProc := AProc;
  FDone := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TStep.Destroy;
begin
  inherited Destroy;
  FDone.Free;
end;

procedure TStep.Execute;
begin
  try
    FProc();
  finally
    FDone.SetEvent;
  end;
end;

function TStep.Finishes: Boolean;
begin
  Result := FDone.WaitFor(cHangMs) = TWaitResult.wrSignaled;
end;

{ TAtlasLinkServerTests }

procedure TAtlasLinkServerTests.SetUp;
begin
  FClient := 0;
  FConnection := 0;
  FServer := TAtlasLinkServer.Create(cToken, cTokenHeader);
  Assert.IsTrue(FServer.Open(
    function: Cardinal
    begin
      Result := Cardinal(Random(MaxInt));
    end), 'freier Port');
  Connect;
end;

procedure TAtlasLinkServerTests.TearDown;
begin
  CloseClient;
  FreeAndNil(FServer);
end;

procedure TAtlasLinkServerTests.Connect;
var
  mAddress: TClientAddress;
  mRequest: TBytes;
begin
  FClient := WsSocket(cAfInet, cSockStream, cIpProtoTcp);
  mAddress := Default(TClientAddress);
  mAddress.Family := cAfInet;
  mAddress.Port := WsHostToNet16(Word(FServer.Port));
  mAddress.Address := WsHostToNet32(cLoopback);
  Assert.AreEqual(0, WsConnect(FClient, @mAddress, SizeOf(mAddress)), 'connect');
  mRequest := TEncoding.ASCII.GetBytes('GET / HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10'Upgrade: websocket'#13#10 +
    'Connection: Upgrade'#13#10'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ=='#13#10 +
    'Sec-WebSocket-Version: 13'#13#10 + cTokenHeader + ': ' + cToken + #13#10#13#10);
  Assert.AreEqual(Integer(Length(mRequest)), WsSend(FClient, @mRequest[0], Length(mRequest), 0), 'Handschlag');
  Assert.IsTrue(Await(TAtlasLinkServerEventKind.Connected), 'verbunden');
end;

procedure TAtlasLinkServerTests.CloseClient;
begin
  if FClient <> 0 then
  begin
    WsClose(FClient);
    FClient := 0;
  end;
end;

function TAtlasLinkServerTests.Await(AKind: TAtlasLinkServerEventKind): Boolean;
const
  cStepMs = 10;
var
  mEvent: TAtlasLinkServerEvent;
  mWaited: Integer;
begin
  Result := False;
  mWaited := 0;
  while not Result and (mWaited < cHangMs) do
  begin
    for mEvent in FServer.TakeEvents do
    begin
      if mEvent.Kind = AKind then
      begin
        FConnection := mEvent.Connection;
        Result := True;
      end;
    end;
    if not Result then
    begin
      TThread.Sleep(cStepMs);
      Inc(mWaited, cStepMs);
    end;
  end;
end;

procedure TAtlasLinkServerTests.TextReachesTheClient;
var
  mBuffer: TBytes;
  mCount, mRead: Integer;
  mText: string;
begin
  Assert.IsTrue(FServer.Send(FConnection, 'Hallo'));
  mBuffer := nil;
  SetLength(mBuffer, 4096);
  mCount := 0;
  mText := '';
  // Antwort auf den Handschlag und Rahmen können in einem oder mehreren Stücken kommen.
  while not mText.EndsWith('Hallo') do
  begin
    mRead := WsRecv(FClient, @mBuffer[mCount], Length(mBuffer) - mCount, 0);
    Assert.IsTrue(mRead > 0, 'Verbindung steht');
    Inc(mCount, mRead);
    mText := TEncoding.ANSI.GetString(mBuffer, 0, mCount);
  end;
  Assert.StartsWith('HTTP/1.1 101', mText);
end;

procedure TAtlasLinkServerTests.ClientThatStopsReadingIsDisconnected;
var
  mStep: TStep;
  mSent: Boolean;
  mFinished: Boolean;
begin
  mSent := True;
  mStep := TStep.Create(
    procedure
    var
      mChunk: Integer;
      mText: string;
    begin
      mText := StringOfChar(Char('x'), cChunkChars);
      for mChunk := 1 to cChunks do
      begin
        mSent := mSent and FServer.Send(FConnection, mText);
      end;
    end);
  try
    mFinished := mStep.Finishes;
    if not mFinished then
    begin
      // Löst den hängenden Schritt, damit der Test endet.
      CloseClient;
    end;
  finally
    mStep.Free;
  end;
  Assert.IsTrue(mFinished, 'Senden kehrt zurück');
  Assert.IsFalse(mSent, 'der Client nimmt nicht alles an');
  Assert.IsTrue(Await(TAtlasLinkServerEventKind.Disconnected), 'getrennt gemeldet');
end;

procedure TAtlasLinkServerTests.DropAndFreeDoNotWaitForTheClient;
var
  mStep: TStep;
  mFinished: Boolean;
begin
  mStep := TStep.Create(
    procedure
    var
      mText: string;
    begin
      mText := StringOfChar(Char('x'), cChunkChars);
      while FServer.Send(FConnection, mText) do
      begin
        // Bis der Puffer voll ist.
      end;
      FServer.Drop(FConnection);
      FreeAndNil(FServer);
    end);
  try
    mFinished := mStep.Finishes;
    if not mFinished then
    begin
      CloseClient;
    end;
  finally
    mStep.Free;
  end;
  Assert.IsTrue(mFinished, 'Trennen und Freigeben kehren zurück');
end;

end.
