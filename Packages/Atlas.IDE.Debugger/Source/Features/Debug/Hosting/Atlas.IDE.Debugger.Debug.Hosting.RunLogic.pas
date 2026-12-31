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
  TAtlasDebugConsoleSlot = TAtlasDebugLogic<IAtlasDebugConsoleLogic>;
  /// <summary>Logik der Startverbünde.</summary>
  TAtlasDebugLaunchSlot = TAtlasDebugLogic<IAtlasDebugLaunchLogic>;
  /// <summary>Logik von „Erneut anhängen“.</summary>
  TAtlasDebugReattachSlot = TAtlasDebugLogic<IAtlasDebugReattachLogic>;
  /// <summary>Logik des Speicherverlaufs.</summary>
  TAtlasDebugMemorySlot = TAtlasDebugLogic<IAtlasDebugMemoryLogic>;
  /// <summary>Logik des Neustarts.</summary>
  TAtlasDebugRestartSlot = TAtlasDebugLogic<IAtlasDebugRestartLogic>;
  /// <summary>Logik des Laufzeitberichts.</summary>
  TAtlasDebugRuntimeReportSlot = TAtlasDebugLogic<IAtlasDebugRuntimeReportLogic>;
  /// <summary>Logik von „Gezielt hineinspringen“.</summary>
  TAtlasDebugStepIntoSlot = TAtlasDebugLogic<IAtlasDebugStepIntoLogic>;
  /// <summary>Logik des Profilers.</summary>
  TAtlasDebugProfilerSlot = TAtlasDebugLogic<IAtlasDebugProfilerLogic>;
  /// <summary>Logik des Schrittfilters.</summary>
  TAtlasDebugStepFilterSlot = TAtlasDebugLogic<IAtlasDebugStepFilterLogic>;
  /// <summary>Logik des Fensters „Atlas-Lecks“.</summary>
  TAtlasDebugLeaksSlot = TAtlasDebugLogic<IAtlasDebugLeaksLogic>;

implementation

end.
