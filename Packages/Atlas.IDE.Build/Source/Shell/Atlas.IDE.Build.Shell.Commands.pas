/// <summary>Was hinter der Modulklasse der Build-Werkzeuge steht: Befehle, Menüeinträge, Einstellungen, Thema,
/// Startprofile und Projektaufgaben.</summary>
/// <remarks>
/// Was hinter der Modulklasse der Build-Werkzeuge (Atlas.IDE.Build.Adapters.Module) steht: Befehle (Palette),
/// Einträge im Atlas-Menü (Untermenü „Build“ mit „Compiler-Schalter“, einem Eintrag je Aufgabe und „Projektaufgaben
/// einrichten …“), Einstellungen und Thema und für andere Module Startprofile und Projektaufgaben
/// (IAtlasBuildToolsSource). Hooks setzt daraus
/// TAtlasBuildModuleHooks zusammen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Build.Adapters.Module;

type
  TAtlasBuildShellCommands = class
  public
    /// <summary>Was die Modulklasse braucht; AStopStartProfiles hält die Startprofile an (startProfiles.enabled
    /// aus).</summary>
    class function Hooks(const AStopStartProfiles: TProc): TAtlasBuildModuleHooks; static;
    /// <summary>Teil „Kompilierreihenfolge der Projektgruppe“ (#557) für die Feature-Tabelle.</summary>
    class function GroupOrderPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>Teil „Veraltete und fremde .dcu“ (#552) für die Feature-Tabelle.</summary>
    class function DcuCheckPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Service,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Settings,
  Atlas.IDE.Build.Shell.ProjectParts,
  Atlas.IDE.Build.Shell.DeprecatedUsages,
  Atlas.IDE.Build.Shell.Components,
  Atlas.IDE.Build.Shell.VersionInfo,
  Atlas.IDE.Build.Shell.Messages,
  Atlas.IDE.Build.Shell.ErrorInsight,
  Atlas.IDE.Build.Shell.InternalErrors,
  Atlas.IDE.Build.Shell.TabMarkers,
  Atlas.IDE.Build.Shell.RuntimeFiles,
  Atlas.IDE.Build.Shell.ExeSize,
  Atlas.IDE.Build.Shell.GroupOrder,
  Atlas.IDE.Build.Shell.DcuCheck,
  Atlas.IDE.Build.Shell.Parts,
  Atlas.IDE.Build.Tasks.Runner,
  Atlas.IDE.Build.Tasks.Texts,
  Atlas.IDE.Build.Shell.Tasks,
  Atlas.IDE.Build.Shell.TaskSaves,
  Atlas.IDE.Build.Shell.TaskSetup,
  Atlas.IDE.Build.Shell.StartProfiles,
  Atlas.IDE.Build.Shell.Texts;

const
  /// <summary>Kennung der Einträge je Aufgabe im Untermenü „Build“.</summary>
  cTaskEntryPrefix = 'Atlas.Task:';

function CompilerSwitchesVisible: Boolean;
begin
  Result := TAtlasCompilerSwitchesSettings.Current.BuildCompilerSwitches;
end;

function ProjectOptionsVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.OptionsStarted;
end;

function ComponentsVisible: Boolean;
begin
  Result := TAtlasBuildShellComponents.Started;
end;

function ProjectChangesVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.ChangesStarted;
end;

function DeprecatedUsagesVisible: Boolean;
begin
  Result := TAtlasBuildShellDeprecatedUsages.Started;
end;

function VersionInfoVisible: Boolean;
begin
  Result := TAtlasBuildShellVersionInfo.Started;
end;

function MessagesVisible: Boolean;
begin
  Result := TAtlasBuildShellMessages.Started;
end;

function ErrorInsightVisible: Boolean;
begin
  Result := TAtlasBuildShellErrorInsight.Started;
end;

function RuleGapsVisible: Boolean;
begin
  Result := TAtlasBuildShellParts.RuleGapsVisible;
end;

function InternalErrorsVisible: Boolean;
begin
  Result := TAtlasBuildShellInternalErrors.Started and TAtlasBuildShellInternalErrors.HasError;
end;

function ExeSizeVisible: Boolean;
begin
  Result := TAtlasBuildShellExeSize.Started;
end;

function RuntimeFilesVisible: Boolean;
begin
  Result := TAtlasBuildShellRuntimeFiles.Started;
end;

function GroupOrderVisible: Boolean;
begin
  Result := TAtlasBuildShellGroupOrder.Started;
end;

function MatrixVisible: Boolean;
begin
  Result := TAtlasBuildShellParts.MatrixVisible;
end;

function AffectedVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.AffectedStarted;
end;

function SnapshotsVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.SnapshotsStarted;
end;

function ProjectOptionSearchVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.SearchStarted;
end;

function PathEditorVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.PathEditorStarted;
end;

function DcuCheckVisible: Boolean;
begin
  Result := TAtlasBuildShellDcuCheck.Started;
end;

function UnitSourcesVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.UnitSourcesStarted;
end;

function ConditionalSymbolsVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.ConditionalSymbolsStarted;
end;

function ObsoleteBranchesVisible: Boolean;
begin
  Result := TAtlasBuildShellProjectParts.ObsoleteBranchesStarted;
end;

function TwinVisible: Boolean;
begin
  Result := TAtlasBuildShellParts.TwinVisible;
end;

function StartProfilesVisible: Boolean;
begin
  Result := TAtlasCompilerSwitchesSettings.Shared.StartProfiles and TAtlasBuildShellStartProfiles.Started;
end;

function TasksVisible: Boolean;
begin
  Result := TAtlasCompilerSwitchesSettings.Shared.TasksEnabled and (TAtlasBuildShellTasks.Current <> nil);
end;

/// <summary>AProc der Projektaufgaben, abgesichert; ohne Läufer nichts.</summary>
function TasksCommand(const AProc: TProc<TAtlasTaskRunner>): TProc;
begin
  Result :=
    procedure
    var
      mTasks: TAtlasTaskRunner;
    begin
      mTasks := TAtlasBuildShellTasks.Current;
      if mTasks <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tasks,
          procedure
          begin
            AProc(mTasks);
          end);
      end;
    end;
