/// <summary>Vertrag von „Bedingung beim Halt zerlegen“: Teile der Antwort, Zeilen des Fensters, Texte und Logik.
/// </summary>
/// <remarks>
/// Vertrag der Zerlegung einer Bedingung am Halt (#3927) für das Hosting: die Bedingung mit ihren Teilen aus der
/// Antwort des Servers, die fertigen Zeilen für das Fenster, die Texte, IAtlasConditionBreakdown (umgesetzt in
/// TAtlasConditionBreakdown), IAtlasBuiltSources (TAtlasBuiltSources) und die Logik
/// IAtlasDebugConditionLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown;

interface

{$SCOPEDENUMS ON}

const
  /// <summary>Befehl des Servers: Bedingung an einer Zeile mit ihren Teilen.</summary>
  cAtlasConditionBreakdownCommand = 'atlas.server.conditionBreakdown';

type
  /// <summary>Teil der Bedingung aus der Antwort des Servers.</summary>
  TAtlasConditionPart = record
    /// <summary>and, or, xor, not, compare oder value.</summary>
    Kind: string;
    /// <summary>Operator, etwa „and“, „&gt;“ oder „is“; bei value leer.</summary>
    Operator_: string;
    /// <summary>Quelltext in einer Zeile, für die Anzeige gekürzt.</summary>
    Text: string;
    /// <summary>Vollständiger Ausdruck für den Debugger.</summary>
    Expression: string;
    /// <summary>Index des Elternteils, -1 an der Wurzel.</summary>
    Parent: Integer;
    /// <summary>Laut Server ohne Nebenwirkung auswertbar, samt allen Kindern. Fehlt die Angabe: False.</summary>
    Safe: Boolean;
    /// <summary>Literal, Konstante oder Aufzählungswert; sein Wert steht nie als Zusatz hinter der Zeile.</summary>
    Constant: Boolean;
  end;

  /// <summary>Bedingung am Halt aus der Antwort des Servers.</summary>
  TAtlasCondition = record
    /// <summary>if, while, until, case oder assert.</summary>
    Kind: string;
    /// <summary>Erste Zeile der Bedingung (ab 0).</summary>
    Line: Integer;
    /// <summary>Letzte Zeile der Bedingung (ab 0); darunter steht das Fenster.</summary>
    EndLine: Integer;
    /// <summary>Spalte der Bedingung (ab 0) in ihrer ersten Zeile.</summary>
    Character: Integer;
    /// <summary>Vollständige Auswertung ({$B+}): Der Compiler überspringt keinen Teil.</summary>
    FullEval: Boolean;
    /// <summary>Teile, Eltern vor ihren Kindern; der erste ist die ganze Bedingung.</summary>
    Parts: TArray<TAtlasConditionPart>;
  end;

  /// <summary>Stand einer Zeile: Ergebnis da, durch Kurzschluss nicht nötig, Aufruf und deshalb nicht ausgewertet,
  /// Auswertung gescheitert, Auswertung steht aus, Verknüpfung noch offen, Rest hinter „weitere Teile zeigen“.
  /// </summary>
  TAtlasConditionRowState = (Value, NotNeeded, NotEvaluated, Unavailable, Pending, Open, More);

  /// <summary>Fertige Zeile für das Fenster.</summary>
  TAtlasConditionRow = record
    /// <summary>Index des Teils; -1 bei „weitere Teile zeigen“.</summary>
    Part: Integer;
    /// <summary>Astzeichen vor dem Text, etwa „│ ├ “; in der Kopfzeile leer.</summary>
    Branch: string;
    /// <summary>Quelltext des Teils; in der Kopfzeile „Ergebnis: True“.</summary>
    Text: string;
    /// <summary>Vollständiger Ausdruck für „Atlas: Auswerten“.</summary>
    Expression: string;
    /// <summary>Stand der Zeile.</summary>
    State: TAtlasConditionRowState;
    /// <summary>Ergebnis („False“), „…“ solange es aussteht; leer ohne.</summary>
    Outcome: string;
    /// <summary>Gedämpfter Zusatz: Werte der Seiten eines Vergleichs, „nicht nötig“, „nicht verfügbar“.</summary>
    Extra: string;
    /// <summary>Anklickbarer Text: „auswerten“ bzw. „3 weitere Teile zeigen“; leer ohne.</summary>
    Link: string;
    /// <summary>Anzahl der verborgenen Zeilen; nur bei State = More.</summary>
    More: Integer;
  end;

  /// <summary>Inhalt des Fensters.</summary>
  TAtlasConditionTree = record
    /// <summary>Kopfzeile mit dem Ergebnis der ganzen Bedingung.</summary>
    Head: TAtlasConditionRow;
    /// <summary>Zeilen der Teile; leer, wenn die Bedingung nur aus einem Teil besteht.</summary>
    Rows: TArray<TAtlasConditionRow>;
  end;

  /// <summary>Wörter der Anzeige, von der Oberfläche in der Sprache der IDE.</summary>
  TAtlasConditionTexts = record
    /// <summary>Kopfzeile: „Ergebnis: %s“.</summary>
    ResultCaption: string;
    /// <summary>Kopfzeile bei case: „Auswahl: %s“.</summary>
    SelectorCaption: string;
    /// <summary>Ergebnis, das ohne einen nicht ausgewerteten Teil offen bleibt („offen“).</summary>
    Open: string;
    /// <summary>Kurzschluss: Teil nicht gelaufen („nicht nötig“).</summary>
    NotNeeded: string;
    /// <summary>„Aufruf, nicht ausgewertet“.</summary>
    NotEvaluated: string;
    /// <summary>Anklickbarer Text „auswerten“.</summary>
    Evaluate: string;
    /// <summary>Auswertung gescheitert („nicht verfügbar“).</summary>
    Unavailable: string;
    /// <summary>„%d weitere Teile zeigen“.</summary>
    More: string;
  end;

  /// <summary>Ein Teil, den das Plugin auswerten soll.</summary>
  TAtlasConditionRef = record
    /// <summary>Index des Teils.</summary>
    Part: Integer;
    /// <summary>Ausdruck für den Debugger.</summary>
    Expression: string;
    /// <summary>Vom Benutzer mit „auswerten“ freigegeben: mit Nebenwirkungen auswerten.</summary>
    SideEffects: Boolean;
  end;

  /// <summary>Zerlegte Bedingung je Halt: offene Auswertungen, Freigaben und Zeilen des Fensters.</summary>
  IAtlasConditionBreakdown = interface
    ['{D0B7C2E4-5A19-4F83-9C6E-72E1A4F85B3D}']
    /// <summary>Neuer Halt in AFileName; AUnavailable ergänzt die bekannten Texte für „kein Zugriff“.</summary>
    procedure Start(const AFileName: string; const ACondition: TAtlasCondition; const AUnavailable: TArray<string>);
    /// <summary>Vergisst den Halt; danach ist Active False.</summary>
    procedure Clear;
    /// <summary>Gibt es zum Halt etwas zu zeigen? False auch bei einem einfachen Wert („if mDone then“).</summary>
    function Active: Boolean;
    /// <summary>Liegt ALine (ab 0) in der gezeigten Bedingung in AFileName?</summary>
    function Covers(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Nächster Teil, den das Plugin auswerten soll; False, wenn nichts mehr aussteht.</summary>
    function NextPending(out ARef: TAtlasConditionRef): Boolean;
    /// <summary>Wert eines Teils; AOk = False: Auswertung gescheitert.</summary>
    procedure Put(const ARef: TAtlasConditionRef; const AValue: string; AOk: Boolean);
    /// <summary>„auswerten“ in der Zeile des Teils APart: gibt nur diesen Teil frei.</summary>
    procedure Allow(APart: Integer);
    /// <summary>„weitere Teile zeigen“: alle Zeilen zeigen und auswerten.</summary>
    procedure ShowAll;
    /// <summary>Kopfzeile und Zeilen nach dem Stand der Auswertung.</summary>
    function Tree(const ATexts: TAtlasConditionTexts): TAtlasConditionTree;
  end;

  /// <summary>Quelltext beim Start der Debug-Sitzung: Ist eine Datei seitdem geändert?</summary>
  IAtlasBuiltSources = interface
    ['{F137E9FB-5D37-4979-AC78-EB6AD462A4F5}']
    /// <summary>Neue Sitzung um AAt; vergisst die Texte der vorigen.</summary>
    procedure Start(AAt: TDateTime);
    /// <summary>AFileName war beim Start ungespeichert und hatte den Inhalt AText.</summary>
    procedure Add(const AFileName, AText: string);
    /// <summary>Ist AText in AFileName noch der gebaute Quelltext? AModified: Der Editor hat ungespeicherte
    /// Änderungen. Wann die Datei gespeichert wurde, liest die Methode von der Platte.</summary>
    function Unchanged(const AFileName, AText: string; AModified: Boolean): Boolean;
  end;

  /// <summary>Logik der Zerlegung für das Hosting.</summary>
  IAtlasDebugConditionLogic = interface
    ['{46BF7A33-968D-4B3F-9BB0-9BEE81DC6891}']
    /// <summary>Neue Zerlegung (TAtlasConditionBreakdown).</summary>
    function NewBreakdown: IAtlasConditionBreakdown;
    /// <summary>Neuer Merker für den Quelltext beim Start der Sitzung, noch ohne Sitzung (TAtlasBuiltSources).
    /// </summary>
    function NewBuiltSources: IAtlasBuiltSources;
    /// <summary>Argumente des Befehls als JSON: [uri, line].</summary>
    function Arguments(const AUri: string; ALine: Integer): string;
    /// <summary>Antwort des Servers lesen; False ohne Bedingung, ohne format 1 und bei kaputtem Text.</summary>
    function ReadAnswer(const AText: string; out ACondition: TAtlasCondition): Boolean;
  end;

implementation

end.
