/// <summary>Füllt die Plätze der Logik für Sitzung, Halt, Exceptions und Threads und nimmt sie in umgekehrter
/// Reihenfolge zurück.</summary>
/// <remarks>
/// Füllt die Plätze für Sitzung, Halt, Exceptions und Threads (#3093, Atlas.IDE.Debugger.Debug.Hosting.StopsLogic):
/// ruft die Composition jedes Bereichs auf, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Stops;

interface

/// <summary>Logik setzen.</summary>
procedure UseStopsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseStopsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition.Session,
  Atlas.IDE.Debugger.Debug.Composition.Threads,
  Atlas.IDE.Debugger.Debug.Composition.Exceptions,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Composition.Modules,
  Atlas.IDE.Debugger.Debug.Composition.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Composition.NoSource,
  Atlas.IDE.Debugger.Debug.Composition.StopProgress,
  Atlas.IDE.Debugger.Debug.Composition.Elapsed,
  Atlas.IDE.Debugger.Debug.Composition.Note,
  Atlas.IDE.Debugger.Debug.Composition.WhyHere,
  Atlas.IDE.Debugger.Debug.Composition.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Composition.AssistantControl,
  Atlas.IDE.Debugger.Debug.Composition.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Composition.EventLog,
  Atlas.IDE.Debugger.Debug.Composition.AccessViolation;

procedure UseStopsLogic;
begin
  UseSessionLogic;
  UseThreadsLogic;
  UseExceptionsLogic;
  UseExceptionRulesLogic;
  UseExceptionBarLogic;
  UseModulesLogic;
  UseAsyncOriginLogic;
  UseNoSourceLogic;
  UseStopProgressLogic;
  UseElapsedLogic;
  UseNoteLogic;
  UseWhyHereLogic;
  UseConditionBreakdownLogic;
  UseAssistantControlLogic;
  UseOpenedFilesLogic;
  UseEventLogLogic;
  UseAccessViolationLogic;
end;

procedure ReleaseStopsLogic;
begin
  ReleaseAccessViolationLogic;
  ReleaseEventLogLogic;
  ReleaseOpenedFilesLogic;
  ReleaseAssistantControlLogic;
  ReleaseConditionBreakdownLogic;
  ReleaseWhyHereLogic;
  ReleaseNoteLogic;
  ReleaseElapsedLogic;
  ReleaseStopProgressLogic;
  ReleaseNoSourceLogic;
  ReleaseAsyncOriginLogic;
  ReleaseModulesLogic;
  ReleaseExceptionBarLogic;
  ReleaseExceptionRulesLogic;
  ReleaseExceptionsLogic;
  ReleaseThreadsLogic;
  ReleaseSessionLogic;
end;

end.
