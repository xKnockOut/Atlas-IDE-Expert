/// <summary>Visualisierer und eigene Wertdarstellung je Typ als Vertrag: Optionen, Ansicht, Regeln und Logik.</summary>
/// <remarks>
/// Visualisierer (#835) und eigene Wertdarstellung je Typ (#854) als Vertrag zwischen Logik und Hosting (#3093):
/// Optionen, Ansicht, Regeln und IAtlasDisplayRules. Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.Visualizers,
/// .Visualizers.Format, .VisualizerFlow und .DisplayRules; das Hosting erreicht diese Logik über
/// TAtlasDebugVisualizersLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Visualizers;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.Text.DebugDisplay.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasVisualizerViewMode = (None, Table, Hex, Tree, Image, Color, Text);
  /// <summary>Spalten der Tabellenansicht; die Oberfläche setzt die Überschriften.</summary>
  TAtlasVisualizerColumn = (Index, Value, Key, Field, FieldType, OldValue);
  {$SCOPEDENUMS OFF}

  /// <summary>Knoten der Baumansicht (JSON): Tiefe und Text.</summary>
  TAtlasVisualizerNode = record
    Level: Integer;
    Text: string;
  end;

  /// <summary>Anmeldung beim Debugger: Typname, mit Nachfahren, generisch.</summary>
  TAtlasVisualizerType = record
    TypeName: string;
    AllDescendants: Boolean;
    IsGeneric: Boolean;
  end;

  TAtlasVisualizerTypes = TArray<TAtlasVisualizerType>;

  /// <summary>Wertet AExpression im angehaltenen Programm aus; AEvaluation sagt, was der Ausdruck braucht. False
  /// bei Fehler oder Zeitüberschreitung.</summary>
  TAtlasVisualizerEval = reference to function(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
    out AText: string): Boolean;
  /// <summary>Liest ACount Bytes ab AAddress aus dem Programm; False, wenn es nicht geht.</summary>
  TAtlasVisualizerRead = reference to function(AAddress: UInt64; ACount: Integer; out ABytes: TBytes): Boolean;

  TAtlasVisualizerContext = record
    Eval: TAtlasVisualizerEval;
    Read: TAtlasVisualizerRead;
  end;

  TAtlasVisualizerOptions = record
  public const
    /// <summary>Elemente im Ersatztext.</summary>
    cPreviewItems = 5;
    /// <summary>Zeilen der Tabellenansicht.</summary>
    cViewItems = 1000;
    /// <summary>Bytes in der Hex-Ansicht.</summary>
    cViewBytes = 16 * 1024 * 1024;
    /// <summary>Bytes im Ersatztext.</summary>
    cPreviewBytes = 16;
  public
    Kinds: TAtlasVisualizerKinds;
    NameFields: TArray<string>;
    MaxLength: Integer;
    Evaluation: TAtlasVisualizerEvaluation;
    MaxImagePixels: Integer;
  end;

  TAtlasVisualizerView = record
    Mode: TAtlasVisualizerViewMode;
    Kind: TAtlasVisualizerKind;
    Summary: string;
    Columns: TArray<TAtlasVisualizerColumn>;
    Rows: TArray<TArray<string>>;
    /// <summary>Tabelle: alle Felder, wenn Rows nur eine Auswahl zeigt (atlas-debug-children, #854); sonst nil.
    /// </summary>
    AllRows: TArray<TArray<string>>;
    /// <summary>Hex: gelesene Bytes; Total ist die ganze Länge (mehr als Bytes, wenn gekürzt).</summary>
    Bytes: TBytes;
    Total: Int64;
    Nodes: TArray<TAtlasVisualizerNode>;
    Width: Integer;
    Height: Integer;
    /// <summary>Bild von oben nach unten, je Pixel $AARRGGBB.</summary>
    Pixels: TArray<Cardinal>;
    /// <summary>Farbe als $RRGGBB.</summary>
    Color: Cardinal;
    Text: string;
    /// <summary>Etwas fehlt, weil debug.visualizers.evaluation es nicht erlaubt.</summary>
    NeedsMore: Boolean;
  end;

  /// <summary>Eigene Darstellung eines Typs (#854).</summary>
  TAtlasDisplayRule = record
    /// <summary>Unit.Typ vom Server bzw. der Name aus der Projektdatei.</summary>
    TypeName: string;
    /// <summary>Typ ohne Unit.</summary>
    Name: string;
    Template: string;
    Children: TArray<string>;
    Origin: TDebugDisplayOrigin;
    FileName: string;
    /// <summary>0-basierte Zeile der Regel; -1 ohne (Projektdatei).</summary>
    Line: Integer;
    /// <summary>Hat die Regel eine Vorlage für den Text?</summary>
    function HasTemplate: Boolean;
  end;

  TAtlasDisplayRuleOptions = record
    /// <summary>debug.displayRules.allowCalls: Getter und Funktionsaufrufe auswerten.</summary>
    AllowCalls: Boolean;
    /// <summary>Höchstlänge des Ersatztexts; 0 = ohne Grenze.</summary>
    MaxLength: Integer;
  end;

  /// <summary>Regeln der eigenen Darstellung aus Server und Projektdatei; eine Regel im Quelltext schlägt eine
  /// gleichnamige aus der Projektdatei.</summary>
  IAtlasDisplayRules = interface
    /// <summary>Vergisst alle Regeln.</summary>
    ['{1E87639D-A147-4036-85C5-C4B66D09FC3C}']
    procedure Clear;
    /// <summary>Nimmt ARule auf (Typname getrimmt); ohne Typ oder ohne Vorlage und Kinder wird sie
    /// übergangen.</summary>
    procedure Add(const ARule: TAtlasDisplayRule);
    /// <summary>Typ ATypeName erbt die Regel von AFrom.</summary>
    procedure AddInherit(const ATypeName, AFrom: string);
    /// <summary>Antwort von atlas.server.debugDisplayRules hinzufügen; False bei falschem Format.</summary>
    function LoadJson(const AJson: string): Boolean;
    /// <summary>Regel für ATypeName, auch geerbt; False ohne.</summary>
    function Find(const ATypeName: string; out ARule: TAtlasDisplayRule): Boolean;
    /// <summary>Regel des ersten Glieds einer Vererbungskette (Typ zuerst), das eine hat.</summary>
    function FindChain(const AChain: array of string; out ARule: TAtlasDisplayRule): Boolean;
    /// <summary>Typnamen für die Anmeldung beim Debugger: Regeln und Erben, voll und kurz, ohne doppelte.</summary>
    function TypeNames: TArray<string>;
    /// <summary>Alle eigenen Regeln.</summary>
    function Rules: TArray<TAtlasDisplayRule>;
    /// <summary>Anzahl der eigenen Regeln.</summary>
    function Count: Integer;
    /// <summary>Namen der Regeln aus der Projektdatei (für die Erben über den Server).</summary>
    function ProjectNames: TArray<string>;
  end;

  /// <summary>Typnamen, für die sich der Visualisierer der Art beim Debugger anmeldet.</summary>
  TAtlasVisualizerTypesOf = reference to function(AKind: TAtlasVisualizerKind): TAtlasVisualizerTypes;
  /// <summary>Art des ersten Glieds einer Vererbungskette (Typ zuerst), das eine hat.</summary>
  TAtlasVisualizerKindOfChain = reference to function(const ATypeNames: TArray<string>;
    out AKind: TAtlasVisualizerKind): Boolean;
  /// <summary>Ersatztext für den Wert AExpression; '' = den Text der IDE lassen.</summary>
  TAtlasVisualizerReplacement = reference to function(AKind: TAtlasVisualizerKind;
    const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
    const AContext: TAtlasVisualizerContext): string;
  /// <summary>Zusammenfassung eines Objekts ohne Art (#3110); '' = den Text der IDE lassen.</summary>
  TAtlasVisualizerObjectSummary = reference to function(const AExpression, ATypeName, AEvalResult: string;
    const AOptions: TAtlasVisualizerOptions; const AContext: TAtlasVisualizerContext): string;
  /// <summary>Inhalt des Ansichtsfensters.</summary>
  TAtlasVisualizerViewOf = reference to function(AKind: TAtlasVisualizerKind;
    const AExpression, ATypeName, AEvalResult: string; const AOptions: TAtlasVisualizerOptions;
    const AContext: TAtlasVisualizerContext): TAtlasVisualizerView;
  /// <summary>Prüft einen Text (Ergebnis der IDE).</summary>
  TAtlasVisualizerTextTest = reference to function(const AText: string): Boolean;
  /// <summary>Formt einen Text um.</summary>
  TAtlasVisualizerTextMap = reference to function(const AText: string): string;
  /// <summary>Hex-Zeile ALine (0-basiert) aus ABytes.</summary>
  TAtlasVisualizerHexLine = reference to function(const ABytes: TBytes; ALine: Integer): string;
  /// <summary>Zahl der Hex-Zeilen für ALength Bytes.</summary>
  TAtlasVisualizerHexCount = reference to function(ALength: Integer): Integer;
  /// <summary>$RRGGBB als Farbe der VCL ($BBGGRR).</summary>
  TAtlasVisualizerRgbToColor = reference to function(ARgb: Cardinal): Cardinal;
  /// <summary>Hat die Art ein Ansichtsfenster?</summary>
  TAtlasVisualizerKindTest = reference to function(AKind: TAtlasVisualizerKind): Boolean;
  /// <summary>Optionen aus den aktuellen Einstellungen.</summary>
  TAtlasVisualizerOptionsOf = reference to function: TAtlasVisualizerOptions;
  /// <summary>Kennung der Einstellungen, die die Anmeldung beim Debugger betreffen.</summary>
  TAtlasVisualizerSignature = reference to function: string;
  /// <summary>Neu anmelden, wenn gestartet und die Kennung sich geändert hat.</summary>
  TAtlasVisualizerNeedsReregister = reference to function(AStarted: Boolean; const AOld, ANew: string): Boolean;
  /// <summary>Visualisierer an und die Art gewählt?</summary>
  TAtlasVisualizerWants = reference to function(AEnabled: Boolean; AKind: TAtlasVisualizerKind;
    const AKinds: TAtlasVisualizerKinds): Boolean;
  /// <summary>Gezeigter Text: der eigene, sonst der der IDE.</summary>
  TAtlasVisualizerShown = reference to function(const AOwn, AEvalResult: string): string;
  /// <summary>Gültiger Index eines angemeldeten Typs?</summary>
  TAtlasVisualizerValidType = reference to function(AIndex, ACount: Integer): Boolean;
  /// <summary>Ersatztext nach der Vorlage der Regel; '' ohne bzw. bei ungültiger Vorlage.</summary>
  TAtlasDisplayRuleRender = reference to function(const ARule: TAtlasDisplayRule; const AExpression: string;
    const AOptions: TAtlasDisplayRuleOptions; const AEval: TAtlasVisualizerEval): string;
  /// <summary>Tabelle Feld/Wert: Unterelemente der Regel, AllRows alle Felder.</summary>
  TAtlasDisplayRuleView = reference to function(const ARule: TAtlasDisplayRule;
    const AExpression, AEvalResult: string; const AOptions: TAtlasDisplayRuleOptions;
    const AEval: TAtlasVisualizerEval): TAtlasVisualizerView;
  /// <summary>Neue, leere Regeln.</summary>
  TAtlasDisplayRulesFactory = reference to function: IAtlasDisplayRules;

  /// <summary>Logik der Visualisierer und der eigenen Darstellung für das Hosting.</summary>
  TAtlasDebugVisualizersLogic = record
    SupportedTypes: TAtlasVisualizerTypesOf;
    KindOfChain: TAtlasVisualizerKindOfChain;
    Replacement: TAtlasVisualizerReplacement;
    ObjectSummary: TAtlasVisualizerObjectSummary;
    View: TAtlasVisualizerViewOf;
    IsStructured: TAtlasVisualizerTextTest;
    Unquote: TAtlasVisualizerTextMap;
    HexLineAt: TAtlasVisualizerHexLine;
    HexLineCount: TAtlasVisualizerHexCount;
    RgbToColor: TAtlasVisualizerRgbToColor;
    HasViewer: TAtlasVisualizerKindTest;
    Options: TAtlasVisualizerOptionsOf;
    Signature: TAtlasVisualizerSignature;
    NeedsReregister: TAtlasVisualizerNeedsReregister;
    Wants: TAtlasVisualizerWants;
    Shown: TAtlasVisualizerShown;
    ValidType: TAtlasVisualizerValidType;
    RuleRender: TAtlasDisplayRuleRender;
    RuleView: TAtlasDisplayRuleView;
    NewDisplayRules: TAtlasDisplayRulesFactory;
  end;

implementation

{ TAtlasDisplayRule }

function TAtlasDisplayRule.HasTemplate: Boolean;
begin
  Result := Template <> '';
end;

end.
