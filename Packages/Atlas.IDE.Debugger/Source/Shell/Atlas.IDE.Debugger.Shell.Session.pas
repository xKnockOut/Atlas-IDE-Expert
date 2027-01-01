/// <summary>Modul Debugger, Teil der Komposition: die Teile, die der Debug-Sitzung zuhören.</summary>
/// <remarks>
/// Modul Debugger (#1455), Teil der Komposition: die Teile der Feature-Tabelle, die der Debug-Sitzung zuhören, in
/// drei Gruppen nach ihrer Stelle in der Startreihenfolge:
///   - DebugExceptionParts: Exception-Verlauf (#517), nur eigener Code (#578) und Exception-Leiste (#783).
///   - DebugThreadParts: Threads beim Halt: „Was wartet worauf?“ (#587), „Parallele Aufrufstapel“ (#837),
///     „Parallel auswerten“ (#866) und „Threads im Quelltext“ (#852) samt Schicht der Rinne
///     (ProvideDebugThreadLayers) und die Herkunft eingereihter Methoden (#859, experimentell), dazu das Fenster
///     „Atlas-Aufrufstapel“ (#843) aus Atlas.IDE.Debugger.Shell.CallStack.
///   - DebugLeakParts: Leckbericht am Ende der Debug-Sitzung und Fenster „Atlas-Lecks“ (#1875); Serverantworten
///     über den Scope des Moduls.
/// Dazu die Befehle der Gruppen, die Atlas.IDE.Debugger.Shell.Composition in seine Befehle aufnimmt, das Fenster
/// „Exception-Regeln“ (#838) und das Thema des Fensters. Atlas.IDE.Debugger.Shell.Composition stellt die Teile über den
/// Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Session;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects,
  Atlas.IDE.Debugger.Shell.CallStack;

