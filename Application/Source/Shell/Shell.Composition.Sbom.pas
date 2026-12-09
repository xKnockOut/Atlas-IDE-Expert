unit Shell.Composition.Sbom;

// Komposition der Stückliste (#3613): setzt zusammen, was Core.Sbom von außen braucht, aber nicht selbst erzeugt
// (Konzept 8.1): die installierten Delphi-Versionen samt Pfaden (TShellPlatformAdapters) und den Dateizugriff auf
// der Platte (Adapters.Sbom.Files). Gemeinsam für --sbom (Core.Linter.Sbom) und get_sbom (Adapters.Mcp.Sbom).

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
  Atlas.Common.Sbom.Contract,
  Adapters.Sbom.Files,
  Shell.Composition.Platform;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New;
end;

{ TShellSbom }

class function TShellSbom.Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Factories := TShellPlatformAdapters.WorkspaceFactories;
  Result.Files := DiskFiles;
end;

end.
