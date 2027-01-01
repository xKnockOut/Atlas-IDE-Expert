/// <summary>Plätze der Logik für Sitzung, Halt, Exceptions und Threads (#3093).</summary>
/// <remarks>Wie in Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopsLogic;

interface

uses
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
  /// <summary>Logik für Sitzung, Halt, Exceptions und Threads; die Composition füllt jedes Feld.</summary>
  TAtlasDebugStopLogic = record
    /// <summary>Logik der Debug-Sitzung.</summary>
    Session: IAtlasDebugSessionLogic;
    /// <summary>Logik: Threads.</summary>
    Threads: IAtlasDebugThreadsLogic;
    /// <summary>Logik: Exceptions.</summary>
    Exceptions: IAtlasDebugExceptionsLogic;
    /// <summary>Logik: ExceptionRules.</summary>
    ExceptionRules: IAtlasDebugExceptionRulesLogic;
    /// <summary>Logik: ExceptionBar.</summary>
    ExceptionBar: IAtlasDebugExceptionBarLogic;
    /// <summary>Logik: Modules.</summary>
    Modules: IAtlasDebugModulesLogic;
    /// <summary>Logik: AsyncOrigin.</summary>
    AsyncOrigin: IAtlasDebugAsyncOriginLogic;
    /// <summary>Logik: NoSource.</summary>
    NoSource: IAtlasDebugNoSourceLogic;
    /// <summary>Logik: StopProgress.</summary>
    StopProgress: IAtlasDebugStopProgressLogic;
    /// <summary>Logik: Elapsed.</summary>
    Elapsed: IAtlasDebugElapsedLogic;
    /// <summary>Logik: Note.</summary>
    Note: IAtlasDebugNoteLogic;
    /// <summary>Logik: WhyHere.</summary>
    WhyHere: IAtlasDebugWhyHereLogic;
    /// <summary>Logik: Bedingung am Halt zerlegen (#3927).</summary>
    Condition: IAtlasDebugConditionLogic;
    /// <summary>Logik: AssistantControl.</summary>
    AssistantControl: IAtlasDebugAssistantControlLogic;
    /// <summary>Logik: OpenedFiles.</summary>
    OpenedFiles: IAtlasDebugOpenedFilesLogic;
    /// <summary>Logik: EventLog.</summary>
    EventLog: IAtlasDebugEventLogLogic;
    /// <summary>Logik: Ausgabestellen im Ereignisprotokoll (#4002).</summary>
    EventSites: IAtlasDebugEventSitesLogic;
    /// <summary>Logik: Logdateien im Ereignisprotokoll mitlesen (#4002).</summary>
    LogTail: IAtlasDebugLogTailLogic;
    /// <summary>Logik: AccessViolation.</summary>
    AccessViolation: IAtlasDebugAccessViolationLogic;
  end;

implementation

end.
