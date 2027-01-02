unit Atlas.Common.Http.Server.Tests;

// Tests von THttpServer (#2429) mit Verbindungen im Speicher: eine Anfrage beantworten, Fehler als 400, 403, 405,
// 408, 431 und 500, Annehmen im eigenen Thread bis zum Freigeben, auch nach einem Fehler beim Annehmen.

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
    /// <summary>Ausnahme im Handler: 500 mit fester Meldung; die Ausnahme geht nur an den Melder.</summary>
    [Test]
    procedure HandlerErrorIs500WithoutMessage;
    /// <summary>Host unter fremdem Namen (DNS-Rebinding): 403, ohne den Handler zu rufen.</summary>
    [Test]
    procedure ForeignHostIs403;
    /// <summary>Ohne Kopfzeile Host: 403.</summary>
    [Test]
    procedure MissingHostIs403;
    /// <summary>Host mit anderem Port oder IPv6-Loopback (die Plattform bindet nur 127.0.0.1): 403.</summary>
    [Test]
    procedure OtherPortOrIpv6HostIs403;
    /// <summary>localhost:Port gilt wie 127.0.0.1:Port, ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
    [Test]
    procedure LocalhostHostIsServed;
    /// <summary>Kopf kommt in Stücken, die zusammen länger brauchen als die Frist: 408.</summary>
    [Test]
    procedure SlowHeadIs408;
    /// <summary>Annehmen scheitert zweimal: einmal gemeldet, danach nimmt der Server weiter an.</summary>
    [Test]
    procedure AcceptErrorIsReportedAndServerKeepsRunning;
    /// <summary>Am Standardport 80 lassen Browser den Port im Host-Kopf weg; andere Ports und Namen bleiben
    /// gesperrt.</summary>
    [Test]
    procedure DefaultPortMayBeOmitted;
    /// <summary>Server nimmt im Thread Verbindungen an und beantwortet sie; Freigeben hält ihn an.</summary>
    [Test]
    procedure AcceptsUntilFreed;
    [Test]
    procedure RefusedHeadHasNoBody;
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
    FDelayMs: Integer;
    FSent: string;
    FDone: TEvent;
  public
    constructor Create(const APieces: TArray<string>);
    destructor Destroy; override;
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    procedure Send(const AData: TBytes);
    property Sent: string read FSent;
    /// <summary>Wartezeit vor jedem Stück.</summary>
    property DelayMs: Integer read FDelayMs write FDelayMs;
    property Done: TEvent read FDone;
  end;

  TFakeListener = class(TInterfacedObject, IHttpListener)
  private
    FLock: TCriticalSection;
    FWaiting: IHttpConnection;
    FFailures: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
    procedure Offer(const AConnection: IHttpConnection);
    /// <summary>So viele Aufrufe von Accept lösen EHttpListenError aus.</summary>
    property Failures: Integer read FFailures write FFailures;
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
  if FDelayMs > 0 then
  begin
    TThread.Sleep(FDelayMs);
  end;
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
    if FFailures > 0 then
    begin
      Dec(FFailures);
      raise EHttpListenError.Create('Socketfehler');
    end;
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

const
  cPort = 4711;
  cHost = 'Host: 127.0.0.1:4711'#13#10;

function Serve(const APieces: TArray<string>): string;
var
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
begin
  mConnection := TFakeConnection.Create(APieces);
  mKeep := mConnection;
  THttpServer.Serve(mKeep, EchoPath, THttpServeOptions.Create(cPort, nil));
  Result := mConnection.Sent;
end;

procedure THttpServerTests.ServesRequestInPieces;
var
  mSent: string;
