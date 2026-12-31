/// <summary>Vertrag von „Warum bin ich hier?“ und der Vorhersage: Blöcke, Teile, Texte, Auswertung und Logik.</summary>
/// <remarks>
/// Vertrag von „Warum bin ich hier?“ (#1878) und der Vorhersage (#2169) für das Hosting (#3093): Blöcke und Teile
/// der Antwort des Servers, Texte, IAtlasWhyHere und IAtlasForecast (umgesetzt in TAtlasWhyHere bzw.
/// TAtlasForecast) und die Logik TAtlasDebugWhyHereLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.WhyHere;

interface

{$SCOPEDENUMS ON}

const
  /// <summary>Befehl des Servers für die umgebenden Bedingungen.</summary>
  cAtlasWhyHereCommand = 'atlas.server.enclosingConditions';
  /// <summary>Befehl des Servers für die kommenden Bedingungen (Vorhersage).</summary>
  cAtlasForecastCommand = 'atlas.server.upcomingConditions';

type
  TAtlasWhyHereState = (Pending, Value, Failed, Skipped);

  TAtlasWhyHereTruth = (Unknown, IsFalse, IsTrue);

  TAtlasWhyHerePart = record
    /// <summary>and, or, xor, not, compare oder value.</summary>
    Kind: string;
    Operator_: string;
    Text: string;
    Parent: Integer;
    /// <summary>Enthält einen Aufruf; wird erst nach Allow ausgewertet.</summary>
    Call: Boolean;
    /// <summary>Aufruf vom Benutzer freigegeben.</summary>
    Allowed: Boolean;
    State: TAtlasWhyHereState;
    Value: string;
  end;

  TAtlasWhyHereBlock = record
    /// <summary>if, while, repeat, for, forIn, case oder with.</summary>
    Kind: string;
    /// <summary>Zeile (ab 0), an deren Ende der Text steht.</summary>
    Line: Integer;
    Branch: string;
    Descending: Boolean;
    Parts: TArray<TAtlasWhyHerePart>;
  end;

  TAtlasWhyHereBlocks = TArray<TAtlasWhyHereBlock>;

  /// <summary>Wörter der Anzeige, von der Oberfläche in der Sprache der IDE.</summary>
  TAtlasWhyHereTexts = record
    /// <summary>Kurzschluss: Teil nicht ausgewertet, weil schon entschieden („nicht nötig“).</summary>
    NotNeeded: string;
    /// <summary>Aufruf, noch nicht ausgewertet („‹Aufruf›“).</summary>
    NotEvaluated: string;
    /// <summary>Auswertung gescheitert („?“).</summary>
    Failed: string;
    /// <summary>else-Zweig eines if bzw. case („else-Zweig“).</summary>
    ElseBranch: string;
    /// <summary>for: „von“ in „I = 3 von 7“.</summary>
    Of_: string;
  end;

  /// <summary>Ein Teil, den das Plugin auswerten soll.</summary>
  TAtlasWhyHereRef = record
    Block: Integer;
    Part: Integer;
    Expression: string;
    /// <summary>Freigegebener Aufruf: mit Nebenwirkungen auswerten.</summary>
    SideEffects: Boolean;
  end;

  TAtlasForecastBranch = record
    /// <summary>then, else, body oder item.</summary>
    Name: string;
    /// <summary>Erste und letzte Zeile (ab 0).</summary>
    FromLine: Integer;
    ToLine: Integer;
    /// <summary>Nur bei item: je Marke Index des Teils für Anfang und Ende (-1 ohne Bereich).</summary>
    Labels: TArray<TArray<Integer>>;
  end;

  TAtlasForecastBranches = TArray<TAtlasForecastBranch>;

  /// <summary>Wörter der Anzeige, von der Oberfläche in der Sprache der IDE.</summary>
  TAtlasForecastTexts = record
    /// <summary>case ohne Treffer mit else („else-Zweig“).</summary>
    ElseBranch: string;
    /// <summary>case ohne Treffer und ohne else („kein Zweig“).</summary>
    NoBranch: string;
  end;

  /// <summary>Klick auf den Text einer Zeile: nichts, Rückfrage zu den Aufrufen, Menü der Vorhersage.</summary>
  TAtlasWhyHereClick = (None, Calls, Forecast);

  /// <summary>„Warum bin ich hier?“ je Halt: Blöcke, offene Auswertungen, Werte und Text am Zeilenende.</summary>
  IAtlasWhyHere = interface
    ['{A3C5E817-2B9D-4F60-8E14-6D7B0C92F5A1}']
    /// <summary>Neuer Halt in AFileName mit ABlocks; Teile, die nichts auswerten, sind sofort fertig.</summary>
    procedure Start(const AFileName: string; const ABlocks: TAtlasWhyHereBlocks);
    /// <summary>Vergisst den Halt; danach ist Active False.</summary>
    procedure Clear;
    /// <summary>Gibt es Blöcke für den aktuellen Halt?</summary>
    function Active: Boolean;
    /// <summary>Nächster Teil, den das Plugin auswerten soll; False, wenn nichts mehr aussteht.</summary>
    function NextPending(out ARef: TAtlasWhyHereRef): Boolean;
    /// <summary>Wert eines Teils; AOk = False: Auswertung gescheitert.</summary>
    procedure Put(const ARef: TAtlasWhyHereRef; const AValue: string; AOk: Boolean);
    /// <summary>Alle Aufrufe der Blöcke an ALine freigeben; Ergebnis: ihre Texte (für die Rückfrage), leer ohne.
    /// </summary>
    function CallsAt(ALine: Integer): TArray<string>;
    /// <summary>Gibt die Aufrufe aus CallsAt(ALine) frei; NextPending liefert sie danach mit SideEffects.</summary>
    procedure AllowCalls(ALine: Integer);
    /// <summary>Text am Ende der Zeile ALine (ab 0) in AFileName; '' ohne Block dort.</summary>
    function LineText(const AFileName: string; ALine: Integer; const ATexts: TAtlasWhyHereTexts): string;
  end;

  /// <summary>Vorhersage je Halt: welcher Zweig der kommenden Bedingungen drankommt.</summary>
  IAtlasForecast = interface
    ['{6F1D2A84-C93B-4E57-A0B8-15E4D7C3926F}']
    /// <summary>Neuer Halt in AFileName.</summary>
    procedure Start(const AFileName: string; const ABlocks: TAtlasWhyHereBlocks;
      const ABranches: TArray<TAtlasForecastBranches>);
    /// <summary>Vergisst den Halt; danach ist Active False.</summary>
    procedure Clear;
    /// <summary>Gibt es Zweige für den aktuellen Halt?</summary>
    function Active: Boolean;
    /// <summary>Nächster Teil zum Auswerten, nie ein Aufruf; False, wenn nichts mehr aussteht.</summary>
    function NextPending(out ARef: TAtlasWhyHereRef): Boolean;
    /// <summary>Wert eines Teils; AOk = False: Auswertung gescheitert.</summary>
    procedure Put(const ARef: TAtlasWhyHereRef; const AValue: string; AOk: Boolean);
    /// <summary>Index des Zweigs, der drankommt, oder cUnknown bzw. cNone.</summary>
    function Taken(ABlock: Integer): Integer;
    /// <summary>Text am Ende der Zeile ALine (ab 0); '' ohne Vorhersage dort.</summary>
    function LineText(const AFileName: string; ALine: Integer; const ATexts: TAtlasForecastTexts): string;
    /// <summary>Liegt ALine nur in Zweigen, die nach der Vorhersage übersprungen werden?</summary>
    function Dimmed(const AFileName: string; ALine: Integer): Boolean;
  end;

  /// <summary>Neues „Warum bin ich hier?“.</summary>
  TAtlasWhyHereFactory = reference to function: IAtlasWhyHere;

  /// <summary>Neue Vorhersage.</summary>
  TAtlasForecastFactory = reference to function: IAtlasForecast;

  /// <summary>Argumente des Befehls als JSON: [uri, line, depth].</summary>
  TAtlasWhyHereArguments = reference to function(const AUri: string; ALine, ADepth: Integer): string;

  /// <summary>Wie ReadAnswer, aus dem JSON-Text der Antwort; False bei leerem oder kaputtem Text.</summary>
  TAtlasWhyHereReadAnswerText = reference to function(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean;

  /// <summary>Argumente des Befehls als JSON: [uri, line, lines].</summary>
  TAtlasForecastArguments = reference to function(const AUri: string; ALine, ALines: Integer): string;

  /// <summary>Antwort des Servers lesen; je Block seine Zweige an derselben Stelle in ABranches. False ohne
  /// format 1 bzw. bei leerem oder kaputtem Text.</summary>
  TAtlasForecastReadAnswerText = reference to function(const AText: string; out ABlocks: TAtlasWhyHereBlocks;
    out ABranches: TArray<TAtlasForecastBranches>): Boolean;

  /// <summary>Nächster Teil zum Auswerten: erst „Warum bin ich hier?“ (AWhy), dann die Vorhersage
  /// (AForecast, AIsForecast = True). False, wenn nichts mehr aussteht.</summary>
  TAtlasWhyHereFlowNextOf = reference to function(const AWhy: IAtlasWhyHere; const AForecast: IAtlasForecast;
    out ARef: TAtlasWhyHereRef; out AIsForecast: Boolean): Boolean;

  /// <summary>Text am Zeilenende: „Warum bin ich hier?“, dann die Vorhersage; '' ohne beide.</summary>
  TAtlasWhyHereFlowLineText = reference to function(const AWhyText, AForecastText: string): string;

  /// <summary>Aufrufe gehen vor (Rückfrage), sonst das Menü der Vorhersage, wenn die Zeile eine hat.</summary>
  TAtlasWhyHereFlowClick = reference to function(ACallCount: Integer; const AForecastText: string): TAtlasWhyHereClick;

  /// <summary>Zeigt etwas anderes schon das Ergebnis der Bedingung in Zeile ALine (ab 0) von AFileName? Die
  /// zerlegte Bedingung (#3927).</summary>
  TAtlasWhyHereCovered = reference to function(const AFileName: string; ALine: Integer): Boolean;

  /// <summary>Hinweis AText der Vorhersage in Zeile ALine von AFileName; '', solange ACovered für sie zutrifft.
  /// </summary>
  TAtlasWhyHereFlowForecastText = reference to function(const AText: string; const ACovered: TAtlasWhyHereCovered;
    const AFileName: string; ALine: Integer): string;

  /// <summary>Logik von „Warum bin ich hier?“ und der Vorhersage für das Hosting.</summary>
  TAtlasDebugWhyHereLogic = record
    /// <summary>Neues „Warum bin ich hier?“ (TAtlasWhyHere).</summary>
    NewWhyHere: TAtlasWhyHereFactory;
    /// <summary>Neue Vorhersage (TAtlasForecast).</summary>
    NewForecast: TAtlasForecastFactory;
    /// <summary>Argumente des Befehls als JSON: [uri, line, depth].</summary>
    WhyHereArguments: TAtlasWhyHereArguments;
    /// <summary>Wie ReadAnswer, aus dem JSON-Text der Antwort; False bei leerem oder kaputtem Text.</summary>
    WhyHereReadAnswerText: TAtlasWhyHereReadAnswerText;
    /// <summary>Argumente des Befehls als JSON: [uri, line, lines].</summary>
    ForecastArguments: TAtlasForecastArguments;
    /// <summary>Antwort des Servers lesen; je Block seine Zweige an derselben Stelle in ABranches. False ohne
    /// format 1 bzw. bei leerem oder kaputtem Text.</summary>
    ForecastReadAnswerText: TAtlasForecastReadAnswerText;
    /// <summary>Nächster Teil zum Auswerten: erst „Warum bin ich hier?“ (AWhy), dann die Vorhersage
    /// (AForecast, AIsForecast = True). False, wenn nichts mehr aussteht.</summary>
    WhyHereNextOf: TAtlasWhyHereFlowNextOf;
    /// <summary>Text am Zeilenende: „Warum bin ich hier?“, dann die Vorhersage; '' ohne beide.</summary>
    WhyHereLineText: TAtlasWhyHereFlowLineText;
    /// <summary>Aufrufe gehen vor (Rückfrage), sonst das Menü der Vorhersage, wenn die Zeile eine hat.</summary>
    WhyHereClick: TAtlasWhyHereFlowClick;
    /// <summary>Hinweis der Vorhersage; '' in den Zeilen der zerlegten Bedingung.</summary>
    WhyHereForecastText: TAtlasWhyHereFlowForecastText;
  end;

implementation

end.
