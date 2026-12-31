/// <summary>Projektaufgaben in der IDE: setzt den Läufer mit Ausgabe, Starter, Projektdaten, Meldungen, Tasten und Takt
/// zusammen.</summary>
/// <remarks>
/// Projektaufgaben (#900) in der IDE: setzt den Läufer (Atlas.IDE.Build.Tasks.Providers.Runner) mit allem zusammen, was
/// nur die IDE kann: Register „Atlas-Aufgaben“ (Atlas.IDE.Build.Tasks.Hosting.Output), Starter mit Prozess
/// (Atlas.IDE.Build.Tasks.Providers.Launcher, Atlas.IDE.Build.Tasks.Providers.Process), Projektdateien, Suchpfad und
/// Variablen aus der Open Tools API, Meldungen (Gruppe Atlas), Speichern geänderter Dateien, Tasten
/// (IAtlasKeyBindings), Palettenfenster, Problemspeicher und den Takt. Dazu der Teilnehmer an den Compile-Ereignissen
/// (tasks.beforeBuild). Den Neubau nach bestandener Prüfung und das Ende einer Aufgabe für andere Module übernimmt
/// Atlas.IDE.Build.Shell.TaskModules. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Tasks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract.Runner,
  Atlas.IDE.Build.Tasks.Contract.Texts;

type
  TAtlasBuildShellTasks = class
  public
    /// <summary>Läufer, Takt und Teilnehmer an den Compile-Ereignissen anlegen.</summary>
    class procedure Start; static;
    /// <summary>Teilnehmer, Takt und Läufer abbauen; die Befunde der Aufgaben verschwinden mit ihm.</summary>
    class procedure Stop; static;
    /// <summary>Läufer; nil, solange der Teil Tasks nicht läuft.</summary>
    class function Current: IAtlasTaskRunner; static;
    /// <summary>Namen der Projektaufgaben von AProject; ohne laufenden Teil Tasks keine.</summary>
    class function TaskNames(const AProject: string): TArray<string>; static;
    /// <summary>Aufgabe AName des Projekts AProject von Hand starten (ohne Frage nach Zustimmung); False mit Grund.
    /// Der Teil Tasks muss laufen.</summary>
    class function RunByHand(const AProject, AName: string; out AReason: string): Boolean; static;
    /// <summary>Texte der Projektaufgaben in der Sprache der Oberfläche, auch ohne laufenden Teil Tasks.</summary>
    class function Texts: IAtlasTaskTexts; static;
    /// <summary>Meldung in der Meldungsansicht (Gruppe Atlas); AShow bringt die Ansicht nach vorn (#2298).</summary>
    class procedure Announce(const AText: string; AShow: Boolean); static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Launcher,
  Atlas.IDE.Build.Tasks.Contract.Trust,
  Atlas.IDE.Build.Tasks.Adapters.Participant,
  Atlas.IDE.Build.Tasks.Providers.Launcher,
  Atlas.IDE.Build.Tasks.Providers.Process,
  Atlas.IDE.Build.Tasks.Providers.Runner,
  Atlas.IDE.Build.Tasks.Providers.Texts,
  Atlas.IDE.Build.Tasks.Providers.Trust,
  Atlas.IDE.Build.Tasks.Hosting.Output,
  Atlas.IDE.Build.Tasks.Hosting.Pickers,
  Atlas.IDE.Build.Tasks.Hosting.Ticker,
  Atlas.IDE.Build.Tasks.Hosting.TrustDialog,
  Atlas.IDE.Build.Shell.TaskFollowers,
  Atlas.IDE.Build.Shell.TaskLauncher,
  Atlas.IDE.Build.Shell.TaskModules,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.ToolsApi.Files.Service;

const
  cMessageGroup = 'Atlas';

var
  GRunner: IAtlasTaskRunner;
  /// <summary>Zustimmungen für selbst startende Aufgaben (F-13); lebt länger als der Läufer.</summary>
  GTrust: IAtlasTaskTrust;
  GTicker: TAtlasIdeTaskTicker;
  /// <summary>Teilnehmer der Projektaufgaben an den Compile-Ereignissen (#900, tasks.beforeBuild).</summary>
  GParticipant: IAtlasCompileParticipant;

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

