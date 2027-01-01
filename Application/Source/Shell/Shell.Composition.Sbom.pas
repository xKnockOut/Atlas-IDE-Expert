/// <summary>Komposition der Stückliste: was Core.Sbom von außen braucht.</summary>
/// <remarks>
/// Komposition der Stückliste (#3613): gibt Core.Sbom, was es von außen braucht, aber nicht selbst erzeugt
/// (docs/Architektur.md, „Importregeln“): die installierten Delphi-Versionen samt Pfaden, den Dateizugriff auf der
/// Platte (Adapters.Sbom.Files), die Version der Bibliotheken aus Git (Adapters.Sbom.Repository, #3614) sowie
/// Netzzugriff und Zwischenspeicher für den Abgleich mit OSV.dev (Adapters.Sbom.Http und Adapters.Sbom.Cache, #3616).
/// Beides wird erst erzeugt, wenn der Abgleich eingeschaltet ist und fragt (Core.Sbom.Vulnerabilities). Den Host für
/// --sbom und die Regeln zur Stückliste reicht TShellPlatformAdapters.SbomHost, den einen Host je Sitzung für die
/// Befehle von LSP- und MCP-Server (auch get_sbom) SbomSession.</remarks>
unit Shell.Composition.Sbom;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Core.Sbom,
  Core.Workspace.Setup;

type
  /// <summary>Setzt den Host der Stückliste zusammen.</summary>
  TShellSbom = class
  public
    /// <summary>Host der Stückliste mit den Installationen aus AFactories; ANewRunner erzeugt den Prozessläufer für
    /// git und curl.</summary>
    class function Host(const AFactories: TCoreWorkspaceFactories; const ANewRunner: TFunc<IAtlasVcsRunner>):
      TCoreSbomHost; static;
    /// <summary>Host für die Befehle einer Sitzung: Jeder Aufruf liefert denselben. Ein gemerkter Ausfall von OSV.dev
    /// gilt so auch für den nächsten Befehl.</summary>
    class function Session(const AFactories: TCoreWorkspaceFactories; const ANewRunner: TFunc<IAtlasVcsRunner>):
      TFunc<TCoreSbomHost>; static;
  end;

implementation

uses
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Cache,
  Adapters.Sbom.Files,
  Adapters.Sbom.Http,
  Adapters.Sbom.Repository,
  Adapters.Sbom.Outage,
  Atlas.Common.Documents.Contract;

/// <summary>Dateizugriff der Stückliste auf die Platte mit den Codepages AEncodings.</summary>
function SbomDiskFilesOf(const AEncodings: IFileEncodings): TFunc<ISbomFiles>;
begin
  Result :=
    function: ISbomFiles
    begin
      Result := TSbomDiskFiles.New(AEncodings);
    end;
end;

/// <summary>Zwischenspeicher der Antworten von OSV.dev (#3616).</summary>
function SbomFileCache: ISbomVulnerabilityCache;
begin
  Result := TSbomFileCache.New;
end;

/// <summary>Version der Bibliotheken aus Git (#3614) über Prozesse aus ANewRunner.</summary>
function RepositoryOf(const ANewRunner: TFunc<IAtlasVcsRunner>): TFunc<string, Integer, ISbomRepository>;
begin
  Result :=
    function(AGitPath: string; ATimeoutSeconds: Integer): ISbomRepository
    begin
      Result := TSbomGitRepository.New(ANewRunner(), AGitPath, ATimeoutSeconds);
    end;
end;

/// <summary>Netzzugriff (#3616): curl über Prozesse aus ANewRunner, mit Gedächtnis für einen Ausfall.</summary>
function HttpOf(const ANewRunner: TFunc<IAtlasVcsRunner>): ISbomHttp;
begin
  Result := TSbomOutageHttp.Create(
    function: ISbomHttp
    begin
      Result := TSbomCurlHttp.New(ANewRunner());
    end);
end;

{ TShellSbom }

class function TShellSbom.Host(const AFactories: TCoreWorkspaceFactories;
  const ANewRunner: TFunc<IAtlasVcsRunner>): TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Factories := AFactories;
  Result.Files := SbomDiskFilesOf(AFactories.Encodings);
  Result.Repository := RepositoryOf(ANewRunner);
  Result.Http := HttpOf(ANewRunner);
  Result.Cache := SbomFileCache;
end;

class function TShellSbom.Session(const AFactories: TCoreWorkspaceFactories;
  const ANewRunner: TFunc<IAtlasVcsRunner>): TFunc<TCoreSbomHost>;
var
  mHost: TCoreSbomHost;
begin
  mHost := Host(AFactories, ANewRunner);
  Result :=
    function: TCoreSbomHost
    begin
      Result := mHost;
    end;
end;

end.
