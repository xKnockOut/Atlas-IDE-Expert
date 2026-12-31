/// <summary>Füllt die Plätze der Logik für Lauf, Prozesse und Speicher und nimmt sie in umgekehrter Reihenfolge
/// zurück.</summary>
/// <remarks>
/// Füllt die Plätze für Lauf, Prozesse und Speicher (Konsole, Start, Wieder anhängen, Speicher, Neustart,
/// Laufzeitbericht, gezielt hineinspringen, Profiler, Schrittfilter, Lecks) (#3093,
/// Atlas.IDE.Debugger.Debug.Hosting.RunLogic): ruft die Composition jedes Bereichs auf, beim Zurücknehmen in
/// umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Run;

interface

/// <summary>Logik setzen.</summary>
procedure UseRunLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseRunLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Providers.Console,
  Atlas.IDE.Debugger.Debug.Providers.Launch,
  Atlas.IDE.Debugger.Debug.Providers.Reattach,
  Atlas.IDE.Debugger.Debug.Providers.Memory,
  Atlas.IDE.Debugger.Debug.Providers.Restart,
  Atlas.IDE.Debugger.Debug.Providers.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Providers.StepInto,
  Atlas.IDE.Debugger.Debug.Providers.Profiler,
  Atlas.IDE.Debugger.Debug.Providers.StepFilter,
  Atlas.IDE.Debugger.Debug.Providers.Leaks;

procedure UseRunLogic;
begin
  UseConsoleLogic;
  UseLaunchLogic;
  UseReattachLogic;
  UseMemoryLogic;
  UseRestartLogic;
  UseRuntimeReportLogic;
  UseStepIntoLogic;
  UseProfilerLogic;
  UseStepFilterLogic;
  UseLeaksLogic;
end;

procedure ReleaseRunLogic;
begin
  ReleaseLeaksLogic;
  ReleaseStepFilterLogic;
  ReleaseProfilerLogic;
  ReleaseStepIntoLogic;
  ReleaseRuntimeReportLogic;
  ReleaseRestartLogic;
  ReleaseMemoryLogic;
  ReleaseReattachLogic;
  ReleaseLaunchLogic;
  ReleaseConsoleLogic;
end;

end.
