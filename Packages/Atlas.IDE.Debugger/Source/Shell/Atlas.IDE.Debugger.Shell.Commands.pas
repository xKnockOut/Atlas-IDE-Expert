/// <summary>Eigene Befehle, Menüeinträge, Tasten und Hooks der Modulklasse des Debuggers.</summary>
/// <remarks>
/// Eigene Beiträge der Modulklasse des Debuggers (#1455, #3093): Befehle, Menüeinträge (Atlas-Menü, Ansicht › Atlas ›
/// Debuggen, Kontextmenü des Editors) und Taste von „Gezielt hineinspringen“ (#836), Schrittfilter (#850),
/// Exception-Verlauf (#517), Exception-Leiste (#783) und „Nur eigener Code“ (#578), Einstellungen und Thema, die
/// Ansicht des Editors und Werte im Tooltip (#835, #854). DebugModuleHooks hängt sie an die Beiträge der Teile; die
/// Modulklasse (Atlas.IDE.Debugger.Adapters.Module) ruft nur die Hooks und kennt kein Hosting.</remarks>
unit Atlas.IDE.Debugger.Shell.Commands;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  System.SysUtils,
  Atlas.IDE.Debugger.Adapters.Module,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Eigene Beiträge der Modulklasse.</summary>
  TAtlasDebugCommandsShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Ist „Gezielt hineinspringen“ (#836) an?</summary>
    function StepIntoTargetVisible: Boolean;
    /// <summary>Läuft der Schrittfilter (#850)?</summary>
    function StepFilterRunning: Boolean;
    /// <summary>Taste von „Gezielt hineinspringen“ unter der Sicherung des Debuggers (#493): nur im angehaltenen
    /// Zustand; sonst (und nach einem Fehler) geht die Taste an die IDE.</summary>
    function TryStepInto: Boolean;
    /// <summary>Befehl Atlas.DebugJustMyCode: „Nur eigener Code“ umschalten.</summary>
    procedure ToggleDebugJustMyCode;
    /// <summary>Eigene Befehle der Modulklasse.</summary>
    function DebugCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Eigene Tasten der Modulklasse.</summary>
    function DebugKeys: TArray<TAtlasModuleKey>;
    /// <summary>Geänderte Einstellungen an die eigenen Teile geben.</summary>
    procedure ApplyDebugSettings;
    /// <summary>Nach einem Wechsel des IDE-Themas.</summary>
    procedure DebugThemeChanged;
    /// <summary>Eine andere Ansicht des Editors ist vorn.</summary>
    procedure DebugEditorViewActivated;
    /// <summary>Text eines Werts im Tooltip: eigene Regel vor Visualisierer; '' ohne.</summary>
    function DebugHoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Beiträge der Modulklasse: eigene vor denen der Teile AParts; Einstellungen erst die der
    /// Teile.</summary>
    function DebugModuleHooks(const AParts: TAtlasDebugModuleHooks): TAtlasDebugModuleHooks;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Shell.Session;

{ TAtlasDebugCommandsShell }

constructor TAtlasDebugCommandsShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

function DebugExceptionsVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionHistory;
end;
{ TAtlasDebugCommandsShell }

function TAtlasDebugCommandsShell.StepIntoTargetVisible: Boolean;
begin
  Result := FObjects.Run.StepInto.Enabled;
end;
function TAtlasDebugCommandsShell.StepFilterRunning: Boolean;
begin
  Result := FObjects.Run.StepFilter.Started;
end;
/// <summary>Taste von „Gezielt hineinspringen“ (#836); 0, solange debug.stepIntoTarget aus ist.</summary>
function StepIntoTargetKey: Integer;
begin
  Result := 0;
  if TAtlasSettings.Current.DebugStepIntoTarget then
  begin
    Result := TAtlasSettings.Current.DebugStepIntoTargetKey;
  end;
end;
{ TAtlasDebugCommandsShell }

function TAtlasDebugCommandsShell.TryStepInto: Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      mDone := FObjects.Run.StepInto.TryRun;
    end);
  Result := mDone;
