/// <summary>Füllt die Plätze der Logik für Sitzung, Halt, Exceptions und Threads und nimmt sie in umgekehrter
/// Reihenfolge zurück.</summary>
/// <remarks>
/// Füllt die Plätze für Sitzung, Halt, Exceptions und Threads (#3093, Atlas.IDE.Debugger.Debug.Hosting.StopsLogic):
/// erzeugt die Providers jedes Bereichs, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Stops;

interface

/// <summary>Logik setzen.</summary>
procedure UseStopsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseStopsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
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
  TAtlasDebugSessionSlot.Use(TAtlasDebugSessionLogic.Create);
  TAtlasDebugThreadsSlot.Use(TAtlasDebugThreadsLogic.Create);
  TAtlasDebugExceptionsSlot.Use(TAtlasDebugExceptionsLogic.Create);
  TAtlasDebugExceptionRulesSlot.Use(TAtlasDebugExceptionRulesLogic.Create);
  TAtlasDebugExceptionBarSlot.Use(TAtlasDebugExceptionBarLogic.Create);
  TAtlasDebugModulesSlot.Use(TAtlasDebugModulesLogic.Create);
  TAtlasDebugAsyncOriginSlot.Use(TAtlasDebugAsyncOriginLogic.Create);
  TAtlasDebugNoSourceSlot.Use(TAtlasDebugNoSourceLogic.Create);
  TAtlasDebugStopProgressSlot.Use(TAtlasDebugStopProgressLogic.Create);
  TAtlasDebugElapsedSlot.Use(TAtlasDebugElapsedLogic.Create);
  TAtlasDebugNoteSlot.Use(TAtlasDebugNoteLogic.Create);
  TAtlasDebugWhyHereSlot.Use(TAtlasDebugWhyHereLogic.Create);
  TAtlasDebugConditionSlot.Use(TAtlasDebugConditionLogic.Create);
  TAtlasDebugAssistantControlSlot.Use(TAtlasDebugAssistantControlLogic.Create);
  TAtlasDebugOpenedFilesSlot.Use(TAtlasDebugOpenedFilesLogic.Create);
  TAtlasDebugEventLogSlot.Use(TAtlasDebugEventLogLogic.Create);
  TAtlasDebugEventSitesSlot.Use(TAtlasDebugEventSitesLogic.Create);
  TAtlasDebugLogTailSlot.Use(TAtlasDebugLogTailLogic.Create);
  TAtlasDebugAccessViolationSlot.Use(TAtlasDebugAccessViolationLogic.Create);
end;

procedure ReleaseStopsLogic;
begin
  TAtlasDebugAccessViolationSlot.Release;
  TAtlasDebugLogTailSlot.Release;
  TAtlasDebugEventSitesSlot.Release;
  TAtlasDebugEventLogSlot.Release;
  TAtlasDebugOpenedFilesSlot.Release;
  TAtlasDebugAssistantControlSlot.Release;
  TAtlasDebugConditionSlot.Release;
  TAtlasDebugWhyHereSlot.Release;
  TAtlasDebugNoteSlot.Release;
  TAtlasDebugElapsedSlot.Release;
  TAtlasDebugStopProgressSlot.Release;
  TAtlasDebugNoSourceSlot.Release;
  TAtlasDebugAsyncOriginSlot.Release;
  TAtlasDebugModulesSlot.Release;
  TAtlasDebugExceptionBarSlot.Release;
  TAtlasDebugExceptionRulesSlot.Release;
  TAtlasDebugExceptionsSlot.Release;
  TAtlasDebugThreadsSlot.Release;
  TAtlasDebugSessionSlot.Release;
end;

end.
