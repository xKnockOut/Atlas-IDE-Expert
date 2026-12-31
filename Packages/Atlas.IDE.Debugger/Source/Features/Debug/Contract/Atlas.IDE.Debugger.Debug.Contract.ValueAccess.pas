/// <summary>Vertrag: Werte im angehaltenen Programm und ihre Ergänzungen für die Adapters des Features.</summary>
/// <remarks>
/// Atlas.IDE.Debugger.Debug.Adapters.ValueSource und .ValueDetails (#2929) bieten Base und den Editor-Funktionen die
/// Werte an und kennen die Open Tools API nicht; das Hosting setzt diese Verträge um
/// (Atlas.IDE.Debugger.Debug.Hosting.ValueAccess). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ValueAccess;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Auswertung im angehaltenen Programm mit höchstens einer ausstehenden Antwort.</summary>
  IAtlasDebugValueAccess = interface
    ['{5D1E93B7-6A0C-4F82-B4D9-1C7E8A2F5063}']
    /// <summary>Ist ein Programm angehalten?</summary>
    function Stopped: Boolean;
    /// <summary>Wertet AExpression an AFileName, ALine (1-basiert) aus; ASideEffects erlaubt Aufrufe. Antwortet der
    /// Debugger verzögert, kommt der Wert später an AOnDone.</summary>
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Wie Evaluate ohne Aufrufe, wartet aber nicht auf eine verzögerte Antwort.</summary>
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    /// <summary>Verwirft die ausstehende Antwort.</summary>
    procedure Cancel;
  end;

  /// <summary>Teil des Debuggers, der dem Wert im Hover Aktionen, Zeilen oder Etiketten gibt: Baum (#895), Pins
  /// (#526), Ändern (#868), markierte Objekte (#839). Was nicht läuft, liefert nichts.</summary>
  IAtlasDebugHoverPart = interface
    ['{B80F2A46-D7C1-4E59-A3F6-92E5D0B1784C}']
    /// <summary>Aktionen unter dem Wert AValue; leer ohne.</summary>
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    /// <summary>Führt die Aktion AAction zu AValue an AFileName, ALine (1-basiert) aus; False, wenn sie zu einem
    /// anderen Teil gehört.</summary>
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
    /// <summary>AValue mit den Ergänzungen dieses Teils; ARefresh, sobald Ausstehendes da ist.</summary>
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
  end;

  /// <summary>Was genau ein Teil des Debuggers zum Wert im Hover weiß.</summary>
  IAtlasDebugHoverAccess = interface
    ['{37C9E5D2-8B14-4A60-9F7D-E06A3C5B21F8}']
    /// <summary>AValue mit vorläufiger Erklärung von „kein Zugriff“ (#840); die fertige kommt später an ADone.
    /// </summary>
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    /// <summary>Führt die Korrektur AFix aus AValue.Note.Fixes aus.</summary>
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    /// <summary>Klappt die Zeile ARow des Baums auf bzw. zu oder lädt nach.</summary>
    procedure Row(ARow: Integer);
    /// <summary>Dürfen Ausdrücke mit Aufrufen ausgewertet werden (#3110)?</summary>
    function SideEffectsAllowed: Boolean;
  end;

implementation

end.
