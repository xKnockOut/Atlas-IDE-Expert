unit Atlas.IDE.Build.Shell.Tasks;

// Projektaufgaben (#900) in der IDE: setzt den Läufer (Atlas.IDE.Build.Tasks.Runner) mit allem zusammen, was nur
// die IDE kann: Register „Atlas-Aufgaben“ (Atlas.IDE.Build.Tasks.Hosting.Output), Starter mit Prozess
// (Atlas.IDE.Build.Tasks.Launcher, Atlas.IDE.Build.Tasks.Providers.Process), Projektdateien, Suchpfad und
// Variablen aus der Open Tools API, Meldungen (Gruppe Atlas), Speichern geänderter Dateien, Tasten
// (TAtlasIdeKeyBinding), Palettenfenster, Problemspeicher und den Takt. Dazu der Teilnehmer an den
// Compile-Ereignissen (tasks.beforeBuild), der Neubau nach bestandener Prüfung über die Builds auf Auftrag der
// Build-Pipeline (IAtlasBuildJobs) und das Ende einer Aufgabe an jeden IAtlasTaskListener. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Runner;

type
  TAtlasBuildShellTasks = class
  public
    /// <summary>Läufer, Takt und Teilnehmer an den Compile-Ereignissen anlegen.</summary>
    class procedure Start; static;
    /// <summary>Teilnehmer, Takt und Läufer abbauen; die Befunde der Aufgaben verschwinden mit ihm.</summary>
    class procedure Stop; static;
    /// <summary>Läufer; nil, solange der Teil Tasks nicht läuft.</summary>
    class function Current: TAtlasTaskRunner; static;
    /// <summary>Namen der Projektaufgaben von AProject; ohne laufenden Teil Tasks keine.</summary>
    class function TaskNames(const AProject: string): TArray<string>; static;
    /// <summary>Meldung in der Meldungsansicht (Gruppe Atlas); AShow bringt die Ansicht nach vorn (#2298).</summary>
    class procedure Announce(const AText: string; AShow: Boolean); static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Build.Tasks.Runs,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Texts,
  Atlas.IDE.Build.Tasks.Projects,
  Atlas.IDE.Build.Tasks.Launcher,
  Atlas.IDE.Build.Tasks.Providers.Process,
  Atlas.IDE.Build.Tasks.Hosting.Output,
  Atlas.IDE.Build.Tasks.Hosting.Pickers,
  Atlas.IDE.Build.Tasks.Hosting.Ticker,
  Atlas.IDE.Build.Tasks.Hosting.TrustDialog,
  Atlas.IDE.Build.Tasks.Trust,
  Atlas.IDE.Build.Shell.TaskFollowers,
  Atlas.IDE.Base.Platform.Diagnostics.Edition,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Platform.StartOptions,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Projects.Context,
  Atlas.ToolsApi.Files.Service;

const
  cMessageGroup = 'Atlas';

var
  GRunner: TAtlasTaskRunner;
  GTicker: TAtlasIdeTaskTicker;
  /// <summary>Teilnehmer der Projektaufgaben an den Compile-Ereignissen (#900, tasks.beforeBuild).</summary>
  GParticipant: TAtlasCompileParticipant;

{ IDE-Seite des Starters }

function ProjectFilesOf(const AProject: string; out ASearchPath: TArray<string>): TArray<string>;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  ASearchPath := nil;
  mProject := TAtlasIdeStartOptions.FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    if mProject.GetModule(mIndex).FileName <> '' then
    begin
      Result := Result + [mProject.GetModule(mIndex).FileName];
    end;
  end;
  ASearchPath := TAtlasTaskProjects.SearchPathOf(TAtlasIdeProjectContext.Read(mProject).SearchPaths,
    ExtractFileDir(AProject));
end;

function VariablesOf(const AProject: string): TAtlasTaskVariables;
var
  mServices: IOTAModuleServices;
  mEditors: IOTAEditorServices;
  mProject: IOTAProject;
