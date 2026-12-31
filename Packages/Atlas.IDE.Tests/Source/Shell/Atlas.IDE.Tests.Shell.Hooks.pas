/// <summary>Haken des Testläufers: Build vor den Tests, Problemfenster, Zusammenfassung und Hörer nach dem
/// Lauf.</summary>
/// <remarks>
/// Haken des Testläufers, aus Atlas.IDE.Tests.Shell.Composition gelöst; die
/// Composition setzt sie in StartTests:
/// - OnBuild: vor den Tests bauen über IAtlasBuildJobs der Build-Pipeline
///   (Atlas.IDE.Base.Foundation.BuildPipeline, ohne Modul nicht),
/// - OnProblems: Fehlschläge ins Problemfenster von Base,
/// - OnFinished: Projekt-Zusammenfassung (TAtlasIdeProjectSummaries, #69) und
///   jeder IAtlasTestsListener (Schnellaktionen der Willkommensseite),
/// - Ziel und Pfad des Servers der betroffenen Tests, Probleme leeren, Meldung ohne Läufer,
///   Leckprüfung einrichten, Sichtbarkeit von „Test debuggen“;
/// - OnLastFailed: fehlgeschlagene Tests des letzten Laufs aus den
///   Projektdateien (TAtlasProjectSummaries), auch ohne Willkommensseite.
/// - Mutationslauf (#1460): Schattenprojekt vollständig bauen, mit
///   Konfiguration und Plattform des Testprojekts, Auftraggeber "mutation".</remarks>
unit Atlas.IDE.Tests.Shell.Hooks;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Affected;

/// <summary>Vor den Tests bauen: über die Builds auf Auftrag (#261) der Build-Pipeline, Auftraggeber "tests".
/// </summary>
function BuildForTests(const AProject: string; const ADone: TAtlasTestsBuildDone; out AReason: string): Boolean;
/// <summary>Mutationslauf (#1460): ATarget.Project vollständig bauen (Build, nicht make: Die mutierte Kopie ist
/// keine offene Datei) mit Konfiguration und Plattform aus ATarget; Auftraggeber "mutation".</summary>
function BuildForMutation(const ATarget: TAtlasTestTarget; const ADone: TAtlasTestsBuildDone;
  out AReason: string): Boolean;
/// <summary>Fehlschläge AProblems ins Problemfenster von Base übernehmen, wenn es angelegt ist.</summary>
procedure ShowProblems(const AProblems: TArray<TPair<string, TAtlasProblem>>);
/// <summary>Fehlschläge der Tests aus dem Problemfenster nehmen.</summary>
procedure ClearProblems;
/// <summary>Ziel der betroffenen Tests (#1353): Testprojekt, das ATests für die aktive Unit wählen, an AThen.</summary>
procedure ResolveTestTarget(ATests: TAtlasIdeTests; const AThen: TAtlasAffectedTargetProc);
/// <summary>Meldung „Tests ausführen ist aus“ in der Meldungsansicht.</summary>
procedure WarnTestsOff;
/// <summary>Leckprüfung des aktiven Projekts einrichten (#1880, Testing.Internals.LeakSetupCommand).</summary>
procedure SetUpLeakCheck(const AScope: IAtlasModuleScope);
/// <summary>Pfad des Atlas-Servers (Betroffene Tests, #1353).</summary>
function ServerPath: string;
/// <summary>„Test debuggen“ nach den Einstellungen gewünscht.</summary>
function DebugWanted: Boolean;
/// <summary>Ende eines Laufs in die Projekt-Zusammenfassung und an jeden IAtlasTestsListener.</summary>
procedure AnnounceTests(const AProject: string; const ATests: TAtlasProjectTests);
/// <summary>Namen der im letzten Lauf des Projekts AProject fehlgeschlagenen Tests aus der
/// Projekt-Zusammenfassung.</summary>
function LastFailed(AProject: string): TArray<string>;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.IDE.Tests.Testing.Internals.LeakSetupCommand,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.Plugin.Localization.Strings;

/// <summary>Builds auf Auftrag des Moduls Build-Pipeline (Vertrag); False ohne laufendes Modul.</summary>
function BuildJobs(out AJobs: IAtlasBuildJobs): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, AJobs);
end;