end;

function TaskMenuRun(const AName: string): TProc;
begin
  Result := TasksCommand(
    procedure(ATasks: TAtlasTaskRunner)
    begin
      ATasks.RunFromMenu(AName);
    end);
end;

{ Befehle }

function Command(const AId: string; ACaption: TAtlasBuildTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasBuildTexts.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

procedure ChooseTask(ATasks: TAtlasTaskRunner);
begin
  ATasks.Choose;
end;

procedure RunChecks(ATasks: TAtlasTaskRunner);
begin
  ATasks.RunChecks;
end;

procedure RepeatTask(ATasks: TAtlasTaskRunner);
begin
  ATasks.RepeatLast;
end;

procedure CancelTasks(ATasks: TAtlasTaskRunner);
begin
  // Auch das nach dem Speichern Vorgemerkte (#2299) startet dann nicht.
  TAtlasBuildShellTaskSaves.Discard;
  ATasks.CancelAll;
end;

procedure ToggleTasksOutput(ATasks: TAtlasTaskRunner);
begin
  ATasks.ToggleOutput;
end;

procedure ChooseTaskFindings(ATasks: TAtlasTaskRunner);
begin
  ATasks.ChooseFindings;
end;

/// <summary>Dialog „Projektaufgaben einrichten“ für das aktive Projekt (#2298); ein Grund für „nicht geöffnet“
/// erscheint in der Meldungsansicht.</summary>
procedure SetupTasksOfActiveProject;
var
  mReason: string;
begin
  if not TAtlasBuildShellTaskSetup.Run(TAtlasIdeFiles.ActiveProjectFile, mReason) then
  begin
    TAtlasBuildShellTasks.Announce(mReason, True);
  end;
end;

procedure ShowStartProfilePicker;
begin
  TAtlasBuildShellStartProfiles.Coordinator.ShowPicker;
end;

/// <summary>Befehl „Versionsinfo (Atlas) …“ (#790); sein Text gehört dem Fenster.</summary>
function VersionInfoCommand: TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := 'Atlas.VersionInfo';
  Result.Caption := TAtlasBuildShellVersionInfo.Caption;
  Result.Run := TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellVersionInfo.Show);
  Result.Visible := VersionInfoVisible;