end;
procedure TAtlasDebugCommandsShell.ToggleDebugJustMyCode;
begin
  FObjects.Stops.OwnCode.ToggleSetting(TAtlasIdeHost.Messages());
end;
function TAtlasDebugCommandsShell.DebugCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Gezielt hineinspringen (#836); nur sichtbar, solange debug.stepIntoTarget an ist.
    TAtlasDebugModule.CommandWithKey('Atlas.StepIntoTarget', TAtlasDebugCommandsStrings.StepIntoTargetCommand,
      FObjects.Run.StepInto.Run,
      StepIntoTargetVisible, StepIntoTargetKey),
    // Schrittfilter (#850): Das Fenster schaltet debug.stepFilters selbst, deshalb immer sichtbar.
    TAtlasDebugModule.Command('Atlas.StepFilters',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.StepFilterWindowCommand),
      FObjects.Run.StepFilter.ShowWindow,
      nil),
    TAtlasDebugModule.Command('Atlas.StepIntoAnyway',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.StepFilterStepIntoAnywayCommand),
      FObjects.Run.StepFilter.StepIntoAnyway, StepFilterRunning),
    // Routine an der Schreibmarke in debug.stepFilters.patterns aufnehmen bzw. entfernen (#850); der Aufruf meldet,
    // was danach noch filtert.
    TAtlasDebugModule.Command('Atlas.StepFilterSkip',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.StepFilterSkipCommand),
      FObjects.Run.StepFilter.SkipAtCursor, nil),
    TAtlasDebugModule.Command('Atlas.StepFilterUnskip',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.StepFilterUnskipCommand),
      FObjects.Run.StepFilter.UnskipAtCursor,
      nil),
    // Exception-Verlauf (#517); nur sichtbar, solange debug.exceptionHistory an ist.
    TAtlasDebugModule.Command('Atlas.DebugExceptions',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugExceptionsCommand),
      FObjects.Stops.Exceptions.ShowWindow,
      DebugExceptionsVisible),
    // Nur eigener Code (#578): schaltet debug.justMyCode um, deshalb immer sichtbar.
    TAtlasDebugModule.Command('Atlas.DebugJustMyCode',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugJustMyCodeCommand),
      ToggleDebugJustMyCode, nil),
    // Exception-Leiste (#783): Dialog der IDE für die laufende Debug-Sitzung.
    TAtlasDebugModule.Command('Atlas.DebugExceptionIdeDialog',
      TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugBannerIdeDialogCommand),
      FObjects.Stops.ExceptionBar.ToggleIdeDialog, DebugExceptionBarVisible)];
end;

/// <summary>Ist ein Projekt geladen? Ohne Projekt gibt es nichts zu debuggen.</summary>
function WithProject(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.ProjectOpen;
end;
/// <summary>Eintrag im Untermenü ASection des Atlas-Menüs („-“ = Trennlinie); nur mit offenem Projekt.</summary>
function AtlasEntry(const ACommandId: string; ASection: TAtlasDebugCommandsTextId): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasDebugCommandsStrings.Text(ASection);
  Result.When := WithProject;
end;
/// <summary>Einträge AIds („-“ = Trennlinie) im Untermenü ASection des Atlas-Menüs.</summary>
function AtlasEntries(const AIds: array of string; ASection: TAtlasDebugCommandsTextId): TArray<TAtlasMenuEntry>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AIds));
  for mIndex := 0 to High(AIds) do
  begin
    Result[mIndex] := AtlasEntry(AIds[mIndex], ASection);
  end;
