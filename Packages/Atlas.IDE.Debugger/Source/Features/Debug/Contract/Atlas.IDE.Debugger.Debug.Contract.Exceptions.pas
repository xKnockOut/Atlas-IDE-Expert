/// <summary>Exceptions eines Debug-Halts als Datentypen und Logik: Verlauf, Dialog der IDE, Regeln, Ignorier-Liste und
/// Leiste.</summary>
/// <remarks>
/// Exceptions eines Debug-Halts als Datentypen für Logik und Hosting (#3093): Einträge des Verlaufs, Exception-Dialog
/// der IDE, Regeln und Ignorier-Liste, Inhalt der Exception-Leiste, Zustand beim Erfassen. Was Atlas daraus ableitet,
/// rechnen Atlas.IDE.Debugger.Debug.Internals.Exceptions, .ExceptionDialog(Flow), .ExceptionRules, .IgnoreList,
/// .ExceptionBanner, .ExceptionBarFlow, .ExceptionCapture und .KnownErrors; das Hosting erreicht diese Logik über
/// TAtlasDebugExceptionsLogic, TAtlasDebugExceptionRulesLogic und TAtlasDebugExceptionBarLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Exceptions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.KnownErrors.Contract,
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
    /// <summary>Lesezugriff für Count.</summary>
    ['{8B6F0D3E-4A27-4C9B-9E15-7D2C3A81F604}']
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
    /// <summary>Seit dem letzten Aufruf geändert? Setzt den Merker zurück.</summary>
    function TakeChanged: Boolean;
    /// <summary>Anzahl der Einträge (verschiedene Exceptions).</summary>
    property Count: Integer read GetCount;
    /// <summary>Eintrag AIndex (ab 0).</summary>
    property Items[AIndex: Integer]: TAtlasDebugException read GetItem; default;
    /// <summary>Zähler der Debug-Sitzungen; StartSession zählt weiter.</summary>
    property Session: Integer read GetSession;
  end;

  /// <summary>Neuer, leerer Verlauf.</summary>
  TAtlasDebugExceptionHistoryFactory = reference to function: IAtlasDebugExceptionHistory;

  /// <summary>Schlüssel für „gleiche Exception am gleichen Ort“: Klasse, Datei und Zeile ohne Groß/klein.
  /// </summary>
  TAtlasDebugExceptionKey = reference to function(const AException: TAtlasDebugException): string;

  /// <summary>„Unit1.pas:42“ bzw. die Routine, wenn die Datei fehlt; '' ganz ohne Ort.</summary>
  TAtlasDebugExceptionLocationText = reference to function(const AException: TAtlasDebugException): string;

  /// <summary>„Hauptthread 1234“ bzw. „Name (1234)“.</summary>
  TAtlasDebugExceptionThreadText = reference to function(const AException: TAtlasDebugException;
    const AMainLabel: string): string;

  /// <summary>Klasse, Meldung, Ort, Thread, Anzahl und Aufrufstapel als Text zum Kopieren.</summary>
  TAtlasDebugExceptionCopyText = reference to function(const AException: TAtlasDebugException): string;

  /// <summary>Passt zum Filter? AClass = '' für alle Klassen, sonst genau diese (ohne Groß/klein); jedes Wort
  /// aus AWords (klein, siehe FilterWords) kommt in Klasse, Meldung, Ort, Routine oder Thread vor.</summary>
  TAtlasDebugExceptionMatches = reference to function(const AException: TAtlasDebugException; const AClass: string;
    const AWords: TArray<string>): Boolean;

  /// <summary>Filtertext in kleine Wörter zerlegen.</summary>
  TAtlasDebugExceptionFilterWords = reference to function(const AText: string): TArray<string>;

  /// <summary>Klasse und Meldung aus einer Meldung des Debuggers (deutsch oder englisch). Die Klasse kann auch
  /// ein Code wie „$C0000005“ sein. False, wenn keine Klasse erkennbar ist.</summary>
  TAtlasDebugExceptionTextParse = reference to function(const AText: string; out AClass, AMessage: string): Boolean;

  /// <summary>Texte (Beschriftungen, Felder) und Knöpfe eines Fensters auswerten.</summary>
  TAtlasDebugExceptionDialogRecognize = reference to function(const ATexts,
    AButtons: TArray<string>): TAtlasDebugDialogScan;

  /// <summary>Offenes Formular durchsuchen: sichtbar, nicht das Hauptfenster; bereit (AArmed) nur modale, damit
  /// der Takt die IDE nicht durchsucht.</summary>
  TAtlasExceptionDialogFlowScansOpen = reference to function(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean;

  /// <summary>Beim Beginn eines modalen Fensters: noch nicht gezeigtes Formular durchsuchen (unsichtbar, nicht das
  /// Hauptfenster, noch nicht modal).</summary>
  TAtlasExceptionDialogFlowScansHidden = reference to function(AVisible, AMainForm, AModal: Boolean): Boolean;

  /// <summary>Darf Atlas jetzt einen Dialog ausblenden: bereit und noch keiner ausgeblendet?</summary>
  TAtlasExceptionDialogFlowMayHide = reference to function(AArmed, AHidden: Boolean): Boolean;

  /// <summary>Warten auf den Dialog nach einem Halt abgelaufen (nicht bereit und mindestens AWatch ms)?</summary>
  TAtlasExceptionDialogFlowTimedOut = reference to function(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean;

  /// <summary>Gibt es den Knopf AIndex unter ACount Knöpfen eines gefundenen Dialogs (AFound)?</summary>
  TAtlasExceptionDialogFlowCanClick = reference to function(AFound: Boolean; AIndex, ACount: Integer): Boolean;

  /// <summary>Klasse aus dem Zustandstext bzw. Ersatz: Fehler des Betriebssystems (AFault) oder unbekannt.
  /// </summary>
  TAtlasDebugCaptureClassOrFallback = reference to function(const AClass: string; AFault: Boolean; const AFaultText,
    AUnknownText: string): string;

  /// <summary>Stapel übernehmen: Ort ist der erste Rahmen mit Quelltext (mit AJustMyCode der erste eigene),
  /// sonst nur die Routine des obersten Rahmens.</summary>
  TAtlasDebugCaptureApplyFrames = reference to procedure(var AException: TAtlasDebugException;
    const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean);

  /// <summary>Still fortsetzen, wenn AAuto es verlangt: über den Dialog, wenn einer erkannt ist.</summary>
  TAtlasDebugCaptureResumeOf = reference to function(AAuto: TAtlasDebugAutoContinue;
    AHasDialog: Boolean): TAtlasDebugCaptureResume;

  /// <summary>Ort lässt sich merken: Projekt, Datei und Zeile bekannt.</summary>
  TAtlasDebugCaptureCanIgnoreLocation = reference to function(const AProject, AFileName: string;
    ALine: Integer): Boolean;

  /// <summary>Neue Sitzung bzw. Freigabe: nichts offen, kein vorweggenommener Halt.</summary>
  TAtlasDebugCaptureStateReset = reference to procedure(var AState: TAtlasDebugCaptureState);

  /// <summary>Neue Aufnahme: Stapel und Dialog stehen aus.</summary>
  TAtlasDebugCaptureStateOpen = reference to procedure(var AState: TAtlasDebugCaptureState);

  /// <summary>Stapel und Dialog nicht mehr abwarten (Weiterlaufen, neuer Halt).</summary>
  TAtlasDebugCaptureStateForce = reference to procedure(var AState: TAtlasDebugCaptureState);

  /// <summary>Offen und beides fertig: Aufnahme abschließen (danach nichts mehr offen).</summary>
  TAtlasDebugCaptureStateTake = reference to function(var AState: TAtlasDebugCaptureState): Boolean;

  /// <summary>Stapel kommt verzögert: noch einmal fragen, solange höchstens AMax Versuche.</summary>
  TAtlasDebugCaptureStateRetryStack = reference to function(var AState: TAtlasDebugCaptureState;
    AMax: Integer): Boolean;
  /// <summary>Logik der Exceptions (Verlauf, Dialog, Erfassen) für das Hosting.</summary>
  TAtlasDebugExceptionsLogic = record
    /// <summary>Neuer, leerer Verlauf (TAtlasDebugExceptionHistory).</summary>
    NewHistory: TAtlasDebugExceptionHistoryFactory;
    /// <summary>Schlüssel für „gleiche Exception am gleichen Ort“: Klasse, Datei und Zeile ohne Groß/klein.
    /// </summary>
    ExceptionKey: TAtlasDebugExceptionKey;
    /// <summary>„Unit1.pas:42“ bzw. die Routine, wenn die Datei fehlt; '' ganz ohne Ort.</summary>
    ExceptionLocation: TAtlasDebugExceptionLocationText;
    /// <summary>„Hauptthread 1234“ bzw. „Name (1234)“.</summary>
    ExceptionThread: TAtlasDebugExceptionThreadText;
    /// <summary>Klasse, Meldung, Ort, Thread, Anzahl und Aufrufstapel als Text zum Kopieren.</summary>
    ExceptionCopyText: TAtlasDebugExceptionCopyText;
    /// <summary>Passt zum Filter? AClass = '' für alle Klassen, sonst genau diese (ohne Groß/klein); jedes Wort
    /// aus AWords (klein, siehe FilterWords) kommt in Klasse, Meldung, Ort, Routine oder Thread vor.</summary>
    ExceptionMatches: TAtlasDebugExceptionMatches;
    /// <summary>Filtertext in kleine Wörter zerlegen.</summary>
    FilterWords: TAtlasDebugExceptionFilterWords;
    /// <summary>Klasse und Meldung aus einer Meldung des Debuggers (deutsch oder englisch). Die Klasse kann auch
    /// ein Code wie „$C0000005“ sein. False, wenn keine Klasse erkennbar ist.</summary>
    ParseStatus: TAtlasDebugExceptionTextParse;
    /// <summary>Texte (Beschriftungen, Felder) und Knöpfe eines Fensters auswerten.</summary>
    RecognizeDialog: TAtlasDebugExceptionDialogRecognize;
    /// <summary>Offenes Formular durchsuchen: sichtbar, nicht das Hauptfenster; bereit (AArmed) nur modale, damit
    /// der Takt die IDE nicht durchsucht.</summary>
    ScansOpen: TAtlasExceptionDialogFlowScansOpen;
    /// <summary>Beim Beginn eines modalen Fensters: noch nicht gezeigtes Formular durchsuchen (unsichtbar, nicht das
    /// Hauptfenster, noch nicht modal).</summary>
    ScansHidden: TAtlasExceptionDialogFlowScansHidden;
    /// <summary>Darf Atlas jetzt einen Dialog ausblenden: bereit und noch keiner ausgeblendet?</summary>
    MayHide: TAtlasExceptionDialogFlowMayHide;
    /// <summary>Warten auf den Dialog nach einem Halt abgelaufen (nicht bereit und mindestens AWatch ms)?</summary>
    TimedOut: TAtlasExceptionDialogFlowTimedOut;
    /// <summary>Gibt es den Knopf AIndex unter ACount Knöpfen eines gefundenen Dialogs (AFound)?</summary>
    CanClick: TAtlasExceptionDialogFlowCanClick;
    /// <summary>Klasse aus dem Zustandstext bzw. Ersatz: Fehler des Betriebssystems (AFault) oder unbekannt.
    /// </summary>
    ClassOrFallback: TAtlasDebugCaptureClassOrFallback;
    /// <summary>Stapel übernehmen: Ort ist der erste Rahmen mit Quelltext (mit AJustMyCode der erste eigene),
    /// sonst nur die Routine des obersten Rahmens.</summary>
    ApplyFrames: TAtlasDebugCaptureApplyFrames;
    /// <summary>Still fortsetzen, wenn AAuto es verlangt: über den Dialog, wenn einer erkannt ist.</summary>
    ResumeOf: TAtlasDebugCaptureResumeOf;
    /// <summary>Ort lässt sich merken: Projekt, Datei und Zeile bekannt.</summary>
    CanIgnoreLocation: TAtlasDebugCaptureCanIgnoreLocation;
    /// <summary>Neue Sitzung bzw. Freigabe: nichts offen, kein vorweggenommener Halt.</summary>
    ResetCapture: TAtlasDebugCaptureStateReset;
    /// <summary>Neue Aufnahme: Stapel und Dialog stehen aus.</summary>
    OpenCapture: TAtlasDebugCaptureStateOpen;
    /// <summary>Stapel und Dialog nicht mehr abwarten (Weiterlaufen, neuer Halt).</summary>
    ForceCapture: TAtlasDebugCaptureStateForce;
    /// <summary>Offen und beides fertig: Aufnahme abschließen (danach nichts mehr offen).</summary>
    TakeCapture: TAtlasDebugCaptureStateTake;
    /// <summary>Stapel kommt verzögert: noch einmal fragen, solange höchstens AMax Versuche.</summary>
    RetryCaptureStack: TAtlasDebugCaptureStateRetryStack;
  end;

  /// <summary>Vorschlag aus einer Meldung: Zahlen, Adressen und Texte in Hochkommas werden zu *.</summary>
  TAtlasExceptionRulesSuggestPattern = reference to function(const AMessage: string): string;

  /// <summary>Ist das Muster brauchbar? AError nennt bei einem ungültigen Ausdruck den Grund.</summary>
  TAtlasExceptionRulesValidPattern = reference to function(const APattern: string; ARegex: Boolean;
    out AError: string): Boolean;

  /// <summary>Regel AIndex um ADelta Plätze verschieben (Reihenfolge = Vorrang); False außerhalb.</summary>
  TAtlasExceptionRulesMoveRule = reference to function(var ARules: TAtlasExceptionRuleList; AIndex,
    ADelta: Integer): Boolean;

  /// <summary>Persönliche Regeln vor denen des Projekts, mit gesetzter Herkunft.</summary>
  TAtlasExceptionRulesCombined = reference to function(const APersonal,
    AProject: TAtlasExceptionRuleList): TAtlasExceptionRuleList;

  /// <summary>Index der ersten eingeschalteten Regel einer der Arten AKinds, die passt; -1 ohne.</summary>
  TAtlasExceptionRulesFirstMatch = reference to function(const ARules: TAtlasExceptionRuleList;
    const AFacts: TAtlasExceptionFacts; AKinds: TAtlasExceptionRuleKinds): Integer;

  /// <summary>Arten nach den Schaltern debug.exceptionMessageRules und debug.exceptionRules.</summary>
  TAtlasExceptionRulesKinds = reference to function(AMessages, APlaces: Boolean): TAtlasExceptionRuleKinds;

  /// <summary>Braucht eine eingeschaltete Regel der Arten AKinds die Vorfahren von AClass (mit Nachfahren und
  /// anderer Klasse)?</summary>
  TAtlasExceptionRulesNeedsAncestors = reference to function(const ARules: TAtlasExceptionRuleList;
    const AClass: string; AKinds: TAtlasExceptionRuleKinds): Boolean;

  /// <summary>Routine des ersten eigenen Rahmens, Ort der Regeln (auch ohne debug.justMyCode); '' ohne.</summary>
  TAtlasExceptionRulesOwnRoutine = reference to function(const AFrames: TAtlasDebugFrames): string;

  /// <summary>Unit des ersten eigenen Rahmens („Kunden.Import“); '' ohne.</summary>
  TAtlasExceptionRulesOwnUnit = reference to function(const AFrames: TAtlasDebugFrames): string;

  /// <summary>Gleiche Regeln in gleicher Reihenfolge (Inhalt wie in der Datei, ohne Herkunft)?</summary>
  TAtlasExceptionRulesSameRules = reference to function(const ALeft, ARight: TAtlasExceptionRuleList): Boolean;

  /// <summary>Text der Projektdatei mit ARules unter "exceptionRules"; Kommentare und übrige Schlüssel bleiben.
  /// Ein leerer Text beginnt mit ASkeleton.</summary>
  TAtlasExceptionRulesWithProjectRules = reference to function(const AText, ASkeleton: string;
    const ARules: TAtlasExceptionRuleList): string;

  /// <summary>Regeln aus dem Feld "rules"; unbrauchbare (ohne Klasse, ungültiges Muster) entfallen.</summary>
  TAtlasExceptionRulesParse = reference to function(AValue: TJSONValue): TAtlasExceptionRuleList;

  /// <summary>Regel hinzufügen; eine mit gleichen Bedingungen wird ersetzt. True bei einer Änderung.</summary>
  TAtlasExceptionRulesPut = reference to function(var ARules: TAtlasExceptionRuleList;
    const ARule: TAtlasExceptionRule): Boolean;

  TAtlasExceptionRuleHasMessage = reference to function(const ARule: TAtlasExceptionRule): Boolean;

  /// <summary>Schlüssel für die Treffer der Sitzung: Herkunft und Bedingungen.</summary>
  TAtlasExceptionRuleKey = reference to function(const ARule: TAtlasExceptionRule): string;

  TAtlasExceptionRuleMatches = reference to function(const ARule: TAtlasExceptionRule;
    const AFacts: TAtlasExceptionFacts): Boolean;

  TAtlasDebugIgnoreListLoad = reference to function(const AFolder: string): TAtlasDebugIgnoreList;

  TAtlasDebugIgnoreListSave = reference to function(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean;

  TAtlasDebugIgnoreListIgnoresClass = reference to function(const AList: TAtlasDebugIgnoreList;
    const AClass: string): Boolean;

  TAtlasDebugIgnoreListIgnoresLocation = reference to function(const AList: TAtlasDebugIgnoreList; const AProject,
    AClass, AFileName: string; ALine: Integer): Boolean;

  /// <summary>Gibt es Regeln mit Meldung für AClass?</summary>
  TAtlasDebugIgnoreListHasMessageRules = reference to function(const AList: TAtlasDebugIgnoreList;
    const AClass: string): Boolean;

  /// <summary>True, wenn die Klasse neu dazukam.</summary>
  TAtlasDebugIgnoreListAddClass = reference to function(var AList: TAtlasDebugIgnoreList;
    const AClass: string): Boolean;

  /// <summary>True, wenn die Klasse in der Liste stand.</summary>
  TAtlasDebugIgnoreListRemoveClass = reference to function(var AList: TAtlasDebugIgnoreList;
    const AClass: string): Boolean;

  TAtlasDebugIgnoreListAddLocation = reference to function(var AList: TAtlasDebugIgnoreList; const AProject, AClass,
    AFileName: string; ALine: Integer): Boolean;

  /// <summary>Regeln mit Meldung für AClass entfernen; Zahl der entfernten.</summary>
  TAtlasDebugIgnoreListRemoveMessageRules = reference to function(var AList: TAtlasDebugIgnoreList;
    const AClass: string): Integer;
  /// <summary>Logik der Exception-Regeln und der Ignorier-Liste für das Hosting.</summary>
  TAtlasDebugExceptionRulesLogic = record
    /// <summary>Vorschlag aus einer Meldung: Zahlen, Adressen und Texte in Hochkommas werden zu *.</summary>
    SuggestPattern: TAtlasExceptionRulesSuggestPattern;
    /// <summary>Ist das Muster brauchbar? AError nennt bei einem ungültigen Ausdruck den Grund.</summary>
    ValidPattern: TAtlasExceptionRulesValidPattern;
    /// <summary>Regel AIndex um ADelta Plätze verschieben (Reihenfolge = Vorrang); False außerhalb.</summary>
    MoveRule: TAtlasExceptionRulesMoveRule;
    /// <summary>Persönliche Regeln vor denen des Projekts, mit gesetzter Herkunft.</summary>
    Combined: TAtlasExceptionRulesCombined;
    /// <summary>Index der ersten eingeschalteten Regel einer der Arten AKinds, die passt; -1 ohne.</summary>
    FirstMatch: TAtlasExceptionRulesFirstMatch;
    /// <summary>Arten nach den Schaltern debug.exceptionMessageRules und debug.exceptionRules.</summary>
    Kinds: TAtlasExceptionRulesKinds;
    /// <summary>Braucht eine eingeschaltete Regel der Arten AKinds die Vorfahren von AClass (mit Nachfahren und
    /// anderer Klasse)?</summary>
    NeedsAncestors: TAtlasExceptionRulesNeedsAncestors;
    /// <summary>Routine des ersten eigenen Rahmens, Ort der Regeln (auch ohne debug.justMyCode); '' ohne.</summary>
    OwnRoutine: TAtlasExceptionRulesOwnRoutine;
    /// <summary>Unit des ersten eigenen Rahmens („Kunden.Import“); '' ohne.</summary>
    OwnUnit: TAtlasExceptionRulesOwnUnit;
    /// <summary>Gleiche Regeln in gleicher Reihenfolge (Inhalt wie in der Datei, ohne Herkunft)?</summary>
    SameRules: TAtlasExceptionRulesSameRules;
    /// <summary>Text der Projektdatei mit ARules unter "exceptionRules"; Kommentare und übrige Schlüssel bleiben.
    /// Ein leerer Text beginnt mit ASkeleton.</summary>
    WithProjectRules: TAtlasExceptionRulesWithProjectRules;
    /// <summary>Regeln aus dem Feld "rules"; unbrauchbare (ohne Klasse, ungültiges Muster) entfallen.</summary>
    ParseRules: TAtlasExceptionRulesParse;
    /// <summary>Regel hinzufügen; eine mit gleichen Bedingungen wird ersetzt. True bei einer Änderung.</summary>
    PutRule: TAtlasExceptionRulesPut;
    RuleHasMessage: TAtlasExceptionRuleHasMessage;
    /// <summary>Schlüssel für die Treffer der Sitzung: Herkunft und Bedingungen.</summary>
    RuleKey: TAtlasExceptionRuleKey;
    RuleMatches: TAtlasExceptionRuleMatches;
    LoadIgnoreList: TAtlasDebugIgnoreListLoad;
    SaveIgnoreList: TAtlasDebugIgnoreListSave;
    IgnoresClass: TAtlasDebugIgnoreListIgnoresClass;
    IgnoresLocation: TAtlasDebugIgnoreListIgnoresLocation;
    /// <summary>Gibt es Regeln mit Meldung für AClass?</summary>
    HasMessageRules: TAtlasDebugIgnoreListHasMessageRules;
    /// <summary>True, wenn die Klasse neu dazukam.</summary>
    AddIgnoredClass: TAtlasDebugIgnoreListAddClass;
    /// <summary>True, wenn die Klasse in der Liste stand.</summary>
    RemoveIgnoredClass: TAtlasDebugIgnoreListRemoveClass;
    AddIgnoredLocation: TAtlasDebugIgnoreListAddLocation;
    /// <summary>Regeln mit Meldung für AClass entfernen; Zahl der entfernten.</summary>
    RemoveMessageRules: TAtlasDebugIgnoreListRemoveMessageRules;
  end;

  /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
  TAtlasDebugBannerKnownFromResult =
    reference to function(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;

  TAtlasDebugBannerRulesKnownIdeVersion = reference to function(ACompilerVersion: Double): Boolean;

  /// <summary>AEnabled: debug.exceptionBanner. AIdeDialog: Benutzer will in dieser Sitzung den IDE-Dialog.
  /// </summary>
  TAtlasDebugBannerRulesMode = reference to function(AEnabled, AKnownVersion, AIdeDialog: Boolean;
    const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode;

  TAtlasDebugBannerRulesAutoContinue = reference to function(AClassIgnored, ALocationIgnored,
    AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue;

  /// <summary>AAuto aus AutoContinue, überstimmt von einer passenden Regel (AMatched) mit AAction.</summary>
  TAtlasDebugBannerRulesWithRule = reference to function(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
    AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue;

  /// <summary>Inhalt der Leiste aus dem Eintrag des Verlaufs (Rahmen, Ort und Zähler gesetzt). AMainLabel:
  /// Text für den Hauptthread ohne Namen.</summary>
  TAtlasDebugBannerRulesInfo = reference to function(const AException: TAtlasDebugException; AJustMyCode: Boolean;
    const AProject, AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo;

  /// <summary>Takt beim Warten auf die Anzeige: AStillStopped derselbe Halt, AModal ein modaler Dialog offen
  /// (setzt AQuiet zurück); nach cQuietTicks ruhigen Takten Go.</summary>
  TAtlasExceptionBarFlowWaitStep = reference to function(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64;
    AModal: Boolean; var AQuiet: Integer): TAtlasBarWait;

  /// <summary>Taste AKey ohne Umschalttasten.</summary>
  TAtlasExceptionBarFlowKeyOf = reference to function(AKey: Word): TAtlasBarKey;

  /// <summary>Deckt die Leiste den Halt AStop ab: sichtbar für ihn oder wartend auf ihn?</summary>
  TAtlasExceptionBarFlowCovers = reference to function(AVisible: Boolean; AShownStop: Integer; APending: Boolean;
    APendingStop, AStop: Integer): Boolean;

  /// <summary>Knopf „Nur an dieser Stelle ignorieren“: Einstellung an, Projekt und Ort bekannt.</summary>
  TAtlasExceptionBarFlowCanIgnoreLocation = reference to function(AEnabled: Boolean; const AProject: string;
    AHasLocation: Boolean): Boolean;

  /// <summary>Halt AException im Projekt AProject als Anfrage an den Tracker.</summary>
  TAtlasDebugKnownErrorsReportOf = reference to function(const AException: TAtlasDebugException;
    const AProject: string): TAtlasDebugExceptionReport;

  /// <summary>Knopf des Vertrags zum Knopf AAction der Leiste; False bei anderen Knöpfen.</summary>
  TAtlasDebugKnownErrorsActionOf = reference to function(AAction: TAtlasDebugBarAction;
    out AKnownAction: TAtlasKnownErrorAction): Boolean;

  /// <summary>Kennung des Treffers, dem AAction gilt; '' bei „Neues Issue …“ bzw. ohne Treffer.</summary>
  TAtlasDebugKnownErrorsKeyOf = reference to function(AAction: TAtlasDebugBarAction;
    const AKnown: TAtlasDebugBannerKnown): string;
  /// <summary>Logik der Exception-Leiste (Inhalt, Ablauf, bekannte Fehler) für das Hosting.</summary>
  TAtlasDebugExceptionBarLogic = record
    /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
    KnownFromResult: TAtlasDebugBannerKnownFromResult;
    KnownIdeVersion: TAtlasDebugBannerRulesKnownIdeVersion;
    /// <summary>AEnabled: debug.exceptionBanner. AIdeDialog: Benutzer will in dieser Sitzung den IDE-Dialog.
    /// </summary>
    BannerMode: TAtlasDebugBannerRulesMode;
    AutoContinue: TAtlasDebugBannerRulesAutoContinue;
    /// <summary>AAuto aus AutoContinue, überstimmt von einer passenden Regel (AMatched) mit AAction.</summary>
    WithRule: TAtlasDebugBannerRulesWithRule;
    /// <summary>Inhalt der Leiste aus dem Eintrag des Verlaufs (Rahmen, Ort und Zähler gesetzt). AMainLabel:
    /// Text für den Hauptthread ohne Namen.</summary>
    BannerInfo: TAtlasDebugBannerRulesInfo;
    /// <summary>Takt beim Warten auf die Anzeige: AStillStopped derselbe Halt, AModal ein modaler Dialog offen
    /// (setzt AQuiet zurück); nach cQuietTicks ruhigen Takten Go.</summary>
    WaitStep: TAtlasExceptionBarFlowWaitStep;
    /// <summary>Taste AKey ohne Umschalttasten.</summary>
    BarKeyOf: TAtlasExceptionBarFlowKeyOf;
    /// <summary>Deckt die Leiste den Halt AStop ab: sichtbar für ihn oder wartend auf ihn?</summary>
    Covers: TAtlasExceptionBarFlowCovers;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“: Einstellung an, Projekt und Ort bekannt.</summary>
    BarCanIgnoreLocation: TAtlasExceptionBarFlowCanIgnoreLocation;
    /// <summary>Halt AException im Projekt AProject als Anfrage an den Tracker.</summary>
    KnownReportOf: TAtlasDebugKnownErrorsReportOf;
    /// <summary>Knopf des Vertrags zum Knopf AAction der Leiste; False bei anderen Knöpfen.</summary>
    KnownActionOf: TAtlasDebugKnownErrorsActionOf;
    /// <summary>Kennung des Treffers, dem AAction gilt; '' bei „Neues Issue …“ bzw. ohne Treffer.</summary>
    KnownKeyOf: TAtlasDebugKnownErrorsKeyOf;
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
