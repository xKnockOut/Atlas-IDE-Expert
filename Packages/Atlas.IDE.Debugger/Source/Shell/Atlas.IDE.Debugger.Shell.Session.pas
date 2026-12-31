/// <summary>Modul Debugger, Teil der Komposition: die Teile, die der Debug-Sitzung zuhören.</summary>
/// <remarks>
/// Modul Debugger (#1455), Teil der Komposition: die Teile der Feature-Tabelle, die der Debug-Sitzung zuhören, in
/// zwei Gruppen nach ihrer Stelle in der Startreihenfolge:
///   - DebugExceptionParts: Exception-Verlauf (#517), nur eigener Code (#578) und Exception-Leiste (#783).
///   - DebugThreadParts: Threads beim Halt: „Was wartet worauf?“ (#587), „Parallele Aufrufstapel“ (#837) und
///     „Threads im Quelltext“ (#852) samt Schicht der Rinne (ProvideDebugThreadLayers) und die Herkunft eingereihter
///     Methoden (#859, experimentell), dazu das Fenster „Atlas-Aufrufstapel“ (#843) aus
///     Atlas.IDE.Debugger.Shell.CallStack.
///   - DebugLeakParts: Leckbericht am Ende der Debug-Sitzung und Fenster „Atlas-Lecks“ (#1875); Serverantworten
///     über den Scope des Moduls.
/// Dazu die Befehle beider, die Atlas.IDE.Debugger.Shell.Composition in seine Befehle aufnimmt, das Fenster
/// „Exception-Regeln“ (#838) und das Thema des Fensters. Atlas.IDE.Debugger.Shell.Composition stellt die Teile über den
/// Scope des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Session;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Exception-Verlauf, nur eigener Code und Exception-Leiste.</summary>
function DebugExceptionParts: TArray<IAtlasFeaturePart>;
/// <summary>Befehl Atlas.DebugExceptionRules: Fenster „Exception-Regeln“ (#838).</summary>
procedure ShowDebugExceptionRules;
/// <summary>Befehl „Exception-Regeln“ zeigen? (mit dem Verlauf und einer der beiden Regelarten)</summary>
function DebugExceptionRulesVisible: Boolean;
/// <summary>Teile für die Threads eines angehaltenen Programms; Serverantworten des Aufrufstapels über
/// AScope.</summary>
function DebugThreadParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
/// <summary>Befehl Atlas.DebugDeadlocks: Was wartet worauf? (#587).</summary>
procedure RunDebugDeadlocks;
/// <summary>Befehl „Was wartet worauf?“ zeigen? (debug.deadlocks)</summary>
function DebugDeadlocksVisible: Boolean;
/// <summary>Befehl Atlas.DebugParallelStacks: Fenster „Parallele Aufrufstapel“ (#837).</summary>
procedure ShowDebugParallelStacks;
/// <summary>Befehl „Parallele Aufrufstapel“ zeigen? (debug.parallelStacks)</summary>
function DebugParallelStacksVisible: Boolean;
/// <summary>Befehl Atlas.DebugParallelWatch: Fenster „Parallel auswerten“ (#866).</summary>
procedure ShowDebugParallelWatch;
/// <summary>Befehl „Parallel auswerten“ zeigen? (debug.parallelWatch)</summary>
function DebugParallelWatchVisible: Boolean;
/// <summary>Text des Befehls Atlas.DebugParallelWatch.</summary>
function DebugParallelWatchCommandText: string;
/// <summary>Teil „DebugLeakReport“ (#1875); Serverantworten über AScope.</summary>
function DebugLeakParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
/// <summary>Befehl Atlas.DebugLeaks: Fenster „Atlas-Lecks“ mit dem letzten Bericht.</summary>
procedure ShowDebugLeaks;
/// <summary>Befehl „Atlas-Lecks“ zeigen? (debug.leakReport)</summary>
function DebugLeaksVisible: Boolean;
/// <summary>Text des Befehls Atlas.DebugLeaks.</summary>
function DebugLeaksCommandText: string;
/// <summary>Nach einem Wechsel des IDE-Themas (Parallele Aufrufstapel, Parallel auswerten, Atlas-Aufrufstapel,
/// Atlas-Lecks).</summary>
procedure DebugThreadsThemeChanged;
/// <summary>Befehle „Thread markieren“, „einfrieren“, „auftauen“, „Alle auftauen“ (#852) und
/// „Atlas-Aufrufstapel“ (#843).</summary>
function DebugThreadCommands: TArray<TAtlasModuleCommand>;
/// <summary>Schicht der Rinne für die Threads im Quelltext (#852) über den Scope des Moduls.</summary>
procedure ProvideDebugThreadLayers(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Hosting.OwnCode,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Hosting.KnownErrors,
  Atlas.IDE.Debugger.Debug.Hosting.Deadlocks,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatch,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Debugger.Shell.ThreadsGutter,
  Atlas.IDE.Debugger.Debug.Hosting.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Hosting.Leaks,
  Atlas.IDE.Debugger.Shell.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatchTexts,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts;

{ Dienste von Base }

function NotMinimal(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

function DebugExceptionBarVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionHistory and
    TAtlasDebuggerSettings.Current.DebugExceptionBanner;
end;

function DebugDeadlocksVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugDeadlocks;
end;

procedure RunDebugDeadlocks;
begin
  TAtlasIdeDebugDeadlocks.Run;
end;

function DebugParallelStacksVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugParallelStacks;
end;

procedure ShowDebugParallelStacks;
begin
  TAtlasIdeDebugParallelStacks.ShowWindow;
end;

function DebugParallelWatchVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugParallelWatch;
end;

procedure ShowDebugParallelWatch;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugParallelWatch.ShowWindow);
end;

function DebugParallelWatchCommandText: string;
begin
  Result := TAtlasParallelWatchStrings.Text(TAtlasParallelWatchTextId.ParallelWatchCommand);
end;

procedure DebugThreadsThemeChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugParallelStacks.ThemeChanged);
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugParallelWatch.ThemeChanged);
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugLeaks.ThemeChanged);
  CallStackThemeChanged;
