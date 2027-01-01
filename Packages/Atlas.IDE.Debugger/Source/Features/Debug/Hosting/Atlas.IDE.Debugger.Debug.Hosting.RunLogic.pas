/// <summary>Plätze der Logik für Lauf, Prozesse und Speicher (#3093).</summary>
/// <remarks>
/// Plätze der Logik für Lauf, Prozesse und Speicher (Konsole, Start, Wieder anhängen, Speicher, Neustart,
/// Laufzeitbericht, gezielt hineinspringen, Profiler, Schrittfilter, Lecks) (#3093). Wie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RunLogic;

interface

uses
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
  /// <summary>Logik für Lauf, Prozesse und Speicher; die Composition füllt jedes Feld.</summary>
  TAtlasDebugRunLogic = record
    /// <summary>Logik der Konsole im Fenster.</summary>
    Console: IAtlasDebugConsoleLogic;
    /// <summary>Logik der Startverbünde.</summary>
    Launch: IAtlasDebugLaunchLogic;
    /// <summary>Logik von „Erneut anhängen“.</summary>
    Reattach: IAtlasDebugReattachLogic;
    /// <summary>Logik des Speicherverlaufs.</summary>
    Memory: IAtlasDebugMemoryLogic;
    /// <summary>Logik des Neustarts.</summary>
    Restart: IAtlasDebugRestartLogic;
    /// <summary>Logik des Laufzeitberichts.</summary>
    RuntimeReport: IAtlasDebugRuntimeReportLogic;
    /// <summary>Logik von „Gezielt hineinspringen“.</summary>
    StepInto: IAtlasDebugStepIntoLogic;
    /// <summary>Logik des Profilers.</summary>
    Profiler: IAtlasDebugProfilerLogic;
    /// <summary>Logik des Schrittfilters.</summary>
    StepFilter: IAtlasDebugStepFilterLogic;
    /// <summary>Logik des Fensters „Atlas-Lecks“.</summary>
    Leaks: IAtlasDebugLeaksLogic;
  end;

implementation

end.
