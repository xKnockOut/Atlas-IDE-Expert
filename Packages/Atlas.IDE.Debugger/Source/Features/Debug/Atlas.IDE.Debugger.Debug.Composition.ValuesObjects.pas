/// <summary>Objekte des Debuggers für Werte und Auswertung, Speicher.</summary>
/// <remarks>
/// Erzeugt die Dienste des Hostings in der Reihenfolge ihrer Abhängigkeiten und reicht jedem die Objekte, die er
/// braucht, im Konstruktor. Eigentümer ist TAtlasDebugOwner; der Record gibt sie nur weiter.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.ValuesObjects;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Composition.Owner,
  Atlas.IDE.Debugger.Debug.Hosting.DataSetTable,
  Atlas.IDE.Debugger.Debug.Hosting.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Hosting.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.Elapsed,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateWindow,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.Pins,
  Atlas.IDE.Debugger.Debug.Hosting.ReturnValues,
  Atlas.IDE.Debugger.Debug.Hosting.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.WhyHere,
  Atlas.IDE.Debugger.Debug.Hosting.WithQualify,
  Atlas.IDE.Debugger.Debug.Hosting.DisplayRules,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectSummary,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCount,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTimeline,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValues,
  Atlas.IDE.Debugger.Debug.Hosting.Variables;

type
  /// <summary>Werte und Auswertung, Speicher.</summary>
  TAtlasDebugValuesObjects = record
    /// <summary>Datenmenge als Tabelle.</summary>
    DataSetTable: TAtlasIdeDebugDataSetTable;
    /// <summary>Vervollständigung in den Debugger-Dialogen der IDE (#538).</summary>
    DialogCompletion: TAtlasIdeDebugDialogCompletion;
    /// <summary>Werte ändern (#868).</summary>
    EditValue: TAtlasIdeDebugEditValue;
    /// <summary>Laufzeit zwischen Haltepunkten (#579).</summary>
    Elapsed: TAtlasIdeDebugElapsed;
    /// <summary>Andockbares Fenster „Auswerten“.</summary>
    EvaluateWindow: TAtlasIdeDebugEvaluateWindow;
    /// <summary>Andockbares Fenster „Atlas: Speicher“.</summary>
    MemoryWindow: TAtlasIdeDebugMemoryWindow;
    /// <summary>Markierte Objekte (#839).</summary>
    ObjectMarks: TAtlasIdeDebugObjectMarks;
    /// <summary>Angeheftete Werte (#526).</summary>
    Pins: TAtlasIdeDebugPins;
    /// <summary>Rückgabewerte (#844).</summary>
    ReturnValues: TAtlasIdeDebugReturnValues;
    /// <summary>Erklärung für „kein Zugriff auf Wert“ (#840).</summary>
    Unavailable: TAtlasIdeDebugUnavailable;
    /// <summary>Andockbares Fenster „Variablen“.</summary>
    VariablesWindow: TAtlasIdeDebugVariablesWindow;
    /// <summary>Visualisierer für häufige Typen (#835).</summary>
    Visualizers: TAtlasIdeVisualizers;
    /// <summary>„Warum bin ich hier?“ (#1878).</summary>
    WhyHere: TAtlasIdeDebugWhyHere;
    /// <summary>with-Variable im Fenster „Auswerten“ (#3491).</summary>
    WithQualify: TAtlasIdeDebugWithQualify;
    /// <summary>Eigene Wertdarstellung je Typ (#854).</summary>
    DisplayRules: TAtlasIdeDisplayRules;
    /// <summary>Zusammenfassung von Objekten (#3110).</summary>
    ObjectSummary: TAtlasIdeDebugObjectSummary;
    /// <summary>Objektzählung im Fenster „Atlas: Speicher“ (#858).</summary>
    ObjectCount: TAtlasIdeDebugObjectCount;
    /// <summary>Speicherverlauf (#858).</summary>
    MemoryTimeline: TAtlasIdeDebugMemoryTimeline;
    /// <summary>Fenster „Auswerten“ (#784) samt seiner Zusätze zum Wert.</summary>
    Evaluate: TAtlasIdeDebugEvaluate;
    /// <summary>Zerlegte Bedingung am Halt (#3927).</summary>
    ConditionBreakdown: TAtlasIdeDebugConditionBreakdown;
    /// <summary>Aufklappbarer Debug-Hover (#895).</summary>
    HoverTree: TAtlasIdeDebugHoverTree;
    /// <summary>Werte im Editor (#508).</summary>
    InlineValues: TAtlasIdeDebugInlineValues;
    /// <summary>Fenster „Variablen“ (#853).</summary>
    Variables: TAtlasIdeDebugVariables;
    /// <summary>Neue Objekte zum Kontext ADebug; AOwner gibt sie frei.</summary>
    class function New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner): TAtlasDebugValuesObjects; static;
  end;