end;

/// <summary>Die Befehle, die mehrere Builds auslösen oder auswerten: betroffene Projekte (#565), Schnappschüsse
/// (#555) und alle Kombinationen (#553).</summary>
function BuildFlowCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Nur betroffene Projekte der Gruppe bauen (#565): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.BuildAffected', TAtlasBuildTextId.GroupAffectedCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.RunAffected), AffectedVisible),
    // Was hat den Build kaputt gemacht? (#555): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.BuildSnapshots', TAtlasBuildTextId.SnapshotsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.RunSnapshots), SnapshotsVisible),
    // Alle Konfigurationen und Plattformen bauen (#553): ein Befehl auf Abruf; während des Laufs bricht er ab.
    Command('Atlas.BuildMatrix', TAtlasBuildTextId.MatrixCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellParts.RunMatrix), MatrixVisible),
    // Alle Kombinationen aller Projekte der Gruppe bauen (#553).
    Command('Atlas.BuildMatrixGroup', TAtlasBuildTextId.MatrixGroupCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellParts.RunMatrixGroup), MatrixVisible),
    // Bau-Zwilling (#2303): ein Befehl auf Abruf; während des Laufs bricht er ab. Der zweite öffnet nur das Fenster.
    Command('Atlas.BuildTwin', TAtlasBuildTextId.TwinCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellParts.RunTwin), TwinVisible),
    Command('Atlas.BuildTwinWindow', TAtlasBuildTextId.TwinWindowCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellParts.ShowTwin), TwinVisible)];
end;

function Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Wirksame Compiler-Schalter (#558); nur sichtbar, solange build.compilerSwitches an ist.
    Command('Atlas.CompilerSwitches', TAtlasBuildTextId.CompilerSwitchesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasIdeCompilerSwitches.ShowWindow), CompilerSwitchesVisible),
    // Projektoptionen nebeneinander (#525): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.ProjectOptions', TAtlasBuildTextId.ProjectOptionsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowOptions), ProjectOptionsVisible),
    // Änderungen der Projektdatei in Klartext (#561): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.ProjectChanges', TAtlasBuildTextId.ProjectChangesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowChanges), ProjectChangesVisible),
    // Fenster „Atlas Components“ (#3618); nur sichtbar, solange build.componentsWindow an ist.
    Command('Atlas.Components', TAtlasBuildTextId.ComponentsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellComponents.Show), ComponentsVisible),
    // Versionsinfo aller Konfigurationen in einer Tabelle (#790): ein Befehl auf Abruf, sichtbar, solange
    // dialogs.versionInfo an ist.
    VersionInfoCommand,
    // Compilermeldungen gruppieren und vergleichen (#518): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    // Veraltete Aufrufe projektweit ersetzen (#568): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.DeprecatedUsages', TAtlasBuildTextId.DeprecatedUsagesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellDeprecatedUsages.Show), DeprecatedUsagesVisible),
    Command('Atlas.CompilerMessages', TAtlasBuildTextId.MessagesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellMessages.Show), MessagesVisible),
    // Error Insight mit dem Compiler vergleichen (#567): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.ErrorInsightCheck', TAtlasBuildTextId.ErrorInsightCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellErrorInsight.Show), ErrorInsightVisible),
    // Compilermeldungen ohne passende Atlas-Regel (#3933): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.RuleGaps', TAtlasBuildTextId.RuleGapsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellParts.ShowRuleGaps), RuleGapsVisible),
    // Hilfe bei internen Compilerfehlern (#566): ein Befehl auf Abruf, sichtbar nach einem internen Fehler dieser
    // Sitzung.
    Command('Atlas.InternalErrorHelp', TAtlasBuildTextId.InternalErrorCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellInternalErrors.Show), InternalErrorsVisible),
    // Laufzeitdateien ermitteln (#573): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.RuntimeFiles', TAtlasBuildTextId.RuntimeFilesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellRuntimeFiles.Show), RuntimeFilesVisible),
    // Größe der exe nach Units (#559): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.ExeSize', TAtlasBuildTextId.ExeSizeCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellExeSize.Show), ExeSizeVisible),
    // Kompilierreihenfolge der Projektgruppe prüfen (#557): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.CheckGroupOrder', TAtlasBuildTextId.GroupOrderCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellGroupOrder.Check), GroupOrderVisible),
    // Suche über alle Projektoptionen (#792): sichtbar, solange dialogs.projectOptionsSearch an ist (Teil läuft).
    Command('Atlas.ProjectOptionSearch', TAtlasBuildTextId.ProjectOptionSearchCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowSearch), ProjectOptionSearchVisible),
    // Pfad-Editor (#781): sichtbar, solange dialogs.pathEditor an ist (Teil läuft).
    Command('Atlas.PathEditorSearch', TAtlasBuildTextId.PathEditorSearchCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowPathSearch), PathEditorVisible),
    Command('Atlas.PathEditorLibrary', TAtlasBuildTextId.PathEditorLibraryCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowPathLibrary), PathEditorVisible),
    // Suchpfad-Doktor (#2624): sichtbar, solange build.searchPathDoctor an ist (Teil läuft).
    Command('Atlas.UnitSources', TAtlasBuildTextId.UnitSourcesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowUnitSources), UnitSourcesVisible),
    // Bedingte Symbole (#572): sichtbar, solange build.conditionalSymbols an ist (Teil läuft).
    Command('Atlas.ConditionalSymbols', TAtlasBuildTextId.ConditionalSymbolsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowConditionalSymbols),
      ConditionalSymbolsVisible),
    // Veraltete Versionszweige (#574): sichtbar, solange build.obsoleteBranches an ist (Teil läuft).
    Command('Atlas.ObsoleteBranches', TAtlasBuildTextId.ObsoleteBranchesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellProjectParts.ShowObsoleteBranches),
      ObsoleteBranchesVisible),
    // Veraltete und fremde .dcu im Suchpfad finden (#552): ein Befehl auf Abruf, sichtbar, solange der Teil läuft.
    Command('Atlas.CheckDcus', TAtlasBuildTextId.DcuCheckCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasBuildShellDcuCheck.Check), DcuCheckVisible),
    // Projektaufgaben (#900): sichtbar, solange tasks.enabled an ist und der Läufer läuft.
    Command('Atlas.RunTask', TAtlasBuildTextId.TasksRunCommand, TasksCommand(ChooseTask), TasksVisible),
    Command('Atlas.RunChecks', TAtlasBuildTextId.TasksRunChecksCommand, TasksCommand(RunChecks), TasksVisible),
    Command('Atlas.RepeatTask', TAtlasBuildTextId.TasksRepeatCommand, TasksCommand(RepeatTask), TasksVisible),
    Command('Atlas.CancelTasks', TAtlasBuildTextId.TasksCancelCommand, TasksCommand(CancelTasks), TasksVisible),
    Command('Atlas.TasksOutput', TAtlasBuildTextId.TasksOutputCommand, TasksCommand(ToggleTasksOutput),
      TasksVisible),
    Command('Atlas.TasksFindings', TAtlasBuildTextId.TasksFindingsCommand, TasksCommand(ChooseTaskFindings),
      TasksVisible),
    Command('Atlas.SetupTasks', TAtlasBuildTextId.TasksSetupCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Tasks, SetupTasksOfActiveProject), TasksVisible),
    // Startprofile (#575): Auswahl für das aktive Projekt; sichtbar, solange StartProfiles an ist.
    Command('Atlas.StartProfile', TAtlasBuildTextId.StartProfilesCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, ShowStartProfilePicker), StartProfilesVisible)];
  Result := Result + BuildFlowCommands;
end;

{ Menü }

/// <summary>Eintrag im Untermenü „Build“ des Atlas-Menüs („-“ = Trennlinie).</summary>
function MenuEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := TAtlasMenuPlace.AtlasMenu;
  Result.Section := TAtlasBuildTexts.Text(TAtlasBuildTextId.MenuGroupBuild);
end;

/// <summary>Fenster unter Ansicht › Atlas.</summary>
function ViewEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := TAtlasMenuPlace.ViewMenu;
end;

/// <summary>Eintrag ohne Befehl für eine Projektaufgabe im Untermenü „Build“; ARun nil = ausgegraut.</summary>
function TaskEntry(const AId, ACaption: string; const ARun: TProc): TAtlasMenuEntry;
begin
  Result := MenuEntry(AId);
  Result.Caption := ACaption;
  Result.Run := ARun;
