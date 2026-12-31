/// <summary>Teil der Kompositionswurzel für Werkzeuge mit eigenem Fenster oder Menü (#227, #625, #479, #520).</summary>
/// <remarks>
/// Werkzeuge mit eigenem Fenster oder Menü: Hauptmenü Atlas (#227), Einrichtung mit Prüfliste (#625),
/// Diagnosemodus (#479), Tastenkürzel-Übersicht (#520), gemeinsame Zählung je Befehl (#600, #757),
/// Tastenkürzel-Tipps (#600), Update-Prüfung (#495), Änderungsprotokoll über mehrere Dateien (#721) und
/// „Symbol umbenennen…“ (#397); Untermenü Atlas in der Projektverwaltung (#1817).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Tools;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Shell.MainMenu,
  Atlas.IDE.Base.Setup.Hosting.Checklist,
  Atlas.IDE.Base.Core.Diagnostics.Timing,
  Atlas.IDE.Base.Commands.Hosting.KeyMap,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.Vcl.Updates.Service;

/// <summary>Hauptmenü Atlas mit Schnellschaltern und Einstellungen; nil ohne.</summary>
function MainMenu: TAtlasMainMenu;
/// <summary>Einrichtung mit Prüfliste und Statuszeile; nil ohne.</summary>
function Setup: TAtlasIdeSetupChecklist;
/// <summary>Diagnosemodus mit Fenster, Taste und Statuszeile; nil ohne.</summary>
function DiagnosticMode: TAtlasIdeDiagnosticMode;
/// <summary>Tastenkürzel-Übersicht mit Prüfung beim Start; nil ohne.</summary>
function KeyMap: TAtlasIdeKeyMap;
/// <summary>Gemeinsame Zählung je Befehl und Tippquelle; auch abgesichert (liest und schreibt nur lokale Dateien).
/// </summary>
function CommandUsage: TAtlasIdeCommandUsage;
/// <summary>Tastenkürzel-Tipps, zählen in CommandUsage; nur im normalen Start.</summary>
function ShortcutTips: TAtlasIdeShortcutTips;
/// <summary>Rückfrage und tägliche Update-Prüfung; nil ohne.</summary>
function Updates: TAtlasIdeUpdates;
/// <summary>„Symbol umbenennen…“ (#397) aus Menü und Palette.</summary>
procedure RenameSymbol;
/// <summary>Hauptmenü „Atlas“ (#227) anlegen und seine Haken setzen.</summary>
procedure StartMainMenu;
/// <summary>Hauptmenü „Atlas“ (#227) freigeben.</summary>
procedure StopMainMenu;
/// <summary>Läuft das Hauptmenü „Atlas“ (#227)?</summary>
function MainMenuStarted: Boolean;
/// <summary>Untermenü Atlas im Kontextmenü der Projektverwaltung (#1817); „Mit Atlas prüfen“ geht an das Fenster
/// „Atlas-Prüfung“.</summary>
procedure StartProjectMenu;
/// <summary>Untermenü Atlas im Kontextmenü der Projektverwaltung (#1817) lösen.</summary>
procedure StopProjectMenu;
/// <summary>Ist das Untermenü Atlas der Projektverwaltung (#1817) angelegt?</summary>
function ProjectMenuStarted: Boolean;
/// <summary>Befehl an den Server mit Antwort im Hintergrund, nebenläufig zum einen Hintergrundbefehl (#1455): Fenster,
/// die regelmäßig nachfragen (Unit-Beziehungen, Hotspots), und „Ganze Liste“ der Einrichtung (#2993); False ohne
/// Server.</summary>
function RunParallelCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
/// <summary>Einrichtung mit Prüfliste (#625); Zustand des Servers über den Manager und das Statusfeld.</summary>
procedure StartSetup;
/// <summary>Einrichtung (#625) freigeben.</summary>
procedure StopSetup;
/// <summary>Läuft die Einrichtung (#625)?</summary>
function SetupStarted: Boolean;
/// <summary>Diagnosemodus (#479) am Statusfeld anlegen.</summary>
procedure StartDiagnosticMode;
/// <summary>Diagnosemodus (#479) und seinen Host freigeben.</summary>
procedure StopDiagnosticMode;
/// <summary>Läuft der Diagnosemodus (#479)?</summary>
function DiagnosticModeStarted: Boolean;
/// <summary>Tastenkürzel-Übersicht (#520) anlegen.</summary>
procedure StartKeyMap;
/// <summary>Tastenkürzel-Übersicht (#520) freigeben.</summary>
procedure StopKeyMap;
/// <summary>Läuft die Tastenkürzel-Übersicht (#520)?</summary>
function KeyMapStarted: Boolean;
/// <summary>Zählung je Befehl (#600, #757) anlegen; nach dem Zurücksetzen erfahren es auch die Module.</summary>
procedure StartCommandUsage;
/// <summary>Zählung je Befehl (#600, #757) freigeben.</summary>
procedure StopCommandUsage;
/// <summary>Läuft die Zählung je Befehl (#600, #757)?</summary>
function CommandUsageStarted: Boolean;
/// <summary>Tastenkürzel-Tipps (#600) über der Zählung je Befehl anlegen; braucht StartCommandUsage.</summary>
procedure StartShortcutTips;
/// <summary>Tastenkürzel-Tipps (#600) freigeben.</summary>
procedure StopShortcutTips;
/// <summary>Laufen die Tastenkürzel-Tipps (#600)?</summary>
function ShortcutTipsStarted: Boolean;
/// <summary>Tipps zählen auch für „Atlas entdecken“ (#757), solange die Karte und die Zählung an sind.</summary>
procedure ApplyShortcutTipsCounting;
/// <summary>Updates anlegen und starten; zeigt die Zeile „Version“ im Statusfeld (#754).</summary>
procedure StartUpdates;
/// <summary>Updates freigeben.</summary>
procedure StopUpdates;
/// <summary>Laufen die Updates?</summary>
function UpdatesStarted: Boolean;
/// <summary>Änderungsprotokoll (#721) mit Ziel und Sicherung aus dem Kern.</summary>
procedure StartUndo;
/// <summary>Änderungsprotokoll (#721) freigeben; gesicherte Sätze bleiben.</summary>
procedure StopUndo;
/// <summary>Läuft das Änderungsprotokoll (#721)?</summary>
function UndoStarted: Boolean;

