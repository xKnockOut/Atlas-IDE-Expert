/// <summary>Modul Debugger, Teil der Komposition: Werkzeuge rund um den Lauf des Programms.</summary>
/// <remarks>
/// Modul Debugger, Teil der Komposition: Werkzeuge rund um den Lauf des
/// Programms: das Ereignisprotokoll (#580), die Logpunkte (#583, mit Taste
/// Umschalt+F5 und Schicht in der Rinne), das Fenster „Kein Quelltext“
/// (#869), „Neu starten“ (#872, Strg+Umschalt+F2), „Erneut anhängen“ (#2171,
/// Menü Start, Taste debug.reattach.key), Leck- und Absturzberichte aus der
/// Zwischenablage (#74), die Startverbünde (#867, F9 und Strg+F2 mit
/// aktivem Verbund), „Debug-Zustand festhalten“ (#582), das Schließen vom
/// Debugger geöffneter Dateien (#842), die angedockte Konsolenausgabe (#581)
/// und den Profiler (#2057, aus
/// Atlas.IDE.Debugger.Shell.Profiler). Liefert Teile der
/// Feature-Tabelle, Befehle, Menüeinträge, Tasten und das Weiterreichen von
/// Einstellungen und Thema; Atlas.IDE.Debugger.Shell.Composition stellt sie über den
/// Scope des Moduls bereit, die Schicht der Rinne stellt ProvideRun bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Run;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Teile in ihrer Startreihenfolge; AScope liefert den Scope des Moduls für Antworten des Servers.
/// </summary>
function RunParts(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
/// <summary>AScope liefert den Scope des Moduls für Antworten des Servers.</summary>
function RunCommands(const AScope: TFunc<IAtlasModuleScope>): TArray<TAtlasModuleCommand>;
/// <summary>Einträge im Atlas-Menü und im Kontextmenü des Editors für Logpunkte, Neustart, Erneut anhängen und
/// Co.</summary>
function RunMenuEntries: TArray<TAtlasMenuEntry>;
/// <summary>Tastenkürzel der Lauf-Werkzeuge (Logpunkt, Neu starten, Erneut anhängen).</summary>
function RunKeys: TArray<TAtlasModuleKey>;
/// <summary>Schicht der Logpunkte in der Rinne (#583) über AScope bereitstellen.</summary>
procedure ProvideRun(const AScope: IAtlasModuleScope);
/// <summary>Übernimmt geänderte Einstellungen in die Fenster und Schichten der Lauf-Werkzeuge.</summary>
procedure ApplyRunSettings;
/// <summary>Überträgt ein neues IDE-Thema auf die Fenster der Lauf-Werkzeuge.</summary>
procedure RunThemeChanged;

implementation

uses
  System.Classes,
  Winapi.Windows,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.GutterMarks,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValues,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Shell.LogpointGutter,
  Atlas.IDE.Debugger.Debug.Hosting.NoSource,
  Atlas.IDE.Debugger.Debug.Hosting.Restart,
  Atlas.IDE.Debugger.Debug.Hosting.Reattach,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Hosting.Note,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFilesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleCapture,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Shell.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts;

const
  cLogpointCommand = 'Atlas.Logpoint';
  cRestartCommand = 'Atlas.DebugRestart';
  cReattachCommand = 'Atlas.Reattach';
  cRuntimeReportCommand = 'Atlas.RuntimeReportPaste';
  cLaunchGroupsCommand = 'Atlas.LaunchGroups';
  cLaunchRunCommand = 'Atlas.LaunchGroupRun';
  cLaunchStopCommand = 'Atlas.LaunchGroupStop';
  cNoteCommand = 'Atlas.DebugNote';
  cKeepOpenedFileCommand = 'Atlas.DebugKeepOpenedFile';
  cConsoleOutputCommand = 'Atlas.ConsoleOutput';
  cConsoleRunCommand = 'Atlas.ConsoleRunNoDebug';

{ Dienste von Base }

/// <summary>Dienste des Ereignisprotokolls; Antworten des Servers über den Scope aus AScope (#4002).</summary>
function EventLogServices(const AScope: TFunc<IAtlasModuleScope>): TAtlasEventLogServices;
begin
  Result := Default(TAtlasEventLogServices);
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Log(AText);
    end;
  // Fragt den Server nur, wenn er ohnehin läuft.
  Result.Session :=
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end;
  Result.Ask :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.RunningSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(AScope(),
        TAtlasFeature.Debugger, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

function EventLogVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugEventLog;
end;

/// <summary>Start des Ereignisprotokolls mit dem Scope aus AScope.</summary>
function EventLogStarter(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugEventLog.Start(EventLogServices(AScope));
    end;
end;

function LogpointsVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugLogpoints;
end;

/// <summary>Logpunkt-Verlauf (#2552): braucht Logpunkte und das Ereignisprotokoll, aus dem er liest.</summary>
function LogpointValuesVisible: Boolean;
begin
  Result := LogpointsVisible and EventLogVisible and TAtlasIdeSettings.Current.DebugLogpointsRecordValues;
end;

procedure StartNoSource;
begin
  TAtlasIdeDebugNoSource.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

function RestartVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugRestart;
end;

procedure StartRestart;
begin
  TAtlasIdeDebugRestart.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

function ReattachVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugReattach;
end;

procedure StartReattach;
begin
  TAtlasIdeDebugReattach.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end, TAtlasStatusRegistry.Default);
end;

function LaunchGroupsVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugLaunchGroups;
end;

procedure StartLaunchGroups;
begin
  TAtlasIdeLaunchGroups.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end, TAtlasStatusRegistry.Default);
end;

function NoteVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugNote;
end;

/// <summary>Debug-Zustand festhalten (#582): Werte über Serverbefehle im Hintergrund über Base und den Scope des
/// Moduls; die Antwort kommt nur, solange das Modul angemeldet ist.</summary>
function NoteStarter(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    var
      mServices: TAtlasDebugNoteServices;
    begin
      mServices := Default(TAtlasDebugNoteServices);
      mServices.Message :=
        procedure(AText: string)
        begin
          TAtlasIdeHost.Message(AText);
        end;
      mServices.Session :=
        function: TLspSession
        begin
          Result := TAtlasIdeHost.RunningSession;
        end;
      mServices.Run :=
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope(), TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end;
      TAtlasIdeDebugNote.Start(mServices);
    end;
end;

procedure StartOpenedFiles;
begin
  TAtlasIdeOpenedFiles.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

procedure StartLogpointValues;
begin
  TAtlasIdeLogpointValues.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

function ConsoleVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DebugCaptureConsole;
end;

procedure StartConsoleCapture;
begin
  TAtlasIdeConsoleCapture.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

procedure StartLogpoints;
begin
  TAtlasIdeLogpoints.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

/// <summary>Befehl abgesichert ausführen (#493): eine Ausnahme schaltet nur die Debugger-Funktionen ab.</summary>
function RunCommand(const AId, ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Run :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, ARun);
    end;
  Result.Visible := AVisible;
end;

/// <summary>Neu starten, erneut anhängen und Startverbünde.</summary>
function LaunchParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Neu starten (#872): Befehl und Taste; der Zuhörer merkt Haltepunkte und Ende der Sitzung.
    TAtlasFeaturePart.When('DebugRestart',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and RestartVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugRestart.Started;
      end, StartRestart, TAtlasIdeDebugRestart.Release),
    // Erneut anhängen (#2171): Zuhörer merkt angehängte Programme, Einträge im Menü Start, Warten im Hintergrund.
    TAtlasFeaturePart.When('DebugReattach',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and ReattachVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugReattach.Started;
      end, StartReattach, TAtlasIdeDebugReattach.Release),
    // Startverbünde (#867): mehrere Projekte nacheinander starten, Statusfeld und Leiste des Laufs.
    TAtlasFeaturePart.When('DebugLaunchGroups',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and LaunchGroupsVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeLaunchGroups.Started;
      end, StartLaunchGroups, TAtlasIdeLaunchGroups.Release),
    // Konsolenausgabe andocken (#581): Prüfung vor dem Start, Fenster, Eintrag im Menü Start.
    TAtlasFeaturePart.When('DebugCaptureConsole',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and ConsoleVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeConsoleCapture.Started;
      end, StartConsoleCapture, TAtlasIdeConsoleCapture.Release)];
end;

function RunParts(const AScope: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Ereignisprotokoll (#580): Zuhörer der Debug-Sitzung, Mitlesen erst mit einer Sitzung.
    TAtlasFeaturePart.When('DebugEventLog',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and EventLogVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugEventLog.Started;
      end, EventLogStarter(AScope), TAtlasIdeDebugEventLog.Release),
    // Logpunkte (#583): Haltepunkte der IDE ohne Anhalten, Text im Ereignisprotokoll.
    TAtlasFeaturePart.When('DebugLogpoints',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and LogpointsVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeLogpoints.Started;
      end, StartLogpoints, TAtlasIdeLogpoints.Release),
    // Logpunkt-Verlauf (#2552): hört nach dem Ereignisprotokoll mit.
    TAtlasFeaturePart.When('DebugLogpointValues',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and LogpointValuesVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeLogpointValues.Started;
      end, StartLogpointValues, TAtlasIdeLogpointValues.Release),
    // Fenster „Kein Quelltext“ (#869): Zuhörer der Debug-Sitzung.
    TAtlasFeaturePart.When('DebugNoSource',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasIdeSettings.Current.DebugNoSourcePage;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugNoSource.Started;
      end, StartNoSource, TAtlasIdeDebugNoSource.Release)];
  Result := Result + LaunchParts + [
    // Debug-Zustand festhalten (#582): Befehl; die Werte des Halts sammelt er selbst.
    TAtlasFeaturePart.When('DebugNote',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and NoteVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugNote.Started;
      end, NoteStarter(AScope), TAtlasIdeDebugNote.Release),
    // Vom Debugger geöffnete Dateien schließen (#842): IDE-Notifier und Zuhörer der Sitzung.
    TAtlasFeaturePart.When('DebugOpenedFiles',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasIdeOpenedFiles.Visible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeOpenedFiles.Started;
      end, StartOpenedFiles, TAtlasIdeOpenedFiles.Release)];
  // Profiler (#2057): nur mit debug.profiler.
  Result := Result + ProfilerParts(AScope);
end;

/// <summary>Leck- oder Absturzbericht aus der Zwischenablage (#74).</summary>
function PasteRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeRuntimeReport.Paste(AScope());
    end;
end;

function ClearRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeRuntimeReport.Clear(AScope());
    end;
end;

function RunCommands(const AScope: TFunc<IAtlasModuleScope>): TArray<TAtlasModuleCommand>;
begin
  Result := [
    RunCommand('Atlas.DebugEventLog', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEventLogCommand),
      TAtlasIdeDebugEventLog.ShowWindow, EventLogVisible),
    RunCommand(cLogpointCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointCommand),
      TAtlasIdeLogpoints.SetAtCursor, LogpointsVisible),
    RunCommand('Atlas.LogpointsDisable', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointDisableAll),
      TAtlasIdeLogpoints.DisableAll, LogpointsVisible),
    RunCommand('Atlas.LogpointsEnable', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointEnableAll),
      TAtlasIdeLogpoints.EnableAll, LogpointsVisible),
    RunCommand('Atlas.LogpointsDelete', TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointDeleteAll),
      TAtlasIdeLogpoints.DeleteAll, LogpointsVisible),
    RunCommand('Atlas.DebugLogpointValues', TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.ValuesCommand),
      TAtlasIdeLogpointValues.ShowWindow, LogpointValuesVisible),
    RunCommand(cRestartCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RestartCommand),
      TAtlasIdeDebugRestart.Execute, RestartVisible),
    RunCommand(cReattachCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachCommandPlain),
      TAtlasIdeDebugReattach.Execute, ReattachVisible),
    RunCommand('Atlas.ReattachWhenStarted',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachWaitCommand),
      TAtlasIdeDebugReattach.WaitForStart, ReattachVisible),
    // Befehle auf Abruf ohne eigene Oberfläche: keine Einstellung.
    RunCommand(cRuntimeReportCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RuntimeReportPasteCommand),
      PasteRuntimeReport(AScope), nil),
    RunCommand('Atlas.RuntimeReportClear',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RuntimeReportClearCommand),
      ClearRuntimeReport(AScope), nil),
    RunCommand(cLaunchGroupsCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandWindow),
      TAtlasIdeLaunchGroups.ShowWindow, LaunchGroupsVisible),
    RunCommand(cLaunchRunCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandRun),
      TAtlasIdeLaunchGroups.RunActive, LaunchGroupsVisible),
    RunCommand(cLaunchStopCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandStop),
      TAtlasIdeLaunchGroups.StopAll, LaunchGroupsVisible),
    RunCommand(cNoteCommand, TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteCommand), TAtlasIdeDebugNote.Execute,
      NoteVisible),
    RunCommand(cKeepOpenedFileCommand, TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.PinCommand),
      TAtlasIdeOpenedFiles.PinCurrent, TAtlasIdeOpenedFiles.Visible),
    RunCommand(cConsoleOutputCommand, TAtlasConsoleStrings.Text(TAtlasConsoleTextId.CommandWindow),
      TAtlasIdeConsoleCapture.ShowWindow, ConsoleVisible),
    RunCommand(cConsoleRunCommand, TAtlasConsoleStrings.Text(TAtlasConsoleTextId.CommandRunNoDebug),
      TAtlasIdeConsoleCapture.RunWithoutDebugger, ConsoleVisible)];
  // Profiler (#2057); nur sichtbar, solange debug.profiler an ist.
  Result := Result + ProfilerCommands;
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

