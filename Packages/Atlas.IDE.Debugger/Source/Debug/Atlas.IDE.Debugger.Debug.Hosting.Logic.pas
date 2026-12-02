unit Atlas.IDE.Debugger.Debug.Hosting.Logic;

// Zugang des Hostings zur Logik des Debuggers (#3093): Hosting (VCL- und IDE-Code) ruft die Root des Features nie
// direkt auf. Jeder Bereich beschreibt die Logik, die seine Fenster und IDE-Teile brauchen, als Record mit
// Methodenreferenzen bzw. Fabriken für Interfaces in seinem Contract (Atlas.IDE.Debugger.Debug.Contract.*); die
// Composition des Bereichs (Atlas.IDE.Debugger.Debug.Composition.*) füllt ihn mit der Root-Implementierung und legt
// ihn hier ab, die Shell ruft sie beim Anmelden des Moduls und nimmt ihn beim Abmelden zurück (Regel 3).
// Jede Ausprägung TAtlasDebugLogic<T> hat ihren eigenen Platz. Nur im Hauptthread setzen.
// Jeder Bereich benennt seine Ausprägung hier (TAtlasDebug<Bereich>Slot); nur über diesen Namen zugreifen: Free Pascal
// legt sonst je Unit eine eigene Ausprägung mit eigenen Klassenvariablen an.

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Elapsed,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Modules,
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Contract.RunTo,
  Atlas.IDE.Debugger.Debug.Contract.NextStatement,
  Atlas.IDE.Debugger.Debug.Contract.DataBreak,
  Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Contract.EventBreak,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Contract.Restart,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Contract.Profiler,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  Atlas.IDE.Debugger.Debug.Contract.Leaks;