end;

procedure ShowDebugLeaks;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugLeaks.ShowWindow);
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

procedure StartDebugExceptions;
begin
  TAtlasIdeDebugExceptions.Start(TAtlasIdeHost.Messages());
end;

procedure StartDebugOwnCode;
begin
  TAtlasIdeDebugOwnCode.Start(TAtlasIdeHost.Messages());
end;

procedure StartDebugExceptionBar;
begin
  TAtlasIdeDebugExceptionBar.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
  // Bekannte Fehler aus dem Tracker (#2460) zeigt die Leiste; ohne Tracker-Modul bleibt sie leer.
  TAtlasIdeDebugKnownErrors.Start;
end;

procedure ReleaseDebugExceptionBar;
begin
  TAtlasIdeDebugKnownErrors.Release;
  TAtlasIdeDebugExceptionBar.Release;
end;

procedure StartDebugDeadlocks;
begin
  TAtlasIdeDebugDeadlocks.Start(TAtlasIdeHost.Messages());
end;

procedure StartDebugThreadsInSource;
begin
  TAtlasIdeDebugThreadsInSource.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
end;

procedure StartDebugAsyncOrigin;
begin
  TAtlasIdeDebugAsyncOrigin.Start(TAtlasIdeHost.Messages(), TAtlasStatusRegistry.Default);
end;

{ Threads im Quelltext (#852) }

function DebugThreadsInSourceVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugThreadsInSource and TAtlasIdeDebugThreadsInSource.Started;
end;

function DebugThreadFreezeVisible: Boolean;
begin
  Result := DebugThreadsInSourceVisible and TAtlasIdeDebugThreadsInSource.FreezeAvailable;
end;

function DebugThreadsFrozenVisible: Boolean;
begin
  Result := DebugThreadsInSourceVisible and TAtlasIdeDebugThreadsInSource.AnyFrozen;
end;

procedure ShowDebugExceptionRules;
begin
  TAtlasIdeExceptionRules.ShowWindow;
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
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasDebugCommandsStrings.Text(ACaption);
  Result.Run :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, ARun);
    end;
  Result.Visible := AVisible;
end;

function DebugThreadCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    ThreadCommand('Atlas.DebugThreadFlag', TAtlasDebugCommandsTextId.ThreadMarksFlagCommand,
      TAtlasIdeDebugThreadsInSource.FlagAtLine, DebugThreadsInSourceVisible),
    // Einfrieren nur mit debug.threadFreeze (experimentell); Auftauen, solange ein Thread eingefroren ist.
    ThreadCommand('Atlas.DebugThreadFreeze', TAtlasDebugCommandsTextId.ThreadMarksFreezeCommand,
      TAtlasIdeDebugThreadsInSource.FreezeAtLine, DebugThreadFreezeVisible),
    ThreadCommand('Atlas.DebugThreadThaw', TAtlasDebugCommandsTextId.ThreadMarksThawCommand,
      TAtlasIdeDebugThreadsInSource.ThawAtLine, DebugThreadsFrozenVisible),
    ThreadCommand('Atlas.DebugThreadsThawAll', TAtlasDebugCommandsTextId.ThreadMarksThawAllCommand,
      TAtlasIdeDebugThreadsInSource.ThawAll, DebugThreadsFrozenVisible)];
  Result := Result + CallStackCommands;
