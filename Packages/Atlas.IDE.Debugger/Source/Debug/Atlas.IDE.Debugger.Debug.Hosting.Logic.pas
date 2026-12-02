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
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Contract.EditValue,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.IDE.Debugger.Debug.Contract.Pins,
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries,
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Contract.DataSetTable,
  Atlas.IDE.Debugger.Debug.Contract.HoverTree,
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
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues;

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
  /// <summary>Logik von „Werte ändern“.</summary>
  TAtlasDebugEditValueSlot = TAtlasDebugLogic<TAtlasDebugEditValueLogic>;
  /// <summary>Logik der Inline-Werte.</summary>
  TAtlasDebugInlineValuesSlot = TAtlasDebugLogic<TAtlasDebugInlineValuesLogic>;
  /// <summary>Logik der angehefteten Werte.</summary>
  TAtlasDebugPinsSlot = TAtlasDebugLogic<TAtlasDebugPinsLogic>;
  /// <summary>Logik des Werteverlaufs aus Logpunkten.</summary>
  TAtlasDebugValueSeriesSlot = TAtlasDebugLogic<TAtlasDebugValueSeriesLogic>;
  /// <summary>Logik der markierten Objekte (#839).</summary>
  TAtlasDebugObjectMarksSlot = TAtlasDebugLogic<TAtlasDebugObjectMarksLogic>;
  /// <summary>Logik der Objektzählung (#858).</summary>
  TAtlasDebugObjectCountSlot = TAtlasDebugLogic<TAtlasDebugObjectCountLogic>;
  /// <summary>Logik der Datenmenge als Tabelle (#3024).</summary>
  TAtlasDebugDataSetTableSlot = TAtlasDebugLogic<TAtlasDebugDataSetTableLogic>;
  /// <summary>Logik des Hover-Baums (#895).</summary>
  TAtlasDebugHoverTreeSlot = TAtlasDebugLogic<TAtlasDebugHoverTreeLogic>;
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
  /// <summary>Logik der Rückgabewerte (#844).</summary>
  TAtlasDebugReturnValuesSlot = TAtlasDebugLogic<TAtlasDebugReturnValuesLogic>;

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