type
  /// <summary>Platz für die Logik eines Bereichs: T ist der Record aus seinem Contract.</summary>
  TAtlasDebugLogic<T: record> = class
  private class var
    FLogic: T;
    FSet: Boolean;
  public
    /// <summary>Logik setzen (Composition beim Anmelden).</summary>
    class procedure Use(const ALogic: T); static;
    /// <summary>Logik zurücknehmen (Composition beim Abmelden); danach gilt Default(T).</summary>
    class procedure Release; static;
    /// <summary>Gesetzte Logik; Default(T) vor Use und nach Release.</summary>
    class function Get: T; static;
    /// <summary>Ist die Logik gesetzt?</summary>
    class function Assigned: Boolean; static;
  end;

  /// <summary>Logik des Aufrufstapels.</summary>
  TAtlasDebugCallStackSlot = TAtlasDebugLogic<TAtlasDebugCallStackLogic>;
  /// <summary>Logik der Fenster „Auswerten“ und „Variablen“.</summary>
  TAtlasDebugEvaluateSlot = TAtlasDebugLogic<TAtlasDebugEvaluateLogic>;
  /// <summary>Logik des Fensters „Variablen“.</summary>
  TAtlasDebugVariablesSlot = TAtlasDebugLogic<TAtlasDebugVariablesLogic>;
  /// <summary>Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke.</summary>
  TAtlasDebugDialogsSlot = TAtlasDebugLogic<TAtlasDebugDialogsLogic>;
  /// <summary>Logik der Visualisierer und der eigenen Wertdarstellung.</summary>
  TAtlasDebugVisualizersSlot = TAtlasDebugLogic<TAtlasDebugVisualizersLogic>;
  /// <summary>Logik der Prüfung der Haltepunkte.</summary>
  TAtlasDebugBreakpointCheckSlot = TAtlasDebugLogic<TAtlasBreakpointCheckLogic>;
  /// <summary>Logik der Regeln an Haltepunkten.</summary>
  TAtlasDebugBreakpointRulesSlot = TAtlasDebugLogic<TAtlasBreakpointRulesLogic>;
  /// <summary>Logik der Etiketten an Haltepunkten.</summary>
  TAtlasDebugBreakpointTagsSlot = TAtlasDebugLogic<TAtlasBreakpointTagsLogic>;
  /// <summary>Logik der Haltepunkte auf Methoden.</summary>
  TAtlasDebugMethodBreakpointsSlot = TAtlasDebugLogic<TAtlasMethodBreakpointsLogic>;
  /// <summary>Logik der Logpunkte.</summary>
  TAtlasDebugLogpointSlot = TAtlasDebugLogic<TAtlasLogpointLogic>;
  /// <summary>Logik von „Ausführen bis“.</summary>
  TAtlasDebugRunToSlot = TAtlasDebugLogic<TAtlasRunToLogic>;
  /// <summary>Logik der nächsten Anweisung.</summary>
  TAtlasDebugNextStatementSlot = TAtlasDebugLogic<TAtlasNextStatementLogic>;
  /// <summary>Logik des Anhaltens bei Datenänderung.</summary>
  TAtlasDebugDataBreakSlot = TAtlasDebugLogic<TAtlasDataBreakLogic>;
  /// <summary>Logik der Datenhaltepunkte.</summary>
  TAtlasDebugDataBreakpointSlot = TAtlasDebugLogic<TAtlasDataBreakpointLogic>;
  /// <summary>Logik der Haltepunkte je Objekt.</summary>
  TAtlasDebugInstanceBreakpointSlot = TAtlasDebugLogic<TAtlasInstanceBreakpointLogic>;
  /// <summary>Logik des Anhaltens beim nächsten Ereignis.</summary>
  TAtlasDebugEventBreakSlot = TAtlasDebugLogic<TAtlasEventBreakLogic>;
  /// <summary>Logik der Konsole im Fenster.</summary>
  TAtlasDebugConsoleSlot = TAtlasDebugLogic<TAtlasDebugConsoleLogic>;
  /// <summary>Logik der Startverbünde.</summary>
  TAtlasDebugLaunchSlot = TAtlasDebugLogic<TAtlasDebugLaunchLogic>;
  /// <summary>Logik von „Erneut anhängen“.</summary>
  TAtlasDebugReattachSlot = TAtlasDebugLogic<TAtlasDebugReattachLogic>;
  /// <summary>Logik des Speicherverlaufs.</summary>
  TAtlasDebugMemorySlot = TAtlasDebugLogic<TAtlasDebugMemoryLogic>;
  /// <summary>Logik des Neustarts.</summary>
  TAtlasDebugRestartSlot = TAtlasDebugLogic<TAtlasDebugRestartLogic>;
  /// <summary>Logik des Laufzeitberichts.</summary>
  TAtlasDebugRuntimeReportSlot = TAtlasDebugLogic<TAtlasDebugRuntimeReportLogic>;
  /// <summary>Logik von „Gezielt hineinspringen“.</summary>
  TAtlasDebugStepIntoSlot = TAtlasDebugLogic<TAtlasDebugStepIntoLogic>;
  /// <summary>Logik des Profilers.</summary>
  TAtlasDebugProfilerSlot = TAtlasDebugLogic<TAtlasDebugProfilerLogic>;
  /// <summary>Logik des Schrittfilters.</summary>
  TAtlasDebugStepFilterSlot = TAtlasDebugLogic<TAtlasDebugStepFilterLogic>;
  /// <summary>Logik des Fensters „Atlas-Lecks“.</summary>
  TAtlasDebugLeaksSlot = TAtlasDebugLogic<TAtlasDebugLeaksLogic>;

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

  /// <summary>Logik: AssistantControl.</summary>
  TAtlasDebugAssistantControlSlot = TAtlasDebugLogic<TAtlasDebugAssistantControlLogic>;

  /// <summary>Logik: OpenedFiles.</summary>
  TAtlasDebugOpenedFilesSlot = TAtlasDebugLogic<TAtlasDebugOpenedFilesLogic>;

  /// <summary>Logik: EventLog.</summary>
  TAtlasDebugEventLogSlot = TAtlasDebugLogic<TAtlasDebugEventLogLogic>;

implementation

{ TAtlasDebugLogic<T> }

class procedure TAtlasDebugLogic<T>.Use(const ALogic: T);
begin
  FLogic := ALogic;
  FSet := True;
end;

class procedure TAtlasDebugLogic<T>.Release;
begin
  FLogic := Default(T);
  FSet := False;
end;

class function TAtlasDebugLogic<T>.Get: T;
begin
  Result := FLogic;
end;

class function TAtlasDebugLogic<T>.Assigned: Boolean;
begin
  Result := FSet;
end;

end.
