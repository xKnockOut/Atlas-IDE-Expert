/// <summary>Vertrag der Erklärung einer Zugriffsverletzung: Meldung, Prüfungen, Fragen an den Debugger, Ergebnis und
/// Logik.</summary>
/// <remarks>
/// Vertrag der Erklärung einer Zugriffsverletzung (#865) für das Hosting (#3093): Meldung, Prüfungen, Fragen an den
/// Debugger und Ergebnis als Records, die Auswertung als IAtlasAvAnalysis (umgesetzt in TAtlasAvAnalysis,
/// Atlas.IDE.Debugger.Debug.Internals.AccessViolation); das Hosting erhält sie und den Ablauf am Halt über
/// TAtlasDebugAccessViolationLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.AccessViolation;

interface

uses
  Atlas.Plugin.Lsp.Contract.AccessChains,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

const
  /// <summary>Darunter zeigt ein Zeiger ins Leere (erste Seite des Adressraums).</summary>
  cAtlasAvNearNil = $10000;

type
  {$SCOPEDENUMS ON}
  TAtlasAvOperation = (Unknown, Read, Write, Execute);
  TAtlasAvCheckState = (Pending, Ok, NilValue, Freed, Invalid, OutOfRange, NotEvaluated, NotReached, Failed);
  TAtlasAvVerdictKind = (None, NilLink, Freed, FreedMemory, Invalid, OutOfRange, Ambiguous);
  TAtlasAvPurpose = (Value, PlainValue, Length, Index, Header, Offset);

  /// <summary>Warten auf den Dialog der IDE: verwerfen, weiter warten, erklären.</summary>
  TAtlasAvWaitStep = (Drop, Wait, Go);

  /// <summary>Zerlegung ohne Ergebnis: Server antwortet nicht bzw. keine Ketten in der Zeile.</summary>
  TAtlasAvFailure = (None, NoServer, NoChains);
  {$SCOPEDENUMS OFF}

  TAtlasAvMessage = record
    IsAccessViolation: Boolean;
    AddressKnown: Boolean;
    Operation: TAtlasAvOperation;
    /// <summary>Adresse, auf die zugegriffen wurde.</summary>
    Address: UInt64;
  end;

  TAtlasAvCheck = record
    Chain: Integer;
    Link: Integer;
    Expression: string;
    State: TAtlasAvCheckState;
    /// <summary>Gelesener Wert ($1C, Länge 5 / Index 7) für die Liste.</summary>
    Value: string;
  end;

  TAtlasAvRequest = record
    Expression: string;
    Purpose: TAtlasAvPurpose;
    /// <summary>Darf die Auswertung etwas aufrufen (allowCalls)?</summary>
    SideEffects: Boolean;
  end;

  TAtlasAvVerdict = record
    Kind: TAtlasAvVerdictKind;
    HasCulprit: Boolean;
    Culprit: TAtlasAvLink;
    /// <summary>Wert des Glieds (bei Invalid und Freed) bzw. die Adresse bei FreedMemory.</summary>
    Value: UInt64;
    /// <summary>Feld am Versatz der Adresse; '' ohne.</summary>
    Field: string;
    FieldOffset: Integer;
    /// <summary>Versatz vom Debugger bestätigt; sonst geschätzt.</summary>
    FieldExact: Boolean;
    /// <summary>Adresse 0 bei einer Klasse oder einem Interface: Zugriff auf die VMT.</summary>
    VmtAccess: Boolean;
    Index: Int64;
    Length: Int64;
    /// <summary>Anzahl gefundener Ursachen (bei Ambiguous mehr als eine oder keine).</summary>
    Causes: Integer;
  end;

  /// <summary>Unterstrichener Bereich: Zeile (0-basiert) und Zeichen von bis.</summary>
  TAtlasAvUnderlineRange = record
    Line: Integer;
    StartCharacter: Integer;
    EndCharacter: Integer;
  end;

  /// <summary>Auswertung einer Zugriffsverletzung als Folge von Fragen an den Debugger.</summary>
  IAtlasAvAnalysis = interface
    ['{7B3E5D21-9C48-4A6F-B1E2-5D80C4A9F713}']
    /// <summary>Nächste Frage an den Debugger; False, wenn die Analyse fertig ist.</summary>
    function Next(out ARequest: TAtlasAvRequest): Boolean;
    /// <summary>Antwort auf die letzte Frage; AOk = False bei Fehler der Auswertung.</summary>
    procedure Answer(AOk: Boolean; const AText: string);
    /// <summary>Abbrechen (weitergelaufen): Offenes bleibt „nicht ausgewertet“, das Ergebnis steht fest.</summary>
    procedure Abort;
    /// <summary>Ist die Analyse fertig (keine Frage mehr offen oder abgebrochen)?</summary>
    function Done: Boolean;
    /// <summary>Ergebnis der Analyse; vorläufig, solange Done False ist.</summary>
    function Verdict: TAtlasAvVerdict;
    /// <summary>Glied zur Prüfung ACheck (Index in Checks).</summary>
    function LinkOf(ACheck: Integer): TAtlasAvLink;
    /// <summary>Lesezugriff für Checks.</summary>
    function GetChecks: TArray<TAtlasAvCheck>;
    /// <summary>Lesezugriff für Chains.</summary>
    function GetChains: TAtlasAvChains;
    /// <summary>Lesezugriff für AllowCalls.</summary>
    function GetAllowCalls: Boolean;
    /// <summary>Lesezugriff für AccessMessage.</summary>
    function GetAccessMessage: TAtlasAvMessage;
    /// <summary>Prüfungen der Analyse in der Reihenfolge, in der sie gefragt werden.</summary>
    property Checks: TArray<TAtlasAvCheck> read GetChecks;
    /// <summary>Ketten der Ausdrücke, die die Analyse prüft (aus der Zeile des Halts).</summary>
    property Chains: TAtlasAvChains read GetChains;
    /// <summary>Darf die Analyse Funktionen und Getter aufrufen (debug.explainAccessViolation.allowCalls)?</summary>
    property AllowCalls: Boolean read GetAllowCalls;
    /// <summary>Aus der Meldung der Exception gelesene Art und Adresse des Zugriffs.</summary>
    property AccessMessage: TAtlasAvMessage read GetAccessMessage;
  end;

  /// <summary>Neue Auswertung der Ketten AChains zur Meldung AMessage; AAllowCalls: Glieder, die etwas aufrufen,
  /// auswerten.</summary>
  TAtlasAvAnalysisFactory = reference to function(const AChains: TAtlasAvChains; const AMessage: TAtlasAvMessage;
    APointerSize: Integer; AAllowCalls: Boolean): IAtlasAvAnalysis;
  /// <summary>Klasse EAccessViolation oder EExternalException bzw. ein Meldungstext einer Zugriffsverletzung.
  /// </summary>
  TAtlasAvMessageParse = reference to function(const AClassName, AMessage: string): TAtlasAvMessage;
  /// <summary>„Datei:Zeile“ (Zeile 0-basiert); ohne Zeile nur der Name.</summary>
  TAtlasAvStopPlace = reference to function(const AFileName: string; ALine: Integer): string;
  /// <summary>„Klasse: Meldung (Ort)“.</summary>
  TAtlasAvStopHeader = reference to function(const AException: TAtlasDebugException; const APlace: string): string;
  /// <summary>Nur das Modul nennen: oberster Rahmen fehlt, ohne Quelltext oder nicht eigener Code.</summary>
  TAtlasAvStopModuleOnly = reference to function(const AFrames: TAtlasDebugFrames): Boolean;
  /// <summary>Ein Takt des Wartens auf den Dialog der IDE (TAtlasAvStop.WaitStep).</summary>
  TAtlasAvStopWaitStep = reference to function(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64;
    AModal: Boolean; var AQuiet: Integer): TAtlasAvWaitStep;
  /// <summary>Warum die Zerlegung AChains nichts liefert; None, wenn es Ketten gibt.</summary>
  TAtlasAvStopFailure = reference to function(const AChains: TAtlasAvChains): TAtlasAvFailure;
  /// <summary>Schuldiges Glied in seiner ersten Zeile aus ALines; False ohne Glied oder Zeile.</summary>
  TAtlasAvStopUnderline = reference to function(const AVerdict: TAtlasAvVerdict; const ALines: TArray<string>;
    out ARange: TAtlasAvUnderlineRange): Boolean;
  /// <summary>Wert als Hexzahl ($1C).</summary>
  TAtlasAvHexText = reference to function(AValue: UInt64): string;
  /// <summary>Füllmuster freigegebenen Speichers ($80808080, $FEEEFEEE, je nach Zeigergröße).</summary>
  TAtlasAvIsFreedPattern = reference to function(AValue: UInt64; APointerSize: Integer): Boolean;

  /// <summary>Logik der Erklärung einer Zugriffsverletzung für das Hosting.</summary>
  TAtlasDebugAccessViolationLogic = record
    NewAnalysis: TAtlasAvAnalysisFactory;
    ParseMessage: TAtlasAvMessageParse;
    StopPlace: TAtlasAvStopPlace;
    StopHeader: TAtlasAvStopHeader;
    StopModuleOnly: TAtlasAvStopModuleOnly;
    StopWaitStep: TAtlasAvStopWaitStep;
    StopFailure: TAtlasAvStopFailure;
    StopUnderline: TAtlasAvStopUnderline;
    HexText: TAtlasAvHexText;
    IsFreedPattern: TAtlasAvIsFreedPattern;
  end;

implementation

end.