function RunMenuEntries: TArray<TAtlasMenuEntry>;
begin
  // Die Einträge im Atlas-Menü ordnet Atlas.IDE.Debugger.Shell.Composition (Untermenüs Debuggen und Haltepunkte).
  Result := [MenuEntry(cLogpointCommand, TAtlasMenuPlace.EditorContext)];
end;

/// <summary>Umschalt+F5 setzt einen Logpunkt, solange debug.logpoints an ist; sonst geht die Taste an die IDE.
/// </summary>
function TryLogpoint: Boolean;
begin
  Result := LogpointsVisible and TAtlasIdeLogpoints.Started;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeLogpoints.SetAtCursor);
  end;
end;

/// <summary>Strg+Umschalt+F2 startet neu, solange debug.restart an ist; sonst geht die Taste an die IDE.</summary>
function TryRestart: Boolean;
begin
  Result := RestartVisible and TAtlasIdeDebugRestart.Started;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugRestart.Execute);
  end;
end;

/// <summary>Taste von „Erneut anhängen“ (#2171); 0, solange debug.reattach aus ist.</summary>
function ReattachKey: TShortCut;
begin
  Result := 0;
  if ReattachVisible then
  begin
    Result := TShortCut(TAtlasIdeSettings.Current.DebugReattachKey);
  end;
