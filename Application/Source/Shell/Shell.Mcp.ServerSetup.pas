/// <summary>MCP-Modus: Umgebung des MCP-Dienstes mit Sicherheit, abgeschalteten Werkzeugen und Nachladen.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Rückrufe des Hosts an den MCP-Dienst: eingeschränkter Modus (#186),
/// abgeschaltete Werkzeuge (#227), Nachladen geänderter Dateien vor jedem Werkzeugaufruf und refactor (#2150).
/// </remarks>
unit Shell.Mcp.ServerSetup;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Shell.Mcp.Services,
  Mcp.Contract.Host;

/// <summary>Abgeschaltete Werkzeuge: mcp.disabledTools und die Werkzeuge abgeschalteter Funktionen (#227).</summary>
function DisabledTools(const ASettings: TServerSettings): TArray<string>;
/// <summary>Umgebung des MCP-Dienstes über AServices mit refactor und dem Nachladen vor jedem Werkzeugaufruf; davor
/// AEnsureLoaded (#3099: wartet auf das Laden der Projektgruppe oder wirft EMcpToolError; nil = ohne Warten).
/// ARestricted: nur lesende Werkzeuge.</summary>
function ServerHost(const AServices: TMcpServices; ARestricted: Boolean; const ALogger: ILogger;
  const AEnsureLoaded: TMcpBeforeToolCall): TMcpHost;
/// <summary>server.statusFile (#1901) und server.statusPort (#1902) gelten ab dem Laden der Einstellungen des
/// Hauptprojekts und nach jeder Änderung; ein belegter Port steht einmal in ALogger. Vor dem Laden rufen, im
/// Hauptthread.</summary>
procedure FollowStatusSettings(const AServices: TMcpServices; const ALogger: ILogger);

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Core.StatusPage,
  Core.BackgroundLoading,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Atlas.Common.Index.Freshness,
  Atlas.Common.Localization.Texts,
  Core.Workspace,
  Core.CoverageMeasure,
  Shell.Mcp.RefactorSources,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings,
  Atlas.Common.Query.Settings,
  Shell.Composition.Mcp,
  Shell.Composition.StatusPage;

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
    mOff.AddRange(TMcpComposition.Settings.DisabledTools(ASettings));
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

/// <summary>Vor jedem Werkzeugaufruf auf das Laden der Gruppe warten (#3099) und geänderte Projektdateien
/// nachladen (#48).</summary>
function BeforeToolCallOf(const AServices: TMcpServices; const ALogger: ILogger;
  const AEnsureLoaded: TMcpBeforeToolCall): TMcpBeforeToolCall;
var
  mServices: TMcpServices;
  mLogger: ILogger;
  mAllFiles: TFunc<TArray<string>>;
  mEnsureLoaded: TMcpBeforeToolCall;
begin
  mServices := AServices;
  mLogger := ALogger;
  mAllFiles := AServices.AllFiles();
  mEnsureLoaded := AEnsureLoaded;
  Result :=
    procedure(const AName: string; AWantsProgress: Boolean)
    var
      mChanges: TArray<TFileChange>;
      mFileSystem: IIndexFileSystem;
    begin
      if Assigned(mEnsureLoaded) then
      begin
        mEnsureLoaded(AName, AWantsProgress);
      end;
      // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben wird nie freigegeben (#117).
      mFileSystem := TDiskIndexFileSystem.Create(mServices.Group.Encodings);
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
      Result := TCoreBackgroundLoading.WaitIndex(
        function: Boolean
        begin
          Result := mServices.Index.UnitCount > 0;
        end,
        function(out AReason: string): Boolean
        begin
          Result := mServices.Group.Ready(AReason);
        end, TCoreBackgroundLoading.cIndexWaitMs);
    end;
end;

procedure FollowStatusSettings(const AServices: TMcpServices; const ALogger: ILogger);
var
  mPage: TCoreStatusPage;
  mReport: TCoreStatusPageReport;
begin
  // Hier und nicht erst im Ereignis: Es läuft im Ladethread, und Shared legt die Seite ohne Sperre an.
  mPage := TShellStatusPage.Shared;
  mReport := TCoreStatusPage.LogReport(ALogger);
  AServices.Workspace.Events.OnSettingsChanged :=
    procedure(ASettings: TServerSettings)
    begin
      TServerActivity.Shared.Enabled := ASettings.ServerStatusFile;
      mPage.ApplySetting(ASettings.ServerStatusPort, mReport);
    end;
end;

function ServerHost(const AServices: TMcpServices; ARestricted: Boolean; const ALogger: ILogger;
  const AEnsureLoaded: TMcpBeforeToolCall): TMcpHost;
begin
  Result := AServices.Host;
  Result.Adapters.Refactor := TMcpRefactorSources.New(AServices.Index, AServices.Group, ALogger);
  Result.Restricted := ARestricted;
  Result.DisabledTools := DisabledToolsOf(AServices.Workspace, AServices.Root);
  Result.BeforeToolCall := BeforeToolCallOf(AServices, ALogger, AEnsureLoaded);
  Result.ToolReady := ToolReadyOf(AServices);
end;

initialization
  TAtlasTextTables.Add('Shell.Mcp.ServerSetup', cTexts);

end.
