/// <summary>Logik aller Bereiche, die das Hosting des Debuggers braucht.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Debuggers (#3093): Hosting (VCL- und IDE-Code) ruft Providers und Internals des
/// Features nie direkt auf. Jeder Bereich beschreibt die Logik, die seine Fenster und IDE-Teile brauchen, als Interface
/// in seinem Contract (Atlas.IDE.Debugger.Debug.Contract.*), eine Klasse in
/// Atlas.IDE.Debugger.Debug.Providers.&lt;Bereich&gt; setzt es um. Die Composition
/// (Atlas.IDE.Debugger.Debug.Composition) erzeugt sie; die Shell gibt sie an TAtlasDebugContext
/// (Atlas.IDE.Debugger.Debug.Hosting.Context) weiter, und jedes Objekt des Hostings bekommt ihn im Konstruktor.
/// Ansichten ohne Zugriff auf die IDE nehmen nur TAtlasDebugLogic: Sie bleiben damit frei von der Open Tools API und
/// lassen sich ohne laufende IDE prüfen.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Logic;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

type
  /// <summary>Logik aller Bereiche; die Composition füllt jedes Feld.</summary>
  TAtlasDebugLogicSet = record
    /// <summary>Logik des Aufrufstapels.</summary>
    CallStack: IAtlasDebugCallStackLogic;
    /// <summary>Logik für Sitzung, Halt, Exceptions und Threads.</summary>
    Stops: TAtlasDebugStopLogic;
    /// <summary>Logik der Haltepunkte.</summary>
    Breakpoints: TAtlasDebugBreakpointLogic;
    /// <summary>Logik für Lauf, Prozesse und Speicher.</summary>
    Run: TAtlasDebugRunLogic;
    /// <summary>Logik der Werte und der Auswertung.</summary>
    Values: TAtlasDebugValueLogic;
  end;

  /// <summary>Logik aller Bereiche als Objekt; unveränderlich nach dem Anlegen.</summary>
  TAtlasDebugLogic = class
  private
    FLogic: TAtlasDebugLogicSet;
  public
    /// <summary>Übernimmt die Logik der Bereiche.</summary>
    constructor Create(const ALogic: TAtlasDebugLogicSet);
    /// <summary>Logik des Aufrufstapels.</summary>
    property CallStackLogic: IAtlasDebugCallStackLogic read FLogic.CallStack;
    /// <summary>Logik für Sitzung, Halt, Exceptions und Threads.</summary>
    property StopLogic: TAtlasDebugStopLogic read FLogic.Stops;
    /// <summary>Logik der Haltepunkte.</summary>
    property BreakpointLogic: TAtlasDebugBreakpointLogic read FLogic.Breakpoints;
    /// <summary>Logik für Lauf, Prozesse und Speicher.</summary>
    property RunLogic: TAtlasDebugRunLogic read FLogic.Run;
    /// <summary>Logik der Werte und der Auswertung.</summary>
    property ValueLogic: TAtlasDebugValueLogic read FLogic.Values;
  end;

implementation

{ TAtlasDebugLogic }

constructor TAtlasDebugLogic.Create(const ALogic: TAtlasDebugLogicSet);
begin
  inherited Create;
  FLogic := ALogic;
end;

end.