type
  /// <summary>Teile und Befehle, die der Debug-Sitzung zuhören.</summary>
  TAtlasDebugSessionShell = class
  private
    FObjects: TAtlasDebugObjects;
    FCallStack: TAtlasDebugCallStackShell;
    /// <summary>Start des Exception-Verlaufs (#517).</summary>
    procedure StartDebugExceptions;
    /// <summary>Start von „Nur eigener Code“ (#578).</summary>
    procedure StartDebugOwnCode;
    /// <summary>Start der Exception-Leiste (#783) mit den bekannten Fehlern (#2460).</summary>
    procedure StartDebugExceptionBar;
    /// <summary>Ende der Exception-Leiste und der bekannten Fehler.</summary>
    procedure ReleaseDebugExceptionBar;
    /// <summary>Start von „Was wartet worauf?“ (#587).</summary>
    procedure StartDebugDeadlocks;
    /// <summary>Start der Threads im Quelltext (#852).</summary>
    procedure StartDebugThreadsInSource;
    /// <summary>Start der Herkunft eingereihter Methoden (#859).</summary>
    procedure StartDebugAsyncOrigin;
    /// <summary>Läuft „Threads im Quelltext“ (#852)?</summary>
    function DebugThreadsInSourceVisible: Boolean;
    /// <summary>Darf Atlas Threads einfrieren?</summary>
    function DebugThreadFreezeVisible: Boolean;
    /// <summary>Ist ein Thread eingefroren?</summary>
    function DebugThreadsFrozenVisible: Boolean;
    /// <summary>Start mit dem Scope; eigene Routine, damit die Methodenreferenz nur AScope festhält.</summary>
    function LeakStarter(const AScope: IAtlasModuleScope): TProc;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    destructor Destroy; override;
    /// <summary>Exception-Verlauf, nur eigener Code und Exception-Leiste.</summary>
    function DebugExceptionParts: TArray<IAtlasFeaturePart>;
    /// <summary>Befehl Atlas.DebugExceptionRules: Fenster „Exception-Regeln“ (#838).</summary>
    procedure ShowDebugExceptionRules;
    /// <summary>Teile für die Threads eines angehaltenen Programms; Serverantworten des Aufrufstapels über
    /// AScope.</summary>
    function DebugThreadParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
    /// <summary>Befehl Atlas.DebugDeadlocks: Was wartet worauf? (#587).</summary>
    procedure RunDebugDeadlocks;
    /// <summary>Befehl Atlas.DebugParallelStacks: Fenster „Parallele Aufrufstapel“ (#837).</summary>
    procedure ShowDebugParallelStacks;
    /// <summary>Befehl Atlas.DebugParallelWatch: Fenster „Parallel auswerten“ (#866).</summary>
    procedure ShowDebugParallelWatch;
    /// <summary>Teil „DebugLeakReport“ (#1875); Serverantworten über AScope.</summary>
    function DebugLeakParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
    /// <summary>Befehl Atlas.DebugLeaks: Fenster „Atlas-Lecks“ mit dem letzten Bericht.</summary>
    procedure ShowDebugLeaks;
    /// <summary>Nach einem Wechsel des IDE-Themas (Parallele Aufrufstapel, Parallel auswerten, Atlas-Aufrufstapel,
    /// Atlas-Lecks).</summary>
    procedure DebugThreadsThemeChanged;
    /// <summary>Befehle „Thread markieren“, „einfrieren“, „auftauen“, „Alle auftauen“ (#852) und
    /// „Atlas-Aufrufstapel“ (#843).</summary>
    function DebugThreadCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Schicht der Rinne für die Threads im Quelltext (#852) über den Scope des Moduls.</summary>
    procedure ProvideDebugThreadLayers(const AScope: IAtlasModuleScope);
  end;

/// <summary>Zeigt Atlas die Exception-Leiste? (debug.exceptionHistory und debug.exceptionBanner)</summary>
function DebugExceptionBarVisible: Boolean;
/// <summary>Befehl „Exception-Regeln“ zeigen? (mit dem Verlauf und einer der beiden Regelarten)</summary>
function DebugExceptionRulesVisible: Boolean;
/// <summary>Befehl „Was wartet worauf?“ zeigen? (debug.deadlocks)</summary>
function DebugDeadlocksVisible: Boolean;
/// <summary>Befehl „Parallele Aufrufstapel“ zeigen? (debug.parallelStacks)</summary>
function DebugParallelStacksVisible: Boolean;
/// <summary>Befehl „Parallel auswerten“ zeigen? (debug.parallelWatch)</summary>
function DebugParallelWatchVisible: Boolean;
/// <summary>Text des Befehls Atlas.DebugParallelWatch.</summary>
function DebugParallelWatchCommandText: string;
/// <summary>Befehl „Atlas-Lecks“ zeigen? (debug.leakReport)</summary>
function DebugLeaksVisible: Boolean;
/// <summary>Text des Befehls Atlas.DebugLeaks.</summary>
function DebugLeaksCommandText: string;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Adapters.Module,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchTexts,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts;

function DebugExceptionBarVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionHistory and
    TAtlasDebuggerSettings.Current.DebugExceptionBanner;
end;

function DebugDeadlocksVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugDeadlocks;
end;

{ TAtlasDebugSessionShell }

constructor TAtlasDebugSessionShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
  FCallStack := TAtlasDebugCallStackShell.Create(AObjects);
end;

destructor TAtlasDebugSessionShell.Destroy;
begin
  FCallStack.Free;
  inherited Destroy;
end;

procedure TAtlasDebugSessionShell.RunDebugDeadlocks;
begin
  FObjects.Stops.Deadlocks.Run;
end;

function DebugParallelStacksVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugParallelStacks;
end;

{ TAtlasDebugSessionShell }

procedure TAtlasDebugSessionShell.ShowDebugParallelStacks;
begin
  FObjects.Stops.ParallelStacks.ShowWindow;
end;

function DebugParallelWatchVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugParallelWatch;
end;

{ TAtlasDebugSessionShell }

procedure TAtlasDebugSessionShell.ShowDebugParallelWatch;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Stops.ParallelWatch.ShowWindow);
end;

function DebugParallelWatchCommandText: string;
begin
  Result := TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.ParallelWatchCommand);
end;

{ TAtlasDebugSessionShell }

procedure TAtlasDebugSessionShell.DebugThreadsThemeChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Stops.ParallelStacks.ThemeChanged);
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Stops.ParallelWatch.ThemeChanged);
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Run.Leaks.ThemeChanged);
  FCallStack.CallStackThemeChanged;