begin
  mSent := Serve(TArray<string>.Create('GET /doc/Ein', 'heit HTTP/1.1'#13#10'Host: 127.0.0', '.1:4711'#13#10#13#10));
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
  Assert.IsTrue(Serve(TArray<string>.Create('POST / HTTP/1.1'#13#10 + cHost + #13#10)).StartsWith('HTTP/1.1 405 '));
end;

function Failing(const ARequest: THttpRequest): THttpResponse;
begin
  raise Exception.Create('kaputt');
end;

procedure THttpServerTests.HandlerErrorIs500WithoutMessage;
var
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
  mReported: string;
begin
  mReported := '';
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET / HTTP/1.1'#13#10 + cHost + #13#10));
  mKeep := mConnection;
  THttpServer.Serve(mKeep, Failing, THttpServeOptions.Create(cPort,
    procedure(AError: Exception)
    begin
      mReported := AError.Message;
    end));
  Assert.IsTrue(mConnection.Sent.StartsWith('HTTP/1.1 500 '), mConnection.Sent);
  Assert.IsFalse(mConnection.Sent.Contains('kaputt'), mConnection.Sent);
  Assert.AreEqual('kaputt', mReported);
end;

procedure THttpServerTests.ForeignHostIs403;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('GET / HTTP/1.1'#13#10'Host: angreifer.example:4711'#13#10#13#10))
    .StartsWith('HTTP/1.1 403 '));
end;

procedure THttpServerTests.MissingHostIs403;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('GET / HTTP/1.0'#13#10#13#10)).StartsWith('HTTP/1.1 403 '));
end;

procedure THttpServerTests.OtherPortOrIpv6HostIs403;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('GET / HTTP/1.1'#13#10'Host: 127.0.0.1:80'#13#10#13#10))
    .StartsWith('HTTP/1.1 403 '), 'anderer Port');
  Assert.IsTrue(Serve(TArray<string>.Create('GET / HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10#13#10))
    .StartsWith('HTTP/1.1 403 '), 'ohne Port');
  Assert.IsTrue(Serve(TArray<string>.Create('GET / HTTP/1.1'#13#10'Host: [::1]:4711'#13#10#13#10))
    .StartsWith('HTTP/1.1 403 '), 'IPv6');
end;

procedure THttpServerTests.DefaultPortMayBeOmitted;
begin
  Assert.IsTrue(THttpServer.HostAllowed('127.0.0.1:80', 80), 'mit Port');
  Assert.IsTrue(THttpServer.HostAllowed('127.0.0.1', 80), 'ohne Port');
  Assert.IsTrue(THttpServer.HostAllowed('LocalHost', 80), 'localhost ohne Port');
  Assert.IsFalse(THttpServer.HostAllowed('127.0.0.1', 8080), 'anderer Port ohne Angabe');
  Assert.IsFalse(THttpServer.HostAllowed('angreifer.example', 80), 'fremder Name');
end;

procedure THttpServerTests.LocalhostHostIsServed;
begin
  Assert.IsTrue(Serve(TArray<string>.Create('GET /a HTTP/1.1'#13#10'host:  LocalHost:4711 '#13#10#13#10))
    .StartsWith('HTTP/1.1 200 '));
end;

procedure THttpServerTests.SlowHeadIs408;
var
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
  mOptions: THttpServeOptions;
begin
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET / HTTP/1.1'#13#10, cHost, 'X: y'#13#10, #13#10));
  mConnection.DelayMs := 40;
  mKeep := mConnection;
  mOptions := THttpServeOptions.Create(cPort, nil);
  mOptions.HeadDeadlineMs := 60;
  THttpServer.Serve(mKeep, EchoPath, mOptions);
  Assert.IsTrue(mConnection.Sent.StartsWith('HTTP/1.1 408 '), mConnection.Sent);
end;

procedure THttpServerTests.AcceptErrorIsReportedAndServerKeepsRunning;
var
  mListener: TFakeListener;
  mKeepListener: IHttpListener;
  mConnection: TFakeConnection;
  mKeep: IHttpConnection;
  mServer: THttpServer;
  mReports: Integer;
begin
  mReports := 0;
  mListener := TFakeListener.Create;
  mListener.Failures := 2;
  mKeepListener := mListener;
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET /b HTTP/1.1'#13#10 + cHost + #13#10));
  mKeep := mConnection;
  mServer := THttpServer.Create(mKeepListener, EchoPath,
    procedure(AError: Exception)
    begin
      TInterlocked.Increment(mReports);
    end);
  try
    mListener.Offer(mKeep);
    Assert.AreEqual(Ord(wrSignaled), Ord(mConnection.Done.WaitFor(5000)));
  finally
    mServer.Free;
  end;
  Assert.IsTrue(mConnection.Sent.EndsWith('Pfad /b'), mConnection.Sent);
  Assert.AreEqual(1, mReports, 'ein dauerhafter Fehler wird einmal gemeldet');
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
  mConnection := TFakeConnection.Create(TArray<string>.Create('GET /a HTTP/1.1'#13#10 + cHost + #13#10));
  mKeep := mConnection;
  mServer := THttpServer.Create(mKeepListener, EchoPath, nil);
  try
    Assert.AreEqual(4711, mServer.Port);
    mListener.Offer(mKeep);
    Assert.AreEqual(Ord(wrSignaled), Ord(mConnection.Done.WaitFor(5000)));
  finally
    mServer.Free;
  end;
  Assert.IsTrue(mConnection.Sent.EndsWith('Pfad /a'), mConnection.Sent);
end;

procedure THttpServerTests.RefusedHeadHasNoBody;
var
  mSent: string;
begin
  mSent := Serve(TArray<string>.Create('HEAD / HTTP/1.1'#13#10'Host: angreifer.example:4711'#13#10#13#10));
  Assert.IsTrue(mSent.StartsWith('HTTP/1.1 403 '), mSent);
  Assert.IsTrue(mSent.EndsWith(#13#10#13#10), mSent);
end;

initialization
  TDUnitX.RegisterTestFixture(THttpServerTests);

end.