begin
  Result := Default(TAtlasTaskVariables);
  Result.ProjectDir := ExtractFileDir(AProject);
  Result.GroupDir := Result.ProjectDir;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) and (mServices.MainProjectGroup <> nil) and
    (mServices.MainProjectGroup.FileName <> '') then
  begin
    Result.GroupDir := ExtractFileDir(mServices.MainProjectGroup.FileName);
  end;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) and (mEditors.TopBuffer <> nil) then
  begin
    Result.FileName := mEditors.TopBuffer.FileName;
  end;
  mProject := TAtlasIdeStartOptions.FindProject(AProject);
  if mProject <> nil then
  begin
    Result.Config := mProject.CurrentConfiguration;
    Result.Platform := mProject.CurrentPlatform;
  end;
  Result.Bds := GetEnvironmentVariable('BDS');
end;

function LauncherHost: TAtlasTaskLauncherHost;
begin
  Result := Default(TAtlasTaskLauncherHost);
  Result.VariablesOf :=
    function(AProject: string): TAtlasTaskVariables
    begin
      Result := VariablesOf(AProject);
    end;
  Result.ProjectFilesOf := ProjectFilesOf;
  Result.CommandLineMissing :=
    function: Boolean
    begin
      Result := TAtlasIdeEdition.CommandLineMissing;
    end;
end;

{ IDE-Seite des Läufers }

/// <summary>Modul mit einem geänderten Editor speichern.</summary>
procedure SaveIfModified(const AModule: IOTAModule);
var
  mEditor: Integer;
begin
  for mEditor := 0 to AModule.ModuleFileCount - 1 do
  begin
    if (AModule.ModuleFileEditors[mEditor] <> nil) and AModule.ModuleFileEditors[mEditor].Modified then
    begin
      AModule.Save(False, True);
      Exit;
    end;
  end;
end;

procedure SaveModified;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mIndex: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    // Projekte und Gruppen nicht: Ihr Speichern fragt nach Namen bzw. ändert die .dproj.
    if (mModule <> nil) and not Supports(mModule, IOTAProject) and not Supports(mModule, IOTAProjectGroup) then
    begin
      SaveIfModified(mModule);
    end;
  end;
end;

procedure Say(const AText: string; AShow: Boolean);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mGroup := mMessages.GetGroup(cMessageGroup);
  if mGroup = nil then
  begin
    mGroup := mMessages.AddMessageGroup(cMessageGroup);
  end;
  mMessages.AddTitleMessage(AText, mGroup);
  if AShow then
  begin
    mMessages.ShowMessageView(mGroup);
  end;
end;

function BindKey(const AId, AWhat: string; AKey: Word; const AAction: TProc): TObject;
var
  mBinding: TAtlasIdeKeyBinding;
begin
  mBinding := TAtlasIdeKeyBinding.Create(AId, AWhat, TAtlasFeature.Tasks, AAction);
  try
    mBinding.Rebind(AKey, False, AWhat);
  except
    mBinding.Free;
    raise;
  end;
  Result := mBinding;
end;

function OutputTexts: TAtlasTaskOutputTexts;
begin
  Result := Default(TAtlasTaskOutputTexts);
  Result.Group :=
    function: string
    begin
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.Group);
    end;
  Result.Running :=
    function(AName, ACommandLine: string): string
    begin
      Result := TAtlasTaskTexts.Running(AName, ACommandLine);
    end;
  Result.Header :=
    function(ARun: TAtlasTaskRun; ATimeoutSec: Integer): string
    begin
      Result := TAtlasTaskTexts.Header(ARun, ATimeoutSec);
    end;
  Result.MoreLines :=
    function(ACount: Integer): string
    begin
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.MoreLines, [ACount]);
    end;
end;

/// <summary>Auslöser einer selbst startenden Aufgabe in der Frage (F-13).</summary>
function TrustKindText(AKind: TAtlasTaskTrustKind): string;
begin
  case AKind of
    TAtlasTaskTrustKind.BeforeBuild:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindBeforeBuild);
    TAtlasTaskTrustKind.StartProfile:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindStartProfile);
  else
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindSave);
  end;
end;

/// <summary>Frage nach der Zustimmung für ATask (F-13) mit Name, Auslöser, Befehl, Argumenten und Arbeitsordner.
/// </summary>
function AskTrust: TAtlasTaskTrustAsk;
begin
  Result :=
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    var
      mCaptions: TAtlasTaskTrustCaptions;
    begin
      mCaptions[TAtlasTaskTrustAnswer.Allow] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustAllow);
      mCaptions[TAtlasTaskTrustAnswer.NotNow] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustNotNow);
      mCaptions[TAtlasTaskTrustAnswer.Never] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustNever);
      Result := TAtlasIdeTaskTrustDialog.Ask(TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustTitle),
        TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustQuestion, [ATask.Name, TrustKindText(AKind), ATask.Command,
        string.Join(' ', ATask.Args), ATask.Cwd]), mCaptions);
    end;
