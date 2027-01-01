/// <summary>Modul Debugger, Teil der Komposition: neu starten, erneut anhängen und Startverbünde.</summary>
/// <remarks>
/// „Neu starten“ (#872, Strg+Umschalt+F2), „Erneut anhängen“ (#2171, Menü Start, Taste debug.reattach.key) und die
/// Startverbünde (#867, F9 und Strg+F2 mit aktivem Verbund): Teile der Feature-Tabelle, Befehle, Tasten und Thema.
/// Atlas.IDE.Debugger.Shell.Run reiht sie unter die übrigen Lauf-Werkzeuge ein.</remarks>
unit Atlas.IDE.Debugger.Shell.Launch;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Teile, Befehle und Tasten für Neustart, erneutes Anhängen und Startverbünde.</summary>
  TAtlasDebugLaunchShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Start von „Neu starten“ (#872).</summary>
    procedure StartRestart;
    /// <summary>Start von „Erneut anhängen“ (#2171).</summary>
    procedure StartReattach;
    /// <summary>Start der Startverbünde (#867).</summary>
    procedure StartLaunchGroups;
    /// <summary>Strg+Umschalt+F2 startet neu, solange debug.restart an ist; sonst geht die Taste an die IDE.</summary>
    function TryRestart: Boolean;
    /// <summary>Taste von „Erneut anhängen“; ohne laufenden Teil geht sie an die IDE.</summary>
    function TryReattach: Boolean;
    /// <summary>F9 startet den aktiven Verbund, solange keine Sitzung läuft; sonst geht die Taste an die IDE.</summary>
    function TryLaunchRun: Boolean;
    /// <summary>Strg+F2 beendet alle Programme des Verbunds; ohne laufenden Verbund geht die Taste an die
    /// IDE.</summary>
    function TryLaunchStop: Boolean;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Teile für Neustart, erneutes Anhängen und Startverbünde in ihrer Startreihenfolge.</summary>
    function LaunchParts: TArray<IAtlasFeaturePart>;
    /// <summary>Befehle „Neu starten“, „Erneut anhängen“ und „Anhängen, sobald gestartet“.</summary>
    function RestartCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Befehle der Startverbünde (#867): Fenster, starten, alle beenden.</summary>
    function LaunchGroupCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Tastenkürzel für Neustart, erneutes Anhängen und Startverbünde.</summary>
    function LaunchKeys: TArray<TAtlasModuleKey>;
    /// <summary>Überträgt ein neues IDE-Thema auf die Fenster.</summary>
    procedure LaunchThemeChanged;
  end;

implementation

uses
  System.Classes,
  Winapi.Windows,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Adapters.Module;

const
  cRestartCommand = 'Atlas.DebugRestart';
  cReattachCommand = 'Atlas.Reattach';
  cLaunchGroupsCommand = 'Atlas.LaunchGroups';
  cLaunchRunCommand = 'Atlas.LaunchGroupRun';
  cLaunchStopCommand = 'Atlas.LaunchGroupStop';

function RestartVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugRestart;
end;

{ TAtlasDebugLaunchShell }

constructor TAtlasDebugLaunchShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

procedure TAtlasDebugLaunchShell.StartRestart;
begin
  FObjects.Run.Restart.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end);
end;

function ReattachVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Shared.DebugReattach;
end;

{ TAtlasDebugLaunchShell }

procedure TAtlasDebugLaunchShell.StartReattach;
begin
  FObjects.Run.Reattach.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end, TAtlasStatusRegistry.Default);
end;

function LaunchGroupsVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugLaunchGroups;
end;

{ TAtlasDebugLaunchShell }

procedure TAtlasDebugLaunchShell.StartLaunchGroups;
begin
  FObjects.Run.LaunchGroups.Start(
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end, TAtlasStatusRegistry.Default);
end;