/// <summary>Vor den Tests bauen: über die Builds auf Auftrag (#261) der Build-Pipeline, Auftraggeber "tests".
/// </summary>
function BuildForTests(const AProject: string; const ADone: TAtlasTestsBuildDone; out AReason: string): Boolean;
var
  mJobs: IAtlasBuildJobs;
  mJob: TAtlasBuildJob;
  mDone: TAtlasTestsBuildDone;
begin
  if not BuildJobs(mJobs) then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
    Exit(False);
  end;
  mDone := ADone;
  mJob := Default(TAtlasBuildJob);
  mJob.Project := AProject;
  mJob.Kind := TAtlasBuildJobKind.Make;
  mJob.RequestedBy := TAtlasTestRun.cRequestedBy;
  Result := mJobs.Start(mJob,
    procedure(const AResult: TAtlasBuildJobResult)
    begin
      mDone(AResult.Succeeded, AResult.OutputFile, AResult.Error);
    end, AReason);
end;

function BuildForMutation(const ATarget: TAtlasTestTarget; const ADone: TAtlasTestsBuildDone;
  out AReason: string): Boolean;
const
  cRequestedBy = 'mutation';
var
  mJobs: IAtlasBuildJobs;
  mJob: TAtlasBuildJob;
  mDone: TAtlasTestsBuildDone;
begin
  if not BuildJobs(mJobs) then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
    Exit(False);
  end;
  mDone := ADone;
  mJob := Default(TAtlasBuildJob);
  mJob.Project := ATarget.Project;
  mJob.Kind := TAtlasBuildJobKind.Build;
  mJob.Configuration := ATarget.Configuration;
  mJob.Platform := ATarget.Platform;
  mJob.RequestedBy := cRequestedBy;
  Result := mJobs.Start(mJob,
    procedure(const AResult: TAtlasBuildJobResult)
    begin
      mDone(AResult.Succeeded, AResult.OutputFile, AResult.Error);
    end, AReason);
end;

procedure ShowProblems(const AProblems: TArray<TPair<string, TAtlasProblem>>);
begin
  if TAtlasProblemsController.Current <> nil then
  begin
    TAtlasProblemsController.Current.SetTests(AProblems);
  end;
end;

procedure ClearProblems;
begin
  if TAtlasProblemsController.Current <> nil then
  begin
    TAtlasProblemsController.Current.ClearTests;
  end;
end;

procedure ResolveTestTarget(ATests: TAtlasIdeTests; const AThen: TAtlasAffectedTargetProc);
var
  mThen: TAtlasAffectedTargetProc;
begin
  mThen := AThen;
  ATests.ResolveProject('',
    procedure(const AProject: string)
    begin
      mThen(TAtlasIdeTests.TargetOf(AProject, nil));
    end);
end;

procedure WarnTestsOff;
begin
  TAtlasIdeHost.Warning(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

procedure SetUpLeakCheck(const AScope: IAtlasModuleScope);
begin
  TAtlasIdeLeakSetup.Run(AScope);
end;

function ServerPath: string;
var
  mArguments: string;
begin
  Result := TAtlasCodeInsightPaths.ServerPath(mArguments);
end;

function DebugWanted: Boolean;
begin
  Result := TAtlasTestDebug.DebugWanted(TAtlasSettings.Current);
end;

/// <summary>Ende eines Laufs in die Projekt-Zusammenfassung (#69, Karte Tests) und an jeden IAtlasTestsListener
/// (Schnellaktionen der Willkommensseite).</summary>
procedure AnnounceTests(const AProject: string; const ATests: TAtlasProjectTests);
var
  mItem: IInterface;
  mListener: IAtlasTestsListener;
  mPassed, mFailed: Integer;
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordTests(AProject, ATests);
      end);
  end;
  mPassed := ATests.Passed;
  mFailed := ATests.Failed + ATests.Errors;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestsListener) do
  begin
    if Supports(mItem, IAtlasTestsListener, mListener) then
    begin
      TAtlasGuard.Run(TAtlasFeature.Build,
        procedure
        begin
          mListener.TestsFinished(AProject, mPassed, mFailed);
        end);
    end;
  end;
end;

function LastFailed(AProject: string): TArray<string>;
begin
  Result := TAtlasProjectSummaries.FailedTestsOf(TAtlasProjectSummaries.DefaultFolder, AProject);
end;

end.