end;

procedure TAtlasDebugSessionShell.ShowDebugLeaks;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Run.Leaks.ShowWindow);
end;

function DebugLeaksVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugLeakReport;
end;

function DebugLeaksCommandText: string;
begin
  Result := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksCommand);
end;

{ Start der Teile }

{ TAtlasDebugSessionShell }

procedure TAtlasDebugSessionShell.StartDebugExceptions;
begin
  FObjects.Stops.Exceptions.Start(TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugSessionShell.StartDebugOwnCode;
begin
  FObjects.Stops.OwnCode.Start(TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugSessionShell.StartDebugExceptionBar;
begin
  FObjects.Stops.ExceptionBar.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
  // Bekannte Fehler aus dem Tracker (#2460) zeigt die Leiste; ohne Tracker-Modul bleibt sie leer.
  FObjects.Stops.KnownErrors.Start;
end;

procedure TAtlasDebugSessionShell.ReleaseDebugExceptionBar;
begin
  FObjects.Stops.KnownErrors.Release;
  FObjects.Stops.ExceptionBar.Release;
end;

procedure TAtlasDebugSessionShell.StartDebugDeadlocks;
begin
  FObjects.Stops.Deadlocks.Start(TAtlasIdeHost.Messages());
end;

procedure TAtlasDebugSessionShell.StartDebugThreadsInSource;
begin
  FObjects.Stops.ThreadsInSource.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
end;

procedure TAtlasDebugSessionShell.StartDebugAsyncOrigin;
begin
  FObjects.Stops.AsyncOrigin.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
end;

{ Threads im Quelltext (#852) }

function TAtlasDebugSessionShell.DebugThreadsInSourceVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugThreadsInSource and FObjects.Stops.ThreadsInSource.Started;
end;

function TAtlasDebugSessionShell.DebugThreadFreezeVisible: Boolean;
begin
  Result := DebugThreadsInSourceVisible and FObjects.Stops.ThreadsInSource.FreezeAvailable;
end;

function TAtlasDebugSessionShell.DebugThreadsFrozenVisible: Boolean;
begin
  Result := DebugThreadsInSourceVisible and FObjects.Stops.ThreadsInSource.AnyFrozen;
end;

procedure TAtlasDebugSessionShell.ShowDebugExceptionRules;
begin
  FObjects.Stops.ExceptionRules.ShowWindow;
end;

function DebugExceptionRulesVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionHistory and
    (TAtlasDebuggerSettings.Current.DebugExceptionRules or
    TAtlasDebuggerSettings.Current.DebugExceptionMessageRules);
end;

/// <summary>Befehl, dessen Ausführung über TAtlasFeature.Debugger gesichert ist.</summary>
function ThreadCommand(const AId: string; ACaption: TAtlasDebugCommandsTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasDebugModule.Command(AId, TAtlasDebugCommandsStrings.Text(ACaption), ARun, AVisible);
end;

{ TAtlasDebugSessionShell }

function TAtlasDebugSessionShell.DebugThreadCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    ThreadCommand('Atlas.DebugThreadFlag', TAtlasDebugCommandsTextId.ThreadMarksFlagCommand,
      FObjects.Stops.ThreadsInSource.FlagAtLine, DebugThreadsInSourceVisible),
    // Einfrieren nur mit debug.threadFreeze (experimentell); Auftauen, solange ein Thread eingefroren ist.
    ThreadCommand('Atlas.DebugThreadFreeze', TAtlasDebugCommandsTextId.ThreadMarksFreezeCommand,
      FObjects.Stops.ThreadsInSource.FreezeAtLine, DebugThreadFreezeVisible),
    ThreadCommand('Atlas.DebugThreadThaw', TAtlasDebugCommandsTextId.ThreadMarksThawCommand,
      FObjects.Stops.ThreadsInSource.ThawAtLine, DebugThreadsFrozenVisible),
    ThreadCommand('Atlas.DebugThreadsThawAll', TAtlasDebugCommandsTextId.ThreadMarksThawAllCommand,
      FObjects.Stops.ThreadsInSource.ThawAll, DebugThreadsFrozenVisible)];
  Result := Result + FCallStack.CallStackCommands;
end;

procedure TAtlasDebugSessionShell.ProvideDebugThreadLayers(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer,
    TAtlasIdeDebugThreadsGutter.Create(FObjects.Context, FObjects.Stops.ThreadsInSource) as IAtlasGutterLayer);
end;

{ Teile der Feature-Tabelle }

function TAtlasDebugSessionShell.DebugExceptionParts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Exception-Verlauf (#517): Zuhörer der Debug-Sitzung; aus = kein Notifier beim Debugger.
    TAtlasFeaturePart.When('DebugExceptions',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugExceptionHistory;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.Exceptions.Started;
      end, StartDebugExceptions, FObjects.Stops.Exceptions.Release),
    // Nur eigener Code (#578): Zuhörer der Debug-Sitzung und Haken an „Einzelne Anweisung“ (F7).
    TAtlasFeaturePart.When('DebugOwnCode',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugJustMyCode;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.OwnCode.Started;
      end, StartDebugOwnCode, FObjects.Stops.OwnCode.Release),
    // Exception-Leiste (#783): baut auf dem Exception-Verlauf auf; aus = Dialog der IDE unverändert.
    TAtlasFeaturePart.When('DebugExceptionBar',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and DebugExceptionBarVisible;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.ExceptionBar.Started;
      end, StartDebugExceptionBar, ReleaseDebugExceptionBar)]
end;

function TAtlasDebugSessionShell.DebugThreadParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Was wartet worauf? (#587): Zeitgeber für nachgelieferte Stapel (LLDB) und die Liste im Ergebnisfenster.
    TAtlasFeaturePart.When('DebugDeadlocks',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugDeadlocks;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.Deadlocks.Started;
      end, StartDebugDeadlocks, FObjects.Stops.Deadlocks.Release),
    // Parallele Aufrufstapel (#837): Zuhörer der Debug-Sitzung und Fenster; aus = weder Fenster noch Menüpunkt.
    TAtlasFeaturePart.When('DebugParallelStacks',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugParallelStacks;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.ParallelStacks.Started;
      end, FObjects.Stops.ParallelStacks.Start, FObjects.Stops.ParallelStacks.Release),
    // Parallel auswerten (#866): Zuhörer der Debug-Sitzung und Fenster; aus = weder Fenster noch Menüpunkt.
    TAtlasFeaturePart.When('DebugParallelWatch',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugParallelWatch;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.ParallelWatch.Started;
      end, FObjects.Stops.ParallelWatch.Start, FObjects.Stops.ParallelWatch.Release),
    // Threads im Quelltext (#852): Zuhörer der Debug-Sitzung; Release taut alle eingefrorenen Threads auf.
    TAtlasFeaturePart.When('DebugThreadsInSource',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugThreadsInSource;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.ThreadsInSource.Started;
      end, StartDebugThreadsInSource, FObjects.Stops.ThreadsInSource.Release),
    // Herkunft eingereihter Methoden (#859, experimentell): Haltepunkte an den Aufrufstellen; Release entfernt sie.
    TAtlasFeaturePart.When('DebugAsyncOrigin',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugAsyncOrigin;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.AsyncOrigin.Started;
      end, StartDebugAsyncOrigin, FObjects.Stops.AsyncOrigin.Release)];
  Result := Result + FCallStack.CallStackParts(AScope);
end;

{ Leckbericht (#1875) }

function TAtlasDebugSessionShell.LeakStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Run.Leaks.Start(AScope, TAtlasIdeHost.Messages());
    end;
end;

function TAtlasDebugSessionShell.DebugLeakParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Leckbericht am Programmende: Zuhörer der Debug-Sitzung, Zeitgeber und Fenster; aus = nichts.
    TAtlasFeaturePart.When('DebugLeakReport',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugLeakReport;
      end,
      function: Boolean
      begin
        Result := FObjects.Run.Leaks.Started;
      end, LeakStarter(AScope), FObjects.Run.Leaks.Release)];
end;

end.