end;

function RunnerHost: TAtlasTaskRunnerHost;
var
  mProcess: IAtlasTaskProcess;
begin
  Result := Default(TAtlasTaskRunnerHost);
  Result.Output := TAtlasIdeTaskOutput.Create(OutputTexts);
  mProcess := TAtlasTaskProcess.Create;
  Result.NewLauncher := TAtlasTaskThreadLauncher.Factory(mProcess, LauncherHost);
  Result.BindKey := BindKey;
  Result.ShowPalette :=
    procedure(const ACommands: TArray<TAtlasCommand>; const APrompt: string; const APick: TProc<string>)
    begin
      TAtlasIdeTaskPickers.ShowPalette(ACommands, APrompt, APick, TAtlasIdeHost.PopupArea);
    end;
  Result.Say := Say;
  Result.SaveModified := SaveModified;
  Result.ProblemStore :=
    function: TAtlasProblemStore
    begin
      Result := TAtlasProblemsController.Current;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  Result.GroupFileOf :=
    function(const AProject: string): string
    begin
      Result := TAtlasIdeFiles.GroupOfProject(AProject);
    end;
  Result.ReadLines :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Result := TAtlasIdeFiles.ReadLines(AFileName, ALines);
    end;
  // F-13: Zustimmung für selbst startende Aufgaben je Benutzer, nie im Projektordner.
  Result.TrustStore := TAtlasTaskTrustFileStore.Create(TAtlasTaskTrust.StoreFile);
  Result.TrustAsk := AskTrust();
end;

{ Andere Module }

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

/// <summary>Ende eines Laufs: an die Folgen (Start nach dem before, after, #2300) und an die Listener der Module.
/// </summary>
procedure TaskEnded(const AProject: string; const ARun: TAtlasTaskRun);
begin
  TAtlasBuildShellTaskFollowers.TaskFinished(ARun);
  AnnounceTask(AProject, ARun);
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

{ TAtlasBuildShellTasks }

class procedure TAtlasBuildShellTasks.Start;
var
  mEvents: TAtlasCompileEvents;
begin
  GRunner := TAtlasTaskRunner.Create(RunnerHost);
  GRunner.OnRebuild := RebuildAfterTasks;
  GRunner.OnFinished := TaskEnded;
  TAtlasBuildShellTaskFollowers.Start(
    function: TAtlasTaskRunner
    begin
      Result := GRunner;
    end,
    procedure(AText: string)
    begin
      Say(AText, False);
    end);
  GTicker := TAtlasIdeTaskTicker.Create(
    procedure
    begin
      if GRunner <> nil then
      begin
        GRunner.Tick;
      end;
    end,
    procedure
    begin
      TAtlasBuildShellTaskFollowers.Poll;
    end);
  // Projektaufgaben vor dem Build (tasks.beforeBuild); beim Stoppen wieder abgemeldet.
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasTaskRunner.CreateParticipant(
      function: TAtlasTaskRunner
      begin
        Result := GRunner;
      end);
    mEvents.Add(GParticipant);
  end;
end;

class procedure TAtlasBuildShellTasks.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  FreeAndNil(GTicker);
  TAtlasBuildShellTaskFollowers.Stop;
  // Laufende Aufgaben enden mit dem Läufer; ihre Befunde verschwinden mit ihm. Schutznetz: Die Befunde
  // gehen auch dann weg, wenn der Abbau des Läufers scheitert.
  try
    FreeAndNil(GRunner);
  finally
    if TAtlasProblemsController.Current <> nil then
    begin
      TAtlasProblemsController.Current.ClearTasks;
    end;
  end;
end;

class function TAtlasBuildShellTasks.Current: TAtlasTaskRunner;
begin
  Result := GRunner;
end;

class function TAtlasBuildShellTasks.TaskNames(const AProject: string): TArray<string>;
begin
  Result := nil;
  if GRunner <> nil then
  begin
    Result := GRunner.TaskNamesOf(AProject);
  end;
end;

class procedure TAtlasBuildShellTasks.Announce(const AText: string; AShow: Boolean);
begin
  Say(AText, AShow);
end;

end.
