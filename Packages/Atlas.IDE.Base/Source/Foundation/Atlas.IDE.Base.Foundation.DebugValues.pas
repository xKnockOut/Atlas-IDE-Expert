/// <summary>Vertrag zwischen Modulen: Werte von Ausdrücken im angehaltenen Programm und Ergänzungen des
/// Debuggers.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (Modulregel 6): Das Modul, das den Debugger der IDE kennt (der Debugger), stellt über
/// seinen Scope eine IAtlasDebugValueSource bereit: Werte von Ausdrücken im angehaltenen Prozess für den Hover und
/// den Tooltip der IDE (#891). Base fragt sie bei jedem Aufruf über die Registry und hält keinen Verweis; ohne Modul
/// zeigt der Hover keinen Debugwert. Dazu IAtlasDebugValueDetails mit den Ergänzungen des Debuggers im Hover
/// (#2929) und IAtlasDebugValueLookup, über das Base beide den Editor-Funktionen nennt. Nur Interfaces, kein Code.
/// </remarks>
unit Atlas.IDE.Base.Foundation.DebugValues;

interface

uses
  System.SysUtils,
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

  /// <summary>Ergänzungen des Debuggers zum Wert im Hover (#526, #840, #868, #895, #839, #3110): Erklärung bei
  /// „kein Zugriff“, Korrekturen, Aktionen unter dem Wert, Baum und Etiketten, Auswertung mit Aufrufen. Was gerade
  /// nicht läuft, liefert den Wert unverändert bzw. nichts. Alle Aufrufe im Hauptthread der IDE.</summary>
  IAtlasDebugValueDetails = interface
    ['{8C4D2E71-A05B-4F93-B6D8-3E19F7A2C540}']
    /// <summary>AValue mit vorläufiger Erklärung von „kein Zugriff“; die fertige kommt später an ADone.</summary>
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Korrektur AFix (Index in AValue.Note.Fixes) ausführen.</summary>
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    /// <summary>Aktionen unter dem Wert AValue (Kopieren, Anheften, Ändern); leer ohne.</summary>
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    /// <summary>Aktion mit Id AAction für AValue an AFileName, ALine (1-basiert) ausführen.</summary>
    procedure Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
    /// <summary>AValue an AFileName, ALine (1-basiert) mit Zeilen, altem Wert und Etiketten; ARefresh im
    /// Hauptthread, sobald ausstehende Kinder da sind.</summary>
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
    /// <summary>Zeile ARow (Index in AValue.Rows, -1 der Wert selbst) auf- bzw. zuklappen oder nachladen.</summary>
    procedure Row(const AValue: TAtlasDebugValue; ARow: Integer);
    /// <summary>Dürfen Ausdrücke mit Aufrufen (Getter, Funktionen) im Hover ausgewertet werden?</summary>
    function SideEffectsAllowed: Boolean;
  end;

  /// <summary>Stellt Base bereit (#2929): Quelle und Ergänzungen der Debugwerte, bei jedem Aufruf frisch aus der
  /// Registry; der Aufrufer hält das Ergebnis nicht über den Aufruf hinaus. Nur im Hauptthread.</summary>
  IAtlasDebugValueLookup = interface
    ['{E6537835-55AC-41E4-8C56-0C1D2CE9BC9D}']
    /// <summary>Angemeldete Quelle; nil ohne Modul.</summary>
    function Source: IAtlasDebugValueSource;
    /// <summary>Ergänzungen des Debuggers; False ohne Modul.</summary>
    function Details(out ADetails: IAtlasDebugValueDetails): Boolean;
  end;

implementation

end.
