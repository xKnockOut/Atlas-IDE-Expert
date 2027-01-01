/// <summary>Plätze der Logik für Werte und Auswertung (#3093).</summary>
/// <remarks>
/// Auswerten, Variablen, Dialoge, Visualisierer, Werte ändern, Inline-Werte, angeheftete Werte, Werteverlauf,
/// Objektmarken und -zählung, DataSet-Tabelle, Hover-Baum, Rückgabewerte, Parallel auswerten und kein Zugriff auf
/// Wert. Wie in Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

interface

uses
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
  /// <summary>Logik der Werte und der Auswertung; die Composition füllt jedes Feld.</summary>
  TAtlasDebugValueLogic = record
    /// <summary>Logik der Fenster „Auswerten“ und „Variablen“.</summary>
    Evaluate: IAtlasDebugEvaluateLogic;
    /// <summary>Logik des Fensters „Variablen“.</summary>
    Variables: IAtlasDebugVariablesLogic;
    /// <summary>Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke.</summary>
    Dialogs: IAtlasDebugDialogsLogic;
    /// <summary>Logik der Visualisierer und der eigenen Wertdarstellung.</summary>
    Visualizers: IAtlasDebugVisualizersLogic;
    /// <summary>Logik von „Werte ändern“.</summary>
    EditValue: IAtlasDebugEditValueLogic;
    /// <summary>Logik der Inline-Werte.</summary>
    InlineValues: IAtlasDebugInlineValuesLogic;
    /// <summary>Logik der angehefteten Werte.</summary>
    Pins: IAtlasDebugPinsLogic;
    /// <summary>Logik des Werteverlaufs aus Logpunkten.</summary>
    ValueSeries: IAtlasDebugValueSeriesLogic;
    /// <summary>Logik der markierten Objekte (#839).</summary>
    ObjectMarks: IAtlasDebugObjectMarksLogic;
    /// <summary>Logik der Objektzählung (#858).</summary>
    ObjectCount: IAtlasDebugObjectCountLogic;
    /// <summary>Logik der Datenmenge als Tabelle (#3024).</summary>
    DataSetTable: IAtlasDebugDataSetTableLogic;
    /// <summary>Logik des Hover-Baums (#895).</summary>
    HoverTree: IAtlasDebugHoverTreeLogic;
    /// <summary>Logik der Rückgabewerte (#844).</summary>
    ReturnValues: IAtlasDebugReturnValuesLogic;
    /// <summary>Logik von „Parallel auswerten“ (#866).</summary>
    ParallelWatch: IAtlasDebugParallelWatchLogic;
    /// <summary>Logik von „kein Zugriff auf Wert“ (#840).</summary>
    Unavailable: IAtlasDebugUnavailableLogic;
  end;

implementation

end.
