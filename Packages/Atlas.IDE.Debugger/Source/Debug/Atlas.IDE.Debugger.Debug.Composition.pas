unit Atlas.IDE.Debugger.Debug.Composition;

// Füllt alle Plätze der Logik, über die das Hosting des Debuggers Root erreicht (#3093,
// Atlas.IDE.Debugger.Debug.Hosting.Logic). Jeder Bereich hat seine Unit Atlas.IDE.Debugger.Debug.Composition.<Bereich>;
// diese ruft sie nur auf. Die Shell ruft UseDebugLogic beim Anmelden und ReleaseDebugLogic beim Abmelden.

interface

/// <summary>Logik aller Bereiche setzen.</summary>
procedure UseDebugLogic;
/// <summary>Logik aller Bereiche zurücknehmen (rückwärts).</summary>
procedure ReleaseDebugLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition.AssistantControl,
  Atlas.IDE.Debugger.Debug.Composition.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Composition.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Elapsed,
  Atlas.IDE.Debugger.Debug.Composition.EventLog,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Composition.Exceptions,
  Atlas.IDE.Debugger.Debug.Composition.Modules,
  Atlas.IDE.Debugger.Debug.Composition.NoSource,
  Atlas.IDE.Debugger.Debug.Composition.Note,
  Atlas.IDE.Debugger.Debug.Composition.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Composition.Session,
  Atlas.IDE.Debugger.Debug.Composition.StopProgress,
  Atlas.IDE.Debugger.Debug.Composition.Threads,
  Atlas.IDE.Debugger.Debug.Composition.WhyHere;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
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
  UseAssistantControlLogic;
  UseOpenedFilesLogic;
  UseEventLogLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseEventLogLogic;
  ReleaseOpenedFilesLogic;
  ReleaseAssistantControlLogic;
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
  ReleaseCallStackLogic;
end;

end.
