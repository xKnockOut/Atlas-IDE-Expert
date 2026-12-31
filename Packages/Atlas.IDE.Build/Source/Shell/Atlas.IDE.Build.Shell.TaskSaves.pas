/// <summary>Aufgaben nach dem Speichern in der IDE: setzt den Ablauf aus Schaltern, Zustand der IDE, Aufgaben und
/// Läufer zusammen.</summary>
/// <remarks>
/// Aufgaben nach dem Speichern (#2299) in der IDE: setzt den Ablauf (Atlas.IDE.Build.Tasks.Providers.SaveRuns) mit
/// dem zusammen, was nur die IDE und der Läufer wissen: Schalter (taskRunner.enabled, taskRunner.runOnSave), ob
/// ein Build, der Debugger oder eine Compilerprüfung läuft, die Aufgaben und das Projekt des aktiven Projekts und
/// der Start über den Läufer mit dem Auslöser. FileSaved kommt vom Speicherereignis von Base
/// (IAtlasFollowsSaves des Moduls), Poll vom Takt der Shell (Atlas.IDE.Build.Tasks.Hosting.Ticker), Discard von
/// „Alle Aufgaben abbrechen“. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskSaves;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract.Runner;

type
  TAtlasBuildShellTaskSaves = class
  public
    /// <summary>Anlegen; AGetRunner liefert den Läufer (nil, solange der Teil Tasks nicht läuft), ASay eine leise
    /// Meldung in der Meldungsansicht.</summary>
    class procedure Start(const AGetRunner: TFunc<IAtlasTaskRunner>; const ASay: TProc<string>); static;
    /// <summary>Gibt den Ablauf frei.</summary>
    class procedure Stop; static;
    /// <summary>Datei gespeichert: Aufgaben mit runOn "save" vormerken.</summary>
    class procedure FileSaved(const AFileName: string); static;
    /// <summary>Takt: fällige Aufgaben starten.</summary>
    class procedure Poll; static;
    /// <summary>Das Vorgemerkte verwerfen.</summary>
    class procedure Discard; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Saves,
  Atlas.IDE.Build.Tasks.Contract.Texts,
  Atlas.IDE.Build.Tasks.Providers.SaveRuns,
  Atlas.IDE.Build.Tasks.Providers.Texts;

var
  GSaves: IAtlasTaskSaveRuns;

/// <summary>Nach dem Speichern nichts starten: Debug-Sitzung, Build oder Compilerprüfung (die Compile-Ereignisse
/// zählen beide) läuft.</summary>
function SavesBlocked: Boolean;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  Result := TAtlasIdeStartOptions.Debugging or ((mEvents <> nil) and mEvents.Compiling);
end;

/// <summary>Aufgaben des aktiven Projekts, dazu seine .dproj und die geöffnete .groupproj, die es enthält.
/// </summary>
function ActiveTasks(const AGetRunner: TFunc<IAtlasTaskRunner>; out AProject, AGroup: string):
  TAtlasTaskDefinitions;
var
  mRunner: IAtlasTaskRunner;
begin
  Result := nil;
  AProject := '';
  AGroup := '';
  mRunner := AGetRunner();
  if mRunner = nil then
  begin
    Exit;
  end;
  Result := mRunner.Definitions;
  AProject := TAtlasIdeFiles.ActiveProjectFile;
  AGroup := TAtlasIdeFiles.GroupOfProject(AProject);
end;

/// <summary>Aufgabe AStart über den Läufer starten, mit dem Auslöser „nach Speichern von …“.</summary>
function StartVia(const AGetRunner: TFunc<IAtlasTaskRunner>; const AStart: TAtlasTaskSaveStart;
  out AReason: string): Boolean;
var
  mRunner: IAtlasTaskRunner;
  mTexts: IAtlasTaskTexts;
begin
  AReason := '';
  mTexts := TAtlasTaskShellTexts.Create;
  mRunner := AGetRunner();
  // F-13: selbst startend, also nur mit Zustimmung des Benutzers.
  Result := (mRunner <> nil) and mRunner.RunInProject(AStart.Project, AStart.Name,
    mTexts.SaveTrigger(AStart.Files), AReason, TAtlasTaskTrustKind.Save);
end;

function SaveRunsHost(const AGetRunner: TFunc<IAtlasTaskRunner>; const ASay: TProc<string>): TAtlasTaskSaveHost;
begin
  Result := Default(TAtlasTaskSaveHost);
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasSettings.Current.TasksEnabled and TAtlasBuildShellSettings.Current.TasksRunOnSave;
    end;
  Result.Blocked := SavesBlocked;
  Result.Clock :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
  Result.Tasks :=
    function(out AProject, AGroup: string): TAtlasTaskDefinitions
    begin
      Result := ActiveTasks(AGetRunner, AProject, AGroup);
    end;
  Result.Run :=
    function(const AStart: TAtlasTaskSaveStart; out AReason: string): Boolean
    begin
      Result := StartVia(AGetRunner, AStart, AReason);
    end;
  Result.Say := ASay;
end;

{ TAtlasBuildShellTaskSaves }

class procedure TAtlasBuildShellTaskSaves.Start(const AGetRunner: TFunc<IAtlasTaskRunner>;
  const ASay: TProc<string>);
begin
  GSaves := TAtlasTaskSaveRuns.Create(SaveRunsHost(AGetRunner, ASay));
end;

class procedure TAtlasBuildShellTaskSaves.Stop;
begin
  GSaves := nil;
end;

class procedure TAtlasBuildShellTaskSaves.FileSaved(const AFileName: string);
begin
  if GSaves <> nil then
  begin
    GSaves.FileSaved(AFileName);
  end;
end;

class procedure TAtlasBuildShellTaskSaves.Poll;
begin
  if GSaves <> nil then
  begin
    GSaves.Poll;
  end;
end;

class procedure TAtlasBuildShellTaskSaves.Discard;
begin
  if GSaves <> nil then
  begin
    GSaves.Discard;
  end;
end;

end.