end;

procedure ProvideDebugThreadLayers(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasGutterLayer, TAtlasIdeDebugThreadsGutter.Create as IAtlasGutterLayer);
end;

{ Teile der Feature-Tabelle }

/// <summary>Exception-Verlauf, nur eigener Code und Exception-Leiste.</summary>
function DebugExceptionParts: TArray<IAtlasFeaturePart>;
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
        Result := TAtlasIdeDebugExceptions.Started;
      end, StartDebugExceptions, TAtlasIdeDebugExceptions.Release),
    // Nur eigener Code (#578): Zuhörer der Debug-Sitzung und Haken an „Einzelne Anweisung“ (F7).
    TAtlasFeaturePart.When('DebugOwnCode',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugJustMyCode;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugOwnCode.Started;
      end, StartDebugOwnCode, TAtlasIdeDebugOwnCode.Release),
    // Exception-Leiste (#783): baut auf dem Exception-Verlauf auf; aus = Dialog der IDE unverändert.
    TAtlasFeaturePart.When('DebugExceptionBar',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and DebugExceptionBarVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugExceptionBar.Started;
      end, StartDebugExceptionBar, ReleaseDebugExceptionBar)]
end;

function DebugThreadParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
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
        Result := TAtlasIdeDebugDeadlocks.Started;
      end, StartDebugDeadlocks, TAtlasIdeDebugDeadlocks.Release),
    // Parallele Aufrufstapel (#837): Zuhörer der Debug-Sitzung und Fenster; aus = weder Fenster noch Menüpunkt.
    TAtlasFeaturePart.When('DebugParallelStacks',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugParallelStacks;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugParallelStacks.Started;
      end, TAtlasIdeDebugParallelStacks.Start, TAtlasIdeDebugParallelStacks.Release),
    // Parallel auswerten (#866): Zuhörer der Debug-Sitzung und Fenster; aus = weder Fenster noch Menüpunkt.
    TAtlasFeaturePart.When('DebugParallelWatch',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerSettings.Current.DebugParallelWatch;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugParallelWatch.Started;
      end, TAtlasIdeDebugParallelWatch.Start, TAtlasIdeDebugParallelWatch.Release),
    // Threads im Quelltext (#852): Zuhörer der Debug-Sitzung; Release taut alle eingefrorenen Threads auf.
    TAtlasFeaturePart.When('DebugThreadsInSource',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugThreadsInSource;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugThreadsInSource.Started;
      end, StartDebugThreadsInSource, TAtlasIdeDebugThreadsInSource.Release),
    // Herkunft eingereihter Methoden (#859, experimentell): Haltepunkte an den Aufrufstellen; Release entfernt sie.
    TAtlasFeaturePart.When('DebugAsyncOrigin',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and TAtlasDebuggerShellSettings.Current.DebugAsyncOrigin;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugAsyncOrigin.Started;
      end, StartDebugAsyncOrigin, TAtlasIdeDebugAsyncOrigin.Release)];
  Result := Result + CallStackParts(AScope);
end;

{ Leckbericht (#1875) }

/// <summary>Start mit dem Scope; eigene Routine, damit die Methodenreferenz nur AScope festhält.</summary>
function LeakStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeDebugLeaks.Start(AScope, TAtlasIdeHost.Messages());
    end;
end;

function DebugLeakParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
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
        Result := TAtlasIdeDebugLeaks.Started;
      end, LeakStarter(AScope), TAtlasIdeDebugLeaks.Release)];
end;

end.
