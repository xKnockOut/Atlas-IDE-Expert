/// <summary>Erzeugt die plattformabhängigen Adapter und Provider des Servers.</summary>
/// <remarks>
/// Host-Rolle Shell: erzeugt die plattformabhängigen Adapter und Provider des Servers (#1109). Unter Windows die
/// aus Atlas.Windows und Atlas.VersionControl, unter Linux die aus Atlas.Linux bzw. Adapters.VersionControl.
/// Nach der Host-Matrix importiert nur die Shell Adapters und Providers der Framework-Features; die übrigen
/// Plattformdienste stehen in Framework.Server.</remarks>
unit Shell.Composition.Platform;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Profiling.Contract,
  Atlas.VersionControl.Repository.Contract,
  Core.Workspace.Setup,
  Core.VersionControlChanges,
  Core.Sbom,
  Atlas.Common.Http.Contract,
  Atlas.Common.Documents.Contract,
{$IFDEF MSWINDOWS}
  Atlas.Windows.Compiler.Adapters.ProcessRunner,
  Atlas.Windows.Projects.Adapters.DelphiInstallation,
  Atlas.Windows.Http.Adapters.Listener;
{$ELSE}
  Atlas.Linux.Compiler.Adapters.ProcessRunner,
  Atlas.Linux.Projects.Adapters.DelphiInstallation,
  Atlas.Linux.Http.Adapters.Listener;
{$ENDIF}

type
{$IFDEF MSWINDOWS}
  TProcessRunner = Atlas.Windows.Compiler.Adapters.ProcessRunner.TProcessRunner;
  TDelphiInstallation = Atlas.Windows.Projects.Adapters.DelphiInstallation.TDelphiInstallation;
  THttpLoopback = Atlas.Windows.Http.Adapters.Listener.THttpLoopback;
{$ELSE}
  TProcessRunner = Atlas.Linux.Compiler.Adapters.ProcessRunner.TProcessRunner;
  TDelphiInstallation = Atlas.Linux.Projects.Adapters.DelphiInstallation.TDelphiInstallation;
  THttpLoopback = Atlas.Linux.Http.Adapters.Listener.THttpLoopback;
{$ENDIF}

  /// <summary>Erzeuger der plattformabhängigen Adapter, die keinen eigenen Typalias haben.</summary>
  TShellPlatformAdapters = record
  public
    /// <summary>Senke für Debug-Ausgaben an den Debugger (Windows: OutputDebugString); nil unter Linux, wo
    /// stderr schon das Protokoll des Servers trägt.</summary>
    class function DebugLogSink: ILogSink; static;
    /// <summary>Prozessläufer für git und svn.</summary>
    class function CreateVcsRunner(AAllowMainThread: Boolean; const ACancelled: TFunc<Boolean>): IAtlasVcsRunner;
      static;
    /// <summary>Prober des Stichproben-Profilers (#2057); nil unter Linux, wo es keinen gibt.</summary>
    class function ProfileSampler: IAtlasProfileSampler; static;
    /// <summary>Installation, Dateizugriff des Index und Unit-Suche für die Arbeitsbereiche von LSP- und MCP-Server.
    /// Die Regel component-known-vulnerability (#3616) kennt hier nur gemerkte Antworten von OSV.dev: Die Prüfung nach
    /// jeder Bearbeitung (hook_check) soll weder ins Netz gehen noch darauf warten.</summary>
    class function WorkspaceFactories(const AEncodings: IFolderEncodings): TCoreWorkspaceFactories; static;
    /// <summary>Wie WorkspaceFactories für --check: Dort fragt die Regel OSV.dev, wenn sbom.vulnerabilities es
    /// erlaubt.</summary>
    class function CheckFactories(const AEncodings: IFolderEncodings): TCoreWorkspaceFactories; static;
    /// <summary>Was die Stückliste (#3613) vom Host braucht (Shell.Composition.Sbom); gemeinsam für --sbom, get_sbom,
    /// atlas.server.sbom und die Regeln zur Stückliste.</summary>
    class function SbomHost(const AEncodings: IFolderEncodings): TCoreSbomHost; static;
    /// <summary>Wie SbomHost für die Befehle einer Sitzung von LSP- oder MCP-Server: Alle Aufrufe des Ergebnisses
    /// liefern denselben Host und teilen sich so einen gemerkten Ausfall von OSV.dev.</summary>
    class function SbomSession(const AEncodings: IFolderEncodings): TFunc<TCoreSbomHost>; static;
    /// <summary>git und svn für Kommandozeile und Server: neuer Prozess, Prozessläufer der gemeinsamen Umsetzung
    /// (der Hauptthread darf warten, ohne Abbruch) und ihr Erzeuger.</summary>
    class function VcsAccess(const AEncodings: IFileEncodings): TCoreVcsAccess; static;
    /// <summary>Erzeuger von VcsAccess; jeder Aufruf liefert einen neuen Zugang.</summary>
    class function VcsAccessOf(const AEncodings: IFileEncodings): TFunc<TCoreVcsAccess>; static;
    /// <summary>Wie VcsAccess, nur endet ein laufendes git sofort und nichts Neues beginnt, sobald ACancelled True
    /// liefert.</summary>
    class function CancellableVcsAccess(const AEncodings: IFileEncodings;
      const ACancelled: TFunc<Boolean>): TCoreVcsAccess; static;
    /// <summary>Lauschende Sockets an 127.0.0.1 für den HTTP-Server (#2429).</summary>
    class function HttpListeners: THttpListenerFactory; static;
  end;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Configuration.Workspace,
  Lsp.Providers.ClientSettings,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Providers.UnitLookup,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Architecture.Adapters.GroupFiles,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.VersionControl.Repository.Composition,
  Adapters.Checks.Libraries,
  Shell.Composition.Sbom,
{$IFDEF MSWINDOWS}
  Atlas.Windows.Diagnostics.Adapters.DebugOutputSink,
  Atlas.Windows.Profiling.Adapters.Sampler,
  Atlas.VersionControl.Repository.Providers.ProcessRunner;
{$ELSE}
  Adapters.VersionControl.LinuxRunner;
{$ENDIF}