implementation

{ TAtlasDebugValuesObjects }

class function TAtlasDebugValuesObjects.New(ADebug: TAtlasDebugContext;
  AOwner: TAtlasDebugOwner): TAtlasDebugValuesObjects;
begin
  Result.DataSetTable := TAtlasIdeDebugDataSetTable.Create(ADebug);
  Result.DialogCompletion := TAtlasIdeDebugDialogCompletion.Create(ADebug);
  Result.EditValue := TAtlasIdeDebugEditValue.Create(ADebug);
  Result.Elapsed := TAtlasIdeDebugElapsed.Create(ADebug);
  Result.EvaluateWindow := TAtlasIdeDebugEvaluateWindow.Create(ADebug);
  Result.MemoryWindow := TAtlasIdeDebugMemoryWindow.Create(ADebug);
  Result.ObjectMarks := TAtlasIdeDebugObjectMarks.Create(ADebug);
  Result.Pins := TAtlasIdeDebugPins.Create(ADebug);
  Result.ReturnValues := TAtlasIdeDebugReturnValues.Create(ADebug);
  Result.Unavailable := TAtlasIdeDebugUnavailable.Create(ADebug);
  Result.VariablesWindow := TAtlasIdeDebugVariablesWindow.Create(ADebug);
  Result.Visualizers := TAtlasIdeVisualizers.Create(ADebug);
  Result.WhyHere := TAtlasIdeDebugWhyHere.Create(ADebug);
  Result.WithQualify := TAtlasIdeDebugWithQualify.Create(ADebug);
  Result.DisplayRules := TAtlasIdeDisplayRules.Create(ADebug, Result.Visualizers);
  Result.ObjectSummary := TAtlasIdeDebugObjectSummary.Create(ADebug, Result.Visualizers);
  Result.ObjectCount := TAtlasIdeDebugObjectCount.Create(ADebug, Result.MemoryWindow);
  Result.MemoryTimeline := TAtlasIdeDebugMemoryTimeline.Create(ADebug, Result.MemoryWindow, Result.ObjectCount);
  Result.Evaluate := TAtlasIdeDebugEvaluate.Create(ADebug, Result.DataSetTable, Result.DialogCompletion,
    Result.EvaluateWindow, Result.Unavailable, Result.WithQualify);
  Result.ConditionBreakdown := TAtlasIdeDebugConditionBreakdown.Create(ADebug, Result.Evaluate, Result.Unavailable);
  Result.HoverTree := TAtlasIdeDebugHoverTree.Create(ADebug, Result.Evaluate);
  Result.InlineValues := TAtlasIdeDebugInlineValues.Create(ADebug, Result.Unavailable);
  Result.Variables := TAtlasIdeDebugVariables.Create(ADebug, Result.EditValue, Result.VariablesWindow);
  AOwner.Own([Result.DataSetTable, Result.DialogCompletion, Result.EditValue, Result.Elapsed, Result.EvaluateWindow,
    Result.MemoryWindow, Result.ObjectMarks, Result.Pins, Result.ReturnValues, Result.Unavailable,
    Result.VariablesWindow, Result.Visualizers, Result.WhyHere, Result.WithQualify, Result.DisplayRules,
    Result.ObjectSummary, Result.ObjectCount, Result.MemoryTimeline, Result.Evaluate, Result.ConditionBreakdown,
    Result.HoverTree, Result.InlineValues, Result.Variables]);
end;

end.
