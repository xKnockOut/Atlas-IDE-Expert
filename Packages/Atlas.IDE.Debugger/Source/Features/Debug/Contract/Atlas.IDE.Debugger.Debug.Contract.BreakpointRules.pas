/// <summary>Regeln abhängiger Haltepunkte und Trefferbedingungen als Datentypen und Logik für das Hosting (#864,
/// #3093).</summary>
/// <remarks>Die Entscheidungen rechnet Atlas.IDE.Debugger.Debug.Internals.BreakpointRules, Bestand und Zustand je
/// Sitzung führt Atlas.IDE.Debugger.Debug.Internals.BreakpointRuleSession; das Hosting erreicht beides über
/// IAtlasBreakpointRulesLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic). Zeilen ab 0.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointRules;

interface

uses
  System.SysUtils;

const
  /// <summary>So viele Halte darf eine Aufrufer-Bedingung in einer Sitzung übergehen, bis der Hinweis auf die Laufzeit
  /// kommt.</summary>
  cAtlasCallerSkipWarn = 1000;

type
  {$SCOPEDENUMS ON}
  TAtlasHitMode = (Any, Exactly, AtLeast, EveryNth);
  TAtlasThreadFilter = (Any, NameContains, ThreadId, MainThread);
  TAtlasDependMode = (None, UntilEnd, Once);
  TAtlasRuleDecision = (Stop, Continue);
  {$SCOPEDENUMS OFF}

  TAtlasBreakpointRule = record
    FileName: string;
    /// <summary>Zeile des Haltepunkts, ab 0.</summary>
    Line: Integer;
    Hit: TAtlasHitMode;
    HitCount: Integer;
    Thread: TAtlasThreadFilter;
    ThreadText: string;
    ThreadId: Cardinal;
    Depend: TAtlasDependMode;
    TriggerFile: string;
    /// <summary>Zeile des auslösenden Haltepunkts, ab 0.</summary>
    TriggerLine: Integer;
    /// <summary>Muster des Aufrufers (TAtlasRoutinePattern); '' = jeder.</summary>
    Caller: string;
    /// <summary>Nur der Rahmen direkt unter dem Haltepunkt zählt.</summary>
    CallerDirect: Boolean;
    /// <summary>Keine Regel gesetzt (alles Vorgabe)?</summary>
    function IsEmpty: Boolean;
    /// <summary>Hängt die Regel von einem auslösenden Haltepunkt ab?</summary>
    function HasTrigger: Boolean;
    /// <summary>Hängt die Regel am Aufrufstapel (die IDE-Schicht muss ihn beim Halt lesen)?</summary>
    function HasCaller: Boolean;
  end;

  TAtlasBreakpointRuleList = TArray<TAtlasBreakpointRule>;

  /// <summary>Thread des Halts.</summary>
  TAtlasStopThread = record
    Name: string;
    Id: Cardinal;
    MainId: Cardinal;
    /// <summary>Routinen des Aufrufstapels, die des Haltepunkts zuerst; nur gelesen, wenn die Regel einen
    /// Aufrufer nennt.</summary>
    Routines: TArray<string>;
    /// <summary>Thread des Halts mit Name AName, Kennung AId und der Kennung des Hauptthreads AMainId.</summary>
    class function Create(const AName: string; AId, AMainId: Cardinal): TAtlasStopThread; static;
  end;

  /// <summary>Gespeicherte Regeln und ihr Zustand in der laufenden Debug-Sitzung.</summary>
  IAtlasBreakpointRuleSession = interface
    ['{5AC3725C-692C-437C-B8FF-44CD7B8CCA2D}']
    /// <summary>Liest die gespeicherten Regeln; ohne lesbare Datei keine.</summary>
    procedure Load;
    /// <summary>Schreibt die Regeln; False mit dem Grund in AError.</summary>
    function Save(out AError: string): Boolean;
    /// <summary>Alle Regeln (Kopie).</summary>
    function Rules: TAtlasBreakpointRuleList;
    /// <summary>Gibt es keine Regel?</summary>
    function IsEmpty: Boolean;
    /// <summary>Regel des Haltepunkts an AFileName/ALine; False und leer ohne.</summary>
    function RuleAt(const AFileName: string; ALine: Integer; out ARule: TAtlasBreakpointRule): Boolean;
    /// <summary>Hat eine Regel in AFileName einen Aufrufer?</summary>
    function HasCallers(const AFileName: string): Boolean;
    /// <summary>Regel setzen bzw. ersetzen (leere Regel entfällt).</summary>
    procedure Put(const ARule: TAtlasBreakpointRule);
    /// <summary>Haltepunkt gewandert: Regel und Verweise als Auslöser ziehen mit.</summary>
    procedure Move(const AFileName: string; AFromLine, AToLine: Integer);
    /// <summary>Neue Sitzung: Zustände und übergangene Halte beginnen von vorn.</summary>
    procedure BeginSession;
    /// <summary>Ende der Sitzung: Zustände vergessen.</summary>
    procedure EndSession;
    /// <summary>Anfangszustand der Regel ARule merken; fehlt ihr Auslöser (ATriggerMissing), gilt sie als scharf.
    /// </summary>
    procedure StartRule(const ARule: TAtlasBreakpointRule; ATriggerMissing: Boolean);
    /// <summary>Schaltet Atlas den Haltepunkt der Regel in der IDE? Nur mit Auslöser; AEnabled: ein oder aus. Sonst
    /// gilt, was der Benutzer eingestellt hat.</summary>
    function Switches(const ARule: TAtlasBreakpointRule; out AEnabled: Boolean): Boolean;
    /// <summary>Wurde die Regel AOld durch ANew ohne Auslöser ersetzt, nachdem Atlas ihren Haltepunkt in dieser
    /// Sitzung geschaltet hat? Dann gehört er wieder an.</summary>
    function Releases(const AOld, ANew: TAtlasBreakpointRule): Boolean;
    /// <summary>Regeln mit dem Haltepunkt an AFileName/ALine als Auslöser.</summary>
    function TriggeredBy(const AFileName: string; ALine: Integer): TAtlasBreakpointRuleList;
    /// <summary>Auslöser hat gehalten: Regel scharf schalten; True, wenn sie vorher unscharf war.</summary>
    function Arm(const ARule: TAtlasBreakpointRule): Boolean;
    /// <summary>Entscheidung bei einem Halt; zählt und schaltet im Zustand. ASkipWarn: Dieser Halt ist der
    /// cAtlasCallerSkipWarn. der Sitzung, den eine Aufrufer-Bedingung übergeht.</summary>
    function Decide(const ARule: TAtlasBreakpointRule; const AThread: TAtlasStopThread;
      out ASkipWarn: Boolean): TAtlasRuleDecision;
  end;

  /// <summary>Logik der Haltepunktregeln für das Hosting.</summary>
  IAtlasBreakpointRulesLogic = interface
    ['{A4257B1A-A7ED-4B1D-9EAB-FCD6BE7F064A}']
    /// <summary>Regeln mit der Ablage im Ordner AFolder, noch nicht geladen.</summary>
    function NewSession(const AFolder: string): IAtlasBreakpointRuleSession;
    /// <summary>Hängt ARule an AFileName/ALine als Auslöser?</summary>
    function TriggeredBy(const ARule: TAtlasBreakpointRule; const AFileName: string; ALine: Integer): Boolean;
  end;

implementation

{ TAtlasBreakpointRule }

function TAtlasBreakpointRule.IsEmpty: Boolean;
begin
  Result := (Hit = TAtlasHitMode.Any) and (Thread = TAtlasThreadFilter.Any) and not HasTrigger and not HasCaller;
end;

function TAtlasBreakpointRule.HasCaller: Boolean;
begin
  Result := Trim(Caller) <> '';
end;

function TAtlasBreakpointRule.HasTrigger: Boolean;
begin
  Result := (Depend <> TAtlasDependMode.None) and (TriggerFile <> '');
end;

{ TAtlasStopThread }

class function TAtlasStopThread.Create(const AName: string; AId, AMainId: Cardinal): TAtlasStopThread;
begin
  Result.Name := AName;
  Result.Id := AId;
  Result.MainId := AMainId;
  Result.Routines := nil;
end;

end.
