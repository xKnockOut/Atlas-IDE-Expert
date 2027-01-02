/// <summary>Kleiner HTTP-Server (#2429) auf einem Listener der Plattform, der nur an 127.0.0.1
/// lauscht.</summary>
/// <remarks>
/// Framework-Feature Http (#2429): kleiner HTTP-Server für Seiten im Browser. Die Sockets liefert die
/// Plattform (Atlas.Windows bzw. Atlas.Linux, von der Shell erzeugt) als IHttpListener, der nur an 127.0.0.1 lauscht.
/// Ein Thread nimmt Verbindungen an und beantwortet je Verbindung eine Anfrage (GET oder HEAD, "Connection: close").
///
/// Härtung:
/// - Host: Beantwortet werden nur Anfragen an 127.0.0.1:&lt;Port&gt; oder localhost:&lt;Port&gt;, sonst 403. Eine
///   fremde Seite,
///   die ihren Namen per DNS auf 127.0.0.1 umbiegt (DNS-Rebinding), liest so keine Seiten aus dem Browser.
/// - Frist: Der ganze Kopf muss binnen cHeadDeadlineMs ab Annahme da sein, sonst 408. Ein langsamer Client hält den
///   einzigen Annahme-Thread (und das Beenden) nicht länger fest.
/// - Fehler: Eine Ausnahme im Handler wird zu 500 mit fester Meldung; Einzelheiten gehen an den Melder, nicht an den
///   Client. Fehler beim Annehmen beenden den Thread nicht, sondern gehen ebenfalls an den Melder.</remarks>
unit Atlas.Common.Http.Server;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Messages;

type
  /// <summary>Beantwortet eine Anfrage; Ausnahmen werden zu 500.</summary>
  THttpHandler = reference to function(const ARequest: THttpRequest): THttpResponse;

  /// <summary>Meldet einen Fehler des Servers (Handler, Annahme) ins Protokoll; der Client sieht ihn nicht.</summary>
  THttpErrorReport = reference to procedure(AError: Exception);

  /// <summary>Einstellungen für THttpServer.Serve.</summary>
  THttpServeOptions = record
    /// <summary>Port des Listeners; gültig sind nur Host 127.0.0.1:Port und localhost:Port.</summary>
    Port: Integer;
    /// <summary>Frist für den ganzen Kopf ab Annahme in Millisekunden.</summary>
    HeadDeadlineMs: Integer;
    /// <summary>Melder für Fehler im Handler; nil = still.</summary>
    Report: THttpErrorReport;
    /// <summary>Port APort, Frist THttpServer.cHeadDeadlineMs, Melder AReport.</summary>
    class function Create(APort: Integer; const AReport: THttpErrorReport): THttpServeOptions; static;
  end;

  THttpServer = class
  public const
    /// <summary>Größter Kopf einer Anfrage in Byte; darüber 431.</summary>
    cMaxHead = 16384;
    /// <summary>Wartezeit auf die nächsten Bytes einer Anfrage.</summary>
    cReceiveTimeoutMs = 5000;
    /// <summary>Frist für den ganzen Kopf ab Annahme; danach 408.</summary>
    cHeadDeadlineMs = 10000;
  private
    FListener: IHttpListener;
    FThread: TThread;
  public
    /// <summary>Startet den Thread, der an AListener annimmt und mit AHandler antwortet; AReport (darf nil sein)
    /// bekommt Fehler im Handler und beim Annehmen.</summary>
    constructor Create(const AListener: IHttpListener; const AHandler: THttpHandler;
      const AReport: THttpErrorReport);
    /// <summary>Hält den Thread an und schließt den Socket.</summary>
    destructor Destroy; override;
    /// <summary>Port, an dem der Listener auf 127.0.0.1 lauscht (bei Anfrage von Port 0 der vom System
    /// vergebene).</summary>
    function Port: Integer;
    /// <summary>Liest eine Anfrage von AConnection, beantwortet sie mit AHandler (Fehler als 400, 403, 405, 408,
    /// 431, 500).</summary>
    class procedure Serve(const AConnection: IHttpConnection; const AHandler: THttpHandler;
      const AOptions: THttpServeOptions); static;
    /// <summary>Gilt AHost (Wert der Kopfzeile Host) für einen Server an APort?</summary>
    class function HostAllowed(const AHost: string; APort: Integer): Boolean; static;
  end;

