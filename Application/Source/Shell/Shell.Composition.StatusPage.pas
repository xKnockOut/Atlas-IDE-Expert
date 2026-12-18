/// <summary>Statusseite aller Atlas-Server im Server (#1902): --status-port und server.statusPort, nur an 127.0.0.1.
/// </summary>
/// <remarks>
/// Statusseite aller Atlas-Server (#1902) für Rechner ohne Bildschirm (Linux, WSL, Build-Rechner): Ein AtlasServer
/// öffnet sie mit --status-port &lt;Port&gt; (allein: nur die Seite bis Strg+C; mit einem anderen Modus daneben) oder
/// über die Einstellung server.statusPort (LSP- und MCP-Server; --status-port hat Vorrang). Die Seite liest bei jeder
/// Anfrage die Statusdateien (TServerStatusFile.List) und zeigt TMonitorStatusPage. Gebunden wird nur an 127.0.0.1
/// (Listener der Plattform), die Seite ist nur lesend; THttpServer weist fremde Host-Kopfzeilen (DNS-Rebinding) ab.
/// Ist der Port belegt, meldet Apply das einmal über den Melder (stderr bzw. Protokoll) und versucht denselben Port
/// nicht erneut. Je Prozess gibt es eine Seite (Shared), weil alle Server dieselben Statusdateien zeigen.</remarks>
unit Shell.Composition.StatusPage;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Server,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Monitor.StatusPage;

type
  /// <summary>Gibt eine Meldung zur Statusseite aus (stderr oder Protokoll).</summary>
  TShellStatusPageReport = reference to procedure(const AText: string);

  /// <summary>Statusseite eines Prozesses: an, aus oder auf anderem Port; frei mit dem Objekt.</summary>
  TShellStatusPage = class
  private
    class var FShared: TShellStatusPage;
  private
    FListeners: THttpListenerFactory;
    FEntries: TMonitorStatusEntriesFunc;
    FLock: TCriticalSection;
    FServer: THttpServer;
    FFailedPort: Integer;
    FPinned: Boolean;
    /// <summary>Hält den HTTP-Server an (unter FLock).</summary>
    procedure Stop;
    /// <summary>Öffnet APort (unter FLock); False und eine Meldung an AReport, wenn der Port belegt ist.</summary>
    function Start(APort: Integer; const AReport: TShellStatusPageReport): Boolean;
    /// <summary>Meldet AText an AReport, wenn es einen gibt.</summary>
    class procedure Tell(const AReport: TShellStatusPageReport; const AText: string); static;
  public
    /// <summary>AListeners öffnet Sockets an 127.0.0.1, AEntries liefert die Statusdateien je Anfrage.</summary>
    constructor Create(const AListeners: THttpListenerFactory; const AEntries: TMonitorStatusEntriesFunc);
    /// <summary>Hält den HTTP-Server an.</summary>
    destructor Destroy; override;
    /// <summary>Seite an APort (0 = aus). True, wenn sie dort läuft oder aus ist; False bei belegtem Port, dann eine
    /// Meldung an AReport (darf nil sein), beim selben Port nur einmal.</summary>
    function Apply(APort: Integer; const AReport: TShellStatusPageReport): Boolean;
    /// <summary>--status-port APortText ('' = nichts zu tun, True): öffnet die Seite, meldet ihre Adresse an
    /// AReport und hält sie gegen server.statusPort fest. False und eine Meldung bei ungültigem oder belegtem Port.
    /// </summary>
    function StartPinned(const APortText: string; const AReport: TShellStatusPageReport): Boolean;
    /// <summary>server.statusPort: wie Apply, aber ohne Wirkung, wenn --status-port die Seite festgelegt hat.
    /// </summary>
    procedure ApplySetting(APort: Integer; const AReport: TShellStatusPageReport);
    /// <summary>Port der laufenden Seite; 0 = aus.</summary>
    function Port: Integer;
    /// <summary>http://127.0.0.1:Port/ der laufenden Seite; '' = aus.</summary>
    function Url: string;
    /// <summary>--status-port: 1 bis 65535; False bei anderem Text.</summary>
    class function TryParsePort(const AText: string; out APort: Integer): Boolean; static;
    /// <summary>Melder, der als Warnung ins Protokoll ALogger schreibt (nil = still).</summary>
    class function LogReport(const ALogger: ILogger): TShellStatusPageReport; static;
    /// <summary>Seite des Prozesses über die Statusdateien unter dem Index-Cache und die Sockets der Plattform.
    /// </summary>
    class function Shared: TShellStatusPage; static;
    /// <summary>Gibt die Seite des Prozesses frei (Ende von TApplicationShell.Run).</summary>
    class procedure ReleaseShared; static;
  end;

implementation

uses
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Localization.Texts,
  Shell.Composition.Platform;

type
  {$SCOPEDENUMS ON}
  TShellStatusPageText = (PortBusy, BadPort, Serving);
  {$SCOPEDENUMS OFF}

