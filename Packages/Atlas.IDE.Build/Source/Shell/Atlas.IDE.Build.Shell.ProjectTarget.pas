/// <summary>Das aktive Projekt mit Konfiguration und Plattform für die Teile, die ein gebautes Programm
/// auswerten.</summary>
/// <remarks>
/// Das aktive Projekt mit Konfiguration und Plattform (#573, #559): Die Teile der Build-Werkzeuge, die ein gebautes
/// Programm auswerten, fragen es hier, statt es jeder für sich aus der Open Tools API zu holen. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Shell.ProjectTarget;

interface

type
  TAtlasBuildShellProjectTarget = class
  public
    /// <summary>Projektdatei des aktiven Projekts ('' ohne) und, wenn die IDE es dafür kennt, Konfiguration und
    /// Plattform.</summary>
    class procedure Active(out AProject, AConfig, APlatform: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Target,
  Atlas.ToolsApi.Build.Target,
  Atlas.ToolsApi.Files.Service;

class procedure TAtlasBuildShellProjectTarget.Active(out AProject, AConfig, APlatform: string);
var
  mTarget: TAtlasBuildTarget;
begin
  AProject := TAtlasIdeFiles.ActiveProjectFile;
  AConfig := '';
  APlatform := '';
  if (AProject <> '') and TAtlasIdeBuildTarget.Read(mTarget) and SameText(mTarget.Project, AProject) then
  begin
    AConfig := mTarget.Config;
    APlatform := mTarget.Platform;
  end;
end;

end.
