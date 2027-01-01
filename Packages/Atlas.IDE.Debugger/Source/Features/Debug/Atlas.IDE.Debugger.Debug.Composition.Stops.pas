/// <summary>Erzeugt die Logik für Sitzung, Halt, Exceptions und Threads.</summary>
/// <remarks>
/// Logik für Sitzung, Halt, Exceptions und Threads (#3093): erzeugt die Providers
/// jedes Bereichs und gibt sie als TAtlasDebugStopLogic (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic) heraus.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Stops;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic;

/// <summary>Neue Logik; jedes Feld ist besetzt.</summary>
function NewStopLogic: TAtlasDebugStopLogic;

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

function NewStopLogic: TAtlasDebugStopLogic;
begin
  Result.Session := TAtlasDebugSessionLogic.Create;
  Result.Threads := TAtlasDebugThreadsLogic.Create;
  Result.Exceptions := TAtlasDebugExceptionsLogic.Create;
  Result.ExceptionRules := TAtlasDebugExceptionRulesLogic.Create;
  Result.ExceptionBar := TAtlasDebugExceptionBarLogic.Create;
  Result.Modules := TAtlasDebugModulesLogic.Create;
  Result.AsyncOrigin := TAtlasDebugAsyncOriginLogic.Create;
  Result.NoSource := TAtlasDebugNoSourceLogic.Create;
  Result.StopProgress := TAtlasDebugStopProgressLogic.Create;
  Result.Elapsed := TAtlasDebugElapsedLogic.Create;
  Result.Note := TAtlasDebugNoteLogic.Create;
  Result.WhyHere := TAtlasDebugWhyHereLogic.Create;
  Result.Condition := TAtlasDebugConditionLogic.Create;
  Result.AssistantControl := TAtlasDebugAssistantControlLogic.Create;
  Result.OpenedFiles := TAtlasDebugOpenedFilesLogic.Create;
  Result.EventLog := TAtlasDebugEventLogLogic.Create;
  Result.EventSites := TAtlasDebugEventSitesLogic.Create;
  Result.LogTail := TAtlasDebugLogTailLogic.Create;
  Result.AccessViolation := TAtlasDebugAccessViolationLogic.Create;
end;

end.
