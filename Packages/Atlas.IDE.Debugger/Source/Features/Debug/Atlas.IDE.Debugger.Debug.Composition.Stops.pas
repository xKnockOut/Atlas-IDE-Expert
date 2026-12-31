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
  Atlas.IDE.Debugger.Debug.Providers.Session,
  Atlas.IDE.Debugger.Debug.Providers.Threads,
  Atlas.IDE.Debugger.Debug.Providers.Exceptions,
  Atlas.IDE.Debugger.Debug.Providers.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Providers.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Providers.Modules,
  Atlas.IDE.Debugger.Debug.Providers.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Providers.NoSource,
  Atlas.IDE.Debugger.Debug.Providers.StopProgress,
  Atlas.IDE.Debugger.Debug.Providers.Elapsed,
  Atlas.IDE.Debugger.Debug.Providers.Note,
  Atlas.IDE.Debugger.Debug.Providers.WhyHere,
  Atlas.IDE.Debugger.Debug.Providers.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Providers.AssistantControl,
  Atlas.IDE.Debugger.Debug.Providers.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Providers.EventLog,
  Atlas.IDE.Debugger.Debug.Providers.AccessViolation;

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
