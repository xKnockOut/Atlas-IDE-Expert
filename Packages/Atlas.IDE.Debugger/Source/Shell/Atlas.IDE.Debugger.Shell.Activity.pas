/// <summary>Modul Debugger: die Atlas-Debugfenster als Einträge der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Debugger, Teil der Komposition: die Atlas-Debugfenster als Einträge der Aktivitätsleisten (#3055).
/// Atlas.IDE.Debugger.Shell.Composition meldet sie über den Scope des Moduls an. „Variablen“ (Kennung atlas.debug,
/// Text „Ausführen und Debuggen“), Aufrufstapel, Haltepunkte und Ereignisprotokoll stehen ohne Wahl des Nutzers nur
/// im Kontext Debugger in der Leiste; Auswerten, Exceptions, Lecks, Speicher, Parallele Stacks, Profiler und
/// Schrittfilter sind in jedem Kontext nur wählbar (Menü „Anpassen“ der Leiste).</remarks>
unit Atlas.IDE.Debugger.Shell.Activity;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Die Debugfenster als Einträge der Aktivitätsleisten über AScope anmelden.</summary>
procedure ProvideDebugActivities(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow,
  Atlas.IDE.Debugger.Debug.Hosting.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointList,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Leaks,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTimeline,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilter,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterWindow;

const
  // Codepunkte in Segoe Fluent Icons / Segoe MDL2 Assets.
  cGlyphDebug = $EBE8;
  cGlyphCallStack = $E81E;
  cGlyphBreakpoints = $E7C1;
  cGlyphEventLog = $E81C;
  cGlyphEvaluate = $E8EF;
  cGlyphExceptions = $E7BA;
  cGlyphLeaks = $EA39;
  cGlyphMemory = $E950;
  cGlyphParallelStacks = $E8A9;
  cGlyphProfiler = $E9D9;
  cGlyphStepFilter = $E71C;
  /// <summary>Linke Leiste vor Tests und „Atlas-Prüfung“; die übrigen dahinter bzw. rechts.</summary>
  cOrderDebug = 50;
  cOrderCallStack = 52;
  cOrderBreakpoints = 54;
  cOrderEventLog = 60;
  cOrderMore = 70;

/// <summary>Kontexte, in denen ein Debugfenster ohne Wahl des Nutzers ausgeblendet ist.</summary>
function OutsideDebugger: TAtlasActivityContexts;
begin
  Result := [TAtlasActivityContext.Designer, TAtlasActivityContext.Editor];
end;

function Everywhere: TAtlasActivityContexts;
begin
  Result := [TAtlasActivityContext.Designer, TAtlasActivityContext.Editor, TAtlasActivityContext.Debugger];
end;

/// <summary>Teile mit Info; Fensterfunktionen setzt der Aufrufer.</summary>
function NewParts(const AId: string; ATextId: TAtlasDebugCommandsTextId; AGlyph: Integer; ASide: TAtlasActivitySide;
  AOrder: Integer; AHiddenIn: TAtlasActivityContexts): TAtlasActivityItemParts;
begin
  Result := Default(TAtlasActivityItemParts);
  Result.Info := TAtlasActivityItem.NewInfo(AId, TAtlasDebugCommandsStrings.Text(ATextId), AGlyph, ASide, AOrder);
  Result.Info.HiddenIn := AHiddenIn;
end;

procedure Provide(const AScope: IAtlasModuleScope; const AParts: TAtlasActivityItemParts);
var
  mItem: IAtlasActivityItem;
begin
  mItem := TAtlasActivityItem.Create(AParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

/// <summary>Auswerten hat zwei ShowWindow; die Fassung ohne Ausdruck als eigene Routine.</summary>
procedure ShowEvaluate;
begin
  TAtlasIdeDebugEvaluate.ShowWindow;
end;

/// <summary>Variablen, Aufrufstapel, Haltepunkte und Ereignisprotokoll: ohne Wahl nur im Kontext Debugger.
/// </summary>
procedure ProvideDebuggerContext(const AScope: IAtlasModuleScope);
const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := NewParts('atlas.debug', TAtlasDebugCommandsTextId.ActivityDebug, cGlyphDebug, cLeft, cOrderDebug,
    OutsideDebugger);
  mParts.IsShown := TAtlasIdeDebugVariablesWindow.Visible;
  mParts.Show := TAtlasIdeDebugVariables.ShowWindow;
  mParts.Hide := TAtlasIdeDebugVariablesWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugVariablesWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.callStack', TAtlasDebugCommandsTextId.ActivityCallStack, cGlyphCallStack, cLeft,
    cOrderCallStack, OutsideDebugger);
  mParts.IsShown := TAtlasIdeDebugCallStackWindow.Visible;
  mParts.Show := TAtlasIdeDebugCallStack.ShowWindow;
  mParts.Hide := TAtlasIdeDebugCallStackWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugCallStackWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.breakpoints', TAtlasDebugCommandsTextId.ActivityBreakpoints, cGlyphBreakpoints,
    cLeft, cOrderBreakpoints, OutsideDebugger);
  mParts.IsShown := TAtlasIdeDebugBreakpointsWindow.Visible;
  mParts.Show := TAtlasIdeDebugBreakpointList.ShowWindow;
  mParts.Hide := TAtlasIdeDebugBreakpointsWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugBreakpointsWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.eventLog', TAtlasDebugCommandsTextId.ActivityEventLog, cGlyphEventLog, cRight,
    cOrderEventLog, OutsideDebugger);
  mParts.IsShown := TAtlasIdeDebugEventLogWindow.Visible;
  mParts.Show := TAtlasIdeDebugEventLog.ShowWindow;
  mParts.Hide := TAtlasIdeDebugEventLogWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugEventLogWindow.DockTo;
  Provide(AScope, mParts);