type
  /// <summary>Hält die Taste einer Aufgabe; Freigeben meldet sie ab.</summary>
  TTaskKey = class
  private
    FBinding: IAtlasKeyBinding;
  public
    /// <summary>Hält ABinding.</summary>
    constructor Create(const ABinding: IAtlasKeyBinding);
  end;

constructor TTaskKey.Create(const ABinding: IAtlasKeyBinding);
begin
  inherited Create;
  FBinding := ABinding;
end;

function BindKey(const AId, AWhat: string; AKey: Word; const AAction: TProc): TObject;
var
  mBinding: IAtlasKeyBinding;
begin
  mBinding := TAtlasBaseServices.KeyBindings.NewBinding(AId, AWhat, TAtlasGuard.Wrap(TAtlasFeature.Tasks, AAction));
  mBinding.Rebind(AKey, False, AWhat);
  Result := TTaskKey.Create(mBinding);
end;

/// <summary>Frage nach der Zustimmung für eine selbst startende Aufgabe (F-13).</summary>
function AskTrust: TAtlasTaskTrustAsk;
begin
  Result :=
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    var
      mTexts: IAtlasTaskTexts;
    begin
      mTexts := TAtlasBuildShellTasks.Texts;
      Result := TAtlasIdeTaskTrustDialog.Ask(mTexts.TrustTitle, mTexts.TrustQuestion(ATask, AKind),
        mTexts.TrustCaptions);
    end;
end;

/// <summary>Erzeuger der Starter für den Läufer; alle nutzen denselben Prozessanbieter.</summary>
function NewLauncher: TAtlasTaskLauncherFactory;
var
  mProcess: IAtlasTaskProcess;
  mHost: TAtlasTaskLauncherHost;
begin
  mProcess := TAtlasTaskProcess.Create;
  mHost := TAtlasBuildShellTaskLauncher.Host;
  Result :=
    function(const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded;
      const AAlive: TFunc<Boolean>): IAtlasTaskLauncher
    begin
      Result := TAtlasTaskThreadLauncher.Create(mProcess, mHost, AOutput, AOnEnded, AAlive);
    end;
end;

function RunnerHost: TAtlasTaskRunnerHost;
begin
  Result := Default(TAtlasTaskRunnerHost);
  Result.Output := TAtlasIdeTaskOutput.Create(TAtlasBuildShellTasks.Texts.Output);
  Result.NewLauncher := NewLauncher();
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
  Result.Trust := GTrust;
end;

/// <summary>Ende eines Laufs: an die Folgen (Start nach dem before, after, #2300) und an die Listener der Module.
/// </summary>
procedure TaskEnded(const AProject: string; const ARun: TAtlasTaskRun);
begin
  TAtlasBuildShellTaskFollowers.TaskFinished(ARun);
  TAtlasBuildShellTaskModules.Announce(AProject, ARun, TAtlasBuildShellTasks.Texts);
end;

{ TAtlasBuildShellTasks }

class procedure TAtlasBuildShellTasks.Start;
var
  mEvents: TAtlasCompileEvents;
  mRunner: TAtlasTaskRunner;
begin
  GTrust := TAtlasTaskTrust.Create(AskTrust());
  mRunner := TAtlasTaskRunner.Create(RunnerHost);
  mRunner.OnRebuild := TAtlasBuildShellTaskModules.Rebuild;
  mRunner.OnFinished := TaskEnded;
  GRunner := mRunner;
  TAtlasBuildShellTaskFollowers.Start(
    function: IAtlasTaskRunner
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
    GParticipant := TAtlasTaskParticipant.Create(
      function: IAtlasTaskRunner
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
    GRunner := nil;
  finally
    GTrust := nil;
    if TAtlasProblemsController.Current <> nil then
    begin
      TAtlasProblemsController.Current.ClearTasks;
    end;
  end;
end;

class function TAtlasBuildShellTasks.Current: IAtlasTaskRunner;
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

class function TAtlasBuildShellTasks.RunByHand(const AProject, AName: string; out AReason: string): Boolean;
begin
  Result := GRunner.RunInProject(AProject, AName, '', AReason, TAtlasTaskTrustKind.Manual);
end;

class function TAtlasBuildShellTasks.Texts: IAtlasTaskTexts;
begin
  Result := TAtlasTaskShellTexts.Create;
end;

class procedure TAtlasBuildShellTasks.Announce(const AText: string; AShow: Boolean);
begin
  Say(AText, AShow);
end;

end.
