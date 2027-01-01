/// <summary>Erzeugt die Logik für Werte und Auswertung.</summary>
/// <remarks>
/// Logik für Werte und Auswertung (#3093): erzeugt die Providers
/// jedes Bereichs und gibt sie als TAtlasDebugValueLogic (Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic)
/// heraus.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Values;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

/// <summary>Neue Logik; jedes Feld ist besetzt.</summary>
function NewValueLogic: TAtlasDebugValueLogic;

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

function NewValueLogic: TAtlasDebugValueLogic;
begin
  Result.Evaluate := TAtlasDebugEvaluateLogic.Create;
  Result.Variables := TAtlasDebugVariablesLogic.Create;
  Result.Dialogs := TAtlasDebugDialogsLogic.Create;
  Result.Visualizers := TAtlasDebugVisualizersLogic.Create;
  Result.EditValue := TAtlasDebugEditValueLogic.Create;
  Result.InlineValues := TAtlasDebugInlineValuesLogic.Create;
  Result.Pins := TAtlasDebugPinsLogic.Create;
  Result.ValueSeries := TAtlasDebugValueSeriesLogic.Create;
  Result.ObjectMarks := TAtlasDebugObjectMarksLogic.Create;
  Result.ObjectCount := TAtlasDebugObjectCountLogic.Create;
  Result.DataSetTable := TAtlasDebugDataSetTableLogic.Create;
  Result.HoverTree := TAtlasDebugHoverTreeLogic.Create;
  Result.ReturnValues := TAtlasDebugReturnValuesLogic.Create;
  Result.ParallelWatch := TAtlasDebugParallelWatchLogic.Create;
  Result.Unavailable := TAtlasDebugUnavailableLogic.Create;
end;

end.
