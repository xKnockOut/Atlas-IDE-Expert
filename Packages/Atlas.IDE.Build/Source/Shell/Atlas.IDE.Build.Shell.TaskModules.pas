/// <summary>Projektaufgaben und andere Module: Ende einer Aufgabe melden, Neubau über die Build-Pipeline.</summary>
/// <remarks>
/// Beides läuft über die Verträge von Base (IAtlasTaskListener, IAtlasBuildJobs); ohne das andere Modul geschieht
/// nichts bzw. nennt der Neubau den Grund. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskModules;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Texts;

type
  TAtlasBuildShellTaskModules = class
  public
    /// <summary>Ende einer Aufgabe an jeden IAtlasTaskListener (etwa die Schnellaktionen der Willkommensseite).
    /// </summary>
    class procedure Announce(const AProject: string; const ARun: TAtlasTaskRun;
      const ATexts: IAtlasTaskTexts); static;
    /// <summary>Neubau nach bestandener Prüfung über die Builds auf Auftrag (#261) der Build-Pipeline.</summary>
    class function Rebuild(const AProject: TAtlasCompileProject; const ADone: TProc;
      out AReason: string): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry;

/// <summary>Builds auf Auftrag des Moduls Build-Pipeline (Vertrag); False ohne laufendes Modul.</summary>
function BuildJobs(out AJobs: IAtlasBuildJobs): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, AJobs);
end;

/// <summary>ADone ohne das Ergebnis des Auftrags; nil ohne ADone.</summary>
function JobDone(const ADone: TProc): TAtlasBuildJobDone;
begin
  Result := nil;
  if Assigned(ADone) then
  begin
    Result :=
      procedure(const AResult: TAtlasBuildJobResult)
      begin
        ADone();
      end;
  end;
end;

{ TAtlasBuildShellTaskModules }

class procedure TAtlasBuildShellTaskModules.Announce(const AProject: string; const ARun: TAtlasTaskRun;
  const ATexts: IAtlasTaskTexts);
var
  mResult: TAtlasTaskResult;
  mItem: IInterface;
  mListener: IAtlasTaskListener;
begin
  if AProject = '' then
  begin
    Exit;
  end;
  mResult := Default(TAtlasTaskResult);
  mResult.Name := ARun.Name;
  mResult.Passed := ARun.Passed;
  mResult.Summary := ATexts.LastResult(ARun);
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTaskListener) do
  begin
    if Supports(mItem, IAtlasTaskListener, mListener) then
    begin
      TAtlasGuard.Run(TAtlasFeature.Tasks,
        procedure
        begin
          mListener.TaskFinished(AProject, mResult);
        end);
    end;
  end;
end;

class function TAtlasBuildShellTaskModules.Rebuild(const AProject: TAtlasCompileProject; const ADone: TProc;
  out AReason: string): Boolean;
var
  mJobs: IAtlasBuildJobs;
  mJob: TAtlasBuildJob;
begin
  if not BuildJobs(mJobs) then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
    Exit(False);
  end;
  mJob := Default(TAtlasBuildJob);
  mJob.Project := AProject.FileName;
  // Dieselbe Art wie der angehaltene Compile; Make für alles außer Build und Check.
  mJob.Kind := TAtlasBuildJobKind.Make;
  if AProject.Kind = TAtlasCompileKind.Build then
  begin
    mJob.Kind := TAtlasBuildJobKind.Build;
  end
  else if AProject.Kind = TAtlasCompileKind.Check then
  begin
    mJob.Kind := TAtlasBuildJobKind.Check;
  end;
  // Auftraggeber '' wie ein Build des Benutzers: Tests nach dem Build und die übrigen Teilnehmer laufen mit.
  Result := mJobs.Start(mJob, JobDone(ADone), AReason);
end;

end.
