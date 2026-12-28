/// <summary>MCP-Modus: Einrichtung des Servers mit Werkzeugen, Sicherheit, Konventionen und Nachladen.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Einrichtung des Servers: Werkzeuge und Sicherheit (#99), abgeschaltete
/// Werkzeuge (#227), Konventionen, Nachladen geänderter Dateien vor jedem Werkzeugaufruf, batch (#2638) und die
/// Prompts (#1357).</remarks>
unit Shell.Mcp.ServerSetup;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Mcp.Server,
  Mcp.Prompts,
  Shell.Mcp.Services;

/// <summary>Abgeschaltete Werkzeuge: mcp.disabledTools und die Werkzeuge abgeschalteter Funktionen (#227).</summary>
function DisabledTools(const ASettings: TServerSettings): TArray<string>;
/// <summary>Werkzeuge, Sicherheit (#99), Konventionen und das Nachladen vor jedem Werkzeugaufruf; davor
/// AEnsureLoaded mit dem Namen des Werkzeugs (#3099: wartet auf das Laden der Projektgruppe oder wirft
/// EMcpToolError).</summary>
procedure ConfigureServer(AServer: TMcpServer; const AServices: TMcpServices; ARestricted: Boolean;
  const ALogger: ILogger; const AEnsureLoaded: TProc<string>);
/// <summary>Prompts und Ressourcenvorlagen (#1357), abschaltbar mit mcp.prompts.</summary>
function NewPrompts(AServer: TMcpServer; const AServices: TMcpServices): TMcpPrompts;
/// <summary>server.statusFile (#1901) und server.statusPort (#1902) gelten ab dem Laden der Einstellungen des
/// Hauptprojekts und nach jeder Änderung; ein belegter Port steht einmal in ALogger. Vor dem Laden rufen, im
/// Hauptthread.</summary>
procedure FollowStatusSettings(const AServices: TMcpServices; const ALogger: ILogger);

implementation

uses
  Mcp.Settings,
  System.Generics.Collections,
  System.StrUtils,
  Shell.Composition.StatusPage,
  Shell.Mcp.Loading,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Index.Freshness,
  Mcp.Paths,
  Mcp.BatchTool,
  Atlas.Common.Localization.Texts,
  Core.Workspace,
  Core.CoverageMeasure,
  Mcp.Tools.Context,
  Shell.Mcp.RefactorSources,
  Mcp.Tools,
  Mcp.Tools.Changes,
  Mcp.Tools.Conventions,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings,
  Atlas.Common.Query.Settings;

type
{$SCOPEDENUMS ON}
  TMcpServerSetupText = (Reloaded);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpServerSetupText] of TAtlasText = (
    (De: '%d geänderte Dateien nachgeladen, %d Units aktualisiert'; En: '%d changed files reloaded, %d units updated'));

function DisabledTools(const ASettings: TServerSettings): TArray<string>;
var
  mOff: TList<string>;
begin
  mOff := TList<string>.Create;
  try
    mOff.AddRange(TMcpSettings.From(ASettings).DisabledTools);
    if not TArchitectureSettings.From(ASettings).Enabled then
    begin
      mOff.Add('get_architecture');
    end;
    if not THotspotSettings.From(ASettings).Enabled then
    begin
      mOff.Add('get_hotspots');
    end;
    if not TNavigationSettings.From(ASettings).SymbolPath then
    begin
      mOff.Add('find_path');
    end;
    // Betroffene Tests (#1353).
    if not TTestsSettings.From(ASettings).Affected then
    begin
      mOff.Add('get_affected_tests');
    end;
    if not TQuerySettings.From(ASettings).Enabled then
    begin
      mOff.Add('query_code');
    end;
    Result := mOff.ToArray;
  finally
    mOff.Free;
  end;
end;

/// <summary>Abgeschaltete Werkzeuge nach den Einstellungen von AWorkspace und nach dem, was es hier gibt: Die
/// Teilmessung der Testabdeckung (#4052) braucht Linux, Valgrind und ihr Skript unter ARoot.</summary>
function DisabledToolsOf(AWorkspace: TCoreWorkspace; const ARoot: string): TFunc<TArray<string>>;
var
  mPlatformOff: TArray<string>;
begin
  mPlatformOff := nil;
  if not TCoverageMeasure.Supported(ARoot, GetEnvironmentVariable('PATH')) then
  begin
    mPlatformOff := ['measure_test_coverage'];
  end;
  Result :=
    function: TArray<string>
    begin
      Result := DisabledTools(AWorkspace.Configuration.Settings) + mPlatformOff;
    end;
end;

function ServerAuditOf(const ALogger: ILogger): TProc<string>;
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  Result :=
    procedure(AText: string)
    begin
      mLogger.Info(AText);
    end;
end;

/// <summary>Vor jedem Werkzeugaufruf auf das Laden der Gruppe warten (#3099) und geänderte Projektdateien
/// nachladen (#48).</summary>
function BeforeToolCallOf(const AServices: TMcpServices; const ALogger: ILogger;
  const AEnsureLoaded: TProc<string>): TProc<string>;
var
  mServices: TMcpServices;
  mLogger: ILogger;
  mAllFiles: TFunc<TArray<string>>;
  mEnsureLoaded: TProc<string>;
begin
  mServices := AServices;
  mLogger := ALogger;
  mAllFiles := AServices.AllFiles();
  mEnsureLoaded := AEnsureLoaded;
  Result :=
    procedure(AName: string)
    var
      mChanges: TArray<TFileChange>;
      mFileSystem: IIndexFileSystem;
    begin
      if Assigned(mEnsureLoaded) then
      begin
        mEnsureLoaded(AName);
      end;
      // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben wird nie freigegeben (#117).
      mFileSystem := TDiskIndexFileSystem.Create;
      mChanges := TIndexFreshness.Changes(mServices.Index, mFileSystem, mAllFiles());

      if Length(mChanges) > 0 then
      begin
        mLogger.Info(cTexts[TMcpServerSetupText.Reloaded].Fmt([Length(mChanges),
          mServices.Group.ApplyChanges(mChanges)]));
      end;
    end;