implementation

uses
  System.Diagnostics,
  System.Math;

type
  TAcceptThread = class(TThread)
  private
    FListener: IHttpListener;
    FHandler: THttpHandler;
    FReport: THttpErrorReport;
    /// <summary>Gibt AError an den Melder, wenn es einen gibt.</summary>
    procedure ReportError(AError: Exception);
    /// <summary>Nimmt die nächste Verbindung an; nil, wenn keine kam oder das Annehmen scheiterte (an den Melder,
    /// ein dauerhafter Fehler nur einmal).</summary>
    function NextConnection(var AFailing: Boolean): IHttpConnection;
  protected
    procedure Execute; override;
  public
    constructor Create(const AListener: IHttpListener; const AHandler: THttpHandler;
      const AReport: THttpErrorReport);
  end;

const
  /// <summary>Pause nach einem Fehler beim Annehmen, damit ein dauerhafter Socketfehler nicht im Kreis läuft.
  /// </summary>
  cAcceptRetryMs = 100;
  /// <summary>Standardport von HTTP; Browser und curl lassen ihn im Host-Kopf weg.</summary>
  cDefaultHttpPort = 80;

{ THttpServeOptions }

class function THttpServeOptions.Create(APort: Integer; const AReport: THttpErrorReport): THttpServeOptions;
begin
  Result := Default(THttpServeOptions);
  Result.Port := APort;
  Result.HeadDeadlineMs := THttpServer.cHeadDeadlineMs;
  Result.Report := AReport;
end;

{ TAcceptThread }

constructor TAcceptThread.Create(const AListener: IHttpListener; const AHandler: THttpHandler;
  const AReport: THttpErrorReport);
begin
  FListener := AListener;
  FHandler := AHandler;
  FReport := AReport;
  inherited Create(False);
end;

procedure TAcceptThread.ReportError(AError: Exception);
begin
  if Assigned(FReport) then
  begin
    FReport(AError);
  end;
end;

function TAcceptThread.NextConnection(var AFailing: Boolean): IHttpConnection;
begin
  try
    Result := FListener.Accept(100);
    AFailing := False;
  except
    on E: Exception do
    begin
      Result := nil;
      if not AFailing then
      begin
        ReportError(E);
      end;
      AFailing := True;
      // Ein dauerhafter Socketfehler soll nicht im Kreis laufen.
      Sleep(cAcceptRetryMs);
    end;
  end;
end;

procedure TAcceptThread.Execute;
var
  mConnection: IHttpConnection;
  mOptions: THttpServeOptions;
  mFailing: Boolean;
begin
  try
    mOptions := THttpServeOptions.Create(FListener.Port, FReport);
    mFailing := False;
    while not Terminated do
    begin
      mConnection := NextConnection(mFailing);
      if mConnection <> nil then
      begin
        try
          THttpServer.Serve(mConnection, FHandler, mOptions);
        except
          // Gegenseite weg oder Socketfehler: diese Verbindung aufgeben, weiter annehmen.
        end;
        mConnection := nil;
      end;
    end;
  except
    // Was außerhalb einer Verbindung schiefgeht, beendet den Thread nicht still.
    on E: Exception do
    begin
      ReportError(E);
    end;
  end;
end;

{ THttpServer }

constructor THttpServer.Create(const AListener: IHttpListener; const AHandler: THttpHandler;
  const AReport: THttpErrorReport);
begin
  inherited Create;
  FListener := AListener;
  FThread := TAcceptThread.Create(AListener, AHandler, AReport);
end;

destructor THttpServer.Destroy;
begin
  if FThread <> nil then
  begin
    FThread.Terminate;
    FThread.WaitFor;
    FThread.Free;
  end;
  FListener := nil;
  inherited;
end;

function THttpServer.Port: Integer;
begin
  Result := FListener.Port;
end;

