/// <summary>Plätze der Logik für Lauf, Prozesse und Speicher (#3093).</summary>
/// <remarks>
/// Plätze der Logik für Lauf, Prozesse und Speicher (Konsole, Start, Wieder anhängen, Speicher, Neustart,
/// Laufzeitbericht, gezielt hineinspringen, Profiler, Schrittfilter, Lecks) (#3093). Wie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RunLogic;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Contract.Restart,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Contract.Profiler,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  Atlas.IDE.Debugger.Debug.Contract.Leaks;

type
  /// <summary>Logik der Konsole im Fenster.</summary>
  TAtlasDebugConsoleSlot = TAtlasDebugLogic<TAtlasDebugConsoleLogic>;
  /// <summary>Logik der Startverbünde.</summary>
  TAtlasDebugLaunchSlot = TAtlasDebugLogic<TAtlasDebugLaunchLogic>;
  /// <summary>Logik von „Erneut anhängen“.</summary>
  TAtlasDebugReattachSlot = TAtlasDebugLogic<TAtlasDebugReattachLogic>;
  /// <summary>Logik des Speicherverlaufs.</summary>
  TAtlasDebugMemorySlot = TAtlasDebugLogic<TAtlasDebugMemoryLogic>;
  /// <summary>Logik des Neustarts.</summary>
  TAtlasDebugRestartSlot = TAtlasDebugLogic<TAtlasDebugRestartLogic>;
  /// <summary>Logik des Laufzeitberichts.</summary>
  TAtlasDebugRuntimeReportSlot = TAtlasDebugLogic<TAtlasDebugRuntimeReportLogic>;
  /// <summary>Logik von „Gezielt hineinspringen“.</summary>
  TAtlasDebugStepIntoSlot = TAtlasDebugLogic<TAtlasDebugStepIntoLogic>;
  /// <summary>Logik des Profilers.</summary>
  TAtlasDebugProfilerSlot = TAtlasDebugLogic<TAtlasDebugProfilerLogic>;
  /// <summary>Logik des Schrittfilters.</summary>
  TAtlasDebugStepFilterSlot = TAtlasDebugLogic<TAtlasDebugStepFilterLogic>;
  /// <summary>Logik des Fensters „Atlas-Lecks“.</summary>
  TAtlasDebugLeaksSlot = TAtlasDebugLogic<TAtlasDebugLeaksLogic>;

implementation

end.