end;
/// <summary>Einträge im Atlas-Menü: Untermenü Debuggen (Fenster; Was wartet worauf?; Neu starten und
/// Startverbünde; Profiler; Bericht einfügen, Debug-Zustand festhalten und Datei offen halten) und Untermenü
/// Haltepunkte, je Gruppe durch Trennlinien getrennt.
/// </summary>
function AtlasMenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := AtlasEntries(['Atlas.DebugExceptions', 'Atlas.DebugEvaluate', 'Atlas.DebugVariables',
    'Atlas.DebugCallStack', 'Atlas.DebugParallelStacks', 'Atlas.DebugParallelWatch', 'Atlas.DebugEventLog',
    'Atlas.DebugLogpointValues', 'Atlas.DebugMemory', 'Atlas.DebugLeaks', 'Atlas.DebugObjectMarks', '-',
    'Atlas.DebugDeadlocks', '-', 'Atlas.DebugRestart', 'Atlas.LaunchGroups', 'Atlas.ConsoleOutput',
    'Atlas.ConsoleRunNoDebug', '-', 'Atlas.DebugProfile', 'Atlas.DebugProfileRun', 'Atlas.DebugProfileToggle', '-',
    'Atlas.RuntimeReportPaste', 'Atlas.DebugNote', 'Atlas.DebugKeepOpenedFile'],
    TAtlasDebugCommandsTextId.DebugEditorMenuGroup);
  Result := Result + AtlasEntries(['Atlas.BreakpointsWindow', 'Atlas.CheckBreakpoints', '-', 'Atlas.Logpoint',
    '-', 'Atlas.MethodBreakpoints', 'Atlas.MethodBreakpointGroups', '-', 'Atlas.BreakpointRules', '-',
    'Atlas.BreakpointSetSave', 'Atlas.BreakpointSetSwitch', '-', 'Atlas.BreakpointAnchorsOrphans',
    'Atlas.BreakpointAnchorsUndo'], TAtlasDebugCommandsTextId.MenuGroupBreakpoints);
end;
/// <summary>Fenster des Debuggers unter Ansicht › Atlas › Debuggen; anders als im Atlas-Menü auch ohne Projekt,
/// damit sich das Layout einrichten lässt.</summary>
function ViewMenuEntries: TArray<TAtlasMenuEntry>;
const
  cWindows: array[0..14] of string = ('Atlas.DebugExceptions', 'Atlas.DebugEvaluate', 'Atlas.DebugVariables',
    'Atlas.DebugCallStack', 'Atlas.DebugParallelStacks', 'Atlas.DebugParallelWatch', 'Atlas.DebugEventLog',
    'Atlas.DebugLogpointValues', 'Atlas.DebugMemory', 'Atlas.DebugLeaks', 'Atlas.DebugObjectMarks',
    'Atlas.StepFilters', 'Atlas.DebugProfile', 'Atlas.BreakpointsWindow', 'Atlas.ConsoleOutput');
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cWindows));
  for mIndex := 0 to High(cWindows) do
  begin
    Result[mIndex] := MenuEntry(cWindows[mIndex], TAtlasMenuPlace.ViewMenu);
    Result[mIndex].Section := TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.DebugEditorMenuGroup);
  end;
end;
function DebugMenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := AtlasMenuEntries + ViewMenuEntries;
  Result := Result + [
    // Kontextmenü des Editors: gezielt hineinspringen (#836) und Schrittfilter (#850).
    ContextEntry('Atlas.StepIntoTarget', WhileDebugging),
    ContextEntry('Atlas.StepFilterSkip', WhileDebugging),
    ContextEntry('Atlas.StepFilterUnskip', WhileDebugging),
    // Threads im Quelltext (#852): für die Threads an der Zeile des Rechtsklicks in die Rinne.
    ContextEntry('Atlas.DebugThreadFlag', WhileDebugging),
    ContextEntry('Atlas.DebugThreadFreeze', WhileDebugging),
    ContextEntry('Atlas.DebugThreadThaw', WhileDebugging),
    ContextEntry('Atlas.DebugThreadsThawAll', WhileDebugging)];
end;

{ TAtlasDebugCommandsShell }

function TAtlasDebugCommandsShell.DebugKeys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  // Gezielt hineinspringen (#836): nur im angehaltenen Zustand; sonst geht die Taste an die IDE weiter.
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.StepIntoTarget';
  mKey.Caption := TAtlasDebugCommandsStrings.StepIntoTargetCommand;
  mKey.Key := StepIntoTargetKey;
  mKey.Attempt :=
    function: Boolean
    begin
      Result := TryStepInto;
    end;
  Result := [mKey];
