/// <summary>Füllt die Plätze der Logik für Werte und Auswertung und nimmt sie in umgekehrter Reihenfolge
/// zurück.</summary>
/// <remarks>
/// Füllt die Plätze der Werte und Auswertung (#3093, Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic): erzeugt die
/// Providers jedes Bereichs, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Values;

interface

/// <summary>Logik der Werte und Auswertung setzen.</summary>
procedure UseValuesLogic;
/// <summary>Logik der Werte und Auswertung zurücknehmen.</summary>
procedure ReleaseValuesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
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
  TAtlasDebugEvaluateSlot.Use(TAtlasDebugEvaluateLogic.Create);
  TAtlasDebugVariablesSlot.Use(TAtlasDebugVariablesLogic.Create);
  TAtlasDebugDialogsSlot.Use(TAtlasDebugDialogsLogic.Create);
  TAtlasDebugVisualizersSlot.Use(TAtlasDebugVisualizersLogic.Create);
  TAtlasDebugEditValueSlot.Use(TAtlasDebugEditValueLogic.Create);
  TAtlasDebugInlineValuesSlot.Use(TAtlasDebugInlineValuesLogic.Create);
  TAtlasDebugPinsSlot.Use(TAtlasDebugPinsLogic.Create);
  TAtlasDebugValueSeriesSlot.Use(TAtlasDebugValueSeriesLogic.Create);
  TAtlasDebugObjectMarksSlot.Use(TAtlasDebugObjectMarksLogic.Create);
  TAtlasDebugObjectCountSlot.Use(TAtlasDebugObjectCountLogic.Create);
  TAtlasDebugDataSetTableSlot.Use(TAtlasDebugDataSetTableLogic.Create);
  TAtlasDebugHoverTreeSlot.Use(TAtlasDebugHoverTreeLogic.Create);
  TAtlasDebugReturnValuesSlot.Use(TAtlasDebugReturnValuesLogic.Create);
  TAtlasDebugParallelWatchSlot.Use(TAtlasDebugParallelWatchLogic.Create);
  TAtlasDebugUnavailableSlot.Use(TAtlasDebugUnavailableLogic.Create);
end;

procedure ReleaseValuesLogic;
begin
  TAtlasDebugUnavailableSlot.Release;
  TAtlasDebugParallelWatchSlot.Release;
  TAtlasDebugReturnValuesSlot.Release;
  TAtlasDebugHoverTreeSlot.Release;
  TAtlasDebugDataSetTableSlot.Release;
  TAtlasDebugObjectCountSlot.Release;
  TAtlasDebugObjectMarksSlot.Release;
  TAtlasDebugValueSeriesSlot.Release;
  TAtlasDebugPinsSlot.Release;
  TAtlasDebugInlineValuesSlot.Release;
  TAtlasDebugEditValueSlot.Release;
  TAtlasDebugVisualizersSlot.Release;
  TAtlasDebugDialogsSlot.Release;
  TAtlasDebugVariablesSlot.Release;
  TAtlasDebugEvaluateSlot.Release;
end;

end.
