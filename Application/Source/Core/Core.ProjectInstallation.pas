/// <summary>Wählt die Delphi-Installation zu einer Projektdatei und wertet das Projekt mit ihr aus.</summary>
/// <remarks>
/// Host-Rolle Core: Installation zu einem Projekt außerhalb des geladenen Arbeitsbereichs, gemeinsam für die
/// Stückliste (Core.Sbom), den Bau je Stand (Core.ProjectBuild) und --build (Core.BackgroundBuild): die Version aus
/// delphiVersion, sonst zur ProjectVersion, sonst die neueste, wie der Index. Die Installationen kommen von der Shell
/// (TCoreWorkspaceFactories).</remarks>
unit Core.ProjectInstallation;

interface

uses
  Atlas.Common.Projects.Contract,
  Core.Workspace.Setup,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Gewählte Delphi-Installation.</summary>
  TProjectInstallation = record
    /// <summary>BDS-Version; auch ohne Installation die erwartete.</summary>
    Version: string;
    /// <summary>Pfade und Variablen; nil, wenn die Version nicht installiert oder nicht lesbar ist.</summary>
    Paths: ILibraryPathProvider;
    /// <summary>Vorgabe-Kodierungen für das Projekt ohne BOM; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    /// <summary>Installation für AProjectFile; AConfigured: delphiVersion aus den Einstellungen ('' = keine).
    /// Fehlt die Datei (Eintrag einer Gruppe), zählen nur AConfigured und die neueste.</summary>
    class function Choose(const AProjectFile, AConfigured: string; const AFactories: TCoreWorkspaceFactories):
      TProjectInstallation; static;
    /// <summary>Wertet AFile für AConfig und APlatform ('' = Vorgaben der Datei) mit den Variablen der Installation
    /// aus; EProjectError, wenn die Datei nicht lesbar ist.</summary>
    function ReadProject(const AFile, AConfig, APlatform: string): TProjectInfo;
    /// <summary>Wurzel der Installation ($(BDS)); '' ohne.</summary>
    function BdsRoot: string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.CommandLine,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.DelphiVersions,
  Atlas.Common.Projects.DprojReader,
  Core.Workspace.Listings;

class function TProjectInstallation.Choose(const AProjectFile, AConfigured: string;
  const AFactories: TCoreWorkspaceFactories): TProjectInstallation;
var
  mInstalled: TArray<string>;
  mProjectVersion: string;
begin
  Result := Default(TProjectInstallation);
  Result.Encodings := AFactories.Encodings;
  mProjectVersion := '';
  if FileExists(AProjectFile) then
  begin
    mProjectVersion := TDelphiVersions.ProjectVersionOf(TFileEncoding.LoadText(AProjectFile,
      AFactories.Encodings));
  end;
  mInstalled := AFactories.Versions;
  Result.Version := TDelphiVersions.Choose(AConfigured, mProjectVersion, mInstalled);
  if not TDelphiVersions.IsInstalled(Result.Version, mInstalled) then
  begin
    Exit;
  end;
  try
    Result.Paths := AFactories.InstallationOf(Result.Version);
  except
    // Ohne lesbare Installation bleibt die Version; Pfade und Wurzel fehlen.
    on EProjectError do
    begin
      Result.Paths := nil;
    end;
  end;
end;

function TProjectInstallation.ReadProject(const AFile, AConfig, APlatform: string): TProjectInfo;
var
  mOptions: TDprojOptions;
begin
  mOptions := Default(TDprojOptions);
  mOptions.Config := AConfig;
  mOptions.Platform := APlatform;
  mOptions.FileExists := TCoreFileAccess.ExistsFunc();
  if Paths <> nil then
  begin
    mOptions.Variables := Paths.Variables;
  end;
  Result := TDprojReader.Load(AFile, mOptions, Encodings);
end;

function TProjectInstallation.BdsRoot: string;
begin
  Result := '';
  if Paths <> nil then
  begin
    Result := TCompilerCommandLine.BdsRoot(Paths.Variables);
  end;
end;

end.
