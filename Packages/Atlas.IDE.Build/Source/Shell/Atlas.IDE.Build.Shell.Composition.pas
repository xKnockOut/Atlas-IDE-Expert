/// <summary>Modul Build-Werkzeuge: meldet das Modul „atlas.build“ bei der Registry an und stellt über seinen Scope
/// Teile und Beiträge bereit.</summary>
/// <remarks>
/// Kompositionswurzel des Moduls Build-Werkzeuge (#1455). Sie meldet in ihrer Initialisierung das Modul „atlas.build“
/// (Modulschalter buildTools, #1454) bei der Registry von Base an und stellt über dessen Scope bereit:
/// - die Teile der Feature-Tabelle. Selbst erzeugt sie „Beim Öffnen bauen“ (OpenBuild, #764) und den Teilnehmer
///   „Laufendes Programm vor dem Build beenden“ (StopRunningProgram, #551, build.stopRunningProgram). Projektaufgaben
///   (Tasks, #900), Startprofile (StartProfiles, #575), Compiler-Schalter (CompilerSwitches, #558) und
///   Compilermeldungen (Messages, #518) erzeugen ihre Shell-Units, Kompilierreihenfolge und .dcu-Prüfung kommen aus
///   Atlas.IDE.Build.Shell.Commands, die übrigen Teile aus Atlas.IDE.Build.Shell.BuildParts und
///   Atlas.IDE.Build.Shell.ProjectParts,
/// - Befehle (Palette) und Einträge im Atlas-Menü (Untermenü „Build“), gebaut in Atlas.IDE.Build.Shell.Commands,
/// - Hörer für Einstellungen, Thema und gespeicherte Dateien,
/// - für andere Module Startprofile und Projektaufgaben (IAtlasBuildToolsSource,
///   Atlas.IDE.Base.Foundation.BuildTools); das Ende einer Aufgabe geht an jeden IAtlasTaskListener.
/// Die Build-Pipeline selbst (Läufer der Builds auf Auftrag, Prüfung vor dem Kompilieren, Release-Wächter, Bewertung)
/// ist ein eigenes Modul (atlas.buildpipeline); dieses Modul erreicht die Builds auf Auftrag über den Vertrag
/// IAtlasBuildJobs, die Compile-Ereignisse über TAtlasIdeHost. Seine Teilnehmer an den Compile-Ereignissen meldet es
/// beim Stoppen ab. Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die Vertragsversion von Base
/// nicht, meldet sich das Modul nicht an (Regel 7). Die Modulklasse steht in Atlas.IDE.Build.Adapters.Module.
/// </remarks>
unit Atlas.IDE.Build.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.Shell.SettingsParts,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Build.OpenBuild.Contract,
  Atlas.IDE.Build.OpenBuild.Providers.Plan,
  Atlas.IDE.Build.OpenBuild.Hosting.Service,
  Atlas.Vcl.Compile.Progress,
  Atlas.IDE.Build.RunningProgram.Adapters.Participant,
  Atlas.IDE.Build.RunningProgram.Contract,
  Atlas.IDE.Build.RunningProgram.Hosting.Debugger,
  Atlas.IDE.Build.RunningProgram.Hosting.Prompt,
  Atlas.IDE.Build.RunningProgram.Providers.Processes,
  Atlas.IDE.Build.Shell.Commands,
  Atlas.IDE.Build.Shell.CompilerSwitches,
  Atlas.IDE.Build.Shell.BuildParts,
  Atlas.IDE.Build.Shell.ProjectParts,
  Atlas.IDE.Build.Shell.Messages,
  Atlas.IDE.Build.Shell.StartProfiles,
  Atlas.IDE.Build.Shell.Tasks,
  Atlas.IDE.Build.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  GOpenBuild: TAtlasIdeOpenBuild;
  /// <summary>Lief „Beim Öffnen bauen“ in dieser IDE-Sitzung schon einmal?</summary>
  GOpenBuildStarted: Boolean;
  /// <summary>Teilnehmer „Laufendes Programm vor dem Build beenden“ (#551).</summary>
  GRunningParticipant: IAtlasCompileParticipant;

