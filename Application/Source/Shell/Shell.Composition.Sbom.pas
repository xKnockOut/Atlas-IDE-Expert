unit Shell.Composition.Sbom;

// Komposition der Stückliste (#3613): gibt Core.Sbom, was es von außen braucht, aber nicht selbst erzeugt
// (Konzept 8.1): die installierten Delphi-Versionen samt Pfaden, den Dateizugriff auf der Platte
// (Adapters.Sbom.Files) und die Version der Bibliotheken aus Git (Adapters.Sbom.Repository, #3614). Die Teile
// setzt TShellPlatformAdapters.SbomHost zusammen, weil auch die Regel sbom-component-incomplete sie braucht.
// Gemeinsam für --sbom (Core.Linter.Sbom) und get_sbom (Adapters.Mcp.Sbom).

interface

uses
  Core.Sbom;

type
  TShellSbom = class
  public
    class function Host: TCoreSbomHost; static;
  end;

implementation

uses
  Shell.Composition.Platform;

{ TShellSbom }

class function TShellSbom.Host: TCoreSbomHost;
begin
  Result := TShellPlatformAdapters.SbomHost;
end;

end.
