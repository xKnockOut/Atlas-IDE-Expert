unit Atlas.IDE.Debugger.Debug.Contract.Evaluate;

// Fenster „Auswerten“ (#784) und „Variablen“ (#853) als Vertrag zwischen Logik und Hosting (#3093): die Zeilen als
// Baum (IAtlasEvalNode, IAtlasEvalList), die Auswertung in Zeitscheiben (IAtlasEvalSlices) und ihre Datentypen.
// Umgesetzt in Atlas.IDE.Debugger.Debug.Evaluate, .EvalSlices und .EvaluateRows; das Hosting erreicht diese Logik
// über TAtlasDebugEvaluateLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasEvalPart = record
    Name: string;
    Value: string;
    /// <summary>Ohne Namen im Ergebnis (Array): Index ab 0.</summary>
    Indexed: Boolean;
  end;

  TAtlasEvalParts = TArray<TAtlasEvalPart>;

  TAtlasEvalView = (Text, Lines, Json, Hex);

  TAtlasEvalState = (Pending, Value, Error, Unavailable);

  /// <summary>Zeile des Fensters „Auswerten“ bzw. „Variablen“ als Knoten im Baum. Der Schlüssel ist der Pfad vom
  /// Ausdruck bis zum Feld; über ihn merkt die Liste den Wert des vorigen Halts.</summary>
  IAtlasEvalNode = interface
    ['{381674D0-419A-49B1-B94F-4E9223DB148B}']
    function GetValue: string;
    procedure SetValue(const AValue: string);
    function GetState: TAtlasEvalState;
    procedure SetState(AValue: TAtlasEvalState);
    function GetChanged: Boolean;
    procedure SetChanged(AValue: Boolean);
    function GetExpanded: Boolean;
    procedure SetExpanded(AValue: Boolean);
    function GetChildrenLoaded: Boolean;
    procedure SetChildrenLoaded(AValue: Boolean);
    function GetFromParts: Boolean;
    procedure SetFromParts(AValue: Boolean);
    function GetPinned: Boolean;
    procedure SetPinned(AValue: Boolean);
    function GetParent: IAtlasEvalNode;
    function GetName: string;
    function GetExpression: string;
    function GetKey: string;
    function GetChildCount: Integer;
    function GetChild(AIndex: Integer): IAtlasEvalNode;
    /// <summary>Kinder entfernen; danach weder geladen noch aus Teilen.</summary>
    procedure ClearChildren;
    /// <summary>Neues Kind mit Namen und Ausdruck; Schlüssel aus dem eigenen und dem Namen.</summary>
    function AddChild(const AName, AExpression: string): IAtlasEvalNode;
    /// <summary>Lässt sich aufklappen: Wert ausgewertet und nicht einfach.</summary>
    function CanExpand: Boolean;
    property Value: string read GetValue write SetValue;
    property State: TAtlasEvalState read GetState write SetState;
    /// <summary>Seit dem letzten Halt geändert.</summary>
    property Changed: Boolean read GetChanged write SetChanged;
    property Expanded: Boolean read GetExpanded write SetExpanded;
    /// <summary>Kinder geholt (Felder bzw. Teile); bis dahin nur ein Platzhalter im Baum.</summary>
    property ChildrenLoaded: Boolean read GetChildrenLoaded write SetChildrenLoaded;
    /// <summary>Kinder aus den Teilen des Ergebnis-Strings statt eigener Auswertung.</summary>
    property FromParts: Boolean read GetFromParts write SetFromParts;
    /// <summary>Festgeheftet (Strg+Enter): bleibt über Halte und Sitzungen.</summary>
    property Pinned: Boolean read GetPinned write SetPinned;
    /// <summary>Elternknoten; nil an der Wurzel.</summary>
    property Parent: IAtlasEvalNode read GetParent;
    property Name: string read GetName;
    /// <summary>'' bei Kindern aus Teilen: Wert steht schon fest.</summary>
    property Expression: string read GetExpression;
    property Key: string read GetKey;
    property ChildCount: Integer read GetChildCount;
    property Children[AIndex: Integer]: IAtlasEvalNode read GetChild;
  end;

  TAtlasEvalNodes = TArray<IAtlasEvalNode>;

  /// <summary>Die Zeilen eines Fensters: Wurzeln mit Ausdruck, darunter Felder bzw. Teile.</summary>
  IAtlasEvalList = interface
    ['{65AD8427-39A8-4476-9B1C-E423E08271B8}']
    function GetCount: Integer;
    function GetRoot(AIndex: Integer): IAtlasEvalNode;
    /// <summary>Neue Zeile mit AExpression (getrimmt) am Ende; nil bei leerem Ausdruck.</summary>
    function Add(const AExpression: string): IAtlasEvalNode;
    procedure Delete(AIndex: Integer);
    /// <summary>Wurzeln auf AExpressions bringen, in deren Reihenfolge und ohne Doppelte: gleiche Ausdrücke behalten
    /// ihren Knoten samt Wert und Aufklappzustand, übrige fallen weg, neue kommen offen dazu.</summary>
    procedure Replace(const AExpressions: TArray<string>);
    function IndexOf(const ANode: IAtlasEvalNode): Integer;
    /// <summary>Neuer Halt: Werte dieses Halts werden die vorigen, alle Knoten mit Ausdruck sind wieder offen.
    /// </summary>
    procedure BeginStop;
    /// <summary>Kein angehaltener Prozess: alle Knoten Unavailable, die Werte bleiben für den Vergleich.</summary>
    procedure Unavailable;
    /// <summary>Ergebnis für ANode; markiert Changed gegenüber dem vorigen Halt.</summary>
    procedure SetResult(const ANode: IAtlasEvalNode; AOk: Boolean; const AText: string);
    /// <summary>Kinder aus den Teilen des Werts (ohne Server); False, wenn der Wert keine hat.</summary>
    function SetParts(const ANode: IAtlasEvalNode): Boolean;
    /// <summary>Offene Knoten in Anzeigereihenfolge: Wurzeln und Kinder aufgeklappter Knoten.</summary>
    function Pending: TAtlasEvalNodes;
    /// <summary>Knoten zum Schlüssel; nil, wenn es ihn nicht mehr gibt.</summary>
    function Find(const AKey: string): IAtlasEvalNode;
    /// <summary>Erste Zeile (Wurzel) mit dem Ausdruck AExpression ohne Leerzeichen am Rand; nil ohne.</summary>
    function FindRoot(const AExpression: string): IAtlasEvalNode;
    /// <summary>Ausdrücke der festgehefteten Zeilen in Reihenfolge.</summary>
    function PinnedExpressions: TArray<string>;
    property Count: Integer read GetCount;
    property Roots[AIndex: Integer]: IAtlasEvalNode read GetRoot;
  end;

  TAtlasEvalLists = TArray<IAtlasEvalList>;

  /// <summary>Was die Ansicht unten zeigt: gewählter Knoten, sein Zustand und Wert, Ansicht und Wert von „.Text“.
  /// Gleich wie beim letzten Mal: nichts neu berechnen. Der Frame gleicht nach jeder Zeitscheibe der Auswertung
  /// ab; JSON formatieren und den Text des Memos lesen kostet bei langen Werten sonst jedes Mal.</summary>
  TAtlasEvalDetailInput = record
    Valid: Boolean;
    Key: string;
    State: TAtlasEvalState;
    Value: string;
    View: TAtlasEvalView;
    LinesOk: Boolean;
    Lines: string;
    /// <summary>Eingabe für ANode (nil: keine Auswahl).</summary>
    class function ForNode(const ANode: IAtlasEvalNode; AView: TAtlasEvalView; ALinesOk: Boolean;
      const ALines: string): TAtlasEvalDetailInput; static;
    function Same(const AOther: TAtlasEvalDetailInput): Boolean;
  end;

  /// <summary>Ergebnis einer Zeitscheibe: alles ausgewertet, Zeit um, auf einen verzögerten Wert warten, kein
  /// angehaltener Prozess mehr.</summary>
  TAtlasEvalSliceStep = (Done, More, Wait, Stopped);

  /// <summary>Ort der Auswertung: Datei und Zeile (0-basiert); ASideEffects erlaubt Aufrufe.</summary>
  TAtlasEvalPlace = record
    FileName: string;
    Line: Integer;
    SideEffects: Boolean;
    class function Create(const AFileName: string; ALine: Integer; ASideEffects: Boolean): TAtlasEvalPlace; static;
  end;

  /// <summary>Kennzeichnung „kein Zugriff“: Beschriftung ('' abgeschaltet) und zusätzliche Muster.</summary>
  TAtlasEvalUnavailable = record
    Caption: string;
    Patterns: TArray<string>;
    class function Create(const ACaption: string; const APatterns: TArray<string>): TAtlasEvalUnavailable; static;
  end;

  /// <summary>Auswertung offener Knoten in Zeitscheiben; verzögerte Werte kommen über OnArrived.</summary>
  IAtlasEvalSlices = interface
    ['{F00F31B4-4BED-44CE-B61E-C339F3C4302D}']
    function GetUnavailable: TAtlasEvalUnavailable;
    procedure SetUnavailable(const AValue: TAtlasEvalUnavailable);
    function GetTimeoutText: string;
    procedure SetTimeoutText(const AValue: string);
    function GetEmptyErrorText: string;
    procedure SetEmptyErrorText(const AValue: string);
    function GetOnArrived: TProc;
    procedure SetOnArrived(const AValue: TProc);
    /// <summary>Offene Knoten von ALists in dieser Reihenfolge auswerten; AChanged: mindestens ein Wert neu.
    /// </summary>
    function Slice(const ALists: TAtlasEvalLists; const APlace: TAtlasEvalPlace;
      out AChanged: Boolean): TAtlasEvalSliceStep;
    /// <summary>Wartet ein verzögerter Wert?</summary>
    function Waiting: Boolean;
    /// <summary>Wartet er länger als die Zeitgrenze?</summary>
    function Overdue: Boolean;
    /// <summary>Den verzögerten Wert aufgeben: Zeitüberschreitung an seiner Zeile.</summary>
    procedure Expire;
    /// <summary>Läuft die Auswertung der Zeile ARowKey von AList oder eines ihrer Felder: verwerfen.</summary>
    procedure Drop(const AList: IAtlasEvalList; const ARowKey: string);
    /// <summary>Laufende Auswertung verwerfen; ein späterer Rückruf kommt nicht mehr an.</summary>
    procedure Cancel;
    /// <summary>Kennzeichnung „kein Zugriff“ (#840) vor passenden Fehlertexten; leer ohne.</summary>
    property Unavailable: TAtlasEvalUnavailable read GetUnavailable write SetUnavailable;
    /// <summary>Text der Zeile nach Expire.</summary>
    property TimeoutText: string read GetTimeoutText write SetTimeoutText;
    /// <summary>Text eines Fehlers ohne Meldung des Debuggers; leer: bleibt leer.</summary>
    property EmptyErrorText: string read GetEmptyErrorText write SetEmptyErrorText;
    /// <summary>Ein verzögerter Wert ist angekommen (neu zeichnen).</summary>
    property OnArrived: TProc read GetOnArrived write SetOnArrived;
  end;

  /// <summary>Ausdruck unter dem Cursor; ACharacter 0-basiert.</summary>
  TAtlasEvalExpressionAt = reference to function(const ALine: string; ACharacter: Integer): string;
  /// <summary>Anfang (0-basiert) des Ausdrucks unter dem Cursor; -1 ohne.</summary>
  TAtlasEvalExpressionStart = reference to function(const ALine: string; ACharacter: Integer): Integer;
  /// <summary>Eigenschaft eines Ergebnis-Strings.</summary>
  TAtlasEvalValueTest = reference to function(const AValue: string): Boolean;
  /// <summary>Ausdruck für das Feld AField von AExpression.</summary>
  TAtlasEvalFieldExpression = reference to function(const AExpression, AField: string): string;
  /// <summary>AValue in der Ansicht AView; False, wenn sie für den Wert nicht passt.</summary>
  TAtlasEvalRender = reference to function(const AValue: string; AView: TAtlasEvalView; out AText: string): Boolean;
  /// <summary>Feldnamen aus der Antwort von atlas/expressionCompletion.</summary>
  TAtlasEvalFieldsOf = reference to function(const AResponse: TJSONValue; AWithProperties: Boolean): TArray<string>;
  /// <summary>Neue, leere Liste von Zeilen.</summary>
  TAtlasEvalListFactory = reference to function: IAtlasEvalList;
  /// <summary>Neue Auswertung in Zeitscheiben über AEvaluator.</summary>
  TAtlasEvalSlicesFactory = reference to function(const AEvaluator: IAtlasDebugEvaluator;
    ASliceMs, ATimeoutMs: Cardinal): IAtlasEvalSlices;
  /// <summary>Felder AFields für ANode in AList übernehmen; False, wenn nichts zu tun ist.</summary>
  TAtlasEvalAcceptFields = reference to function(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
    const AFields: TArray<string>): Boolean;
  /// <summary>Schlüssel aus einer Liste.</summary>
  TAtlasEvalListKeys = reference to function(const AList: IAtlasEvalList): TArray<string>;
  /// <summary>Etwas an einem Knoten tun.</summary>
  TAtlasEvalNodeAction = reference to procedure(const ANode: IAtlasEvalNode);
  /// <summary>Festgeheftete Zeilen von AList durch APinned ersetzen.</summary>
  TAtlasEvalReplacePinned = reference to procedure(const AList: IAtlasEvalList; const APinned: TArray<string>;
    AStopped: Boolean);

  /// <summary>Logik der Fenster „Auswerten“ und „Variablen“ für das Hosting.</summary>
  TAtlasDebugEvaluateLogic = record
    /// <summary>Ausdruck unter dem Cursor (Strg+F7): Bezeichner samt Punkten und ^ davor bis zum Wortende.</summary>
    ExpressionAt: TAtlasEvalExpressionAt;
    /// <summary>Anfang (0-basiert) von ExpressionAt; -1 ohne (#3491: Stelle für die with-Variable).</summary>
    ExpressionStartAt: TAtlasEvalExpressionStart;
    /// <summary>Wert in runden Klammern mit Teilen.</summary>
    IsStructured: TAtlasEvalValueTest;
    /// <summary>Zahl, String, Boolean, nil oder Aufzählungswert: nichts aufzuklappen.</summary>
    IsSimple: TAtlasEvalValueTest;
    /// <summary>Ausdruck für ein Feld; Klammern um zusammengesetzte Ausdrücke.</summary>
    FieldExpression: TAtlasEvalFieldExpression;
    /// <summary>Wert in einer Ansicht (Text, Zeilen, JSON, Hex).</summary>
    Render: TAtlasEvalRender;
    /// <summary>Feldnamen aus atlas/expressionCompletion auf „Ausdruck.“.</summary>
    FieldsOf: TAtlasEvalFieldsOf;
    /// <summary>Neue Liste von Zeilen.</summary>
    NewList: TAtlasEvalListFactory;
    /// <summary>Neue Auswertung in Zeitscheiben.</summary>
    NewSlices: TAtlasEvalSlicesFactory;
    /// <summary>Felder für einen Knoten übernehmen (ohne Felder die Teile des Werts).</summary>
    AcceptFields: TAtlasEvalAcceptFields;
    /// <summary>Aufgeklappte Felder aus dem Index leeren; ihre Schlüssel zum Neuladen.</summary>
    IndexFieldKeys: TAtlasEvalListKeys;
    /// <summary>Knoten und seine Felder neu auswerten.</summary>
    MarkPending: TAtlasEvalNodeAction;
    /// <summary>Festgeheftete Zeilen ersetzen; ohne angehaltenen Prozess nicht verfügbar.</summary>
    ReplacePinned: TAtlasEvalReplacePinned;
  end;