implementation

uses
  System.JSON,
  Atlas.Plugin.Updates.Check,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Setup.Checklist,
  Atlas.IDE.Base.Core.Settings,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.ToolsApi.Undo.Changes,
  Atlas.IDE.Base.Commands.Hosting.ProjectMenu,
  Atlas.ToolsApi.Problems.Service,
  Atlas.IDE.Base.Shell.Composition.HostAdapters,
  Atlas.IDE.Base.Adapters.SetupEnvironment,
  Atlas.IDE.Base.Shell.Composition.SetupAdapters,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Setup.Contract;

const
  /// <summary>Zeitlimit eines Serverbefehls aus dem Menü ohne Antwortverarbeitung.</summary>
  cServerCommandTimeoutMs = 30000;

var
  MainMenuInstance: TAtlasMainMenu;
  SetupInstance: TAtlasIdeSetupChecklist;
  DiagnosticModeInstance: TAtlasIdeDiagnosticMode;
  KeyMapInstance: TAtlasIdeKeyMap;
  CommandUsageInstance: TAtlasIdeCommandUsage;
  ShortcutTipsInstance: TAtlasIdeShortcutTips;
  UpdatesInstance: TAtlasIdeUpdates;

function MainMenu: TAtlasMainMenu;
begin
  Result := MainMenuInstance;
end;

function Setup: TAtlasIdeSetupChecklist;
begin
  Result := SetupInstance;
end;

function DiagnosticMode: TAtlasIdeDiagnosticMode;
begin
  Result := DiagnosticModeInstance;
end;

function KeyMap: TAtlasIdeKeyMap;
begin
  Result := KeyMapInstance;
end;

function CommandUsage: TAtlasIdeCommandUsage;
begin
  Result := CommandUsageInstance;
end;

function ShortcutTips: TAtlasIdeShortcutTips;
begin
  Result := ShortcutTipsInstance;
end;

function Updates: TAtlasIdeUpdates;
begin
  Result := UpdatesInstance;
end;

procedure RenameSymbol;
begin
  if Manager = nil then
  begin
    Exit;
  end;
  TAtlasIdeRename.Execute(Manager.ActiveSession,
    TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits), Warnings());