end;

const
  /// <summary>Werkzeuge ohne Symbolindex: Sie laufen auch, solange er leer ist (find_breaking_change wartet selbst auf
  /// den vollständigen).</summary>
  cWithoutIndex: array[0..25] of string = ('get_server_status', 'search_atlas_docs', 'ask_user', 'get_last_build',
    'get_last_tests', 'get_ide_context', 'get_current_issue', 'get_profile', 'analyze_report', 'resolve_address',
    'explain_compiler_message', 'build_project', 'run_tests', 'debug_start', 'debug_continue', 'debug_step',
    'debug_state', 'debug_stop', 'debug_evaluate', 'set_breakpoint', 'remove_breakpoint', 'get_mutants',
    'get_last_selftest', 'run_corpus', 'find_breaking_commit', 'find_breaking_change');

/// <summary>Vor Werkzeugen, die den Index brauchen: kurz auf die ersten Units warten, sonst eine klare Meldung mit
/// Grund statt leerer Ergebnisse („0 Units“).</summary>
function ToolReadyOf(const AServices: TMcpServices): TFunc<string, string>;
var
  mServices: TMcpServices;
begin
  mServices := AServices;
  Result :=
    function(AName: string): string
    begin
      Result := '';
      if MatchText(AName, cWithoutIndex) then
      begin
        Exit;
      end;
      Result := TMcpLoading.WaitIndex(
        function: Boolean
        begin
          Result := mServices.Index.UnitCount > 0;
        end,
        function(out AReason: string): Boolean
        begin
          Result := mServices.Group.Ready(AReason);
        end, TMcpLoading.cIndexWaitMs);
    end;
end;

/// <summary>Grenzen von batch (#2638): requestTimeoutMs und Abbruch über notifications/cancelled.</summary>
function BatchLimitsOf(AWorkspace: TCoreWorkspace): TFunc<TMcpBatchLimits>;
begin
  Result :=
    function: TMcpBatchLimits
    var
      Token: IJsonRpcCancellationToken;
    begin
      Result := Default(TMcpBatchLimits);
      Result.TimeoutMs := AWorkspace.Configuration.Settings.RequestTimeoutMs;
      Token := TJsonRpcCurrentRequest.Token;
      Result.Cancelled :=
        function: Boolean
        begin
          Result := (Token <> nil) and Token.IsCancellationRequested;
        end;
    end;
end;

procedure FollowStatusSettings(const AServices: TMcpServices; const ALogger: ILogger);
var
  mPage: TShellStatusPage;
  mReport: TShellStatusPageReport;
begin
  // Hier und nicht erst im Ereignis: Es läuft im Ladethread, und Shared legt die Seite ohne Sperre an.
  mPage := TShellStatusPage.Shared;
  mReport := TShellStatusPage.LogReport(ALogger);
  AServices.Workspace.Events.OnSettingsChanged :=
    procedure(ASettings: TServerSettings)
    begin
      TServerActivity.Shared.Enabled := ASettings.ServerStatusFile;
      mPage.ApplySetting(ASettings.ServerStatusPort, mReport);
    end;
end;

procedure ConfigureServer(AServer: TMcpServer; const AServices: TMcpServices; ARestricted: Boolean;
  const ALogger: ILogger; const AEnsureLoaded: TProc<string>);
var
  mContext: TMcpToolContext;
begin
  mContext := AServices.ToolContext(AServer);
  TMcpRefactorSources.Attach(mContext, AServices.Group, ALogger);
  RegisterContextTools(mContext);
  TMcpBatchTool.Register(AServer, BatchLimitsOf(AServices.Workspace));
  AServer.Restricted := ARestricted;
  AServer.OnDisabledTools := DisabledToolsOf(AServices.Workspace, AServices.Root);
  AServer.OnAudit := ServerAuditOf(ALogger);
  TMcpConventions.Register(AServer, AServices.McpWorkspace, mContext.Adapters.Conventions);
  AServer.OnBeforeToolCall := BeforeToolCallOf(AServices, ALogger, AEnsureLoaded);
  AServer.OnToolReady := ToolReadyOf(AServices);
end;

function PromptSettingsOf(AWorkspace: TCoreWorkspace): TFunc<TServerSettings>;
begin
  Result :=
    function: TServerSettings
    begin
      Result := AWorkspace.Configuration.Settings;
    end;
end;

function ResolveFileOf(AGuard: TMcpPathGuard): TFunc<string, string>;
begin
  Result :=
    function(APath: string): string
    begin
      Result := AGuard.Resolve(APath);
    end;
end;

function NewPrompts(AServer: TMcpServer; const AServices: TMcpServices): TMcpPrompts;
begin
  Result := TMcpPrompts.Create(AServer, PromptSettingsOf(AServices.Workspace));
  Result.ReadText := ReadSourceText;
  Result.ResolveFile := ResolveFileOf(AServices.Guard);
  Result.ResolveUnit := UnitFileOf(AServices.Index, AServices.McpWorkspace, AServices.Guard);
  Result.Changes := ChangesOf(TMcpServices.GroupAdapters(AServices.Group), AServices.McpWorkspace, AServices.Root);
  Result.Register;
end;

initialization
  TAtlasTextTables.Add('Shell.Mcp.ServerSetup', cTexts);

end.
