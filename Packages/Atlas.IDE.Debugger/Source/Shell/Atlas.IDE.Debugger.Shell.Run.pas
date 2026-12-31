/// <summary>Modul Debugger, Teil der Komposition: Werkzeuge rund um den Lauf des Programms.</summary>
/// <remarks>
/// Das Ereignisprotokoll (#580), die Logpunkte (#583, mit Taste Umschalt+F5 und Schicht in der Rinne), das Fenster
/// „Kein Quelltext“ (#869), Leck- und Absturzberichte aus der Zwischenablage (#74), „Debug-Zustand festhalten“ (#582),
/// das Schließen vom Debugger geöffneter Dateien (#842), die angedockte Konsolenausgabe (#581), Neustart, erneutes
/// Anhängen und Startverbünde (aus Atlas.IDE.Debugger.Shell.Launch) und den Profiler (#2057, aus
/// Atlas.IDE.Debugger.Shell.Profiler).
/// Liefert Teile der Feature-Tabelle, Befehle, Menüeinträge, Tasten und das Weiterreichen von Einstellungen und Thema;
/// Atlas.IDE.Debugger.Shell.Composition stellt sie über den Scope des Moduls bereit, die Schicht der Rinne stellt
/// ProvideRun bereit.</remarks>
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
/// <summary>Schicht der Logpunkte in der Rinne (#583) über AScope bereitstellen; Register des Laufzeitberichts
/// (#2643) an AScope hängen.</summary>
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
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValues,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointGutter,
  Atlas.IDE.Debugger.Debug.Hosting.NoSource,
  Atlas.IDE.Debugger.Debug.Hosting.Note,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFilesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleCapture,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleTexts,
  Atlas.IDE.Debugger.Shell.Profiler,
  Atlas.IDE.Debugger.Shell.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Shell.Launch,
  Atlas.IDE.Debugger.Adapters.Module;

const
  cLogpointCommand = 'Atlas.Logpoint';
  cRuntimeReportCommand = 'Atlas.RuntimeReportPaste';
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

function EventLogVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugEventLog;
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
  Result := TAtlasDebuggerSettings.Current.DebugLogpoints;
end;

/// <summary>Logpunkt-Verlauf (#2552): braucht Logpunkte und das Ereignisprotokoll, aus dem er liest.</summary>
function LogpointValuesVisible: Boolean;
begin
  Result := LogpointsVisible and EventLogVisible and TAtlasDebuggerSettings.Current.DebugLogpointsRecordValues;
end;

procedure StartNoSource;
begin
  TAtlasIdeDebugNoSource.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

function NoteVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Shared.DebugNote;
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
  Result := TAtlasDebuggerSettings.Current.DebugCaptureConsole;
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

/// <summary>Angedockte Konsolenausgabe.</summary>
function ConsoleParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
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
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugNoSourcePage;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugNoSource.Started;
      end, StartNoSource, TAtlasIdeDebugNoSource.Release)];
  Result := Result + LaunchParts + ConsoleParts + [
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

function RunCommands(const AScope: TFunc<IAtlasModuleScope>): TArray<TAtlasModuleCommand>;
begin
  Result := [
    TAtlasDebugModule.Command('Atlas.DebugEventLog',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEventLogCommand),
      TAtlasIdeDebugEventLog.ShowWindow, EventLogVisible),
    TAtlasDebugModule.Command(cLogpointCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointCommand),
      TAtlasIdeLogpoints.SetAtCursor, LogpointsVisible),
    TAtlasDebugModule.Command('Atlas.LogpointsDisable',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointDisableAll),
      TAtlasIdeLogpoints.DisableAll, LogpointsVisible),
    TAtlasDebugModule.Command('Atlas.LogpointsEnable',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointEnableAll),
      TAtlasIdeLogpoints.EnableAll, LogpointsVisible),
    TAtlasDebugModule.Command('Atlas.LogpointsDelete',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointDeleteAll),
      TAtlasIdeLogpoints.DeleteAll, LogpointsVisible),
    TAtlasDebugModule.Command('Atlas.DebugLogpointValues',
      TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.ValuesCommand),
      TAtlasIdeLogpointValues.ShowWindow, LogpointValuesVisible)];
  Result := Result + RestartCommands + [
    // Befehle auf Abruf ohne eigene Oberfläche: keine Einstellung.
    TAtlasDebugModule.Command(cRuntimeReportCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RuntimeReportPasteCommand),
      PasteRuntimeReport(AScope), nil),
    TAtlasDebugModule.Command('Atlas.RuntimeReportClear',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RuntimeReportClearCommand),
      ClearRuntimeReport(AScope), nil)];
  Result := Result + LaunchGroupCommands + [
    TAtlasDebugModule.Command(cNoteCommand,
      TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteCommand), TAtlasIdeDebugNote.Execute,
      NoteVisible),
    TAtlasDebugModule.Command(cKeepOpenedFileCommand, TAtlasOpenedFilesStrings.Text(TAtlasOpenedFilesTextId.PinCommand),
      TAtlasIdeOpenedFiles.PinCurrent, TAtlasIdeOpenedFiles.Visible),
    TAtlasDebugModule.Command(cConsoleOutputCommand, TAtlasConsoleStrings.Text(TAtlasConsoleTextId.CommandWindow),
      TAtlasIdeConsoleCapture.ShowWindow, ConsoleVisible),
    TAtlasDebugModule.Command(cConsoleRunCommand, TAtlasConsoleStrings.Text(TAtlasConsoleTextId.CommandRunNoDebug),
      TAtlasIdeConsoleCapture.RunWithoutDebugger, ConsoleVisible)];
  // Profiler (#2057); nur sichtbar, solange debug.profiler an ist.
  Result := Result + ProfilerCommands;
end;

function RunMenuEntries: TArray<TAtlasMenuEntry>;
begin
  // Die Einträge im Atlas-Menü ordnet Atlas.IDE.Debugger.Shell.Commands (Untermenüs Debuggen und Haltepunkte).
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

function RunKeys: TArray<TAtlasModuleKey>;
begin
  Result := [ModuleKey(cLogpointCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LogpointCommand),
    ShortCut(VK_F5, [ssShift]), TryLogpoint)];
  Result := Result + LaunchKeys;
end;

procedure ProvideRun(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer, TAtlasIdeLogpointGutter.Create as IAtlasGutterLayer);
  ProvideRuntimeReport(AScope);
end;

procedure ApplyRunSettings;
begin
  // debug.eventLog aus: Fenster zu; debug.eventLogColors: neu zeichnen.
  TAtlasIdeDebugEventLog.ApplySettings;
  // debug.logpoints.recordValues aus: Fenster zu; recordLimit: Reihen kürzen (#2552).
  TAtlasIdeLogpointValues.ApplySettings;
  // debug.profiler aus: Fenster „Atlas: Profil“ zu (#2057).
  ApplyProfilerSettings;
  // issues.create.fromCrash: „Issue anlegen …“ im gezeigten Laufzeitbericht (#2643).
  ApplyRuntimeReportSettings;
end;

procedure RunThemeChanged;
begin
  TAtlasIdeDebugEventLog.ThemeChanged;
  TAtlasIdeLogpointValues.ThemeChanged;
  TAtlasIdeDebugNoSource.ThemeChanged;
  LaunchThemeChanged;
  TAtlasIdeOpenedFiles.ThemeChanged;
  TAtlasIdeConsoleCapture.ThemeChanged;
  ProfilerThemeChanged;
end;

end.