end;

/// <summary>Taste von „Erneut anhängen“; ohne laufenden Teil geht sie an die IDE.</summary>
function TryReattach: Boolean;
begin
  Result := ReattachVisible and TAtlasIdeDebugReattach.Started;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugReattach.Execute);
  end;
end;

/// <summary>Taste eines Startverbunds (#867); 0, solange debug.launchGroups aus ist.</summary>
function LaunchKey(AKey: Word; AShift: TShiftState): TShortCut;
begin
  Result := 0;
  if LaunchGroupsVisible then
  begin
    Result := ShortCut(AKey, AShift);
  end;
end;

/// <summary>F9 startet den aktiven Verbund, solange keine Sitzung läuft; sonst geht die Taste an die IDE.</summary>
function TryLaunchRun: Boolean;
begin
  Result := TAtlasIdeLaunchGroups.TryRun;
end;

/// <summary>Strg+F2 beendet alle Programme des Verbunds; ohne laufenden Verbund geht die Taste an die IDE.</summary>
function TryLaunchStop: Boolean;
begin
  Result := TAtlasIdeLaunchGroups.TryStop;
end;

function RunKey(const AId, ACaption: string; AKey: TShortCut; const AAttempt: TFunc<Boolean>): TAtlasModuleKey;
begin
  Result := Default(TAtlasModuleKey);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Key := AKey;
  Result.Attempt := AAttempt;