const
  cTexts: array[TShellStatusPageText] of TAtlasText = (
    (De: 'Statusseite: Port %d an 127.0.0.1 lässt sich nicht öffnen (belegt?)';
     En: 'Status page: cannot open port %d on 127.0.0.1 (in use?)'),
    (De: '--status-port erwartet einen Port von 1 bis 65535, nicht "%s"';
     En: '--status-port expects a port from 1 to 65535, not "%s"'),
    (De: 'Statusseite unter %s'; En: 'Status page at %s'));

  cMaxPort = 65535;

{ TShellStatusPage }

constructor TShellStatusPage.Create(const AListeners: THttpListenerFactory;
  const AEntries: TMonitorStatusEntriesFunc);
begin
  inherited Create;
  FListeners := AListeners;
  FEntries := AEntries;
  FLock := TCriticalSection.Create;
end;

destructor TShellStatusPage.Destroy;
begin
  Stop;
  FLock.Free;
  inherited;
end;

procedure TShellStatusPage.Stop;
begin
  FreeAndNil(FServer);
end;

function TShellStatusPage.Start(APort: Integer; const AReport: TShellStatusPageReport): Boolean;
var
  mListener: IHttpListener;
begin
  try
    mListener := FListeners(APort);
  except
    on EHttpListenError do
    begin
      FFailedPort := APort;
      Tell(AReport, cTexts[TShellStatusPageText.PortBusy].Fmt([APort]));
      Exit(False);
    end;
  end;
  FFailedPort := 0;
  FServer := THttpServer.Create(mListener, TMonitorStatusPage.Handler(FEntries), nil);
  Result := True;
end;

function TShellStatusPage.Apply(APort: Integer; const AReport: TShellStatusPageReport): Boolean;
begin
  FLock.Enter;
  try
    if APort <= 0 then
    begin
      Stop;
      FFailedPort := 0;
      Exit(True);
    end;
    if (FServer <> nil) and (FServer.Port = APort) then
    begin
      Exit(True);
    end;
    if APort = FFailedPort then
    begin
      Exit(False);
    end;
    Stop;
    Result := Start(APort, AReport);
  finally
    FLock.Leave;
  end;
end;

class procedure TShellStatusPage.Tell(const AReport: TShellStatusPageReport; const AText: string);
begin
  if Assigned(AReport) then
  begin
    AReport(AText);
  end;
end;

function TShellStatusPage.StartPinned(const APortText: string; const AReport: TShellStatusPageReport): Boolean;
var
  mPort: Integer;
begin
  if APortText = '' then
  begin
    Exit(True);
  end;
  if not TryParsePort(APortText, mPort) then
  begin
    Tell(AReport, cTexts[TShellStatusPageText.BadPort].Fmt([APortText]));
    Exit(False);
  end;
  Result := Apply(mPort, AReport);
  if Result then
  begin
    FPinned := True;
    Tell(AReport, cTexts[TShellStatusPageText.Serving].Fmt([Url]));
  end;
end;

procedure TShellStatusPage.ApplySetting(APort: Integer; const AReport: TShellStatusPageReport);
begin
  if not FPinned then
  begin
    Apply(APort, AReport);
  end;
end;

function TShellStatusPage.Port: Integer;
begin
  FLock.Enter;
  try
    Result := 0;
    if FServer <> nil then
    begin
      Result := FServer.Port;
    end;
  finally
    FLock.Leave;
  end;
end;

function TShellStatusPage.Url: string;
var
  mPort: Integer;
begin
  mPort := Port;
  Result := '';
  if mPort > 0 then
  begin
    Result := 'http://127.0.0.1:' + IntToStr(mPort) + '/';
  end;
end;

class function TShellStatusPage.TryParsePort(const AText: string; out APort: Integer): Boolean;
begin
  Result := TryStrToInt(Trim(AText), APort) and (APort >= 1) and (APort <= cMaxPort);
  if not Result then
  begin
    APort := 0;
  end;
end;

class function TShellStatusPage.LogReport(const ALogger: ILogger): TShellStatusPageReport;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    procedure(const AText: string)
    begin
      if mLogger <> nil then
      begin
        mLogger.Warning(AText);
      end;
    end;
end;

class function TShellStatusPage.Shared: TShellStatusPage;
begin
  if FShared = nil then
  begin
    FShared := TShellStatusPage.Create(TShellPlatformAdapters.HttpListeners(),
      function: TArray<TServerStatusEntry>
      begin
        Result := TServerStatusFile.List(TIndexCacheDirectory.DefaultRoot, Now, nil);
      end);
  end;
  Result := FShared;
end;

class procedure TShellStatusPage.ReleaseShared;
begin
  FreeAndNil(FShared);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.StatusPage', cTexts);

finalization
  // Absicherung für Prozesse ohne TApplicationShell.Run (Tests mit der Komposition).
  TShellStatusPage.ReleaseShared;

end.
