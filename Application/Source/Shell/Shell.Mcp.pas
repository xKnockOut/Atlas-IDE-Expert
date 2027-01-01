/// <summary>MCP-Modus: bietet den Symbolindex eines Projektordners über das Model Context Protocol an.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48). Bietet den Symbolindex eines
/// Projektordners über das Model Context Protocol an, z. B. für KI-Assistenten (MCP):
///
///   claude mcp add atlas -- AtlasServer.exe --mcp --root C:\Projekte\App
///
/// stdout gehört dem Protokoll (eine JSON-Nachricht je Zeile); Meldungen gehen
/// auf stderr und in die Logdatei.
/// Sicherheit (#99): mcp.disabledTools aus atlas.json, --restricted schaltet
/// schreibende Werkzeuge ab, schreibende Aufrufe stehen im Log. Ungespeicherte
/// Dateien der IDE meldet das Plugin in %LOCALAPPDATA%\Atlas\editor-dirty-&lt;pid&gt;.json.
/// Formatieren (format_code, #1358) mit den Formatregeln des Projekts, zu dem die Datei gehört.
/// Prüfregeln (get_diagnostics, check_code, explain_finding, apply_code_action, fix_findings)
/// bekommen den Symbolindex und die Projektdienste über TCoreWorkspaceGroup wie
/// im Server (#1112); solange der Index lädt, sagt get_diagnostics das dazu.
/// get_server_status (#1356) zeigt den Status des Atlas-Servers der IDE für den
/// Ordner (aus dessen Statusdatei), sonst den dieses Prozesses.
/// Werkzeuge, Prompts und Ressourcenvorlagen (#1357) legt der MCP-Dienst an
/// (Mcp.Providers.Service); hier nur Verbindung, Laden und Umgebung.
/// Start (#3099): initialize und die Listen kommen sofort; die Projektgruppe lädt
/// Shell.Mcp.Loading im Hintergrund, Werkzeugaufrufe warten darauf.
/// Aufrufstatistik (#2611, mcp.statistics): zählt je Sitzung, steht in der
/// Statusdatei (Abschnitt mcp), in atlas://stats und get_server_status; beim
/// Beenden eine Zeile je Werkzeug in Status\mcp-stats.jsonl.</remarks>
unit Shell.Mcp;

interface

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract,
  Core.CommandLine;

type
  TMcpShell = class
  public
    /// <summary>Läuft, bis der Client die Eingabe schließt; liefert den Exit-Code.</summary>
    class function Run(const AOptions: TCommandLineOptions): Integer; static;
    /// <summary>Bedient den Client an ATransport, bis er die Eingabe schließt; liefert den Exit-Code.</summary>
    class function RunOver(const AOptions: TCommandLineOptions; const ATransport: IJsonRpcTransport;
      const ALogger: ILogger): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Product.Version,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.JsonRpc.Connection,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.Outgoing,
  Atlas.Common.JsonRpc.Providers.LineTransport,
  Atlas.Common.JsonRpc.RecentMessages,
  Atlas.Common.JsonRpc.Providers.ServerActivityObserver,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Index.CacheDirectory,
  Framework.Server,
  Core.CrashCases,
  Core.WorkspaceGroup,
  Shell.Mcp.Services,
  Shell.Mcp.Startup,
  Shell.Mcp.ServerSetup,
  Core.BackgroundLoading,
  Shell.Mcp.Loading,
  Atlas.Text.LogMarks,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.Host,
  Mcp.Contract.Service,
  Mcp.Providers.Service;

type
{$SCOPEDENUMS ON}
  TMcpHostText = (Statistics, HistoryNotWritten);
{$SCOPEDENUMS OFF}

const
  /// <summary>Vor den ids eigener Anfragen an den Client.</summary>
  cOutgoingPrefix = 'atlas/out/';
  cTexts: array[TMcpHostText] of TAtlasText = (
    (De: 'MCP-Statistik: %d Aufrufe, %d Fehler'; En: 'MCP statistics: %d calls, %d errors'),
    (De: 'MCP-Statistik: Verlauf nicht geschrieben'; En: 'MCP statistics: history not written'));

function ConnectionErrorOf(const ALogger: ILogger): TJsonRpcErrorEvent;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    procedure(const AError: Exception)
    begin
      mLogger.Error(Format('MCP: %s: %s', [AError.ClassName, TLogMarks.Text(AError.Message)]));
    end;
end;

/// <summary>Lädt die Projektgruppe mit den globalen Einstellungen (im Thread von TCoreBackgroundLoading).</summary>
function GroupLoadOf(AGroup: TCoreWorkspaceGroup; const AGlobalSettings: string): TProc;
var
  mGlobalSettings: string;
begin
  mGlobalSettings := AGlobalSettings;
  Result :=
    procedure
    begin
      AGroup.Load(mGlobalSettings);
    end;
end;