end;

procedure TAtlasDebugCommandsShell.ApplyDebugSettings;
begin
  // debug.exceptionHistory (#517).
  FObjects.Stops.Exceptions.ApplySettings;
  // debug.exceptionBanner* (#783).
  FObjects.Stops.ExceptionBar.ApplySettings;
  // debug.stepFilters* (#850): Fenster mit dem gespeicherten Stand, Treffer neuer Muster zählen.
  FObjects.Run.StepFilter.ApplySettings;
  // debug.visualizers aus: abmelden; Arten geändert: neu anmelden (#835).
  FObjects.Values.Visualizers.ApplySettings;
  // debug.displayRules aus: abmelden; an: Regeln beim nächsten Takt neu lesen (#854).
  FObjects.Values.DisplayRules.ApplySettings;
end;

procedure TAtlasDebugCommandsShell.DebugThemeChanged;
begin
  FObjects.Stops.Exceptions.ThemeChanged;
  FObjects.Stops.ExceptionBar.ThemeChanged;
  FObjects.Run.StepFilter.ThemeChanged;
end;

procedure TAtlasDebugCommandsShell.DebugEditorViewActivated;
begin
  // Gezielt hineinspringen (#836): Die Liste gehört zum Ausführungspunkt in der bisherigen Ansicht.
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Run.StepInto.Dismiss);
end;

function TAtlasDebugCommandsShell.DebugHoverValue(const AExpression: string; const ATypeChain: TArray<string>;
  const AText: string): string;
begin
  // Eigene Regel des Typs vor den Visualisierern für Bibliothekstypen (#835, #854); beide liefern '', solange ihr
  // Teil nicht läuft.
  Result := FObjects.Values.DisplayRules.HoverText(AExpression, ATypeChain);
  if Result = '' then
  begin
    Result := FObjects.Values.Visualizers.HoverText(AExpression, ATypeChain, AText);
  end;
end;

function TAtlasDebugCommandsShell.DebugModuleHooks(const AParts: TAtlasDebugModuleHooks): TAtlasDebugModuleHooks;
var
  mParts: TAtlasDebugModuleHooks;
begin
  mParts := AParts;
  Result := Default(TAtlasDebugModuleHooks);
  Result.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      // Exception-Regeln, Fenster, Threads, Lauf, Haltepunkte und Werte aus den Teilen der Composition.
      Result := DebugCommands + mParts.Commands();
    end;
  Result.MenuEntries :=
    function: TArray<TAtlasMenuEntry>
    begin
      // Ereignisprotokoll, Logpunkte, Neu starten und Laufzeitberichte (#580, #583, #872, #74), Haltepunkte und
      // Werte ändern (#868).
      Result := DebugMenuEntries + mParts.MenuEntries();
    end;
  Result.Keys :=
    function: TArray<TAtlasModuleKey>
    begin
      // Lauf, bis hier, Haltepunkte überspringen (#851), Wert ändern mit F2 (#868).
      Result := DebugKeys + mParts.Keys();
    end;
  Result.ApplySettings :=
    procedure
    begin
      // debug.breakOnNextEvent (#856), debug.explainUnavailable (#840), debug.completionInDialogs (#538),
      // debug.evaluateWindow.replaceCtrlF7 (#784), debug.memoryTimeline* (#858), debug.eventLog* (#580).
      mParts.ApplySettings();
      ApplyDebugSettings;
    end;
  Result.ThemeChanged :=
    procedure
    begin
      DebugThemeChanged;
      // Fenster „Auswerten“ (#784), „Variablen“ (#853), „Atlas: Speicher“ (#858) und die übrigen Teile.
      mParts.ThemeChanged();
    end;
  Result.EditorViewActivated := DebugEditorViewActivated;
  Result.HoverValue := DebugHoverValue;
end;

end.