end;

function MenuEntries: TArray<TAtlasMenuEntry>;
var
  mItem: TAtlasTaskMenuItem;
  mItems: TArray<TAtlasTaskMenuItem>;
  mTasks: TAtlasTaskRunner;
begin
  // Wirksame Compiler-Schalter an der Cursorposition (#558), auch als Fenster unter Ansicht › Atlas.
  Result := [MenuEntry('Atlas.CompilerSwitches'), ViewEntry('Atlas.CompilerSwitches'),
    MenuEntry('Atlas.ProjectOptions'), MenuEntry('Atlas.ProjectChanges'), MenuEntry('Atlas.Components'),
    ViewEntry('Atlas.Components'), MenuEntry('Atlas.CompilerMessages'), MenuEntry('Atlas.VersionInfo'),
    MenuEntry('Atlas.ErrorInsightCheck'), MenuEntry('Atlas.RuleGaps'), MenuEntry('Atlas.InternalErrorHelp'),
    MenuEntry('Atlas.RuntimeFiles'),
    MenuEntry('Atlas.ExeSize'), MenuEntry('Atlas.DeprecatedUsages'), MenuEntry('Atlas.CheckGroupOrder'),
    MenuEntry('Atlas.BuildAffected'), MenuEntry('Atlas.BuildSnapshots'),
    MenuEntry('Atlas.ProjectOptionSearch'),
    MenuEntry('Atlas.PathEditorSearch'), MenuEntry('Atlas.PathEditorLibrary'),
    MenuEntry('Atlas.UnitSources'),
    MenuEntry('Atlas.ConditionalSymbols'),
    MenuEntry('Atlas.CheckDcus'), MenuEntry('Atlas.BuildMatrix'), MenuEntry('Atlas.BuildMatrixGroup'),
    MenuEntry('Atlas.BuildTwin'), MenuEntry('Atlas.BuildTwinWindow'), ViewEntry('Atlas.BuildTwinWindow')];
  // Projektaufgaben (#900) hinter einer Trennlinie: ohne Läufer bzw. mit tasks.enabled aus fehlen sie; Base fragt
  // bei jedem Öffnen.
  if not TasksVisible then
  begin
    Exit;
  end;
  Result := Result + [MenuEntry('-')];
  mItems := nil;
  mTasks := TAtlasBuildShellTasks.Current;
  TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    begin
      mItems := mTasks.MenuItems;
    end);
  for mItem in mItems do
  begin
    Result := Result + [TaskEntry(cTaskEntryPrefix + mItem.Name, mItem.Caption, TaskMenuRun(mItem.Name))];
  end;
  if Length(mItems) = 0 then
  begin
    Result := Result + [TaskEntry(cTaskEntryPrefix, TAtlasBuildTexts.Text(TAtlasBuildTextId.TasksMenuEmpty), nil)];
  end
  else
  begin
    Result := Result + [MenuEntry('-')];
  end;
  // Einrichten (#2298): auch mit Aufgaben, um weitere Skripte und CI-Schritte aufzunehmen.
  Result := Result + [MenuEntry('Atlas.SetupTasks')];
end;

{ Einstellungen }

procedure ApplySettings(const AStopStartProfiles: TProc);
var
  mTasks: TAtlasTaskRunner;
begin
  // tasks.onlyFindings und Tasten der Projektaufgaben (#900).
  mTasks := TAtlasBuildShellTasks.Current;
  if mTasks <> nil then
  begin
    mTasks.ApplySettings;
  end;
  // build.compilerSwitches, build.showSwitchesInStatusBar (#558).
  TAtlasIdeCompilerSwitches.ApplySettings;
  // build.errorInsightCheck (#567).
  TAtlasBuildShellErrorInsight.ApplySettings;
  // build.tabMarkers (#563).
  TAtlasBuildShellTabMarkers.ApplySettings;
  // startProfiles.enabled aus: Zeitgeber und Feld weg (die Feature-Tabelle startet sie wieder);
  // startProfiles.statusField oder .atlas geändert: Feld neu melden (#575).
  if not TAtlasCompilerSwitchesSettings.Shared.StartProfiles then
  begin
    AStopStartProfiles();
  end
  else
  begin
    TAtlasBuildShellStartProfiles.Coordinator.Refresh;
  end;
