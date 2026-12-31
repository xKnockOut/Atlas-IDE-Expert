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
  Atlas.IDE.Debugger.Debug.Providers.Evaluate,
  Atlas.IDE.Debugger.Debug.Providers.Variables,
  Atlas.IDE.Debugger.Debug.Providers.Dialogs,
  Atlas.IDE.Debugger.Debug.Providers.Visualizers,
  Atlas.IDE.Debugger.Debug.Providers.EditValue,
  Atlas.IDE.Debugger.Debug.Providers.InlineValues,
  Atlas.IDE.Debugger.Debug.Providers.Pins,
  Atlas.IDE.Debugger.Debug.Providers.ValueSeries,
  Atlas.IDE.Debugger.Debug.Providers.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Providers.ObjectCount,
  Atlas.IDE.Debugger.Debug.Providers.DataSetTable,
  Atlas.IDE.Debugger.Debug.Providers.HoverTree,
  Atlas.IDE.Debugger.Debug.Providers.ReturnValues,
  Atlas.IDE.Debugger.Debug.Providers.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Providers.Unavailable;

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
