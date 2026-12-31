/// <summary>Plätze der Logik für Sitzung, Halt, Exceptions und Threads (#3093).</summary>
/// <remarks>Wie in Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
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
  TAtlasDebugSessionSlot = TAtlasDebugLogic<IAtlasDebugSessionLogic>;
  /// <summary>Logik: Threads.</summary>
  TAtlasDebugThreadsSlot = TAtlasDebugLogic<IAtlasDebugThreadsLogic>;
  /// <summary>Logik: Exceptions.</summary>
  TAtlasDebugExceptionsSlot = TAtlasDebugLogic<IAtlasDebugExceptionsLogic>;
  /// <summary>Logik: ExceptionRules.</summary>
  TAtlasDebugExceptionRulesSlot = TAtlasDebugLogic<IAtlasDebugExceptionRulesLogic>;
  /// <summary>Logik: ExceptionBar.</summary>
  TAtlasDebugExceptionBarSlot = TAtlasDebugLogic<IAtlasDebugExceptionBarLogic>;
  /// <summary>Logik: Modules.</summary>
  TAtlasDebugModulesSlot = TAtlasDebugLogic<IAtlasDebugModulesLogic>;
  /// <summary>Logik: AsyncOrigin.</summary>
  TAtlasDebugAsyncOriginSlot = TAtlasDebugLogic<IAtlasDebugAsyncOriginLogic>;
  /// <summary>Logik: NoSource.</summary>
  TAtlasDebugNoSourceSlot = TAtlasDebugLogic<IAtlasDebugNoSourceLogic>;
  /// <summary>Logik: StopProgress.</summary>
  TAtlasDebugStopProgressSlot = TAtlasDebugLogic<IAtlasDebugStopProgressLogic>;
  /// <summary>Logik: Elapsed.</summary>
  TAtlasDebugElapsedSlot = TAtlasDebugLogic<IAtlasDebugElapsedLogic>;
  /// <summary>Logik: Note.</summary>
  TAtlasDebugNoteSlot = TAtlasDebugLogic<IAtlasDebugNoteLogic>;
  /// <summary>Logik: WhyHere.</summary>
  TAtlasDebugWhyHereSlot = TAtlasDebugLogic<IAtlasDebugWhyHereLogic>;
  /// <summary>Logik: Bedingung am Halt zerlegen (#3927).</summary>
  TAtlasDebugConditionSlot = TAtlasDebugLogic<IAtlasDebugConditionLogic>;
  /// <summary>Logik: AssistantControl.</summary>
  TAtlasDebugAssistantControlSlot = TAtlasDebugLogic<IAtlasDebugAssistantControlLogic>;
  /// <summary>Logik: OpenedFiles.</summary>
  TAtlasDebugOpenedFilesSlot = TAtlasDebugLogic<IAtlasDebugOpenedFilesLogic>;
  /// <summary>Logik: EventLog.</summary>
  TAtlasDebugEventLogSlot = TAtlasDebugLogic<IAtlasDebugEventLogLogic>;
  /// <summary>Logik: Ausgabestellen im Ereignisprotokoll (#4002).</summary>
  TAtlasDebugEventSitesSlot = TAtlasDebugLogic<IAtlasDebugEventSitesLogic>;
  /// <summary>Logik: Logdateien im Ereignisprotokoll mitlesen (#4002).</summary>
  TAtlasDebugLogTailSlot = TAtlasDebugLogic<IAtlasDebugLogTailLogic>;
  /// <summary>Logik: AccessViolation.</summary>
  TAtlasDebugAccessViolationSlot = TAtlasDebugLogic<IAtlasDebugAccessViolationLogic>;

implementation

end.
