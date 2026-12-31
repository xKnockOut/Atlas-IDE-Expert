/// <summary>Exceptions eines Debug-Halts als Datentypen und Logik: Verlauf, Dialog der IDE, Regeln, Ignorier-Liste und
/// Leiste.</summary>
/// <remarks>
/// Exceptions eines Debug-Halts als Datentypen für Logik und Hosting (#3093): Einträge des Verlaufs, Exception-Dialog
/// der IDE, Regeln und Ignorier-Liste, Inhalt der Exception-Leiste, Zustand beim Erfassen. Was Atlas daraus ableitet,
/// rechnen Atlas.IDE.Debugger.Debug.Internals.Exceptions, .ExceptionDialog(Flow), .ExceptionRules, .IgnoreList,
/// .ExceptionRuleBook, .ExceptionAncestors, .ExceptionBanner, .ExceptionBarFlow, .ExceptionCapture und .KnownErrors;
/// das Hosting erreicht diese Logik über IAtlasDebugExceptionsLogic, IAtlasDebugExceptionRulesLogic und
/// IAtlasDebugExceptionBarLogic (Slots in Atlas.IDE.Debugger.Debug.Hosting.StopsLogic). Was die geltenden Regeln
/// (IAtlasExceptionRuleBook) von der IDE brauchen, reicht das Hosting als IAtlasExceptionRuleHost hinein.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Exceptions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type
  /// <summary>Exception im Verlauf der Sitzung (#578).</summary>
  TAtlasDebugException = record
    /// <summary>Zuerst gesehen (Ortszeit).</summary>
    FirstTime: TDateTime;
    /// <summary>Zuletzt gesehen (Ortszeit).</summary>
    LastTime: TDateTime;
    ExceptionClass: string;
    Message: string;
    ThreadId: Cardinal;
    /// <summary>Name des Threads ('' = ohne Namen, etwa der Hauptthread ohne TThread.NameThreadForDebugging).
    /// </summary>
    ThreadName: string;
    /// <summary>Datei des Orts ('' = unbekannt, z. B. ohne Quelltext).</summary>
    FileName: string;
    /// <summary>Zeile des Orts, 1-basiert; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Routine wie im Aufrufstapel der IDE, z. B. „Unit1.TForm1.Button1Click“.</summary>
    Routine: string;
    /// <summary>Wie oft diese Exception an diesem Ort in der Sitzung kam.</summary>
    Count: Integer;
    /// <summary>Atlas hat die Exception still fortgesetzt (Ignorier-Liste, #783); nur im Verlauf gezählt.</summary>
    Ignored: Boolean;
    /// <summary>Aufrufstapel des letzten Auftretens (#578: Anzeige im Fenster, Kopieren).</summary>
    Frames: TAtlasDebugFrames;
    /// <summary>Exception ohne Ort; den Ort setzt At.</summary>
    class function Create(ATime: TDateTime; const AClass, AMessage: string; AThreadId: Cardinal;
      const AThreadName: string): TAtlasDebugException; static;
    /// <summary>Hat die Exception eine Stelle im Quelltext (Datei und Zeile)?</summary>
    function HasSource: Boolean;
  end;

  TAtlasDebugExceptions = TArray<TAtlasDebugException>;

  TAtlasDebugDialogButton = (Other, BreakButton, ContinueButton);

  TAtlasDebugDialogScan = record
    /// <summary>Text des Dialogs mit der Exception; '' wenn keiner passt.</summary>
    Text: string;
    ExceptionClass: string;
    Message: string;
    /// <summary>Index des Knopfs „Anhalten“ bzw. „Fortsetzen“ in den übergebenen Knöpfen; -1 ohne.</summary>
    BreakIndex: Integer;
    ContinueIndex: Integer;
    /// <summary>Text mit Klasse gefunden.</summary>
    function HasException: Boolean;
    /// <summary>Exception-Dialog mit beiden Knöpfen: Atlas darf ihn mit „Fortsetzen“ schließen.</summary>
    function CanContinue: Boolean;
  end;

  TAtlasExceptionAction = (Stop, Log, Continue);

  TAtlasMessageMatch = (Matches, NotMatches);

  /// <summary>Regel mit Muster für die Meldung (#2549, debug.exceptionMessageRules) bzw. nur nach Klasse und Ort
  /// (#838, debug.exceptionRules).</summary>
  TAtlasExceptionRuleKind = (Message, Place);

  /// <summary>Persönlich (debug-ignore.json) oder aus der Projektdatei .atlas (für alle im Team).</summary>
  TAtlasExceptionRuleOrigin = (Personal, Project);

  TAtlasExceptionRuleKinds = set of TAtlasExceptionRuleKind;

  /// <summary>Was beim Halt über die Exception bekannt ist.</summary>
  TAtlasExceptionFacts = record
    ExceptionClass: string;
    Message: string;
    /// <summary>Routine des ersten eigenen Rahmens ('' = unbekannt).</summary>
    Routine: string;
    /// <summary>Vorfahren der Klasse, nächster zuerst; nil = unbekannt (dann passt nur die Klasse selbst).
    /// </summary>
    Ancestors: TArray<string>;
    /// <summary>Fakten einer Exception für die Regeln: Klasse, Meldung und eigene Routine.</summary>
    class function Create(const AClass, AMessage, ARoutine: string): TAtlasExceptionFacts; static;
  end;

  TAtlasExceptionRule = record
    ExceptionClass: string;
    /// <summary>Muster der Meldung; '' = jede.</summary>
    Message: string;
    Regex: Boolean;
    MessageMatch: TAtlasMessageMatch;
    /// <summary>Muster für die Routine des ersten eigenen Rahmens; '' = überall.</summary>
    Location: string;
    Action: TAtlasExceptionAction;
    Enabled: Boolean;
    /// <summary>Auch abgeleitete Klassen (TAtlasExceptionFacts.Ancestors).</summary>
    Descendants: Boolean;
    /// <summary>Nicht in der Datei; setzt Combined.</summary>
    Origin: TAtlasExceptionRuleOrigin;
    /// <summary>Regel für Klasse AClass und Meldung AMessage mit der Art des Vergleichs AMatch.</summary>
    class function Create(const AClass, AMessage: string; AMatch: TAtlasMessageMatch;
      AAction: TAtlasExceptionAction): TAtlasExceptionRule; static;
  end;

  TAtlasExceptionRuleList = TArray<TAtlasExceptionRule>;

  /// <summary>Treffer je Regel in der laufenden Sitzung (Schlüssel aus TAtlasExceptionRule.Key).</summary>
  TAtlasExceptionRuleHits = record
    Keys: TArray<string>;
    Counts: TArray<Integer>;
    /// <summary>Zählt den Treffer der Regel AKey hoch (neu mit 1).</summary>
    procedure Add(const AKey: string);
    /// <summary>Treffer der Regel AKey; 0 ohne.</summary>
    function CountOf(const AKey: string): Integer;
    /// <summary>Vergisst alle Treffer.</summary>
    procedure Clear;
  end;

  TAtlasDebugIgnoredLocation = record
    Project: string;
    ExceptionClass: string;
    FileName: string;
    /// <summary>1-basiert.</summary>
    Line: Integer;
    /// <summary>Ignorierte Stelle: Exception AClass im Projekt AProject an AFileName, Zeile ALine.</summary>
    class function Create(const AProject, AClass, AFileName: string; ALine: Integer): TAtlasDebugIgnoredLocation;
      static;
  end;

  TAtlasDebugIgnoreList = record
  public const
    cFormat = 1;
    cFileName = 'debug-ignore.json';
  public
    Classes: TArray<string>;
    Locations: TArray<TAtlasDebugIgnoredLocation>;
    Rules: TAtlasExceptionRuleList;
    /// <summary>Datei vorhanden, aber nicht lesbar (gesperrt): Die Liste begann leer und darf die Datei nicht
    /// überschreiben.</summary>
    Kept: Boolean;
    /// <summary>Leere Liste ohne Klassen, Stellen und Regeln.</summary>
    class function Empty: TAtlasDebugIgnoreList; static;
  end;

  TAtlasDebugBannerMode = (Off, Replace, Additional);

  TAtlasDebugAutoContinue = (None, ByClass, ByLocation, ByRule, Silent);

  TAtlasDebugBannerMark = (Neutral, Ok, Bad);

  /// <summary>Knöpfe der Exception-Leiste und ihre anklickbare Ortszeile (Open); Known*: bekannte Fehler (#2460).
  /// </summary>
  TAtlasDebugBarAction = (None, BreakHere, Continue, IgnoreClass, IgnoreLocation, Copy, Open, WhereAssigned, Evaluate,
    CopyExplanation, CreateTest, MessageRule, KnownOpen, KnownComment, KnownReopen, KnownNew);

  TAtlasDebugBannerLine = record
    Mark: TAtlasDebugBannerMark;
    Text: string;
    /// <summary>Zeile der Leiste mit Zeichen AMark und Text AText.</summary>
    class function Create(AMark: TAtlasDebugBannerMark; const AText: string): TAtlasDebugBannerLine; static;
    /// <summary>✓, ✗ bzw. –.</summary>
    class function MarkText(AMark: TAtlasDebugBannerMark): string; static;
  end;

  /// <summary>Erklärung unter der Meldung (#865); Active = False: keine.</summary>
  TAtlasDebugBannerExplanation = record
    Active: Boolean;
    /// <summary>Atlas prüft noch: nur die Ergebniszeile, keine Knöpfe.</summary>
    Busy: Boolean;
    HeadlineMark: TAtlasDebugBannerMark;
    Headline: string;
    /// <summary>Hinter der Ergebniszeile, gedämpft (Feld und Versatz, Füllmuster).</summary>
    Detail: string;
    Lines: TArray<TAtlasDebugBannerLine>;
    /// <summary>Name für „Wo wird X zugewiesen?“; '' = kein Knopf.</summary>
    WhereName: string;
    /// <summary>Ausdruck für „Ausdruck auswerten“; '' = kein Knopf.</summary>
    EvaluateExpression: string;
    /// <summary>Text für „Erklärung kopieren“; '' = kein Knopf.</summary>
    CopyText: string;
  end;

  /// <summary>Bekannte Fehler zum Halt (#2460); ohne Treffer keine Zeilen.</summary>
  TAtlasDebugBannerKnown = record
    /// <summary>Beste zuerst, höchstens vier; die Knöpfe gelten dem ersten.</summary>
    Errors: TArray<TAtlasKnownError>;
    CanComment: Boolean;
    /// <summary>Knopf „Neues Issue …“ in der letzten Zeile.</summary>
    CanCreate: Boolean;
    /// <summary>Kennt Atlas zu der Exception bekannte Fehler?</summary>
    function HasErrors: Boolean;
    /// <summary>Ist der beste Treffer erledigt („wieder aufgetreten?“)?</summary>
    function FirstResolved: Boolean;
  end;

  TAtlasDebugBannerInfo = record
    ExceptionClass: string;
    Message: string;
    ThreadText: string;
    /// <summary>Wie oft diese Klasse an dieser Stelle in der Sitzung kam (mit diesem Mal).</summary>
    Count: Integer;
    /// <summary>Index des gezeigten Rahmens im Stapel; -1 ohne.</summary>
    FrameIndex: Integer;
    /// <summary>Rahmen über dem gezeigten (RTL, VCL, ohne Quelltext).</summary>
    Hidden: Integer;
    Routine: string;
    FileName: string;
    /// <summary>1-basiert; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“: Einstellung an, Projekt, Datei und Zeile bekannt.
    /// </summary>
    CanIgnoreLocation: Boolean;
    /// <summary>Knopf „Test daraus anlegen …“ (#1873): Ein Modul bietet den Befehl an.</summary>
    CanCreateTest: Boolean;
    /// <summary>Knopf „Meldung …“ (#2549): Einstellung an und eine Meldung da.</summary>
    CanMessageRule: Boolean;
    /// <summary>Hat die Exception eine Stelle mit Datei und Zeile?</summary>
    function HasLocation: Boolean;
    /// <summary>„Unit1.pas:42“; '' ohne Datei.</summary>
    function LocationText: string;
  end;

  /// <summary>Wie Atlas still fortsetzt: gar nicht, über „Fortsetzen“ im erkannten Dialog, ohne Dialog direkt am
  /// Prozess.</summary>
  TAtlasDebugCaptureResume = (None, ByDialog, ByProcess);

  /// <summary>Stand der Aufnahme des aktuellen Halts.</summary>
  TAtlasDebugCaptureState = record
    HasPending: Boolean;
    DialogDone: Boolean;
    StackDone: Boolean;
    Retries: Integer;
    /// <summary>Halt, den der Dialog schon vor der Meldung der Session ausgelöst hat; 0 = keiner.</summary>
    EarlyStop: Integer;
  end;

  /// <summary>Nach einem Takt: aufgeben (Halt vorbei oder zu lange), weiter warten, jetzt zeigen.</summary>
  TAtlasBarWait = (Drop, Wait, Go);

  /// <summary>Taste bei sichtbarer Leiste: keine, Fortsetzen (F9), hier anhalten (Esc, F8).</summary>
  TAtlasBarKey = (None, Continue, BreakHere);

  /// <summary>Verlauf der Exceptions einer Sitzung (#578), höchstens cMaxEntries Einträge.</summary>
  IAtlasDebugExceptionHistory = interface
    ['{8B6F0D3E-4A27-4C9B-9E15-7D2C3A81F604}']
    /// <summary>Lesezugriff für Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Items.</summary>
    function GetItem(AIndex: Integer): TAtlasDebugException;
    /// <summary>Lesezugriff für Session.</summary>
    function GetSession: Integer;
    /// <summary>Neue Debug-Sitzung: Liste leeren, Sitzungszähler weiter.</summary>
    procedure StartSession;
    /// <summary>Alle Einträge entfernen.</summary>
    procedure Clear;
    /// <summary>Exception aufnehmen; gleiche (Key) zählt hoch. Liefert den Index des Eintrags.</summary>
    function Add(const AException: TAtlasDebugException): Integer;
    /// <summary>Indizes der Einträge, die zum Filter passen, zuletzt gesehene zuerst.</summary>
    function Filter(const AClass, AText: string): TArray<Integer>;
    /// <summary>Klassen im Verlauf, sortiert, ohne Doppel.</summary>
    function Classes: TArray<string>;
    /// <summary>Anzahl aller Auftreten (Summe der Zähler).</summary>
    function Total: Integer;
    /// <summary>Eintrag zum Schlüssel; False, wenn es ihn nicht gibt.</summary>
    function TryFind(const AKey: string; out AException: TAtlasDebugException): Boolean;
    /// <summary>Anzahl der Einträge (verschiedene Exceptions).</summary>
    property Count: Integer read GetCount;
    /// <summary>Eintrag AIndex (ab 0).</summary>
    property Items[AIndex: Integer]: TAtlasDebugException read GetItem; default;
    /// <summary>Zähler der Debug-Sitzungen; StartSession zählt weiter.</summary>
    property Session: Integer read GetSession;
  end;

  /// <summary>Was Atlas nach einer Änderung an den Regeln meldet; in Klammern die Werte für die Platzhalter.</summary>
  TAtlasExceptionRuleSaid = (
    /// <summary>Regel mit Meldung angelegt (Klasse, Muster).</summary>
    MessageRule,
    /// <summary>Regel nach Ort angelegt (Klasse, Ort).</summary>
    PlaceRule,
    /// <summary>Regeln mit Meldung entfernt (Klasse).</summary>
    MessageRulesRemoved,
    /// <summary>Die Projektdatei ist abgeschaltet oder es gibt keinen Ort für sie.</summary>
    ProjectOff,
    /// <summary>Die Projektdatei ließ sich nicht schreiben (Grund).</summary>
    ProjectFailed,
    /// <summary>Regeln des Projekts geschrieben (Datei, Anzahl).</summary>
    ProjectSaved);

  /// <summary>Fragen nach Klassen an den Server, alle an dieselbe Sitzung.</summary>
  IAtlasExceptionClassQuery = interface
    ['{198FDDC8-ADCC-4036-9B81-C256917EF6A1}']
    /// <summary>Symbole zum Namen AClass; leer nach ATimeoutMs.</summary>
    function Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
    /// <summary>Einträge der Typhierarchie am Fundort von ASymbol.</summary>
    function Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
    /// <summary>Direkte Obertypen von AItem.</summary>
    function Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
  end;

  /// <summary>Was die geltenden Regeln von der IDE brauchen; umgesetzt im Hosting.</summary>
  IAtlasExceptionRuleHost = interface
    ['{CC4BE04F-9574-4440-B9B4-306F3703192C}']
    /// <summary>Persönliche Regeln; leer ohne Ablage.</summary>
    function Personal: TAtlasExceptionRuleList;
    /// <summary>Speichert die persönlichen Regeln ARules und meldet ASaid ('' = still).</summary>
    procedure SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
    /// <summary>"exceptionRules" aus der Projektdatei .atlas als JSON-Text; '' ohne.</summary>
    function ProjectText: string;
    /// <summary>Projektdatei, in die Atlas schreibt; '' wenn abgeschaltet oder ohne Projekt.</summary>
    function ProjectFile: string;
    /// <summary>Liest die Projektdatei neu.</summary>
    procedure RefreshProject;
    /// <summary>debug.exceptionMessageRules.</summary>
    function MessageRulesOn: Boolean;
    /// <summary>debug.exceptionRules.</summary>
    function PlaceRulesOn: Boolean;
    /// <summary>Fragen an die laufende Sitzung des Servers; nil ohne.</summary>
    function ClassQuery: IAtlasExceptionClassQuery;
    /// <summary>Meldung ASaid mit den Werten AArgs in der Sprache der IDE.</summary>
    function Said(ASaid: TAtlasExceptionRuleSaid; const AArgs: array of const): string;
  end;

  /// <summary>Die geltenden Exception-Regeln: persönliche vor denen des Projekts, mit Treffern je Sitzung. Nur im
  /// Hauptthread.</summary>
  IAtlasExceptionRuleBook = interface
    ['{875769DD-65BD-49A7-8AFF-1C677DE9854D}']
    /// <summary>Regeln aus der Projektdatei .atlas; ohne Datei keine.</summary>
    function ProjectRules: TAtlasExceptionRuleList;
    /// <summary>Alle Regeln in der Reihenfolge, in der sie gelten.</summary>
    function All: TAtlasExceptionRuleList;
    /// <summary>Treffer je Regel in der laufenden Sitzung.</summary>
    function Hits: TAtlasExceptionRuleHits;
    /// <summary>Erste passende Regel aus APersonal und denen des Projekts nach den Schaltern; zählt ihren Treffer.
    /// </summary>
    function Decide(const APersonal: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
      out AAction: TAtlasExceptionAction): Boolean;
    /// <summary>Neue Debug-Sitzung: Treffer zurück auf 0, Vorfahren neu fragen.</summary>
    procedure SessionStarted;
    /// <summary>Persönliche Regel speichern (#2549); False, wenn sie schon so galt oder unbrauchbar ist.</summary>
    function AddRule(const ARule: TAtlasExceptionRule): Boolean;
    /// <summary>Persönliche Regeln mit Meldung für AClass entfernen (#2549).</summary>
    procedure RemoveMessageRules(const AClass: string);
    /// <summary>„Nur an dieser Stelle ignorieren“ als Regel (#838): Klasse in der ersten eigenen Methode nur
    /// vermerken. False ohne debug.exceptionRules oder ohne eigene Methode (dann gilt der gemerkte Ort).</summary>
    function IgnoreHere(const AClass: string; const AFrames: TAtlasDebugFrames): Boolean;
    /// <summary>Schreibt ARules in die Projektdatei .atlas; Kommentare und übrige Schlüssel bleiben. Das Ergebnis
    /// meldet Atlas über SavePersonal des Hosts, mit den dort gespeicherten persönlichen Regeln.</summary>
    procedure SaveProject(const ARules: TAtlasExceptionRuleList);
  end;

  /// <summary>Logik der Exceptions (Verlauf, Dialog, Erfassen) für das Hosting.</summary>
  IAtlasDebugExceptionsLogic = interface
    ['{D6FF6EE6-6D35-46C8-933F-449B214F875F}']
    /// <summary>Neuer, leerer Verlauf (TAtlasDebugExceptionHistory).</summary>
    function NewHistory: IAtlasDebugExceptionHistory;
    /// <summary>Schlüssel für „gleiche Exception am gleichen Ort“: Klasse, Datei und Zeile ohne Groß/klein.
    /// </summary>
    function ExceptionKey(const AException: TAtlasDebugException): string;
    /// <summary>„Unit1.pas:42“ bzw. die Routine, wenn die Datei fehlt; '' ganz ohne Ort.</summary>
    function ExceptionLocation(const AException: TAtlasDebugException): string;
    /// <summary>„Hauptthread 1234“ bzw. „Name (1234)“.</summary>
    function ExceptionThread(const AException: TAtlasDebugException; const AMainLabel: string): string;
    /// <summary>Klasse, Meldung, Ort, Thread, Anzahl und Aufrufstapel als Text zum Kopieren.</summary>
    function ExceptionCopyText(const AException: TAtlasDebugException): string;
    /// <summary>Passt zum Filter? AClass = '' für alle Klassen, sonst genau diese (ohne Groß/klein); jedes Wort
    /// aus AWords (klein, siehe FilterWords) kommt in Klasse, Meldung, Ort, Routine oder Thread vor.</summary>
    function ExceptionMatches(const AException: TAtlasDebugException; const AClass: string;
      const AWords: TArray<string>): Boolean;
    /// <summary>Filtertext in kleine Wörter zerlegen.</summary>
    function FilterWords(const AText: string): TArray<string>;
    /// <summary>Klasse und Meldung aus einer Meldung des Debuggers (deutsch oder englisch). Die Klasse kann auch
    /// ein Code wie „$C0000005“ sein. False, wenn keine Klasse erkennbar ist.</summary>
    function ParseStatus(const AText: string; out AClass, AMessage: string): Boolean;
    /// <summary>Texte (Beschriftungen, Felder) und Knöpfe eines Fensters auswerten.</summary>
    function RecognizeDialog(const ATexts, AButtons: TArray<string>): TAtlasDebugDialogScan;
    /// <summary>Offenes Formular durchsuchen: sichtbar, nicht das Hauptfenster; bereit (AArmed) nur modale, damit
    /// der Takt die IDE nicht durchsucht.</summary>
    function ScansOpen(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean;
    /// <summary>Beim Beginn eines modalen Fensters: noch nicht gezeigtes Formular durchsuchen (unsichtbar, nicht das
    /// Hauptfenster, noch nicht modal).</summary>
    function ScansHidden(AVisible, AMainForm, AModal: Boolean): Boolean;
    /// <summary>Darf Atlas jetzt einen Dialog ausblenden: bereit und noch keiner ausgeblendet?</summary>
    function MayHide(AArmed, AHidden: Boolean): Boolean;
    /// <summary>Warten auf den Dialog nach einem Halt abgelaufen (nicht bereit und mindestens AWatch ms)?</summary>
    function TimedOut(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean;
    /// <summary>Gibt es den Knopf AIndex unter ACount Knöpfen eines gefundenen Dialogs (AFound)?</summary>
    function CanClick(AFound: Boolean; AIndex, ACount: Integer): Boolean;
    /// <summary>Klasse aus dem Zustandstext bzw. Ersatz: Fehler des Betriebssystems (AFault) oder unbekannt.
    /// </summary>
    function ClassOrFallback(const AClass: string; AFault: Boolean; const AFaultText, AUnknownText: string): string;
    /// <summary>Stapel übernehmen: Ort ist der erste Rahmen mit Quelltext (mit AJustMyCode der erste eigene),
    /// sonst nur die Routine des obersten Rahmens.</summary>
    procedure ApplyFrames(var AException: TAtlasDebugException; const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean);
    /// <summary>Still fortsetzen, wenn AAuto es verlangt: über den Dialog, wenn einer erkannt ist.</summary>
    function ResumeOf(AAuto: TAtlasDebugAutoContinue; AHasDialog: Boolean): TAtlasDebugCaptureResume;
    /// <summary>Ort lässt sich merken: Projekt, Datei und Zeile bekannt.</summary>
    function CanIgnoreLocation(const AProject, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Neue Sitzung bzw. Freigabe: nichts offen, kein vorweggenommener Halt.</summary>
    procedure ResetCapture(var AState: TAtlasDebugCaptureState);
    /// <summary>Neue Aufnahme: Stapel und Dialog stehen aus.</summary>
    procedure OpenCapture(var AState: TAtlasDebugCaptureState);
    /// <summary>Stapel und Dialog nicht mehr abwarten (Weiterlaufen, neuer Halt).</summary>
    procedure ForceCapture(var AState: TAtlasDebugCaptureState);
    /// <summary>Offen und beides fertig: Aufnahme abschließen (danach nichts mehr offen).</summary>
    function TakeCapture(var AState: TAtlasDebugCaptureState): Boolean;
    /// <summary>Stapel kommt verzögert: noch einmal fragen, solange höchstens AMax Versuche.</summary>
    function RetryCaptureStack(var AState: TAtlasDebugCaptureState; AMax: Integer): Boolean;
  end;

  /// <summary>Logik der Exception-Regeln und der Ignorier-Liste für das Hosting.</summary>
  IAtlasDebugExceptionRulesLogic = interface
    ['{E47C5F7A-41FA-4ABA-8C0B-79F6BDD4B4C8}']
    /// <summary>Die geltenden Regeln (TAtlasExceptionRuleBook) mit AHost für IDE, Server und Projektdatei.</summary>
    function NewRuleBook(const AHost: IAtlasExceptionRuleHost): IAtlasExceptionRuleBook;
    /// <summary>Vorschlag aus einer Meldung: Zahlen, Adressen und Texte in Hochkommas werden zu *.</summary>
    function SuggestPattern(const AMessage: string): string;
    /// <summary>Ist das Muster brauchbar? AError nennt bei einem ungültigen Ausdruck den Grund.</summary>
    function ValidPattern(const APattern: string; ARegex: Boolean; out AError: string): Boolean;
    /// <summary>Regel AIndex um ADelta Plätze verschieben (Reihenfolge = Vorrang); False außerhalb.</summary>
    function MoveRule(var ARules: TAtlasExceptionRuleList; AIndex, ADelta: Integer): Boolean;
    /// <summary>Routine des ersten eigenen Rahmens, Ort der Regeln (auch ohne debug.justMyCode); '' ohne.</summary>
    function OwnRoutine(const AFrames: TAtlasDebugFrames): string;
    /// <summary>Unit des ersten eigenen Rahmens („Kunden.Import“); '' ohne.</summary>
    function OwnUnit(const AFrames: TAtlasDebugFrames): string;
    /// <summary>Gleiche Regeln in gleicher Reihenfolge (Inhalt wie in der Datei, ohne Herkunft)?</summary>
    function SameRules(const ALeft, ARight: TAtlasExceptionRuleList): Boolean;
    /// <summary>Hat die Regel ein Muster für die Meldung?</summary>
    function RuleHasMessage(const ARule: TAtlasExceptionRule): Boolean;
    /// <summary>Schlüssel für die Treffer der Sitzung: Herkunft und Bedingungen.</summary>
    function RuleKey(const ARule: TAtlasExceptionRule): string;
    /// <summary>Trifft die eingeschaltete Regel auf die Exception AFacts zu (Klasse, Meldung und Ort)?</summary>
    function RuleMatches(const ARule: TAtlasExceptionRule; const AFacts: TAtlasExceptionFacts): Boolean;
    /// <summary>Liest die Liste aus AFolder; ohne Ordner, ohne Datei oder bei unbrauchbarer Datei leer. Kept bei einer
    /// Datei, die sich nicht lesen ließ.</summary>
    function LoadIgnoreList(const AFolder: string): TAtlasDebugIgnoreList;
    /// <summary>Schreibt AList nach AFolder; False ohne Ordner, nach einem Lesefehler (Kept) oder wenn das Schreiben
    /// scheitert.</summary>
    function SaveIgnoreList(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean;
    /// <summary>Wird die Klasse AClass ignoriert (Groß-/Kleinschreibung egal)?</summary>
    function IgnoresClass(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <summary>Wird die Exception AClass an dieser Stelle ignoriert?</summary>
    function IgnoresLocation(const AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string;
      ALine: Integer): Boolean;
    /// <summary>Gibt es Regeln mit Meldung für AClass?</summary>
    function HasMessageRules(const AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <summary>True, wenn die Klasse neu dazukam.</summary>
    function AddIgnoredClass(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <summary>True, wenn die Klasse in der Liste stand.</summary>
    function RemoveIgnoredClass(var AList: TAtlasDebugIgnoreList; const AClass: string): Boolean;
    /// <summary>Nimmt die Stelle auf; False, wenn sie unvollständig ist oder schon ignoriert wird.</summary>
    function AddIgnoredLocation(var AList: TAtlasDebugIgnoreList; const AProject, AClass, AFileName: string;
      ALine: Integer): Boolean;
  end;

  /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
  TAtlasDebugBannerKnownFromResult =
    reference to function(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;

  /// <summary>Logik der Exception-Leiste (Inhalt, Ablauf, bekannte Fehler) für das Hosting.</summary>
  IAtlasDebugExceptionBarLogic = interface
    ['{E4A716BD-E433-4590-A3EB-04EFDA5ED931}']
    /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
    function KnownFromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;
    /// <summary>Kennt Atlas den Exception-Dialog dieser IDE-Version (Delphi 12 und 13)?</summary>
    function KnownIdeVersion(ACompilerVersion: Double): Boolean;
    /// <summary>AEnabled: debug.exceptionBanner. AIdeDialog: Benutzer will in dieser Sitzung den IDE-Dialog.
    /// </summary>
    function BannerMode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
      const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode;
    /// <summary>Wie still fortgesetzt wird: wegen ignorierter Klasse, wegen ignorierter Stelle (nur mit
    /// AIgnoreAtLocation) oder gar nicht.</summary>
    function AutoContinue(AClassIgnored, ALocationIgnored, AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue;
    /// <summary>AAuto aus AutoContinue, überstimmt von einer passenden Regel (AMatched) mit AAction.</summary>
    function WithRule(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
      AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue;
    /// <summary>Inhalt der Leiste aus dem Eintrag des Verlaufs (Rahmen, Ort und Zähler gesetzt). AMainLabel:
    /// Text für den Hauptthread ohne Namen.</summary>
    function BannerInfo(const AException: TAtlasDebugException; AJustMyCode: Boolean;
      const AProject, AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo;
    /// <summary>Takt beim Warten auf die Anzeige: AStillStopped derselbe Halt, AModal ein modaler Dialog offen
    /// (setzt AQuiet zurück); nach cQuietTicks ruhigen Takten Go.</summary>
    function WaitStep(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean;
      var AQuiet: Integer): TAtlasBarWait;
    /// <summary>Taste AKey ohne Umschalttasten.</summary>
    function BarKeyOf(AKey: Word): TAtlasBarKey;
    /// <summary>Deckt die Leiste den Halt AStop ab: sichtbar für ihn oder wartend auf ihn?</summary>
    function Covers(AVisible: Boolean; AShownStop: Integer; APending: Boolean; APendingStop, AStop: Integer): Boolean;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“: Einstellung an, Projekt und Ort bekannt.</summary>
    function BarCanIgnoreLocation(AEnabled: Boolean; const AProject: string; AHasLocation: Boolean): Boolean;
    /// <summary>Halt AException im Projekt AProject als Anfrage an den Tracker.</summary>
    function KnownReportOf(const AException: TAtlasDebugException; const AProject: string): TAtlasDebugExceptionReport;
    /// <summary>Knopf des Vertrags zum Knopf AAction der Leiste; False bei anderen Knöpfen.</summary>
    function KnownActionOf(AAction: TAtlasDebugBarAction; out AKnownAction: TAtlasKnownErrorAction): Boolean;
    /// <summary>Kennung des Treffers, dem AAction gilt; '' bei „Neues Issue …“ bzw. ohne Treffer.</summary>
    function KnownKeyOf(AAction: TAtlasDebugBarAction; const AKnown: TAtlasDebugBannerKnown): string;
  end;

implementation

class function TAtlasDebugException.Create(ATime: TDateTime; const AClass, AMessage: string; AThreadId: Cardinal;
  const AThreadName: string): TAtlasDebugException;
begin
  Result := Default(TAtlasDebugException);
  Result.FirstTime := ATime;
  Result.LastTime := ATime;
  Result.ExceptionClass := AClass;
  Result.Message := AMessage;
  Result.ThreadId := AThreadId;
  Result.ThreadName := AThreadName;
  Result.Count := 1;
end;

function TAtlasDebugException.HasSource: Boolean;
begin
  Result := (FileName <> '') and (Line > 0);
end;

function TAtlasDebugDialogScan.HasException: Boolean;
begin
  Result := ExceptionClass <> '';
end;

function TAtlasDebugDialogScan.CanContinue: Boolean;
begin
  Result := HasException and (BreakIndex >= 0) and (ContinueIndex >= 0);
end;

class function TAtlasExceptionFacts.Create(const AClass, AMessage, ARoutine: string): TAtlasExceptionFacts;
begin
  Result.ExceptionClass := AClass;
  Result.Message := AMessage;
  Result.Routine := ARoutine;
  Result.Ancestors := nil;
end;

class function TAtlasExceptionRule.Create(const AClass, AMessage: string; AMatch: TAtlasMessageMatch;
  AAction: TAtlasExceptionAction): TAtlasExceptionRule;
begin
  Result := Default(TAtlasExceptionRule);
  Result.ExceptionClass := Trim(AClass);
  Result.Message := AMessage;
  Result.MessageMatch := AMatch;
  Result.Action := AAction;
  Result.Enabled := True;
end;

procedure TAtlasExceptionRuleHits.Add(const AKey: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Keys) do
  begin
    if Keys[mIndex] = AKey then
    begin
      Inc(Counts[mIndex]);
      Exit;
    end;
  end;
  Keys := Keys + [AKey];
  Counts := Counts + [1];
end;

function TAtlasExceptionRuleHits.CountOf(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Keys) do
  begin
    if Keys[mIndex] = AKey then
    begin
      Exit(Counts[mIndex]);
    end;
  end;
  Result := 0;
end;

procedure TAtlasExceptionRuleHits.Clear;
begin
  Keys := nil;
  Counts := nil;
end;

class function TAtlasDebugIgnoredLocation.Create(const AProject, AClass, AFileName: string;
  ALine: Integer): TAtlasDebugIgnoredLocation;
begin
  Result.Project := AProject;
  Result.ExceptionClass := AClass;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

class function TAtlasDebugIgnoreList.Empty: TAtlasDebugIgnoreList;
begin
  Result.Classes := nil;
  Result.Locations := nil;
  Result.Rules := nil;
  Result.Kept := False;
end;

class function TAtlasDebugBannerLine.Create(AMark: TAtlasDebugBannerMark; const AText: string): TAtlasDebugBannerLine;
begin
  Result.Mark := AMark;
  Result.Text := AText;
end;

class function TAtlasDebugBannerLine.MarkText(AMark: TAtlasDebugBannerMark): string;
begin
  case AMark of
    TAtlasDebugBannerMark.Ok:
      Result := #$2713;
    TAtlasDebugBannerMark.Bad:
      Result := #$2717;
  else
    Result := #$2013;
  end;
end;

function TAtlasDebugBannerKnown.HasErrors: Boolean;
begin
  Result := Length(Errors) > 0;
end;

function TAtlasDebugBannerKnown.FirstResolved: Boolean;
begin
  Result := HasErrors and Errors[0].Resolved;
end;

function TAtlasDebugBannerInfo.HasLocation: Boolean;
begin
  Result := (FileName <> '') and (Line > 0);
end;

function TAtlasDebugBannerInfo.LocationText: string;
begin
  Result := '';
  if FileName = '' then
  begin
    Exit;
  end;
  Result := ExtractFileName(FileName);
  if Line > 0 then
  begin
    Result := Result + ':' + IntToStr(Line);
  end;
end;

end.
