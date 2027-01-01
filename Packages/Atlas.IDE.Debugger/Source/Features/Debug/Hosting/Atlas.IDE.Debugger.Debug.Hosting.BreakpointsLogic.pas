/// <summary>Plätze der Logik für Haltepunkte; Zugriff nur über diese Namen.</summary>
/// <remarks>
/// Plätze der Logik für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
/// Anweisung, Daten-, Objekt- und Ereignishaltepunkte, Anker, Sätze) (#3093). Wie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic nur über
/// diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic;

interface

uses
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
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

type
  /// <summary>Logik der Haltepunkte; die Composition füllt jedes Feld.</summary>
  TAtlasDebugBreakpointLogic = record
    /// <summary>Logik der Prüfung der Haltepunkte.</summary>
    BreakpointCheck: IAtlasBreakpointCheckLogic;
    /// <summary>Logik der Regeln an Haltepunkten.</summary>
    BreakpointRules: IAtlasBreakpointRulesLogic;
    /// <summary>Logik der Etiketten an Haltepunkten.</summary>
    BreakpointTags: IAtlasBreakpointTagsLogic;
    /// <summary>Logik der Haltepunkte auf Methoden.</summary>
    MethodBreakpoints: IAtlasMethodBreakpointsLogic;
    /// <summary>Logik der Logpunkte.</summary>
    Logpoint: IAtlasLogpointLogic;
    /// <summary>Logik von „Ausführen bis“.</summary>
    RunTo: IAtlasRunToLogic;
    /// <summary>Logik der nächsten Anweisung.</summary>
    NextStatement: IAtlasNextStatementLogic;
    /// <summary>Logik des Anhaltens bei Datenänderung.</summary>
    DataBreak: IAtlasDataBreakLogic;
    /// <summary>Logik der Datenhaltepunkte.</summary>
    DataBreakpoint: IAtlasDataBreakpointLogic;
    /// <summary>Logik der Haltepunkte je Objekt.</summary>
    InstanceBreakpoint: IAtlasInstanceBreakpointLogic;
    /// <summary>Logik des Anhaltens beim nächsten Ereignis.</summary>
    EventBreak: IAtlasEventBreakLogic;
    /// <summary>Logik der Anker an Haltepunkten.</summary>
    BreakpointAnchors: IAtlasBreakpointAnchorsLogic;
    /// <summary>Logik der Haltepunktsätze.</summary>
    BreakpointSets: IAtlasBreakpointSetsLogic;
  end;

implementation

end.
