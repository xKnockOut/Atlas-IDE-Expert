unit Atlas.IDE.Build.Shell.Composition;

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
// Die Modulklasse steht in Atlas.IDE.Build.Adapters.Module, Befehle und Menüeinträge in
// Atlas.IDE.Build.Shell.Commands, die IDE-Seite der Projektaufgaben in Atlas.IDE.Build.Shell.Tasks und der
// Startprofile in Atlas.IDE.Build.Shell.StartProfiles.

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Build.Shell.SettingsSection,
  System.Types,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.RunningProgram.Plan,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Build.OpenBuild.Contract,
  Atlas.IDE.Build.OpenBuild.Plan,
  Atlas.IDE.Build.OpenBuild.Hosting.Service,
  Atlas.IDE.Base.Platform.Compile.Progress,
  Atlas.IDE.Build.CompilerSwitches.View,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Service,
  Atlas.IDE.Build.RunningProgram.Composition,
  Atlas.IDE.Build.Shell.Commands,
  Atlas.IDE.Build.Shell.ProjectOptions,
  Atlas.IDE.Build.Shell.ProjectChanges,
  Atlas.IDE.Build.Shell.Messages,
  Atlas.IDE.Build.Shell.ErrorInsight,
  Atlas.IDE.Build.Shell.InternalErrors,
  Atlas.IDE.Build.Shell.TabMarkers,
  Atlas.IDE.Build.Shell.ChangeCost,
  Atlas.IDE.Build.Shell.StartProfiles,
  Atlas.IDE.Build.Shell.Tasks,
  Atlas.IDE.Build.Adapters.Module;

const
  cCompilerSwitchesExtra = 'compilerSwitches';

var
  GScope: IAtlasModuleScope;
  GOpenBuild: TAtlasIdeOpenBuild;
  /// <summary>Teilnehmer „Laufendes Programm vor dem Build beenden“ (#551).</summary>
  GRunningParticipant: TAtlasCompileParticipant;

{ Sichtbarkeit }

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
    end, OpenBuildHost);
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

{ Laufendes Programm vor dem Build beenden (#551) }

function HostMessage: TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
end;

procedure StartRunningProgram;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GRunningParticipant := TAtlasIdeRunningProgram.CreateParticipant(HostMessage());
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
  TAtlasIdeCompilerSwitches.Start(TAtlasCompilerSwitchReader.Logic,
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

{ Projektoptionen (#525) }

procedure StartProjectOptions;
begin
  TAtlasBuildShellProjectOptions.Start(GScope);
end;

procedure StopProjectOptions;
begin
  TAtlasBuildShellProjectOptions.Stop;
end;

{ Projektänderungen (#561) }

procedure StartProjectChanges;
begin
  TAtlasBuildShellProjectChanges.Start(GScope);
end;

procedure StopProjectChanges;
begin
  TAtlasBuildShellProjectChanges.Stop;
end;

{ Error Insight vergleichen (#567) }

procedure StartErrorInsight;
begin
  TAtlasBuildShellErrorInsight.Start(GScope);
end;

procedure StopErrorInsight;
begin
  TAtlasBuildShellErrorInsight.Stop;
end;

{ Hilfe bei internen Compilerfehlern (#566) }

procedure StartInternalErrors;
begin
  TAtlasBuildShellInternalErrors.Start(GScope);
end;

procedure StopInternalErrors;
begin
  TAtlasBuildShellInternalErrors.Stop;
end;

{ Marken an den Editor-Reitern (#563) }

procedure StartTabMarkers;
begin
  TAtlasBuildShellTabMarkers.Start;
end;

procedure StopTabMarkers;
begin
  TAtlasBuildShellTabMarkers.Stop;
end;

{ Kosten einer Änderung im interface (#2636) }

procedure StartChangeCost;
begin
  TAtlasBuildShellChangeCost.Start(GScope);
end;

procedure StopChangeCost;
begin
  TAtlasBuildShellChangeCost.Stop;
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
      end, CompilerSwitchesStarted, StartCompilerSwitches, StopCompilerSwitches),
    // Projektoptionen vergleichen (#525): Befehl auf Abruf, nur die Dienste; kein Zeitgeber, kein Schalter nötig.
    TAtlasFeaturePart.When('ProjectOptions', NotMinimal, TAtlasBuildShellProjectOptions.Started, StartProjectOptions,
      StopProjectOptions),
    // Projektänderungen (#561): Befehl auf Abruf; der Teil hält nur beim Öffnen den Stand der Projekte fest.
    TAtlasFeaturePart.When('ProjectChanges', NotMinimal, TAtlasBuildShellProjectChanges.Started, StartProjectChanges,
      StopProjectChanges),
    // Compilermeldungen gruppieren und vergleichen (#518): Befehl auf Abruf; der Teil hält über den Hörer auf bewertete
    // Builds den Verlauf der letzten Builds, solange er läuft.
    TAtlasFeaturePart.When('Messages', NotMinimal, TAtlasBuildShellMessages.Started, StartMessages, StopMessages),
    // Error Insight mit dem Compiler vergleichen (#567): Befehl auf Abruf und Statusfeld; der Teil hört auf beendete
    // Compilerläufe, solange er läuft.
    TAtlasFeaturePart.When('ErrorInsight',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasIdeSettings.Current.BuildErrorInsightCheck;
      end, TAtlasBuildShellErrorInsight.Started, StartErrorInsight, StopErrorInsight),
    // Hilfe bei internen Compilerfehlern (#566): ein Hörer auf beendete Compilerläufe und der Befehl auf Abruf, solange
    // build.internalErrorHelp an ist.
    TAtlasFeaturePart.When('InternalErrors',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasIdeSettings.Current.BuildInternalErrorHelp;
      end, TAtlasBuildShellInternalErrors.Started, StartInternalErrors, StopInternalErrors),
    // Kosten einer Änderung im interface (#2636): ein Hörer auf beendete Compilerläufe und das Statusfeld, solange
    // build.interfaceChangeCost an ist; gefragt wird der Server nur beim Speichern einer Quelldatei.
    TAtlasFeaturePart.When('ChangeCost',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasIdeSettings.Current.BuildInterfaceChangeCost;
      end, TAtlasBuildShellChangeCost.Started, StartChangeCost, StopChangeCost),
    // Marken an den Reitern des Editors (#563): ein Zeitgeber und je Editorfenster ein Haken; ausgeschaltet
    // (build.tabMarkers = off, „Keine“) läuft nichts und die IDE zeichnet ihre Reiter wie vorher.
    TAtlasFeaturePart.When('TabMarkers',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasBuildShellTabMarkers.Wanted;
      end, TAtlasBuildShellTabMarkers.Started, StartTabMarkers, StopTabMarkers)];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasBuildSettingsSection.ProvideIn(GScope);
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
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasBuildModule.cModuleId, HInstance, nil);
  TAtlasBuildShellStartProfiles.Release;
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
