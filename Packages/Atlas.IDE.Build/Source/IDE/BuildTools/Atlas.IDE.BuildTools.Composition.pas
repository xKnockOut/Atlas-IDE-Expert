unit Atlas.IDE.BuildTools.Composition;

// Modul Build-Werkzeuge (#1455): einzige Unit, die „Beim Öffnen
// bauen“ (#764), die Projektaufgaben (#900), die Startprofile (#575) und die
// wirksamen Compiler-Schalter (#558) erzeugt. Sie meldet in ihrer
// Initialisierung das Modul „atlas.build“ (Modulschalter buildTools, #1454)
// bei der Registry von Base an und stellt über dessen Scope bereit:
// - die Teile der Feature-Tabelle (OpenBuild, Tasks, StartProfiles,
//   CompilerSwitches),
// - Befehle (Palette), Einträge im Atlas-Menü (Untermenü „Build“ mit
//   „Compiler-Schalter“ und einem Eintrag je Aufgabe),
// - Hörer für Einstellungen und Thema,
// - für andere Module Startprofile und Projektaufgaben
//   (IAtlasBuildToolsSource, Atlas.IDE.Base.Foundation.BuildTools); das Ende einer Aufgabe
//   geht an jeden IAtlasTaskListener.
// Dazu der Teilnehmer „Laufendes Programm vor dem Build beenden“ (#551,
// build.stopRunningProgram) an den Compile-Ereignissen.
// Die Build-Pipeline selbst (Läufer der Builds auf Auftrag, Prüfung vor dem
// Kompilieren, Release-Wächter, Bewertung) ist ein eigenes Modul
// (atlas.buildpipeline); dieses Modul erreicht die Builds auf Auftrag über
// den Vertrag IAtlasBuildJobs, die Compile-Ereignisse über TAtlasIdeHost. Seine
// Teilnehmer an den Compile-Ereignissen meldet es beim Stoppen ab.
// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
// Modulklasse, Befehle und Menüeinträge stehen in Atlas.IDE.BuildTools.Adapters.Module.

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.UI.Build.SettingsSection,
  System.Types,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Events,
  Atlas.Core.Build.RunningProgram,
  Atlas.Core.Tasks.Providers.Process,
  Atlas.Core.Tasks.Runs,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Build.OpenBuild,
  Atlas.IDE.Build.CompilerSwitches,
  Atlas.IDE.Build.RunningProgram,
  Atlas.IDE.StartProfiles.Service,
  Atlas.IDE.BuildTools.Adapters.TaskLauncher,
  Atlas.IDE.Tasks.Projects,
  Atlas.IDE.Tasks.Runner,
  Atlas.UI.Tasks.Texts,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildTools.Adapters.Module;

const
  cStartProfileExtra = 'startProfile';
  cCompilerSwitchesExtra = 'compilerSwitches';

var
  GScope: IAtlasModuleScope;
  GOpenBuild: TAtlasIdeOpenBuild;
  GTasks: TAtlasIdeTasks;
  /// <summary>Teilnehmer der Projektaufgaben an den Compile-Ereignissen (#900, tasks.beforeBuild).</summary>
  GTasksParticipant: TAtlasCompileParticipant;
  /// <summary>Teilnehmer „Laufendes Programm vor dem Build beenden“ (#551).</summary>
  GRunningParticipant: TAtlasCompileParticipant;

{ Sichtbarkeit }