function GroupClientOf(AGroup: TCoreWorkspaceGroup): TProc<string>;
begin
  Result :=
    procedure(AClient: string)
    begin
      AGroup.SetClient(AClient);
    end;
end;

/// <summary>Vor jedem Werkzeugaufruf: warten, bis die Gruppe geladen ist, sonst „wird noch geladen“ (#3099).
/// </summary>
function EnsureLoadedOf(ALoading: TCoreBackgroundLoading): TMcpBeforeToolCall;
begin
  Result :=
    procedure(const AName: string; AWantsProgress: Boolean)
    begin
      TMcpLoadGate.EnsureFor(ALoading, AName, AWantsProgress, TJsonRpcCurrentRequest.Token);
    end;
end;

/// <summary>Name aus clientInfo für „Prozesse am Projekt“ und Absturzfälle (#1883). Die Gruppe bekommt ihn über
/// ALoading erst nach dem Laden (#3099).</summary>
function ClientInfoOf(ALoading: TCoreBackgroundLoading; ACrashCases: TCoreCrashCases): TProc<string>;
begin
  Result :=
    procedure(AClient: string)
    begin
      ALoading.SetClient(AClient);
      ACrashCases.Client := AClient;
    end;
end;

/// <summary>Meldet die Aufrufstatistik (#2611) von AService für die Statusdatei an (Abschnitt mcp); ohne Statistik
/// nichts.</summary>
procedure ShowStatistics(const AService: IMcpService; const ARoot: string);
var
  mService: IMcpService;
  mRoot: string;
begin
  if AService.StatisticsJson = '' then
  begin
    Exit;
  end;
  mService := AService;
  mRoot := ARoot;
  TServerActivity.Shared.SetDetails(
    function: TServerDetails
    begin
      Result := Default(TServerDetails);
      Result.Roots := TArray<string>.Create(mRoot);
      Result.Mcp := mService.StatisticsJson;
    end);
end;

/// <summary>Meldet die Statistik ab und hängt die Sitzung an den Verlauf an.</summary>
procedure FinishStatistics(const AService: IMcpService; const ALogger: ILogger);
var
  mSession: TMcpSessionSummary;
begin
  if AService = nil then
  begin
    Exit;
  end;
  if AService.StatisticsJson <> '' then
  begin
    TServerActivity.Shared.SetDetails(nil);
  end;
  mSession := AService.FinishStatistics(TServerStatusFile.FolderOf(TIndexCacheDirectory.DefaultRoot),
    TServerPlatform.CurrentProcessId);
  if not mSession.Counted then
  begin
    Exit;
  end;
  ALogger.Info(cTexts[TMcpHostText.Statistics].Fmt([mSession.Calls, mSession.Errors]));
  if not mSession.Written then
  begin
    ALogger.Warning(cTexts[TMcpHostText.HistoryNotWritten].Text);
  end;
end;

/// <summary>Bedient den Client, bis er die Eingabe schließt; 1, wenn die Verbindung abbricht.</summary>
function Serve(AConnection: TJsonRpcConnection; const ALogger: ILogger): Integer;
begin
  try
    AConnection.Run;
    Result := 0;
  except
    on E: Exception do
    begin
      ALogger.Error('MCP-Server abgebrochen: ' + TLogMarks.Text(E.Message));
      Result := 1;
    end;
  end;
end;

/// <summary>Eigene Anfragen an den Client (elicitation/create, #2620); seine Antworten fängt der Lese-Thread von
/// AConnection ab.</summary>
function ConnectOutgoing(const ATransport: IJsonRpcTransport; AConnection: TJsonRpcConnection): IJsonRpcOutgoing;
begin
  Result := TJsonRpcOutgoing.Create(ATransport, cOutgoingPrefix);
  AConnection.Outgoing := Result;
end;

/// <summary>Letzte Nachrichten und Absturzfälle (#1355) am Dispatcher; der Aufrufer gibt die Absturzfälle frei.
/// </summary>
function AttachCrashCases(ADispatcher: TJsonRpcDispatcher; const AServices: TMcpServices; const ALogger: ILogger):
  TCoreCrashCases;
var
  mRecent: IJsonRpcRecentMessages;
begin
  mRecent := TJsonRpcRecentMessages.Create;
  ADispatcher.Recent := mRecent;
  Result := NewCrashCases(ALogger, mRecent, AServices.Root, AServices.Group.Encodings);
  ADispatcher.OnRequestFailed := RequestFailedOf(Result, AServices.Workspace);
end;

/// <summary>Statusdatei (#1901): Ordner des Servers und laufende Werkzeuge; server.statusFile und server.statusPort
/// gelten, sobald die Einstellungen geladen sind (FollowStatusSettings).</summary>
procedure DescribeActivity(ADispatcher: TJsonRpcDispatcher; const AServices: TMcpServices; const ALogger: ILogger);
begin
  TServerActivity.Shared.Describe(TServerStatusEntry.cKindMcp, '', AServices.Root);
  FollowStatusSettings(AServices, ALogger);
  ADispatcher.Observer := TServerActivityObserver.Create(TServerActivity.Shared, nil);