{ Beim Öffnen bauen (#764) }

function OpenBuildHost: TAtlasOpenBuildHost;
begin
  Result := Default(TAtlasOpenBuildHost);
  Result.PressProgressOk :=
    procedure
    begin
      TAtlasIdeCompilerProgress.PressOk;
    end;
  Result.CompilerBusy :=
    function: Boolean
    begin
      Result := TAtlasIdeCompilerProgress.Busy;
    end;
end;

procedure StartOpenBuild;
var
  mCore: IAtlasOpenBuild;
begin
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben würde nie freigegeben.
  mCore := TAtlasOpenBuildService.Create;
  GOpenBuild := TAtlasIdeOpenBuild.Create(mCore, TAtlasIdeHost.CompileEvents,
    procedure(AText: string)
    begin
      TAtlasIdeHost.Report(AText);
    end, OpenBuildHost, not GOpenBuildStarted);
  GOpenBuildStarted := True;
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

procedure StartTasks;
begin
  TAtlasBuildShellTasks.Start;
end;

procedure StopTasks;
begin
  TAtlasBuildShellTasks.Stop;
end;

function TasksStarted: Boolean;
begin
  Result := TAtlasBuildShellTasks.Current <> nil;
end;

/// <summary>Namen der Projektaufgaben für before und after im Dialog „Startprofile bearbeiten“ (#2300); ohne
/// laufenden Teil Tasks keine.</summary>
function ProjectTaskNames(const AProject: string): TArray<string>;
begin
  Result := TAtlasBuildShellTasks.TaskNames(AProject);
end;

{ Laufendes Programm vor dem Build beenden (#551) }

function RunningProgramHost: TAtlasRunningProgramHost;
begin
  Result := Default(TAtlasRunningProgramHost);
  Result.Debugged :=
    function: TArray<Cardinal>
    begin
      Result := TAtlasIdeDebuggedProcesses.Pids;
    end;
  Result.Ask :=
    function(const AProgram, AProcesses: string): TAtlasRunningPromptChoice
    begin
      Result := TAtlasRunningPrompt.Ask(AProgram, AProcesses);
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
end;

procedure StartRunningProgram;
var
  mEvents: TAtlasCompileEvents;
  mProcesses: IAtlasRunningProcesses;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben würde nie freigegeben.
    mProcesses := TAtlasIdeRunningProcesses.Create;
    GRunningParticipant := TAtlasRunningProgramParticipant.Create(mProcesses, RunningProgramHost);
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

procedure StartStartProfiles;
begin
  TAtlasBuildShellStartProfiles.Start;
end;

procedure StopStartProfiles;
begin
  TAtlasBuildShellStartProfiles.Stop;
end;

function StartProfilesStarted: Boolean;
begin
  Result := TAtlasBuildShellStartProfiles.Started;
end;

{ Compilermeldungen (#518) }

procedure StartMessages;
begin
  TAtlasBuildShellMessages.Start(GScope);
end;

procedure StopMessages;
begin
  TAtlasBuildShellMessages.Stop;
end;

/// <summary>Teile auf Abruf ohne Schalter laufen ab der Stufe Safe (nicht minimal).</summary>
function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Beim Öffnen bauen: nur im normalen Start, mit den Compile-Ereignissen und solange BuildOnOpen an ist.
    TAtlasFeaturePart.When('OpenBuild',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasBuildOnOpenSettings.Current.BuildOnOpen and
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
          TAtlasRunningProgramParticipant.Wanted;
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
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and CompilerSwitchesWanted;
      end, TAtlasBuildShellCompilerSwitches.Started, TAtlasBuildShellCompilerSwitches.Start,
      TAtlasBuildShellCompilerSwitches.Stop),
    // Compilermeldungen gruppieren und vergleichen (#518): Befehl auf Abruf; der Teil hält über den Hörer auf bewertete
    // Builds den Verlauf der letzten Builds, solange er läuft.
    TAtlasFeaturePart.When('Messages', NotMinimal, TAtlasBuildShellMessages.Started, StartMessages, StopMessages)];
  Result := Result + TAtlasBuildShellBuildParts.Parts(GScope);
  // Kompilierreihenfolge der Projektgruppe (#557).
  Result := Result + [TAtlasBuildShellCommands.GroupOrderPart(GScope)];
  // Veraltete und fremde .dcu (#552).
  Result := Result + [TAtlasBuildShellCommands.DcuCheckPart(GScope)];
  Result := Result + TAtlasBuildShellProjectParts.Parts(GScope);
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
  mModule := TAtlasBuildModule.Create(TAtlasBuildShellCommands.Hooks(StopStartProfiles));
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
  GScope.Provide(IAtlasFollowsSaves, mRef);
  // Vertrag zwischen Modulen: Startprofile und Projektaufgaben für die Schnellaktionen der Willkommensseite (#764).
  GScope.Provide(IAtlasBuildToolsSource, mRef);
  TAtlasBuildShellStartProfiles.UseTaskNames(ProjectTaskNames);
  GScope.Provide(IAtlasPaletteSourceProvider, mRef);
  ProvideSettings(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasBuildModule.cModuleId, HInstance, nil);
  TAtlasBuildShellStartProfiles.Release;
end;

initialization
  TAtlasModuleHost.Load(TAtlasBuildModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasBuildModule.cModuleId, HInstance, UnregisterModule);

end.