function InstalledVersions: TArray<string>;
begin
  Result := TDelphiInstallation.Versions;
end;

function InstallationOf(const AVersion: string): ILibraryPathProvider;
begin
  Result := TDelphiInstallation.Create(AVersion);
end;

function IndexFileSystemOf(const AEncodings: IFileEncodings): TFunc<IIndexFileSystem>;
begin
  Result :=
    function: IIndexFileSystem
    begin
      Result := TDiskIndexFileSystem.Create(AEncodings);
    end;
end;

function UnitLookupOf(const ASetup: TUnitLookupSetup): IUnitLookup;
begin
  Result := TUnitLookup.Create(ASetup);
end;

function GroupFilesOf(const AProjects: TArray<TGroupProject>; const AIndex: ISymbolIndex;
  const AReadText: TProjectReadText; const AComplete: TProjectGroupComplete;
  AUsesGraph: TUsesGraphService): IProjectGroupFiles;
begin
  Result := TProjectGroupFiles.Create(AProjects, AIndex, AReadText, AComplete, AUsesGraph);
end;

function OpenVersionControl(const AWorkingCopy: TAtlasVcsWorkingCopy; const ARunner: IAtlasVcsRunner;
  const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.ForWorkingCopy(AWorkingCopy, ARunner, AExecutable, ATimeoutMs);
end;

{ TShellPlatformAdapters }

class function TShellPlatformAdapters.DebugLogSink: ILogSink;
begin
{$IFDEF MSWINDOWS}
  Result := TDebugOutputLogSink.Create;
{$ELSE}
  Result := nil;
{$ENDIF}
end;

class function TShellPlatformAdapters.CreateVcsRunner(AAllowMainThread: Boolean;
  const ACancelled: TFunc<Boolean>): IAtlasVcsRunner;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasVcsProcessRunner.Create(AAllowMainThread, ACancelled);
{$ELSE}
  Result := TLinuxVcsRunner.Create(AAllowMainThread, ACancelled);
{$ENDIF}
end;

class function TShellPlatformAdapters.ProfileSampler: IAtlasProfileSampler;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasWindowsProfileSampler.Create;
{$ELSE}
  Result := nil;
{$ENDIF}
end;

/// <summary>Fehler in atlas.json als publishDiagnostics an den Client.</summary>
function ConfigurationPublisherOf(const ATransport: IJsonRpcTransport): TConfigurationIssuesPublisher;
begin
  Result := TLspClientSettings.Publisher(ATransport);
end;

/// <summary>Prozessläufer für git und curl der Stückliste, ohne Fenster.</summary>
function NewSbomRunner: IAtlasVcsRunner;
begin
  Result := TShellPlatformAdapters.CreateVcsRunner(True, nil);
end;

/// <summary>Bibliotheken eines Arbeitsbereichs (#3614) über AHost: Alle Dienste daraus teilen sich dessen Netzzugriff,
/// also auch einen gemerkten Ausfall.</summary>
function LibrariesOf(const AHost: TCoreSbomHost): TCoreLibrariesFactory;
begin
  Result :=
    function(const ASettings: TServerSettings; const ALogger: ILogger): ICheckLibraries
    begin
      Result := TSbomCheckLibraries.Create(ASettings, AHost, ALogger);
    end;
end;

/// <summary>Erzeuger ohne den Dienst der Bibliotheken; die Stückliste selbst braucht ihn nicht.</summary>
function BasicFactories(const AEncodings: IFolderEncodings): TCoreWorkspaceFactories;
begin
  Result := Default(TCoreWorkspaceFactories);
  Result.InstalledVersions := InstalledVersions;
  Result.Installation := InstallationOf;
  Result.IndexFileSystem := IndexFileSystemOf(AEncodings);
  Result.Encodings := AEncodings;
  Result.UnitLookup := UnitLookupOf;
  Result.GroupFiles := GroupFilesOf;
  Result.ConfigurationPublisher := ConfigurationPublisherOf;
end;

class function TShellPlatformAdapters.SbomHost(const AEncodings: IFolderEncodings): TCoreSbomHost;
begin
  Result := TShellSbom.Host(BasicFactories(AEncodings), NewSbomRunner);
end;

class function TShellPlatformAdapters.SbomSession(const AEncodings: IFolderEncodings): TFunc<TCoreSbomHost>;
begin
  Result := TShellSbom.Session(BasicFactories(AEncodings), NewSbomRunner);
end;

class function TShellPlatformAdapters.WorkspaceFactories(
  const AEncodings: IFolderEncodings): TCoreWorkspaceFactories;
var
  mHost: TCoreSbomHost;
begin
  Result := BasicFactories(AEncodings);
  mHost := SbomHost(AEncodings);
  mHost.Http := nil;
  Result.Libraries := LibrariesOf(mHost);
end;

class function TShellPlatformAdapters.CheckFactories(const AEncodings: IFolderEncodings): TCoreWorkspaceFactories;
begin
  Result := BasicFactories(AEncodings);
  Result.Libraries := LibrariesOf(SbomHost(AEncodings));
end;

class function TShellPlatformAdapters.VcsAccess(const AEncodings: IFileEncodings): TCoreVcsAccess;
begin
  Result := Default(TCoreVcsAccess);
  Result.Process := TProcessRunner.Create;
  Result.Runner := CreateVcsRunner(True, nil);
  Result.Open := OpenVersionControl;
  Result.Encodings := AEncodings;
end;

class function TShellPlatformAdapters.VcsAccessOf(const AEncodings: IFileEncodings): TFunc<TCoreVcsAccess>;
begin
  Result :=
    function: TCoreVcsAccess
    begin
      Result := VcsAccess(AEncodings);
    end;
end;

class function TShellPlatformAdapters.CancellableVcsAccess(const AEncodings: IFileEncodings;
  const ACancelled: TFunc<Boolean>): TCoreVcsAccess;
begin
  Result := VcsAccess(AEncodings);
  Result.Runner := CreateVcsRunner(True, ACancelled);
  Result.Cancelled := ACancelled;
end;

class function TShellPlatformAdapters.HttpListeners: THttpListenerFactory;
begin
  Result :=
    function(APort: Integer): IHttpListener
    begin
      Result := THttpLoopback.Open(APort);
    end;
end;

end.
