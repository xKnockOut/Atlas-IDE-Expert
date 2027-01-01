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
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Debugfenster als Einträge der Aktivitätsleisten.</summary>
  TAtlasDebugActivityShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Auswerten hat zwei ShowWindow; die Fassung ohne Ausdruck als eigene Routine.</summary>
    procedure ShowEvaluate;
    /// <summary>Variablen, Aufrufstapel, Haltepunkte und Ereignisprotokoll: ohne Wahl nur im Kontext Debugger.
    /// </summary>
    procedure ProvideDebuggerContext(const AScope: IAtlasModuleScope);
    /// <summary>Auswerten, Exceptions, Lecks, Speicher, Parallele Stacks, Profiler und Schrittfilter: rechts, in jedem
    /// Kontext nur wählbar.</summary>
    procedure ProvideOnRequest(const AScope: IAtlasModuleScope);
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Die Debugfenster als Einträge der Aktivitätsleisten über AScope anmelden.</summary>
    procedure ProvideDebugActivities(const AScope: IAtlasModuleScope);
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts;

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

{ TAtlasDebugActivityShell }

constructor TAtlasDebugActivityShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

procedure TAtlasDebugActivityShell.ShowEvaluate;
begin
  FObjects.Values.Evaluate.ShowWindow;
end;

procedure TAtlasDebugActivityShell.ProvideDebuggerContext(const AScope: IAtlasModuleScope);
const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := NewParts('atlas.debug', TAtlasDebugCommandsTextId.ActivityDebug, cGlyphDebug, cLeft, cOrderDebug,
    OutsideDebugger);
  mParts.IsShown := FObjects.Values.VariablesWindow.Visible;
  mParts.Show := FObjects.Values.Variables.ShowWindow;
  mParts.Hide := FObjects.Values.VariablesWindow.Hide;
  mParts.DockTo := FObjects.Values.VariablesWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.callStack', TAtlasDebugCommandsTextId.ActivityCallStack, cGlyphCallStack, cLeft,
    cOrderCallStack, OutsideDebugger);
  mParts.IsShown := FObjects.Stops.CallStackWindow.Visible;
  mParts.Show := FObjects.Stops.CallStack.ShowWindow;
  mParts.Hide := FObjects.Stops.CallStackWindow.Hide;
  mParts.DockTo := FObjects.Stops.CallStackWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.breakpoints', TAtlasDebugCommandsTextId.ActivityBreakpoints, cGlyphBreakpoints,
    cLeft, cOrderBreakpoints, OutsideDebugger);
  mParts.IsShown := FObjects.Breakpoints.BreakpointsWindow.Visible;
  mParts.Show := FObjects.Breakpoints.BreakpointList.ShowWindow;
  mParts.Hide := FObjects.Breakpoints.BreakpointsWindow.Hide;
  mParts.DockTo := FObjects.Breakpoints.BreakpointsWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.eventLog', TAtlasDebugCommandsTextId.ActivityEventLog, cGlyphEventLog, cRight,
    cOrderEventLog, OutsideDebugger);
  mParts.IsShown := FObjects.Run.EventLogWindow.Visible;
  mParts.Show := FObjects.Run.EventLog.ShowWindow;
  mParts.Hide := FObjects.Run.EventLogWindow.Hide;
  mParts.DockTo := FObjects.Run.EventLogWindow.DockTo;
  Provide(AScope, mParts);
end;

procedure TAtlasDebugActivityShell.ProvideOnRequest(const AScope: IAtlasModuleScope);
const
  cRight = TAtlasActivitySide.Right;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := NewParts('atlas.debug.evaluate', TAtlasDebugCommandsTextId.ActivityEvaluate, cGlyphEvaluate, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Values.EvaluateWindow.Visible;
  mParts.Show := ShowEvaluate;
  mParts.Hide := FObjects.Values.EvaluateWindow.Hide;
  mParts.DockTo := FObjects.Values.EvaluateWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.exceptions', TAtlasDebugCommandsTextId.ActivityExceptions, cGlyphExceptions,
    cRight, cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Stops.ExceptionsWindow.Visible;
  mParts.Show := FObjects.Stops.Exceptions.ShowWindow;
  mParts.Hide := FObjects.Stops.ExceptionsWindow.Hide;
  mParts.DockTo := FObjects.Stops.ExceptionsWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.leaks', TAtlasDebugCommandsTextId.ActivityLeaks, cGlyphLeaks, cRight, cOrderMore,
    Everywhere);
  mParts.IsShown := FObjects.Run.LeaksWindow.Visible;
  mParts.Show := FObjects.Run.Leaks.ShowWindow;
  mParts.Hide := FObjects.Run.LeaksWindow.Hide;
  mParts.DockTo := FObjects.Run.LeaksWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.memory', TAtlasDebugCommandsTextId.ActivityMemory, cGlyphMemory, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Values.MemoryWindow.Visible;
  mParts.Show := FObjects.Values.MemoryTimeline.ShowWindow;
  mParts.Hide := FObjects.Values.MemoryWindow.Hide;
  mParts.DockTo := FObjects.Values.MemoryWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.parallelStacks', TAtlasDebugCommandsTextId.ActivityParallelStacks,
    cGlyphParallelStacks, cRight, cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Stops.ParallelStacksWindow.Visible;
  mParts.Show := FObjects.Stops.ParallelStacks.ShowWindow;
  mParts.Hide := FObjects.Stops.ParallelStacksWindow.Hide;
  mParts.DockTo := FObjects.Stops.ParallelStacksWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.profiler', TAtlasDebugCommandsTextId.ActivityProfiler, cGlyphProfiler, cRight,
    cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Run.ProfileWindow.Visible;
  mParts.Show := FObjects.Run.Profiler.ShowWindow;
  mParts.Hide := FObjects.Run.ProfileWindow.Hide;
  mParts.DockTo := FObjects.Run.ProfileWindow.DockTo;
  Provide(AScope, mParts);

  mParts := NewParts('atlas.debug.stepFilter', TAtlasDebugCommandsTextId.ActivityStepFilter, cGlyphStepFilter,
    cRight, cOrderMore, Everywhere);
  mParts.IsShown := FObjects.Run.StepFilterWindow.Visible;
  mParts.Show := FObjects.Run.StepFilter.ShowWindow;
  mParts.Hide := FObjects.Run.StepFilterWindow.Hide;
  mParts.DockTo := FObjects.Run.StepFilterWindow.DockTo;
  Provide(AScope, mParts);
end;

procedure TAtlasDebugActivityShell.ProvideDebugActivities(const AScope: IAtlasModuleScope);
begin
  ProvideDebuggerContext(AScope);
  ProvideOnRequest(AScope);
end;

end.