end;

/// <summary>Laden der Gruppe, mit index.projectGroup auch der übrigen Projekte; im Hintergrund (#3099), damit
/// initialize nicht auf die Projekte wartet.</summary>
function NewLoading(const AServices: TMcpServices; const AGlobalSettings: string; const ALogger: ILogger):
  TCoreBackgroundLoading;
begin
  Result := TCoreBackgroundLoading.Create(GroupLoadOf(AServices.Group, AGlobalSettings), GroupClientOf(AServices.Group),
    ALogger);
end;

/// <summary>MCP-Dienst mit der Umgebung aus AServices; meldet seine Methoden an ADispatcher an. In eigener Routine,
/// damit die Umgebung mit ihr endet und nichts über die Gruppe hinaus lebt.</summary>
function NewService(const AHost: TMcpHost; const AServices: TMcpServices; ADispatcher: TJsonRpcDispatcher;
  const AOutgoing: IJsonRpcOutgoing): IMcpService;
var
  mParts: TMcpServiceParts;
begin
  mParts := Default(TMcpServiceParts);
  mParts.Dispatcher := ADispatcher;
  mParts.Outgoing := AOutgoing;
  mParts.UsesGraph := AServices.Group.UsesGraph;
  mParts.ImpactOptionsFor := AServices.ImpactOptions();
  Result := TMcpServiceProvider.Create(AHost, mParts);
end;

/// <summary>Umgebung des Dienstes: wartet vor Werkzeugaufrufen auf ALoading und gibt den Namen des Clients weiter.
/// </summary>
function HostOf(const AServices: TMcpServices; ARestricted: Boolean; ALoading: TCoreBackgroundLoading;
  ACrashCases: TCoreCrashCases; const ALogger: ILogger): TMcpHost;
begin
  Result := ServerHost(AServices, ARestricted, ALogger, EnsureLoadedOf(ALoading));
  Result.ClientInfo := ClientInfoOf(ALoading, ACrashCases);
end;

/// <summary>Beendet den Dienst: Statistik abschließen und AService freigeben, vor der Gruppe.</summary>
procedure CloseService(var AService: IMcpService; const ALogger: ILogger);
begin
  FinishStatistics(AService, ALogger);
  AService := nil;
end;

{ TMcpShell }

class function TMcpShell.Run(const AOptions: TCommandLineOptions): Integer;
var
  mLogger: ILogger;
begin
  mLogger := NewLogger(AOptions);
  // Ab hier erreichen versehentliche Ausgaben nur noch stderr.
  Result := RunOver(AOptions, TJsonRpcLineTransport.Create(TStdStreams.CreateInput,
    TStdStreams.ReserveOutputForProtocol, True) as IJsonRpcTransport, mLogger);
end;

class function TMcpShell.RunOver(const AOptions: TCommandLineOptions; const ATransport: IJsonRpcTransport;
  const ALogger: ILogger): Integer;
var
  mServices: TMcpServices;
  mGlobalSettings: string;
  mService: IMcpService;
  mDispatcher: TJsonRpcDispatcher;
  mConnection: TJsonRpcConnection;
  mCrashCases: TCoreCrashCases;
  mLoading: TCoreBackgroundLoading;
begin
  mServices := TMcpServices.Create(RootOf(AOptions), ALogger);
  mGlobalSettings := GlobalSettingsOf(mServices.Root, ALogger);
  mDispatcher := nil;
  mConnection := nil;
  mCrashCases := nil;
  mLoading := nil;
  try
    mDispatcher := TJsonRpcDispatcher.Create;
    mConnection := TJsonRpcConnection.Create(ATransport, mDispatcher);
    mCrashCases := AttachCrashCases(mDispatcher, mServices, ALogger);
    DescribeActivity(mDispatcher, mServices, ALogger);
    mLoading := NewLoading(mServices, mGlobalSettings, ALogger);
    mService := NewService(HostOf(mServices, AOptions.Restricted, mLoading, mCrashCases, ALogger), mServices,
      mDispatcher, ConnectOutgoing(ATransport, mConnection));
    ShowStatistics(mService, mServices.Root);
    mConnection.OnError := ConnectionErrorOf(ALogger);
    ALogger.Info(Format('%s %s im MCP-Modus für %s', [TProductVersion.cName, TProductVersion.cVersion,
      TLogMarks.Path(mServices.Root)]));
    mLoading.Start;
    Result := Serve(mConnection, ALogger);
    // Erst nach dem Laden anhalten: Load legt die Arbeitsbereiche an, die Stop beendet.
    mLoading.Finish;
    mServices.Group.Stop;
  finally
    // Vor der Gruppe: Der Thread des Ladens greift auf sie zu.
    mLoading.Free;
    mConnection.Free;
    mDispatcher.Free;
    mCrashCases.Free;
    CloseService(mService, ALogger);
    mServices.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Shell.Mcp', cTexts);

end.