implementation

{ TAtlasEvalDetailInput }

class function TAtlasEvalDetailInput.ForNode(const ANode: IAtlasEvalNode; AView: TAtlasEvalView;
  ALinesOk: Boolean; const ALines: string): TAtlasEvalDetailInput;
begin
  Result := Default(TAtlasEvalDetailInput);
  Result.Valid := True;
  Result.View := AView;
  Result.LinesOk := ALinesOk;
  Result.Lines := ALines;
  if ANode <> nil then
  begin
    Result.Key := ANode.Key;
    Result.State := ANode.State;
    Result.Value := ANode.Value;
  end;
end;

function TAtlasEvalDetailInput.Same(const AOther: TAtlasEvalDetailInput): Boolean;
begin
  // Strings derselben Instanz vergleicht Delphi über den Zeiger: ein unveränderter langer Wert kostet nichts.
  Result := Valid and AOther.Valid and (Key = AOther.Key) and (State = AOther.State) and (View = AOther.View) and
    (LinesOk = AOther.LinesOk) and (Value = AOther.Value) and (Lines = AOther.Lines);
end;

{ TAtlasEvalPlace }

class function TAtlasEvalPlace.Create(const AFileName: string; ALine: Integer;
  ASideEffects: Boolean): TAtlasEvalPlace;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.SideEffects := ASideEffects;
end;

{ TAtlasEvalUnavailable }

class function TAtlasEvalUnavailable.Create(const ACaption: string;
  const APatterns: TArray<string>): TAtlasEvalUnavailable;
begin
  Result.Caption := ACaption;
  Result.Patterns := APatterns;
end;

end.
