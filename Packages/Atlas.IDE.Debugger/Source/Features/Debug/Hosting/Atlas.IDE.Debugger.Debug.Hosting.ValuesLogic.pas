/// <summary>Plätze der Logik für Werte und Auswertung (#3093).</summary>
/// <remarks>
/// Auswerten, Variablen, Dialoge, Visualisierer, Werte ändern, Inline-Werte, angeheftete Werte, Werteverlauf,
/// Objektmarken und -zählung, DataSet-Tabelle, Hover-Baum, Rückgabewerte, Parallel auswerten und kein Zugriff auf
/// Wert. Wie in Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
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
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues,
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable;

type
  /// <summary>Logik der Fenster „Auswerten“ und „Variablen“.</summary>
  TAtlasDebugEvaluateSlot = TAtlasDebugLogic<IAtlasDebugEvaluateLogic>;
  /// <summary>Logik des Fensters „Variablen“.</summary>
  TAtlasDebugVariablesSlot = TAtlasDebugLogic<IAtlasDebugVariablesLogic>;
  /// <summary>Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke.</summary>
  TAtlasDebugDialogsSlot = TAtlasDebugLogic<IAtlasDebugDialogsLogic>;
  /// <summary>Logik der Visualisierer und der eigenen Wertdarstellung.</summary>
  TAtlasDebugVisualizersSlot = TAtlasDebugLogic<IAtlasDebugVisualizersLogic>;
  /// <summary>Logik von „Werte ändern“.</summary>
  TAtlasDebugEditValueSlot = TAtlasDebugLogic<IAtlasDebugEditValueLogic>;
  /// <summary>Logik der Inline-Werte.</summary>
  TAtlasDebugInlineValuesSlot = TAtlasDebugLogic<IAtlasDebugInlineValuesLogic>;
  /// <summary>Logik der angehefteten Werte.</summary>
  TAtlasDebugPinsSlot = TAtlasDebugLogic<IAtlasDebugPinsLogic>;
  /// <summary>Logik des Werteverlaufs aus Logpunkten.</summary>
  TAtlasDebugValueSeriesSlot = TAtlasDebugLogic<IAtlasDebugValueSeriesLogic>;
  /// <summary>Logik der markierten Objekte (#839).</summary>
  TAtlasDebugObjectMarksSlot = TAtlasDebugLogic<IAtlasDebugObjectMarksLogic>;
  /// <summary>Logik der Objektzählung (#858).</summary>
  TAtlasDebugObjectCountSlot = TAtlasDebugLogic<IAtlasDebugObjectCountLogic>;
  /// <summary>Logik der Datenmenge als Tabelle (#3024).</summary>
  TAtlasDebugDataSetTableSlot = TAtlasDebugLogic<IAtlasDebugDataSetTableLogic>;
  /// <summary>Logik des Hover-Baums (#895).</summary>
  TAtlasDebugHoverTreeSlot = TAtlasDebugLogic<IAtlasDebugHoverTreeLogic>;
  /// <summary>Logik der Rückgabewerte (#844).</summary>
  TAtlasDebugReturnValuesSlot = TAtlasDebugLogic<IAtlasDebugReturnValuesLogic>;
  /// <summary>Logik von „Parallel auswerten“ (#866).</summary>
  TAtlasDebugParallelWatchSlot = TAtlasDebugLogic<IAtlasDebugParallelWatchLogic>;
  /// <summary>Logik von „kein Zugriff auf Wert“ (#840).</summary>
  TAtlasDebugUnavailableSlot = TAtlasDebugLogic<IAtlasDebugUnavailableLogic>;

implementation

end.
