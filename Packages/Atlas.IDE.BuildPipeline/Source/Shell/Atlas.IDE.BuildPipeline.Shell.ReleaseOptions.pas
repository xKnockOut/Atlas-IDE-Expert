/// <summary>Optionen des Release-Wächters um das ergänzen, was nicht in der IDE steht.</summary>
/// <remarks>
/// Zu den Projektoptionen der IDE kommen für den Release-Wächter (#533) die Version laut build.releaseVersionSource
/// (#2642, Atlas.IDE.BuildPipeline.Shell.ReleaseVersion), der Stand der Stückliste (#3617, ….Shell.Sbom) und die
/// Optionen der Prüfregel release-build-events aus der atlas.json des Projekts (#4320, beim laufenden Server erfragt).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.ReleaseOptions;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Ergänzt die Optionen, die der Release-Wächter prüft.</summary>
  TAtlasPipelineReleaseOptions = class
  public
    /// <summary>Trägt Version, Stückliste und Regeloptionen in AOptions ein; AProjectFile ist die .dproj des Projekts.
    /// </summary>
    class procedure Complete(const AProjectFile: string; var AOptions: TAtlasReleaseOptions); static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules,
  Atlas.IDE.BuildPipeline.Shell.ReleaseVersion,
  Atlas.IDE.BuildPipeline.Shell.Sbom,
  Atlas.IDE.BuildPipeline.Shell.Settings;

/// <summary>Trägt die Optionen der Prüfregel release-build-events ein (#4320), wenn die Prüfung buildEvents an ist.
/// </summary>
procedure ApplyBuildEventRule(var AOptions: TAtlasReleaseOptions);
var
  mRules: IAtlasBuildEventRules;
begin
  if TAtlasReleaseChecks.Parse(TAtlasPipelineShellSettings.Current.ReleaseChecks)
    .Items[TAtlasReleaseCheck.BuildEvents].Enabled then
  begin
    mRules := TAtlasBuildEventRules.Create(TAtlasIdeHost.RunningSession);
    AOptions.BuildEventRule := mRules.RuleOf(AOptions.Project, AOptions.BuildEvents);
  end;
end;

{ TAtlasPipelineReleaseOptions }

class procedure TAtlasPipelineReleaseOptions.Complete(const AProjectFile: string; var AOptions: TAtlasReleaseOptions);
begin
  TAtlasPipelineReleaseVersion.Apply(AProjectFile, AOptions);
  TAtlasPipelineSbom.Apply(AOptions);
  ApplyBuildEventRule(AOptions);
end;

end.
