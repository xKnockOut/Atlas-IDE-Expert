/// <summary>Plätze der Logik für Haltepunkte; Zugriff nur über diese Namen.</summary>
/// <remarks>
/// Plätze der Logik für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
/// Anweisung, Daten-, Objekt- und Ereignishaltepunkte, Anker, Sätze) (#3093). Wie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic nur über
/// diese Namen zugreifen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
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
  /// <summary>Logik der Anker an Haltepunkten.</summary>
  TAtlasDebugBreakpointAnchorsSlot = TAtlasDebugLogic<TAtlasBreakpointAnchorsLogic>;
  /// <summary>Logik der Haltepunktsätze.</summary>
  TAtlasDebugBreakpointSetsSlot = TAtlasDebugLogic<TAtlasBreakpointSetsLogic>;

implementation

end.
