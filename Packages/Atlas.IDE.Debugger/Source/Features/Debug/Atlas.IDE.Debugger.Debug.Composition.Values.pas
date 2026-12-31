/// <summary>Füllt die Plätze der Logik für Werte und Auswertung und nimmt sie in umgekehrter Reihenfolge
/// zurück.</summary>
/// <remarks>
/// Füllt die Plätze der Werte und Auswertung (#3093, Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic): ruft die
/// Composition jedes Bereichs auf, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Values;

interface

/// <summary>Logik der Werte und Auswertung setzen.</summary>
procedure UseValuesLogic;
/// <summary>Logik der Werte und Auswertung zurücknehmen.</summary>
procedure ReleaseValuesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition.Evaluate,
  Atlas.IDE.Debugger.Debug.Composition.Variables,
  Atlas.IDE.Debugger.Debug.Composition.Dialogs,
  Atlas.IDE.Debugger.Debug.Composition.Visualizers,
  Atlas.IDE.Debugger.Debug.Composition.EditValue,
  Atlas.IDE.Debugger.Debug.Composition.InlineValues,
  Atlas.IDE.Debugger.Debug.Composition.Pins,
  Atlas.IDE.Debugger.Debug.Composition.ValueSeries,
  Atlas.IDE.Debugger.Debug.Composition.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Composition.ObjectCount,
  Atlas.IDE.Debugger.Debug.Composition.DataSetTable,
  Atlas.IDE.Debugger.Debug.Composition.HoverTree,
  Atlas.IDE.Debugger.Debug.Composition.ReturnValues,
  Atlas.IDE.Debugger.Debug.Composition.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Composition.Unavailable;

procedure UseValuesLogic;
begin
  UseEvaluateLogic;
  UseVariablesLogic;
  UseDialogsLogic;
  UseVisualizersLogic;
  UseEditValueLogic;
  UseInlineValuesLogic;
  UsePinsLogic;
  UseValueSeriesLogic;
  UseObjectMarksLogic;
  UseObjectCountLogic;
  UseDataSetTableLogic;
  UseHoverTreeLogic;
  UseReturnValuesLogic;
  UseParallelWatchLogic;
  UseUnavailableLogic;
end;

procedure ReleaseValuesLogic;
begin
  ReleaseUnavailableLogic;
  ReleaseParallelWatchLogic;
  ReleaseReturnValuesLogic;
  ReleaseHoverTreeLogic;
  ReleaseDataSetTableLogic;
  ReleaseObjectCountLogic;
  ReleaseObjectMarksLogic;
  ReleaseValueSeriesLogic;
  ReleasePinsLogic;
  ReleaseInlineValuesLogic;
  ReleaseEditValueLogic;
  ReleaseVisualizersLogic;
  ReleaseDialogsLogic;
  ReleaseVariablesLogic;
  ReleaseEvaluateLogic;
end;

end.
