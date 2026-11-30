unit Atlas.Common.Http.Server.Tests;

// Tests von THttpServer (#2429) mit Verbindungen im Speicher: eine Anfrage beantworten, Fehler als 400, 431, 405
// und 500, Annehmen im eigenen Thread bis zum Freigeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  THttpServerTests = class
  public
    /// <summary>GET in zwei Stücken: der Handler bekommt den Pfad, die Antwort geht zurück.</summary>
    [Test]
    procedure ServesRequestInPieces;
    /// <summary>Kaputter Kopf: 400, ohne den Handler zu rufen.</summary>
    [Test]
    procedure BadRequestIs400;
    /// <summary>Kopf über der Grenze: 431.</summary>
    [Test]
    procedure HugeHeadIs431;
    /// <summary>POST: 405, nur GET und HEAD.</summary>
    [Test]
    procedure PostIs405;
    /// <summary>Ausnahme im Handler: 500 mit der Meldung.</summary>
    [Test]
    procedure HandlerErrorIs500;
    /// <summary>Server nimmt im Thread Verbindungen an und beantwortet sie; Freigeben hält ihn an.</summary>
    [Test]
    procedure AcceptsUntilFreed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Messages,
  Atlas.Common.Http.Server;

type
  TFakeConnection = class(TInterfacedObject, IHttpConnection)
  private
    FPieces: TArray<string>;
    FNext: Integer;
    FSent: string;
    FDone: TEvent;
  public
    constructor Create(const APieces: TArray<string>);
    destructor Destroy; override;
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    procedure Send(const AData: TBytes);
    property Sent: string read FSent;
    property Done: TEvent read FDone;
  end;

  TFakeListener = class(TInterfacedObject, IHttpListener)
  private
    FLock: TCriticalSection;
    FWaiting: IHttpConnection;
  public
    constructor Create;
    destructor Destroy; override;
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
    procedure Offer(const AConnection: IHttpConnection);
  end;

constructor TFakeConnection.Create(const APieces: TArray<string>);
begin
  inherited Create;
  FPieces := APieces;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TFakeConnection.Destroy;
begin
  FDone.Free;
  inherited;
end;

function TFakeConnection.Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
begin
  Result := FNext < Length(FPieces);
  if Result then
  begin
    AData := TEncoding.UTF8.GetBytes(FPieces[FNext]);
    Inc(FNext);
  end
  else
  begin
    AData := nil;
  end;
end;

procedure TFakeConnection.Send(const AData: TBytes);
begin
  FSent := FSent + TEncoding.UTF8.GetString(AData);
  FDone.SetEvent;
end;

constructor TFakeListener.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TFakeListener.Destroy;
begin
  FWaiting := nil;
  FLock.Free;
  inherited;
end;

function TFakeListener.Port: Integer;
begin
  Result := 4711;
end;

function TFakeListener.Accept(ATimeoutMs: Integer): IHttpConnection;
begin
  FLock.Enter;
  try
    Result := FWaiting;
    FWaiting := nil;
  finally
    FLock.Leave;
  end;
  if Result = nil then
  begin
    TThread.Sleep(5);
  end;
end;

procedure TFakeListener.Offer(const AConnection: IHttpConnection);
begin
  FLock.Enter;
  try
    FWaiting := AConnection;
  finally
    FLock.Leave;
  end;
end;

function EchoPath(const ARequest: THttpRequest): THttpResponse;
begin
  Result := THttpResponse.Text(200, 'text/plain', 'Pfad ' + ARequest.Path);
end;

function Serve(const APieces: TArray<string>): string;
var
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
begin
  mConnection := TFakeConnection.Create(APieces);
  mKeep := mConnection;
  THttpServer.Serve(mKeep, EchoPath);
  Result := mConnection.Sent;
end;

procedure THttpServerTests.ServesRequestInPieces;
var
  mSent: string;
begin
  mSent := Serve(TArray<string>.Create('GET /doc/Ein', 'heit HTTP/1.1'#13#10'Host: x'#13#10#13#10));
  Assert.IsTrue(mSent.StartsWith('HTTP/1.1 200 OK'#13#10), mSent);
  Assert.IsTrue(mSent.EndsWith(#13#10#13#10'Pfad /doc/Einheit'), mSent);
end;

procedure THttpServerTests.BadRequestIs400;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('Unsinn'#13#10#13#10)).StartsWith('HTTP/1.1 400 '));
end;

procedure THttpServerTests.HugeHeadIs431;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('GET /' + StringOfChar(Char('a'), THttpServer.cMaxHead) +
    ' HTTP/1.1'#13#10#13#10)).StartsWith('HTTP/1.1 431 '));
end;

procedure THttpServerTests.PostIs405;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('POST / HTTP/1.1'#13#10#13#10)).StartsWith('HTTP/1.1 405 '));
end;

function Failing(const ARequest: THttpRequest): THttpResponse;
begin
  raise Exception.Create('kaputt');
end;

procedure THttpServerTests.HandlerErrorIs500;
var
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
begin
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET / HTTP/1.1'#13#10#13#10));
  mKeep := mConnection;
  THttpServer.Serve(mKeep, Failing);
  Assert.IsTrue(mConnection.Sent.StartsWith('HTTP/1.1 500 '), mConnection.Sent);
  Assert.IsTrue(mConnection.Sent.EndsWith('kaputt'), mConnection.Sent);
end;

procedure THttpServerTests.AcceptsUntilFreed;
var
  mListener: TFakeListener;
  mKeepListener: IHttpListener;
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
  mServer: THttpServer;
begin
  mListener := TFakeListener.Create;
  mKeepListener := mListener;
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET /a HTTP/1.1'#13#10#13#10));
  mKeep := mConnection;
  mServer := THttpServer.Create(mKeepListener, EchoPath);
  try
    Assert.AreEqual(4711, mServer.Port);
    mListener.Offer(mKeep);
    Assert.IsTrue(mConnection.Done.WaitFor(5000) = wrSignaled);
  finally
    mServer.Free;
  end;
  Assert.IsTrue(mConnection.Sent.EndsWith('Pfad /a'), mConnection.Sent);
end;

initialization
  TDUnitX.RegisterTestFixture(THttpServerTests);

end.
