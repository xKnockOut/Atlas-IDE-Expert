/// <summary>Objekte des Debuggers für Haltepunkte und nächste Anweisung.</summary>
/// <remarks>
/// Erzeugt die Dienste des Hostings in der Reihenfolge ihrer Abhängigkeiten und reicht jedem die Objekte, die er
/// braucht, im Konstruktor. Eigentümer ist TAtlasDebugOwner; der Record gibt sie nur weiter.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.BreakpointsObjects;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Composition.Owner,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointList,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreak,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreak,
  Atlas.IDE.Debugger.Debug.Hosting.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatement,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementColumn,
  Atlas.IDE.Debugger.Debug.Hosting.RunTo,
  Atlas.IDE.Debugger.Debug.Hosting.RunToColumn;

type
  /// <summary>Haltepunkte und nächste Anweisung.</summary>
  TAtlasDebugBreakpointsObjects = record
    /// <summary>Haltepunkte, die mit dem Code wandern (#841).</summary>
    BreakpointAnchors: TAtlasIdeBreakpointAnchors;
    /// <summary>Prüfung der Haltepunkte vor dem Start (#577).</summary>
    BreakpointCheck: TAtlasIdeBreakpointCheck;
    /// <summary>Haltepunkt-Sätze (#586).</summary>
    BreakpointSets: TAtlasIdeBreakpointSets;
    /// <summary>Andockbares Fenster „Haltepunkte“.</summary>
    BreakpointsWindow: TAtlasIdeDebugBreakpointsWindow;
    /// <summary>Abhängige Haltepunkte und Trefferbedingungen (#864).</summary>
    BreakpointRules: TAtlasIdeBreakpointRules;
    /// <summary>Zeilen und Ablauf des Haltepunktfensters (#863).</summary>
    BreakpointList: TAtlasIdeDebugBreakpointList;
    /// <summary>Anhalten bei Datenzugriff (#870).</summary>
    DataBreak: TAtlasIdeDataBreak;
    /// <summary>Anhalten, wenn sich ein Feld ändert (#584).</summary>
    DataBreakpoint: TAtlasIdeDataBreakpoint;
    /// <summary>Beim nächsten Ereignis anhalten (#856).</summary>
    EventBreak: TAtlasIdeEventBreak;
    /// <summary>Haltepunkt nur für ein Objekt (#857).</summary>
    InstanceBreakpoint: TAtlasIdeInstanceBreakpoint;
    /// <summary>Logpunkte (#583).</summary>
    Logpoints: TAtlasIdeLogpoints;
    /// <summary>Haltepunkte auf Methoden (#855).</summary>
    MethodBreakpoints: TAtlasIdeMethodBreakpoints;
    /// <summary>Nächste Anweisung setzen (#871).</summary>
    NextStatement: TAtlasIdeNextStatement;
    /// <summary>Spalte mit dem ziehbaren Ausführungspfeil (#871).</summary>
    NextStatementColumn: TAtlasIdeNextStatementColumn;
    /// <summary>Bis hier ausführen (#851).</summary>
    RunTo: TAtlasIdeRunTo;
    /// <summary>Spalte „Bis hier ausführen“ im Rand (#851).</summary>
    RunToColumn: TAtlasIdeRunToColumn;
    /// <summary>Neue Objekte zum Kontext ADebug; AOwner gibt sie frei.</summary>
    class function New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner): TAtlasDebugBreakpointsObjects; static;
  end;

implementation

{ TAtlasDebugBreakpointsObjects }

class function TAtlasDebugBreakpointsObjects.New(ADebug: TAtlasDebugContext;
  AOwner: TAtlasDebugOwner): TAtlasDebugBreakpointsObjects;
begin
  Result.BreakpointAnchors := TAtlasIdeBreakpointAnchors.Create(ADebug);
  Result.BreakpointCheck := TAtlasIdeBreakpointCheck.Create(ADebug);
  Result.BreakpointSets := TAtlasIdeBreakpointSets.Create(ADebug);
  Result.BreakpointsWindow := TAtlasIdeDebugBreakpointsWindow.Create(ADebug);
  Result.BreakpointRules := TAtlasIdeBreakpointRules.Create(ADebug, Result.BreakpointAnchors);
  Result.BreakpointList := TAtlasIdeDebugBreakpointList.Create(ADebug, Result.BreakpointCheck, Result.BreakpointRules,
    Result.BreakpointSets, Result.BreakpointsWindow);
  Result.DataBreak := TAtlasIdeDataBreak.Create(ADebug);
  Result.DataBreakpoint := TAtlasIdeDataBreakpoint.Create(ADebug);
  Result.EventBreak := TAtlasIdeEventBreak.Create(ADebug);
  Result.InstanceBreakpoint := TAtlasIdeInstanceBreakpoint.Create(ADebug);
  Result.Logpoints := TAtlasIdeLogpoints.Create(ADebug);
  Result.MethodBreakpoints := TAtlasIdeMethodBreakpoints.Create(ADebug);
  Result.NextStatement := TAtlasIdeNextStatement.Create(ADebug);
  Result.NextStatementColumn := TAtlasIdeNextStatementColumn.Create(ADebug, Result.NextStatement);
  Result.RunTo := TAtlasIdeRunTo.Create(ADebug);
  Result.RunToColumn := TAtlasIdeRunToColumn.Create(ADebug, Result.RunTo);
  AOwner.Own([Result.BreakpointAnchors, Result.BreakpointCheck, Result.BreakpointSets, Result.BreakpointsWindow,
    Result.BreakpointRules, Result.BreakpointList, Result.DataBreak, Result.DataBreakpoint, Result.EventBreak,
    Result.InstanceBreakpoint, Result.Logpoints, Result.MethodBreakpoints, Result.NextStatement,
    Result.NextStatementColumn, Result.RunTo, Result.RunToColumn]);
end;

end.
