/// <summary>Komposition der Stückliste: was Core.Sbom von außen braucht.</summary>
/// <remarks>
/// Komposition der Stückliste (#3613): gibt Core.Sbom, was es von außen braucht, aber nicht selbst erzeugt
/// (Konzept 8.1): die installierten Delphi-Versionen samt Pfaden, den Dateizugriff auf der Platte
/// (Adapters.Sbom.Files) und die Version der Bibliotheken aus Git (Adapters.Sbom.Repository, #3614). Die Teile
/// setzt TShellPlatformAdapters.SbomHost zusammen, weil auch die Regel sbom-component-incomplete sie braucht. Nur hier
/// kommt der Netzzugriff für --vulnerabilities dazu (Adapters.Sbom.Http, curl, #3616).
/// Gemeinsam für --sbom (Core.Linter.Sbom) und get_sbom (Adapters.Mcp.Sbom).</remarks>
unit Shell.Composition.Sbom;

interface

uses
  Core.Sbom;

type
  TShellSbom = class
  public
    /// <summary>Host-Teile der Stückliste samt Netzzugriff.</summary>
    class function Host: TCoreSbomHost; static;
  end;

implementation

uses
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Http,
  Shell.Composition.Platform;

const
  /// <summary>Zeitlimit je Anfrage an OSV.dev (--vulnerabilities).</summary>
  cHttpTimeoutSeconds = 20;

/// <summary>Netzzugriff für --vulnerabilities (#3616): curl über den Prozessläufer der Versionsverwaltung.</summary>
function SbomHttp: ISbomHttp;
begin
  Result := TSbomCurlHttp.New(TShellPlatformAdapters.CreateVcsRunner(True, nil), cHttpTimeoutSeconds);
end;

{ TShellSbom }

class function TShellSbom.Host: TCoreSbomHost;
begin
  Result := TShellPlatformAdapters.SbomHost;
  Result.Http := SbomHttp;
end;

end.
