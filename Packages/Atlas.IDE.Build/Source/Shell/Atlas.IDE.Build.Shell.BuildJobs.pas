/// <summary>Neubau eines Projekts über die Builds auf Auftrag der Build-Pipeline.</summary>
/// <remarks>
/// Dienst für alle Features, die ein Projekt neu bauen lassen (interne Compilerfehler #566, veraltete .dcu-Dateien
/// #552, sauberer Neubau #569): Der Auftrag geht an die Build-Pipeline (Vertrag in Base), bei „sauber“ räumt vorher
/// der Projektbauer der IDE auf. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.BuildJobs;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  TAtlasBuildShellJobs = class
  public
    /// <summary>Startet den Neubau von AProject über die Builds auf Auftrag, mit AClean vorher bereinigt; False mit
    /// AReason, wenn das nicht geht. ARequestedBy steht als Auftraggeber in den Compile-Ereignissen.</summary>
    class function Rebuild(const AProject: TAtlasCompileProject; AClean: Boolean; const ARequestedBy: string;
      out AReason: string): Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

{ TAtlasBuildShellJobs }

class function TAtlasBuildShellJobs.Rebuild(const AProject: TAtlasCompileProject; AClean: Boolean;
  const ARequestedBy: string; out AReason: string): Boolean;
var
  mJobs: IAtlasBuildJobs;
  mJob: TAtlasBuildJob;
  mProject: IOTAProject;
begin
  AReason := '';
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, mJobs) then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
    Result := False;
    Exit;
  end;
  if mJobs.Busy then
  begin
    AReason := TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgBuildBusy);
    Result := False;
    Exit;
  end;
  if AClean then
  begin
    mProject := TAtlasIdeFiles.GroupProject(AProject.FileName);
    if (mProject <> nil) and (mProject.ProjectBuilder <> nil) then
    begin
      mProject.ProjectBuilder.BuildProject(cmOTAClean, True, False);
    end;
  end;
  mJob := Default(TAtlasBuildJob);
  mJob.Project := AProject.FileName;
  mJob.Configuration := AProject.Configuration;
  mJob.Platform := AProject.Platform;
  mJob.Kind := TAtlasBuildJobKind.Make;
  if AClean then
  begin
    mJob.Kind := TAtlasBuildJobKind.Build;
  end;
  mJob.RequestedBy := ARequestedBy;
  Result := mJobs.Start(mJob, nil, AReason);
end;

end.
