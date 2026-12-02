unit Atlas.IDE.Debugger.Debug.Contract.HoverTree;

// Aufklappbare Werte im Debug-Hover (#895) als Vertrag zwischen Logik und Hosting (#3093): Auswertung, Texte,
// IAtlasValueChanges und IAtlasHoverTree. Umgesetzt in Atlas.IDE.Debugger.Debug.HoverTree; das Hosting erreicht
// diese Logik über TAtlasDebugHoverTreeLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  /// <summary>Auswertung, die der Baum braucht. Properties: Eigenschaften aus dem Index für „Expression.“ statt
  /// einer Auswertung im Debugger; SideEffects: Getter, Funktionsaufrufe erlaubt. Key nennt den Knoten.</summary>
  TAtlasHoverTreeRequest = record
    Key: string;
    Expression: string;
    Properties: Boolean;
    SideEffects: Boolean;
  end;

  /// <summary>Texte der Zeilen, die nicht vom Debugger kommen.</summary>
  TAtlasHoverTreeTexts = record
    /// <summary>Getter, noch nicht ausgewertet.</summary>
    Evaluate: string;
    /// <summary>Auswertung läuft.</summary>
    Pending: string;
    /// <summary>„weitere %d …“.</summary>
    More: string;
  end;

  /// <summary>Werte früherer Halte je Kontext und Ausdruck (#895).</summary>
  IAtlasValueChanges = interface
    ['{6A4F1390-37DD-4C74-9BCE-E87D06254DB1}']
    /// <summary>Neuer Halt im Kontext AContext (Thread und Methode): Werte des vorigen Halts werden die alten.
    /// </summary>
    procedure BeginStop(const AContext: string);
    /// <summary>AText ist der Wert von AExpression in diesem Halt. Ergebnis: Wert eines früheren Halts im selben
    /// Kontext, wenn er anders war; sonst ''.</summary>
    function Observe(const AExpression, AText: string): string;
    /// <summary>Alles vergessen (Ende der Debug-Sitzung).</summary>
    procedure Clear;
  end;

  /// <summary>Baum zum Wert unter der Maus.</summary>
  IAtlasHoverTree = interface
    ['{B9F69BC8-D080-4DA8-B38C-61190E3A6AAC}']
    /// <summary>Wert im Hover: anderer Ausdruck oder Wert = neuer Baum (aufgeklappt, was es vorher war);
    /// sonst bleibt er.</summary>
    procedure Bind(const AExpression, AText: string);
    /// <summary>AValue mit Zeilen, altem Wert und Aufklappzustand der Wurzel; unverändert ohne passenden Baum.
    /// </summary>
    function Decorate(const AValue: TAtlasDebugValue): TAtlasDebugValue;
    /// <summary>Sichtbare Zeilen unter der Wurzel (leer, solange sie zugeklappt ist).</summary>
    function Rows: TArray<TAtlasDebugValueRow>;
    /// <summary>Klick auf Zeile ARow aus Rows (-1 die Wurzel): auf- bzw. zuklappen, Getter auswerten, weitere
    /// zeigen. False, wenn sich nichts ändert.</summary>
    function Click(ARow: Integer): Boolean;
    /// <summary>Nächste ausstehende Auswertung in Anzeigereihenfolge; False ohne.</summary>
    function NextRequest(out ARequest: TAtlasHoverTreeRequest): Boolean;
    /// <summary>Ergebnis der Auswertung zu AKey (Wert bzw. Fehlermeldung).</summary>
    procedure SetResult(const AKey: string; AOk: Boolean; const AText: string);
    /// <summary>Eigenschaften zu AKey aus dem Index; die nicht schon Felder sind, werden Getter.</summary>
    procedure SetProperties(const AKey: string; const ANames: TArray<string>);
    /// <summary>Baum verwerfen (neuer Halt); aufgeklappte Ausdrücke bleiben.</summary>
    procedure Reset;
    /// <summary>Baum und aufgeklappte Ausdrücke verwerfen (Ende der Sitzung).</summary>
    procedure Clear;
    function GetMaxChildren: Integer;
    procedure SetMaxChildren(AValue: Integer);
    function GetTexts: TAtlasHoverTreeTexts;
    procedure SetTexts(const AValue: TAtlasHoverTreeTexts);
    function GetShowChanges: Boolean;
    procedure SetShowChanges(AValue: Boolean);
    function GetAllowCalls: Boolean;
    procedure SetAllowCalls(AValue: Boolean);
    property MaxChildren: Integer read GetMaxChildren write SetMaxChildren;
    property Texts: TAtlasHoverTreeTexts read GetTexts write SetTexts;
    /// <summary>Alte Werte zeigen (debug.hoverChanges).</summary>
    property ShowChanges: Boolean read GetShowChanges write SetShowChanges;
    /// <summary>Ausdrücke mit Aufruf („(“) mit Nebenwirkungen auswerten (#3110).</summary>
    property AllowCalls: Boolean read GetAllowCalls write SetAllowCalls;
  end;

  /// <summary>Neue, leere Ablage früherer Werte.</summary>
  TAtlasValueChangesFactory = reference to function: IAtlasValueChanges;
  /// <summary>Neuer Baum; AChanges vergleicht mit früheren Halten (nil = ohne).</summary>
  TAtlasHoverTreeFactory = reference to function(const AChanges: IAtlasValueChanges): IAtlasHoverTree;
  /// <summary>Parameter für atlas/expressionCompletion auf AExpression („Kunde.“) in AUri, Zeile ALine
  /// (0-basiert).</summary>
  TAtlasHoverTreeCompletionParams = reference to function(const AUri: string; ALine: Integer;
    const AExpression: string): string;
  /// <summary>Namen der Eigenschaften (ohne Felder) aus der Antwort von atlas/expressionCompletion; nil, wenn sie
  /// fehlt oder kein JSON ist.</summary>
  TAtlasHoverTreePropertiesOf = reference to function(const AAnswer: string): TArray<string>;

  /// <summary>Logik des Hover-Baums für das Hosting.</summary>
  TAtlasDebugHoverTreeLogic = record
    NewChanges: TAtlasValueChangesFactory;
    NewTree: TAtlasHoverTreeFactory;
    CompletionParams: TAtlasHoverTreeCompletionParams;
    PropertiesOf: TAtlasHoverTreePropertiesOf;
  end;

implementation

end.