class function THttpServer.HostAllowed(const AHost: string; APort: Integer): Boolean;
begin
  Result := SameText(AHost, '127.0.0.1:' + IntToStr(APort)) or SameText(AHost, 'localhost:' + IntToStr(APort)) or
    ((APort = cDefaultHttpPort) and (SameText(AHost, '127.0.0.1') or SameText(AHost, 'localhost')));
end;

/// <summary>Liest bis zur Leerzeile; Status 0 bei Erfolg, sonst 400 (abgebrochen), 408 (Frist ADeadlineMs
/// verstrichen) oder 431 (zu groß).</summary>
function ReadHead(const AConnection: IHttpConnection; ADeadlineMs: Integer; out AHead: string): Integer;
var
  mBuffer, mData: TBytes;
  mEnd: Integer;
  mLeft: Int64;
  mWatch: TStopwatch;
begin
  AHead := '';
  mBuffer := nil;
  mWatch := TStopwatch.StartNew;
  repeat
    mLeft := ADeadlineMs - mWatch.ElapsedMilliseconds;
    if mLeft <= 0 then
    begin
      Exit(408);
    end;
    if not AConnection.Receive(mData, Integer(Min(Int64(THttpServer.cReceiveTimeoutMs), mLeft))) then
    begin
      if mWatch.ElapsedMilliseconds >= ADeadlineMs then
      begin
        Exit(408);
      end;
      Exit(400);
    end;
    mBuffer := mBuffer + mData;
    mEnd := THttpWire.HeadEnd(mBuffer);
    if (mEnd < 0) and (Length(mBuffer) > THttpServer.cMaxHead) then
    begin
      Exit(431);
    end;
    if (mEnd < 0) and (mWatch.ElapsedMilliseconds >= ADeadlineMs) then
    begin
      Exit(408);
    end;
  until mEnd >= 0;
  if mEnd > THttpServer.cMaxHead then
  begin
    Exit(431);
  end;
  AHead := TEncoding.ASCII.GetString(mBuffer, 0, mEnd);
  Result := 0;
end;

/// <summary>Antwort mit Status AStatus und seinem Text.</summary>
function StatusResponse(AStatus: Integer): THttpResponse;
begin
  Result := THttpResponse.Text(AStatus, 'text/plain', THttpWire.Reason(AStatus));
end;

function Answer(const AHead: string; const AHandler: THttpHandler; const AOptions: THttpServeOptions;
  out AHeadOnly: Boolean): THttpResponse;
var
  mRequest: THttpRequest;
begin
  AHeadOnly := False;
  if not THttpWire.TryParse(AHead, mRequest) then
  begin
    Exit(StatusResponse(400));
  end;
  // Vor der ersten Ablehnung: Auch die Antwort mit 403 hat bei HEAD keinen Inhalt.
  AHeadOnly := mRequest.Method = 'HEAD';
  if not THttpServer.HostAllowed(mRequest.Host, AOptions.Port) then
  begin
    Exit(StatusResponse(403));
  end;
  if (mRequest.Method <> 'GET') and not AHeadOnly then
  begin
    Exit(StatusResponse(405));
  end;
  try
    Result := AHandler(mRequest);
  except
    on E: Exception do
    begin
      // Feste Meldung: Die Ausnahme kann Pfade und Bezeichner enthalten.
      Result := StatusResponse(500);
      if Assigned(AOptions.Report) then
      begin
        AOptions.Report(E);
      end;
    end;
  end;
end;

class procedure THttpServer.Serve(const AConnection: IHttpConnection; const AHandler: THttpHandler;
  const AOptions: THttpServeOptions);
var
  mHead: string;
  mStatus: Integer;
  mHeadOnly: Boolean;
  mResponse: THttpResponse;
begin
  mHeadOnly := False;
  mStatus := ReadHead(AConnection, AOptions.HeadDeadlineMs, mHead);
  if mStatus <> 0 then
  begin
    mResponse := StatusResponse(mStatus);
  end
  else
  begin
    mResponse := Answer(mHead, AHandler, AOptions, mHeadOnly);
  end;
  AConnection.Send(THttpWire.Encode(mResponse, mHeadOnly));
end;

end.