end;

{ Für andere Module (IAtlasBuildToolsSource) }

function StartProfileNames(const AProject: string; out AActive: string): TArray<string>;
var
  mEntry: TAtlasStartProfileEntry;
begin
  Result := nil;
  for mEntry in TAtlasBuildShellStartProfiles.Coordinator.Profiles(AProject) do
  begin
    Result := Result + [mEntry.Profile.Name];
  end;
  AActive := TAtlasBuildShellStartProfiles.Coordinator.ActiveName(AProject);
end;

function RunStartProfile(const AProject, AProfile: string; out AReason: string): Boolean;
begin
  Result := TAtlasBuildShellStartProfiles.Coordinator.Run(AProject, AProfile, True, AReason);
end;

function TaskNames(AProject: string): TArray<string>;
begin
  Result := nil;
  if TasksVisible then
  begin
    Result := TAtlasBuildShellTasks.Current.TaskNamesOf(AProject);
  end;
end;

function RunTask(const AProject, AName: string; out AReason: string): Boolean;
begin
  AReason := '';
  if not TasksVisible then
  begin
    AReason := TAtlasTasksTexts.Text(TAtlasTasksTextId.WelcomeQuickReasonOff);
    Exit(False);
  end;
  Result := TAtlasBuildShellTasks.RunByHand(AProject, AName, AReason);
end;

function TaskSetupOffered(AProject: string): Boolean;
begin
  Result := TasksVisible and TAtlasBuildShellTaskSetup.Offered(AProject);
end;

function SetupTasks(const AProject: string; out AReason: string): Boolean;
var
  mReason: string;
  mOpened: Boolean;
begin
  mReason := '';
  mOpened := False;
  TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    begin
      mOpened := TAtlasBuildShellTaskSetup.Run(AProject, mReason);
    end);
  AReason := mReason;
  Result := mOpened;
end;

/// <summary>Gespeicherte Datei an die Projektaufgaben (#2299, runOn "save").</summary>
procedure FileSaved(AFileName: string);
begin
  TAtlasBuildShellTaskSaves.FileSaved(AFileName);
  // Kosten einer Änderung im interface (#2636).
  TAtlasBuildShellParts.FileSaved(AFileName);
end;

function Info: TAtlasModuleInfo;
begin
  // Die Compiler-Schalter liefen schon im abgesicherten Start; die übrigen Teile verlangen den normalen Start.
  Result := TAtlasModuleHost.Info(TAtlasBuildModule.cModuleId,
    TAtlasBuildTexts.Text(TAtlasBuildTextId.ModuleName), TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, TAtlasBuildModule.cSwitch);
end;

{ TAtlasBuildShellCommands }

class function TAtlasBuildShellCommands.GroupOrderPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasBuildShellGroupOrder.Part(AScope);
end;

class function TAtlasBuildShellCommands.DcuCheckPart(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasBuildShellDcuCheck.Part(AScope);
end;

class function TAtlasBuildShellCommands.Hooks(const AStopStartProfiles: TProc): TAtlasBuildModuleHooks;
begin
  Result := Default(TAtlasBuildModuleHooks);
  Result.Info := Info;
  Result.Commands := Commands;
  Result.MenuEntries := MenuEntries;
  Result.ApplySettings :=
    procedure
    begin
      ApplySettings(AStopStartProfiles);
    end;
  Result.ThemeChanged :=
    procedure
    begin
      TAtlasIdeCompilerSwitches.ThemeChanged;
      TAtlasBuildShellComponents.ThemeChanged;
      TAtlasBuildShellParts.TwinThemeChanged;
    end;
  Result.StartProfiles := StartProfileNames;
  Result.RunStartProfile := RunStartProfile;
  Result.TaskNames := TaskNames;
  Result.RunTask := RunTask;
  Result.TaskSetupOffered := TaskSetupOffered;
  Result.SetupTasks := SetupTasks;
  Result.FileSaved := FileSaved;
  Result.PaletteSource := TAtlasBuildShellProjectParts.SearchPaletteSource;
end;

end.
