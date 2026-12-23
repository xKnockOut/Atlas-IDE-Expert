/// <summary>Plätze der Logik für Sitzung, Halt, Exceptions und Threads (#3093).</summary>
/// <remarks>
/// Plätze der Logik für Sitzung, Halt, Exceptions und Threads (#3093). Wie in Atlas.IDE.Debugger.Debug.Hosting.Logic
/// nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopsLogic;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Modules,
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Contract.Elapsed,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation;

type
  /// <summary>Logik der Debug-Sitzung.</summary>
  TAtlasDebugSessionSlot = TAtlasDebugLogic<TAtlasDebugSessionLogic>;
  /// <summary>Logik: Threads.</summary>
  TAtlasDebugThreadsSlot = TAtlasDebugLogic<TAtlasDebugThreadsLogic>;
  /// <summary>Logik: Exceptions.</summary>
  TAtlasDebugExceptionsSlot = TAtlasDebugLogic<TAtlasDebugExceptionsLogic>;
  /// <summary>Logik: ExceptionRules.</summary>
  TAtlasDebugExceptionRulesSlot = TAtlasDebugLogic<TAtlasDebugExceptionRulesLogic>;
  /// <summary>Logik: ExceptionBar.</summary>
  TAtlasDebugExceptionBarSlot = TAtlasDebugLogic<TAtlasDebugExceptionBarLogic>;
  /// <summary>Logik: Modules.</summary>
  TAtlasDebugModulesSlot = TAtlasDebugLogic<TAtlasDebugModulesLogic>;
  /// <summary>Logik: AsyncOrigin.</summary>
  TAtlasDebugAsyncOriginSlot = TAtlasDebugLogic<TAtlasDebugAsyncOriginLogic>;
  /// <summary>Logik: NoSource.</summary>
  TAtlasDebugNoSourceSlot = TAtlasDebugLogic<TAtlasDebugNoSourceLogic>;
  /// <summary>Logik: StopProgress.</summary>
  TAtlasDebugStopProgressSlot = TAtlasDebugLogic<TAtlasDebugStopProgressLogic>;
  /// <summary>Logik: Elapsed.</summary>
  TAtlasDebugElapsedSlot = TAtlasDebugLogic<TAtlasDebugElapsedLogic>;
  /// <summary>Logik: Note.</summary>
  TAtlasDebugNoteSlot = TAtlasDebugLogic<TAtlasDebugNoteLogic>;
  /// <summary>Logik: WhyHere.</summary>
  TAtlasDebugWhyHereSlot = TAtlasDebugLogic<TAtlasDebugWhyHereLogic>;
  /// <summary>Logik: Bedingung am Halt zerlegen (#3927).</summary>
  TAtlasDebugConditionSlot = TAtlasDebugLogic<TAtlasDebugConditionLogic>;
  /// <summary>Logik: AssistantControl.</summary>
  TAtlasDebugAssistantControlSlot = TAtlasDebugLogic<TAtlasDebugAssistantControlLogic>;
  /// <summary>Logik: OpenedFiles.</summary>
  TAtlasDebugOpenedFilesSlot = TAtlasDebugLogic<TAtlasDebugOpenedFilesLogic>;
  /// <summary>Logik: EventLog.</summary>
  TAtlasDebugEventLogSlot = TAtlasDebugLogic<TAtlasDebugEventLogLogic>;
  /// <summary>Logik: Ausgabestellen im Ereignisprotokoll (#4002).</summary>
  TAtlasDebugEventSitesSlot = TAtlasDebugLogic<TAtlasDebugEventSitesLogic>;
  /// <summary>Logik: Logdateien im Ereignisprotokoll mitlesen (#4002).</summary>
  TAtlasDebugLogTailSlot = TAtlasDebugLogic<TAtlasDebugLogTailLogic>;
  /// <summary>Logik: AccessViolation.</summary>
  TAtlasDebugAccessViolationSlot = TAtlasDebugLogic<TAtlasDebugAccessViolationLogic>;

implementation

end.
