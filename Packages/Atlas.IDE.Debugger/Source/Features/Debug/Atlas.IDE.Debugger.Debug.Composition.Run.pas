/// <summary>Erzeugt die Logik für Lauf, Prozesse und Speicher.</summary>
/// <remarks>
/// Logik für Lauf, Prozesse und Speicher (Konsole, Start, Wieder anhängen, Speicher, Neustart,
/// Laufzeitbericht, gezielt hineinspringen, Profiler, Schrittfilter, Lecks) (#3093): erzeugt die Providers
/// jedes Bereichs und gibt sie als TAtlasDebugRunLogic (Atlas.IDE.Debugger.Debug.Hosting.RunLogic) heraus.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Run;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic;

/// <summary>Neue Logik; jedes Feld ist besetzt.</summary>
function NewRunLogic: TAtlasDebugRunLogic;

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

function NewRunLogic: TAtlasDebugRunLogic;
begin
  Result.Console := TAtlasDebugConsoleLogic.Create;
  Result.Launch := TAtlasDebugLaunchLogic.Create;
  Result.Reattach := TAtlasDebugReattachLogic.Create;
  Result.Memory := TAtlasDebugMemoryLogic.Create;
  Result.Restart := TAtlasDebugRestartLogic.Create;
  Result.RuntimeReport := TAtlasDebugRuntimeReportLogic.Create;
  Result.StepInto := TAtlasDebugStepIntoLogic.Create;
  Result.Profiler := TAtlasDebugProfilerLogic.Create;
  Result.StepFilter := TAtlasDebugStepFilterLogic.Create;
  Result.Leaks := TAtlasDebugLeaksLogic.Create;
end;

end.
