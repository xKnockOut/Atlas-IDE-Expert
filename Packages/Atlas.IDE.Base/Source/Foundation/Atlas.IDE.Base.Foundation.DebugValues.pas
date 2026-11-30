unit Atlas.IDE.Base.Foundation.DebugValues;

// Vertrag zwischen Modulen (Modulregel 6): Das Modul, das den Debugger der IDE kennt (der Debugger), stellt über
// seinen Scope eine IAtlasDebugValueSource bereit: Werte von Ausdrücken im angehaltenen Prozess für den Hover und
// den Tooltip der IDE (#891). Base fragt sie bei jedem Aufruf über die Registry und hält keinen Verweis; ohne Modul
// zeigt der Hover keinen Debugwert. Nur Interfaces, kein Code.

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Werte im angehaltenen Debugger. Eine Quelle führt höchstens eine verzögerte Auswertung; eine neue
  /// oder Cancel verwirft sie, ebenso das Abmelden des Moduls. Alle Aufrufe im Hauptthread der IDE.</summary>
  IAtlasDebugValueSource = interface
    ['{3E6A1C84-9B27-4F5D-A0E3-7C52D8B14F69}']
    /// <summary>Ist ein Prozess angehalten (Halt, Fehler, Exception)?</summary>
    function Stopped: Boolean;
    /// <summary>Wertet AExpression im Kontext von AFileName und ALine (1-basiert) aus. Sofort fertig: Wert bzw.
    /// Fehler; verzögert: Pending, AOnDone kommt später im Hauptthread. None ohne angehaltenen Prozess.
    /// ASideEffects erlaubt Funktionsaufrufe im Ausdruck.</summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Wie Evaluate ohne Nebenwirkungen, wartet aber nicht auf eine verzögerte Antwort.</summary>
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    /// <summary>Laufende Auswertung verwerfen; ihr Ergebnis kommt nicht mehr.</summary>
    procedure Cancel;
  end;

implementation

end.