function TAtlasDebugLaunchShell.LaunchParts: TArray<IAtlasFeaturePart>;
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
        Result := FObjects.Run.Restart.Started;
      end, StartRestart, FObjects.Run.Restart.Release),
    // Erneut anhängen (#2171): Zuhörer merkt angehängte Programme, Einträge im Menü Start, Warten im Hintergrund.
    TAtlasFeaturePart.When('DebugReattach',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and ReattachVisible;
      end,
      function: Boolean
      begin
        Result := FObjects.Run.Reattach.Started;
      end, StartReattach, FObjects.Run.Reattach.Release),
    // Startverbünde (#867): mehrere Projekte nacheinander starten, Statusfeld und Leiste des Laufs.
    TAtlasFeaturePart.When('DebugLaunchGroups',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and LaunchGroupsVisible;
      end,
      function: Boolean
      begin
        Result := FObjects.Run.LaunchGroups.Started;
      end, StartLaunchGroups, FObjects.Run.LaunchGroups.Release)];
end;

function TAtlasDebugLaunchShell.RestartCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    TAtlasDebugModule.Command(cRestartCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RestartCommand),
      FObjects.Run.Restart.Execute, RestartVisible),
    TAtlasDebugModule.Command(cReattachCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachCommandPlain),
      FObjects.Run.Reattach.Execute, ReattachVisible),
    TAtlasDebugModule.Command('Atlas.ReattachWhenStarted',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachWaitCommand),
      FObjects.Run.Reattach.WaitForStart, ReattachVisible)];
end;

function TAtlasDebugLaunchShell.LaunchGroupCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    TAtlasDebugModule.Command(cLaunchGroupsCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandWindow),
      FObjects.Run.LaunchGroups.ShowWindow, LaunchGroupsVisible),
    TAtlasDebugModule.Command(cLaunchRunCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandRun),
      FObjects.Run.LaunchGroups.RunActive, LaunchGroupsVisible),
    TAtlasDebugModule.Command(cLaunchStopCommand,
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandStop),
      FObjects.Run.LaunchGroups.StopAll, LaunchGroupsVisible)];
end;

function TAtlasDebugLaunchShell.TryRestart: Boolean;
begin
  Result := RestartVisible and FObjects.Run.Restart.Started;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Run.Restart.Execute);
  end;
end;

/// <summary>Taste von „Erneut anhängen“ (#2171); 0, solange debug.reattach aus ist.</summary>
function ReattachKey: TShortCut;
begin
  Result := 0;
  if ReattachVisible then
  begin
    Result := TShortCut(TAtlasDebuggerSettings.Shared.DebugReattachKey);
  end;
end;

{ TAtlasDebugLaunchShell }

function TAtlasDebugLaunchShell.TryReattach: Boolean;
begin
  Result := ReattachVisible and FObjects.Run.Reattach.Started;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Run.Reattach.Execute);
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

{ TAtlasDebugLaunchShell }

function TAtlasDebugLaunchShell.TryLaunchRun: Boolean;
begin
  Result := FObjects.Run.LaunchGroups.TryRun;
end;

function TAtlasDebugLaunchShell.TryLaunchStop: Boolean;
begin
  Result := FObjects.Run.LaunchGroups.TryStop;
end;

function TAtlasDebugLaunchShell.LaunchKeys: TArray<TAtlasModuleKey>;
begin
  Result := [
    ModuleKey(cRestartCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.RestartCommand),
      ShortCut(VK_F2, [ssCtrl, ssShift]), TryRestart),
    ModuleKey(cReattachCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.ReattachCommandPlain),
      ReattachKey, TryReattach),
    ModuleKey(cLaunchRunCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandRun),
      LaunchKey(VK_F9, []), TryLaunchRun),
    ModuleKey(cLaunchStopCommand, TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.LaunchCommandStop),
      LaunchKey(VK_F2, [ssCtrl]), TryLaunchStop)];
end;

procedure TAtlasDebugLaunchShell.LaunchThemeChanged;
begin
  FObjects.Run.Restart.ThemeChanged;
  FObjects.Run.LaunchGroups.ThemeChanged;
end;

end.
