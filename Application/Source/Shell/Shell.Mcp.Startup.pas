/// <summary>MCP-Modus: Start eines Laufs mit Logger, Projektordner, Einstellungen und Absturzfällen.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Start eines Laufs: Logger und Logdatei, Projektordner, globale
/// Einstellungen und Absturzfälle (#1355). Werkzeuge, Sicherheit und Prompts richtet Shell.Mcp.ServerSetup ein.
/// </remarks>
unit Shell.Mcp.Startup;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.JsonRpc.RecentMessages,
  Core.CommandLine,
  Core.CrashCases,
  Core.Workspace,
  Atlas.Common.Documents.Contract;

/// <summary>Logger mit Warnungen auf stderr und der Logdatei aus --log; die Hinweise der Kommandozeile gleich darin.
/// </summary>
function NewLogger(const AOptions: TCommandLineOptions): ILogger;
/// <summary>Projektordner aus --root, sonst das aktuelle Verzeichnis; absolut, ohne Trenner am Ende.</summary>
function RootOf(const AOptions: TCommandLineOptions): string;
/// <summary>Globale Einstellungen wie im LSP-Server und im Linter, abschaltbar mit mcp.globalSettings in
/// atlas.json. Load übernimmt sie, damit der Index nur einmal mit den wirksamen Einstellungen startet.</summary>
function GlobalSettingsOf(const ARoot: string; const ALogger: ILogger): string;
/// <summary>Absturzfälle auch im MCP-Modus (#1355): Werkzeugaufrufe haben kein Dokument, also nur der Fall, kein
/// Überspringen. Eine Meldung an den Client gibt es nicht (MCP-Clients kennen atlas/crashCase nicht).</summary>
function NewCrashCases(const ALogger: ILogger; const ARecent: IJsonRpcRecentMessages; const ARoot: string;
  const AEncodings: IFileEncodings): TCoreCrashCases;
/// <summary>OnRequestFailed des Dispatchers: Fall sichern, wenn server.crashCases an ist.</summary>
function RequestFailedOf(ACrashCases: TCoreCrashCases; AWorkspace: TCoreWorkspace): TJsonRpcRequestFailedEvent;
implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Common.Product.Version,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Logging.Providers.StreamSink,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Files,
  Atlas.Common.Diagnostics.Anonymizer,
  Framework.Server,
  Core.Bootstrap,
  Shell.Diagnostics,
  Shell.Composition.Mcp;

/// <summary>Logger mit Warnungen auf stderr und der Logdatei aus --log; die Hinweise der Kommandozeile gleich darin.
/// </summary>
function NewLogger(const AOptions: TCommandLineOptions): ILogger;
var
  mLogger: TLogger;
  mAnonymizer: ILogAnonymizer;
  mWarning: TCommandLineWarning;
begin
  mLogger := TLogger.Create;
  Result := mLogger;
  mLogger.AddSink(TStreamLogSink.Create(TStdStreams.CreateError, True), TLogLevel.Warning);
  TShellDiagnostics.AddLogFile(mLogger, AOptions.LogFile, IntToStr(TParentWatcher.CurrentProcessId),
    AOptions.LogNames, AOptions.LogLevel, mAnonymizer);
  for mWarning in AOptions.Warnings do
  begin
    Result.Warning(mWarning.Text);
  end;
end;

/// <summary>Projektordner aus --root, sonst das aktuelle Verzeichnis; absolut, ohne Trenner am Ende.</summary>
function RootOf(const AOptions: TCommandLineOptions): string;
begin
  Result := AOptions.McpRoot;
  if Result = '' then
  begin
    Result := GetCurrentDir;
  end;
  Result := ExcludeTrailingPathDelimiter(TPath.GetFullPath(Result));
end;

/// <summary>Globale Einstellungen wie im LSP-Server und im Linter, abschaltbar mit mcp.globalSettings in
/// atlas.json. Load übernimmt sie, damit der Index nur einmal mit den wirksamen Einstellungen startet.</summary>
function GlobalSettingsOf(const ARoot: string; const ALogger: ILogger): string;
begin
  Result := '';
  if TMcpComposition.Settings.UsesGlobalSettings(TCoreBootstrap.ProjectSettings(ARoot)) then
  begin
    Result := TCoreBootstrap.LoadGlobalSettings(ALogger);
  end
  else
  begin
    ALogger.Info('Globale Einstellungen ausgeschaltet (mcp.globalSettings)');
  end;
end;

/// <summary>Absturzfälle auch im MCP-Modus (#1355): Werkzeugaufrufe haben kein Dokument, also nur der Fall, kein
/// Überspringen. Eine Meldung an den Client gibt es nicht (MCP-Clients kennen atlas/crashCase nicht).</summary>
function NewCrashCases(const ALogger: ILogger; const ARecent: IJsonRpcRecentMessages; const ARoot: string;
  const AEncodings: IFileEncodings): TCoreCrashCases;
var
  mRoot: string;
begin
  mRoot := ARoot;
  Result := TCoreCrashCases.Create('', ALogger, nil, AEncodings, ARecent);
  Result.AtlasVersion := TProductVersion.cVersion;
  Result.ServerPath := ParamStr(0);
  Result.Client := 'MCP-Client';
  Result.SkipEnabled := False;
  Result.SettingsFiles :=
    function(const AUri: string): TArray<string>
    begin
      Result := TArray<string>.Create(TCoreBootstrap.GlobalSettingsFile,
        ExistingOrLegacyFile(mRoot, cConfigurationFileName, cLegacyConfigurationFileName));
    end;
end;

function RequestFailedOf(ACrashCases: TCoreCrashCases; AWorkspace: TCoreWorkspace): TJsonRpcRequestFailedEvent;
begin
  Result :=
    procedure(const AMethod: string; const AParams: TJSONValue; const AError: Exception)
    begin
      ACrashCases.Enabled := AWorkspace.Configuration.Settings.ServerCrashCases;
      ACrashCases.RequestFailed(AMethod, AParams, AError, TServerPlatform.StackTraceOf(AError));
    end;
end;

end.