end;

/// <summary>Auswerten, Exceptions, Lecks, Speicher, Parallele Stacks, Profiler und Schrittfilter: rechts, in jedem
/// Kontext nur wählbar.</summary>
procedure ProvideOnRequest(const AScope: IAtlasModuleScope);
const
  cRight = TAtlasActivitySide.Right;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := NewParts('atlas.debug.evaluate', TAtlasDebugCommandsTextId.ActivityEvaluate, cGlyphEvaluate, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugEvaluateWindow.Visible;
  mParts.Show := ShowEvaluate;
  mParts.Hide := TAtlasIdeDebugEvaluateWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugEvaluateWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.exceptions', TAtlasDebugCommandsTextId.ActivityExceptions, cGlyphExceptions,
    cRight, cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugExceptionsWindow.Visible;
  mParts.Show := TAtlasIdeDebugExceptions.ShowWindow;
  mParts.Hide := TAtlasIdeDebugExceptionsWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugExceptionsWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.leaks', TAtlasDebugCommandsTextId.ActivityLeaks, cGlyphLeaks, cRight, cOrderMore,
    Everywhere);
  mParts.IsShown := TAtlasIdeDebugLeaksWindow.Visible;
  mParts.Show := TAtlasIdeDebugLeaks.ShowWindow;
  mParts.Hide := TAtlasIdeDebugLeaksWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugLeaksWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.memory', TAtlasDebugCommandsTextId.ActivityMemory, cGlyphMemory, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugMemoryWindow.Visible;
  mParts.Show := TAtlasIdeDebugMemoryTimeline.ShowWindow;
  mParts.Hide := TAtlasIdeDebugMemoryWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugMemoryWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.parallelStacks', TAtlasDebugCommandsTextId.ActivityParallelStacks,
    cGlyphParallelStacks, cRight, cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugParallelStacksWindow.Visible;
  mParts.Show := TAtlasIdeDebugParallelStacks.ShowWindow;
  mParts.Hide := TAtlasIdeDebugParallelStacksWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugParallelStacksWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.profiler', TAtlasDebugCommandsTextId.ActivityProfiler, cGlyphProfiler, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugProfileWindow.Visible;
  mParts.Show := TAtlasIdeDebugProfiler.ShowWindow;
  mParts.Hide := TAtlasIdeDebugProfileWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugProfileWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.stepFilter', TAtlasDebugCommandsTextId.ActivityStepFilter, cGlyphStepFilter,
    cRight, cOrderMore, Everywhere);
  mParts.IsShown := TAtlasIdeDebugStepFilterWindow.Visible;
  mParts.Show := TAtlasIdeDebugStepFilter.ShowWindow;
  mParts.Hide := TAtlasIdeDebugStepFilterWindow.Hide;
  mParts.DockTo := TAtlasIdeDebugStepFilterWindow.DockTo;
  Provide(AScope, mParts);
end;

procedure ProvideDebugActivities(const AScope: IAtlasModuleScope);
begin
  ProvideDebuggerContext(AScope);
  ProvideOnRequest(AScope);
end;

end.