end;

/// <summary>Fortschritt im Menütitel nur, wenn er nicht ins Statusfeld gehört (IndexProgressPlace).</summary>
function MenuProgress: string;
begin
  Result := '';
  if (Manager <> nil) and TAtlasIdeSettings.Current.IndexProgressInMenu then
  begin
    Result := Manager.ServerProgress;
  end;
end;

procedure StartMainMenu;
begin
  MainMenuInstance := TAtlasMainMenu.Create(MenuProgress,
    procedure(ACommand: string; ADone: TProc<TJSONValue>)
    begin
      ExecuteServerCommand(ACommand, ADone);
    end,
    Warnings());
  MainMenuInstance.OnBugReport := CreateBugReport;
  MainMenuInstance.OnServerStatus := ShowServerWindow;
  MainMenuInstance.OnRename := RenameSymbol;
  MainMenuInstance.OnSetup :=
    procedure
    begin
      if SetupInstance <> nil then
      begin
        SetupInstance.ShowWindow;
      end;
    end;
  MainMenuInstance.OnKeyMap :=
    procedure
    begin
      if KeyMapInstance <> nil then
      begin
        KeyMapInstance.ShowWindow;
      end;
    end;
end;

procedure StopMainMenu;
begin
  FreeAndNil(MainMenuInstance);
end;

function MainMenuStarted: Boolean;
begin
  Result := MainMenuInstance <> nil;
end;

procedure CheckProjectFiles(AFiles: TArray<string>);
begin
  TAtlasGuard.Run(TAtlasFeature.Problems,
    procedure
    begin
      TAtlasIdeProblems.CheckFiles(AFiles);
    end);
end;

function ProjectCheckVisible: Boolean;
begin
  Result := TAtlasIdeProblems.Enabled and not TAtlasGuard.Disabled(TAtlasFeature.Problems);
end;

procedure StartProjectMenu;
begin
  TAtlasIdeProjectMenu.Install(CheckProjectFiles, ProjectCheckVisible);
end;

procedure StopProjectMenu;
begin
  TAtlasIdeProjectMenu.Uninstall;
end;

function ProjectMenuStarted: Boolean;
begin
  Result := TAtlasIdeProjectMenu.Installed;
end;

/// <summary>Server starten bzw. neu starten aus der Prüfliste; False ohne Manager.</summary>
function StartServer(ARestart: Boolean): Boolean;
begin
  Result := False;
  if Manager = nil then
  begin
    Exit;
  end;
  if ARestart then
  begin
    Result := Manager.RestartServer;
  end
  else
  begin
    // Von Hand: auch nach zwei gleichen Abstürzen. Die aktive Sitzung startet den Server,
    // wenn er noch nicht läuft.
    Manager.AllowStart;
    Result := Manager.ActiveSession <> nil;
  end;
end;

/// <summary>Befehl nur abschicken (#874): Den Fortschritt zeigt die Prüfliste über Indexing.</summary>
function SendServerCommand(ACommand: string): Boolean;
begin
  Result := (Manager <> nil) and (Manager.ActiveSession <> nil);
  if Result then
  begin
    Manager.ExecuteServerCommandAsync(ACommand, cServerCommandTimeoutMs, nil);
  end;
end;

function RunParallelCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := (Manager <> nil) and (Manager.RunningSession <> nil);
  if Result then
  begin
    Manager.RunServerCommandAsync(ACommand, AArgumentsJson, ATimeoutMs, AnswerText(ADone));
  end;
end;

procedure StartSetup;
var
  mHooks: TAtlasSetupHooks;
  mForgetKeys: TProc;
  mSnapshot: TAtlasSetupSnapshot;
  mEnvironment: IAtlasSetupEnvironment;
begin
  mHooks.ServerInfo := ServerInfo;
  mHooks.Indexing := ServerIndexing;
  mHooks.IndexingOf := ServerIndexingOf;
  mHooks.StatusJson := StatusJson;
  mHooks.StartServer := StartServer;
  mHooks.ServerCommand := SendServerCommand;
  mHooks.RunServerCommand := RunParallelCommand;
  mHooks.ServerPath := ServerPath;
  mHooks.DefaultServerPath := TAtlasCodeInsightPaths.DefaultServerPath;
  mEnvironment := SetupEnvironment(mHooks, mForgetKeys, mSnapshot);
  SetupInstance := TAtlasIdeSetupChecklist.Create(TAtlasStatusRegistry.Default, mEnvironment, mSnapshot,
    mForgetKeys);
