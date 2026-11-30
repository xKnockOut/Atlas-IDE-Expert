unit Atlas.Common.Http.Server;

// Platform-Feature Http (#2429): kleiner HTTP-Server für den Doku-Browser (und #1902). Die Sockets liefert die
// Plattform (Atlas.Windows bzw. Atlas.Linux, über Platform.Server) als IHttpListener, der nur an 127.0.0.1 lauscht.
// Ein Thread nimmt Verbindungen an und beantwortet je Verbindung eine Anfrage (GET oder HEAD, "Connection: close").

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Http.Messages;

type
  /// <summary>Socket ließ sich nicht öffnen (Port belegt) oder Senden scheiterte.</summary>
  EHttpListenError = class(Exception);

  /// <summary>Eine angenommene Verbindung; freigegeben schließt sie.</summary>
  IHttpConnection = interface
    ['{6F0B3D52-2E4A-4C86-9B8E-4C51B7E7A9D1}']
    /// <summary>Nächste empfangene Bytes in AData; False, wenn die Gegenseite geschlossen hat, nach ATimeoutMs
    /// nichts kam oder ein Fehler auftrat.</summary>
    function Receive(out AData: TBytes; ATimeoutMs: Integer): Boolean;
    /// <summary>Schickt AData ganz.</summary>
    procedure Send(const AData: TBytes);
  end;

  /// <summary>Lauschender Socket an 127.0.0.1; freigegeben schließt er.</summary>
  IHttpListener = interface
    ['{0C6E1F7A-8B1D-4F0B-A2C3-5D9E4F6A7B80}']
    /// <summary>Port, an dem er lauscht (auch wenn 0 = frei gewählt verlangt war).</summary>
    function Port: Integer;
    /// <summary>Nächste Verbindung; nil, wenn binnen ATimeoutMs keine kam.</summary>
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

  /// <summary>Beantwortet eine Anfrage; Ausnahmen werden zu 500.</summary>
  THttpHandler = reference to function(const ARequest: THttpRequest): THttpResponse;

  THttpServer = class
  public const
    /// <summary>Größter Kopf einer Anfrage in Byte; darüber 431.</summary>
    cMaxHead = 16384;
    /// <summary>Wartezeit auf die nächsten Bytes einer Anfrage.</summary>
    cReceiveTimeoutMs = 5000;
    /// <summary>127.0.0.1 in Host-Reihenfolge; an keine andere Adresse binden die Plattformen.</summary>
    cLoopback = $7F000001;
  private
    FListener: IHttpListener;
    FThread: TThread;
  public
    /// <summary>Startet den Thread, der an AListener annimmt und mit AHandler antwortet.</summary>
    constructor Create(const AListener: IHttpListener; const AHandler: THttpHandler);
    /// <summary>Hält den Thread an und schließt den Socket.</summary>
    destructor Destroy; override;
    function Port: Integer;
    /// <summary>Meldung "Port %d belegt" in der Sprache der Oberfläche (für die Plattformen).</summary>
    class function PortBusyText: string; static;
    /// <summary>Liest eine Anfrage von AConnection, beantwortet sie mit AHandler (Fehler als 400, 405, 431, 500).
    /// </summary>
    class procedure Serve(const AConnection: IHttpConnection; const AHandler: THttpHandler); static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  THttpServerText = (PortBusy);

{$SCOPEDENUMS OFF}

const
  cTexts: array[THttpServerText] of TAtlasText = (
    (De: 'Port %d an 127.0.0.1 lässt sich nicht öffnen (belegt?)';
    En: 'Cannot open port %d on 127.0.0.1 (in use?)'));

type
  TAcceptThread = class(TThread)
  private
    FListener: IHttpListener;
    FHandler: THttpHandler;
  protected
    procedure Execute; override;
  public
    constructor Create(const AListener: IHttpListener; const AHandler: THttpHandler);
  end;

constructor TAcceptThread.Create(const AListener: IHttpListener; const AHandler: THttpHandler);
begin
  FListener := AListener;
  FHandler := AHandler;
  inherited Create(False);
end;

procedure TAcceptThread.Execute;
var
  mConnection: IHttpConnection;
begin
  while not Terminated do
  begin
    mConnection := FListener.Accept(100);
    if mConnection <> nil then
    begin
      try
        THttpServer.Serve(mConnection, FHandler);
      except
        // Gegenseite weg oder Socketfehler: diese Verbindung aufgeben, weiter annehmen.
      end;
      mConnection := nil;
    end;
  end;
end;

constructor THttpServer.Create(const AListener: IHttpListener; const AHandler: THttpHandler);
begin
  inherited Create;
  FListener := AListener;
  FThread := TAcceptThread.Create(AListener, AHandler);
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

class function THttpServer.PortBusyText: string;
begin
  Result := cTexts[THttpServerText.PortBusy].Text;
end;

/// <summary>Liest bis zur Leerzeile; Status 0 bei Erfolg, sonst 400 (abgebrochen) oder 431 (zu groß).</summary>
function ReadHead(const AConnection: IHttpConnection; out AHead: string): Integer;
var
  mBuffer, mData: TBytes;
  mEnd: Integer;
begin
  AHead := '';
  mBuffer := nil;
  repeat
    if not AConnection.Receive(mData, THttpServer.cReceiveTimeoutMs) then
    begin
      Exit(400);
    end;
    mBuffer := mBuffer + mData;
    mEnd := THttpWire.HeadEnd(mBuffer);
    if (mEnd < 0) and (Length(mBuffer) > THttpServer.cMaxHead) then
    begin
      Exit(431);
    end;
  until mEnd >= 0;
  if mEnd > THttpServer.cMaxHead then
  begin
    Exit(431);
  end;
  AHead := TEncoding.ASCII.GetString(mBuffer, 0, mEnd);
  Result := 0;
end;

function Answer(const AHead: string; const AHandler: THttpHandler; out AHeadOnly: Boolean): THttpResponse;
var
  mRequest: THttpRequest;
begin
  AHeadOnly := False;
  if not THttpWire.TryParse(AHead, mRequest) then
  begin
    Exit(THttpResponse.Text(400, 'text/plain', THttpWire.Reason(400)));
  end;
  AHeadOnly := mRequest.Method = 'HEAD';
  if (mRequest.Method <> 'GET') and not AHeadOnly then
  begin
    Exit(THttpResponse.Text(405, 'text/plain', THttpWire.Reason(405)));
  end;
  try
    Result := AHandler(mRequest);
  except
    on E: Exception do
    begin
      Result := THttpResponse.Text(500, 'text/plain', E.Message);
    end;
  end;
end;

class procedure THttpServer.Serve(const AConnection: IHttpConnection; const AHandler: THttpHandler);
var
  mHead: string;
  mStatus: Integer;
  mHeadOnly: Boolean;
  mResponse: THttpResponse;
begin
  mHeadOnly := False;
  mStatus := ReadHead(AConnection, mHead);
  if mStatus <> 0 then
  begin
    mResponse := THttpResponse.Text(mStatus, 'text/plain', THttpWire.Reason(mStatus));
  end
  else
  begin
    mResponse := Answer(mHead, AHandler, mHeadOnly);
  end;
  AConnection.Send(THttpWire.Encode(mResponse, mHeadOnly));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Http.Server', cTexts);

end.