{ Beim Öffnen bauen (#764) }

procedure StartOpenBuild;
begin
  GOpenBuild := TAtlasIdeOpenBuild.Create(TAtlasIdeHost.CompileEvents,
    procedure(AText: string)
    begin
      TAtlasIdeHost.Report(AText);
    end);
end;

procedure StopOpenBuild;
begin
  FreeAndNil(GOpenBuild);
end;

function OpenBuildStarted: Boolean;
begin
  Result := GOpenBuild <> nil;
end;

{ Projektaufgaben (#900) }

/// <summary>Ende einer Aufgabe an jeden IAtlasTaskListener (etwa die Schnellaktionen der Willkommensseite).</summary>
procedure AnnounceTask(const AProject: string; const ARun: TAtlasTaskRun);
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
  mResult.Summary := TAtlasTaskTexts.LastResult(TAtlasTaskLastRun.From(ARun), True);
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

/// <summary>Builds auf Auftrag des Moduls Build-Pipeline (Vertrag); False ohne laufendes Modul.</summary>
function BuildJobs(out AJobs: IAtlasBuildJobs): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, AJobs);
end;

/// <summary>Neubau nach bestandener Prüfung über die Builds auf Auftrag (#261) der Build-Pipeline.</summary>
function RebuildAfterTasks(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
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
  Result := mJobs.Start(mJob, nil, AReason);
end;

procedure StartTasks;
var
  mEvents: TAtlasCompileEvents;
begin
  GTasks := TAtlasIdeTasks.Create(TAtlasIdeTaskLauncher.Factory(TAtlasTaskProcess.Create));
  GTasks.OnRebuild := RebuildAfterTasks;
  GTasks.OnFinished := AnnounceTask;
  // Projektaufgaben vor dem Build (tasks.beforeBuild); beim Stoppen wieder abgemeldet.
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GTasksParticipant := TAtlasIdeTasks.CreateParticipant(
      function: TAtlasIdeTasks
      begin
        Result := GTasks;
      end);
    mEvents.Add(GTasksParticipant);
  end;
end;

procedure StopTasks;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GTasksParticipant <> nil) then
  begin
    mEvents.Remove(GTasksParticipant);
  end;
  GTasksParticipant := nil;
  // Laufende Aufgaben enden mit dem Läufer; ihre Befunde verschwinden mit ihm. Schutznetz: Die Befunde
  // gehen auch dann weg, wenn der Abbau des Läufers scheitert.
  try
    FreeAndNil(GTasks);
  finally
    TAtlasIdeTaskProjects.ClearFindings;
  end;
end;

function TasksStarted: Boolean;
begin
  Result := GTasks <> nil;
end;

{ Laufendes Programm vor dem Build beenden (#551) }

procedure StartRunningProgram;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GRunningParticipant := TAtlasIdeRunningProgram.CreateParticipant;
    mEvents.Add(GRunningParticipant);
  end;
end;

procedure StopRunningProgram;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GRunningParticipant <> nil) then
  begin
    mEvents.Remove(GRunningParticipant);
  end;
  GRunningParticipant := nil;
end;

function RunningProgramStarted: Boolean;
begin
  Result := GRunningParticipant <> nil;
end;

{ Startprofile (#575) }

/// <summary>Startprofil im Zusatzfeld der Statusleiste; ohne startProfiles.statusField kein Feld.</summary>
procedure ShowStartProfileStatus(const AText, AHint: string);
begin
  if (AText = '') or not TAtlasIdeSettings.Current.StartProfilesStatusField then
  begin
    TAtlasIdeHost.SetStatusExtra(cStartProfileExtra, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStartProfileExtra, AText, AHint,
    procedure(APoint: TPoint)
    begin
      TAtlasIdeStartProfiles.ShowPicker;
    end);
end;

procedure StartStartProfiles;
begin
  TAtlasIdeStartProfiles.SetStatusHandler(ShowStartProfileStatus);
  TAtlasIdeStartProfiles.Start;
end;

procedure StopStartProfiles;
begin
  // Stop meldet noch Text '' und entfernt so das Feld; danach kein Empfänger mehr.
  TAtlasIdeStartProfiles.Stop;
  TAtlasIdeStartProfiles.SetStatusHandler(nil);
  TAtlasIdeHost.SetStatusExtra(cStartProfileExtra, '');
end;

function StartProfilesStarted: Boolean;
begin
  Result := TAtlasIdeStartProfiles.Started;
end;

{ Compiler-Schalter (#558) }

procedure ShowSwitchesStatus(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cCompilerSwitchesExtra, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cCompilerSwitchesExtra, AText, AHint,
    procedure(APoint: TPoint)
    begin
      TAtlasIdeCompilerSwitches.ShowWindow;
    end);
end;

procedure StartCompilerSwitches;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  TAtlasIdeCompilerSwitches.Start(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, ShowSwitchesStatus);
end;

procedure StopCompilerSwitches;
begin
  TAtlasIdeCompilerSwitches.Release;
  TAtlasIdeHost.SetStatusExtra(cCompilerSwitchesExtra, '');
end;

function CompilerSwitchesStarted: Boolean;
begin
  Result := TAtlasIdeCompilerSwitches.Started;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Beim Öffnen bauen: nur im normalen Start, mit den Compile-Ereignissen und solange BuildOnOpen an ist.
    TAtlasFeaturePart.When('OpenBuild',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasIdeSettings.Current.BuildOnOpen and
          (TAtlasIdeHost.CompileEvents <> nil);
      end, OpenBuildStarted, StartOpenBuild, StopOpenBuild),
    // Projektaufgaben (#900): nur im normalen Start und solange tasks.enabled an ist.
    TAtlasFeaturePart.When('Tasks',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasIdeSettings.Current.TasksEnabled;
      end, TasksStarted, StartTasks, StopTasks),
    // Laufendes Programm vor dem Build beenden (#551): nur im normalen Start, mit den Compile-Ereignissen und solange
    // build.stopRunningProgram nicht never ist (Modul aus: wirksam never).
    TAtlasFeaturePart.When('StopRunningProgram',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and (TAtlasIdeHost.CompileEvents <> nil) and
          (TAtlasRunningProgram.ModeOf(TAtlasIdeSettings.Current.BuildStopRunningProgram) <>
          TAtlasStopRunningMode.Never);
      end, RunningProgramStarted, StartRunningProgram, StopRunningProgram),
    // Startprofile (#575): nur im normalen Start und solange StartProfiles an ist; liest .atlas über TeamFile.
    TAtlasFeaturePart.When('StartProfiles',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasIdeSettings.Current.StartProfiles;
      end, StartProfilesStarted, StartStartProfiles, StopStartProfiles),
    // Wirksame Compiler-Schalter an der Cursorposition (#558): Fenster, Befehl und Statusfeld; aus = kein Zeitgeber.
    TAtlasFeaturePart.When('CompilerSwitches',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasIdeSettings.Current.BuildCompilerSwitches;
      end, CompilerSwitchesStarted, StartCompilerSwitches, StopCompilerSwitches)];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasBuildSettingsSection.ProvideIn(GScope);
end;

function CurrentTasks: TAtlasIdeTasks;
begin
  Result := GTasks;
end;

/// <summary>Was die Modulklasse von der Composition braucht.</summary>
function ModuleHooks: TAtlasBuildModuleHooks;
begin
  Result := Default(TAtlasBuildModuleHooks);
  Result.Tasks := CurrentTasks;
  Result.StopStartProfiles := StopStartProfiles;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasBuildModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasBuildModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasBuildModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  // Vertrag zwischen Modulen: Startprofile und Projektaufgaben für die Schnellaktionen der Willkommensseite (#764).
  GScope.Provide(IAtlasBuildToolsSource, mRef);
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasBuildModule.cModuleId, HInstance, nil);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