end;

procedure StopSetup;
begin
  FreeAndNil(SetupInstance);
end;

function SetupStarted: Boolean;
begin
  Result := SetupInstance <> nil;
end;

procedure StartDiagnosticMode;
begin
  DiagnosticModeInstance := TAtlasIdeDiagnosticMode.Create(TAtlasStatusRegistry.Default, DiagnosticModeHost);
end;

procedure StopDiagnosticMode;
begin
  FreeAndNil(DiagnosticModeInstance);
  ReleaseDiagnosticModeHost;
end;

function DiagnosticModeStarted: Boolean;
begin
  Result := DiagnosticModeInstance <> nil;
end;

procedure StartKeyMap;
begin
  KeyMapInstance := TAtlasIdeKeyMap.Create;
end;

procedure StopKeyMap;
begin
  FreeAndNil(KeyMapInstance);
end;

function KeyMapStarted: Boolean;
begin
  Result := KeyMapInstance <> nil;
end;

/// <summary>Zählung zurückgesetzt (#757): an jeden IAtlasCommandUsageListener der laufenden Module.</summary>
procedure UsageResetInModules;
var
  mItem: IInterface;
  mListener: IAtlasCommandUsageListener;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasCommandUsageListener) do
  begin
    if Supports(mItem, IAtlasCommandUsageListener, mListener) then
    begin
      TAtlasGuard.Run(TAtlasFeature.Palette,
        procedure
        begin
          mListener.UsageReset;
        end);
    end;
  end;
end;

procedure StartCommandUsage;
begin
  CommandUsageInstance := TAtlasIdeCommandUsage.Create;
  // Nach „Zählung zurücksetzen“: „Noch nie benutzt“ auf der Karte eines Moduls sofort.
  CommandUsageInstance.OnReset := UsageResetInModules;
end;

procedure StopCommandUsage;
begin
  FreeAndNil(CommandUsageInstance);
end;

function CommandUsageStarted: Boolean;
begin
  Result := CommandUsageInstance <> nil;
end;

procedure ApplyShortcutTipsCounting;
begin
  if ShortcutTipsInstance <> nil then
  begin
    ShortcutTipsInstance.CountAlways := TAtlasIdeSettings.Current.WelcomePage and
      TAtlasIdeSettings.Current.WelcomePageDiscover and TAtlasIdeSettings.Current.TipsUsageTracking;
  end;
end;

procedure StartShortcutTips;
begin
  ShortcutTipsInstance := TAtlasIdeShortcutTips.Create(CommandUsageInstance);
  ApplyShortcutTipsCounting;
end;

procedure StopShortcutTips;
begin
  FreeAndNil(ShortcutTipsInstance);
end;

function ShortcutTipsStarted: Boolean;
begin
  Result := ShortcutTipsInstance <> nil;
end;

procedure StartUpdates;
var
  mHost: TAtlasIdeUpdateHost;
begin
  mHost := UpdateHost;
  mHost.Message := TAtlasIdeHost.Messages();
  mHost.Log := GuardLogs();
  UpdatesInstance := TAtlasIdeUpdates.Create(nil);
  UpdatesInstance.Start(TAtlasUpdates.StateFile, UpdateSource, mHost);
  // Zeile „Version“ im Statusfeld und in der Zustandskachel (#754).
  UpdatesInstance.ShowStatus(TAtlasStatusRegistry.Default);
end;

procedure StopUpdates;
begin
  FreeAndNil(UpdatesInstance);
end;

function UpdatesStarted: Boolean;
begin
  Result := UpdatesInstance <> nil;
end;

procedure StartUndo;
begin
  // Adapter des Kerns setzt nur die Kompositionswurzel ein.
  InstallUndoAdapters;
  TAtlasIdeUndo.Start(Warnings(), GuardLogs());
end;

procedure StopUndo;
begin
  TAtlasIdeUndo.Stop;
end;

function UndoStarted: Boolean;
begin
  Result := TAtlasIdeUndo.Journal <> nil;
end;

end.