end;

function RunKeys: TArray<TAtlasModuleKey>;
begin
  Result := [RunKey(cLogpointCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointCommand),
    ShortCut(VK_F5, [ssShift]), TryLogpoint),
    RunKey(cRestartCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RestartCommand),
    ShortCut(VK_F2, [ssCtrl, ssShift]), TryRestart),
    RunKey(cReattachCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachCommandPlain),
      ReattachKey,
    TryReattach),
    RunKey(cLaunchRunCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandRun),
      LaunchKey(VK_F9, []),
    TryLaunchRun),
    RunKey(cLaunchStopCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandStop),
    LaunchKey(VK_F2, [ssCtrl]), TryLaunchStop)];
end;

procedure ProvideRun(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer, TAtlasIdeLogpointGutter.Create as IAtlasGutterLayer);
end;

procedure ApplyRunSettings;
begin
  // debug.eventLog aus: Fenster zu; debug.eventLogColors: neu zeichnen.
  TAtlasIdeDebugEventLog.ApplySettings;
  // debug.logpoints.recordValues aus: Fenster zu; recordLimit: Reihen kürzen (#2552).
  TAtlasIdeLogpointValues.ApplySettings;
  // debug.profiler aus: Fenster „Atlas: Profil“ zu (#2057).
  ApplyProfilerSettings;
end;

procedure RunThemeChanged;
begin
  TAtlasIdeDebugEventLog.ThemeChanged;
  TAtlasIdeLogpointValues.ThemeChanged;
  TAtlasIdeDebugNoSource.ThemeChanged;
  TAtlasIdeDebugRestart.ThemeChanged;
  TAtlasIdeLaunchGroups.ThemeChanged;
  TAtlasIdeOpenedFiles.ThemeChanged;
  TAtlasIdeConsoleCapture.ThemeChanged;
  ProfilerThemeChanged;
end;

end.
