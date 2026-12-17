/// <summary>Regeln abhängiger Haltepunkte und Trefferbedingungen als Datentypen und Logik für das Hosting.</summary>
/// <remarks>
/// Regeln abhängiger Haltepunkte und Trefferbedingungen (#864) als Datentypen für Logik und Hosting (#3093). Die
/// Entscheidungen rechnet Atlas.IDE.Debugger.Debug.BreakpointRules; das Hosting erreicht sie über
/// TAtlasBreakpointRulesLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointRules;

interface

uses
  System.SysUtils;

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
    /// <summary>Hängt diese Regel an AFileName/ALine als Auslöser?</summary>
    function TriggeredBy(const AFileName: string; ALine: Integer): Boolean;
  end;

  TAtlasBreakpointRuleList = TArray<TAtlasBreakpointRule>;

  /// <summary>Zustand einer Regel in der laufenden Sitzung.</summary>
  TAtlasRuleState = record
    Hits: Integer;
    /// <summary>Abhängiger Haltepunkt scharf (der auslösende hat gehalten)?</summary>
    Armed: Boolean;
    /// <summary>Anfangszustand für ARule: noch nicht ausgelöst, Zähler auf null.</summary>
    class function Start(const ARule: TAtlasBreakpointRule): TAtlasRuleState; static;
  end;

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

  /// <summary>Entscheidung bei einem Halt; zählt und schaltet im Zustand.</summary>
  TAtlasBreakpointRuleDecide = reference to function(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState;
    const AThread: TAtlasStopThread): TAtlasRuleDecision;
  /// <summary>Auslöser hat gehalten: abhängige Regel scharf schalten; True bei einer Änderung.</summary>
  TAtlasBreakpointRuleArm = reference to function(const ARule: TAtlasBreakpointRule;
    var AState: TAtlasRuleState): Boolean;
  /// <summary>Soll der Haltepunkt der Regel in der IDE aktiv sein?</summary>
  TAtlasBreakpointRuleEnabled = reference to function(const ARule: TAtlasBreakpointRule;
    const AState: TAtlasRuleState): Boolean;
  /// <summary>Schlüssel für Datei und Zeile.</summary>
  TAtlasBreakpointRuleKey = reference to function(const AFileName: string; ALine: Integer): string;
  /// <summary>Regeln lesen; False bei fremdem Format.</summary>
  TAtlasBreakpointRulesParse = reference to function(const AJson: string;
    out ARules: TAtlasBreakpointRuleList): Boolean;
  /// <summary>Index der Regel an Datei und Zeile; -1 ohne.</summary>
  TAtlasBreakpointRuleIndex = reference to function(const ARules: TAtlasBreakpointRuleList;
    const AFileName: string; ALine: Integer): Integer;
  /// <summary>Regel setzen bzw. ersetzen (leere Regel entfällt).</summary>
  TAtlasBreakpointRulePut = reference to procedure(var ARules: TAtlasBreakpointRuleList;
    const ARule: TAtlasBreakpointRule);
  /// <summary>Haltepunkt gewandert: Regeln mitnehmen.</summary>
  TAtlasBreakpointRulesMoved = reference to procedure(var ARules: TAtlasBreakpointRuleList;
    const AFileName: string; AFromLine, AToLine: Integer);

  /// <summary>Logik der Haltepunktregeln für das Hosting.</summary>
  TAtlasBreakpointRulesLogic = record
    Decide: TAtlasBreakpointRuleDecide;
    Arm: TAtlasBreakpointRuleArm;
    ShouldBeEnabled: TAtlasBreakpointRuleEnabled;
    Key: TAtlasBreakpointRuleKey;
    ToJson: TFunc<TAtlasBreakpointRuleList, string>;
    Parse: TAtlasBreakpointRulesParse;
    IndexOf: TAtlasBreakpointRuleIndex;
    Put: TAtlasBreakpointRulePut;
    Moved: TAtlasBreakpointRulesMoved;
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

function TAtlasBreakpointRule.TriggeredBy(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := HasTrigger and SameText(TriggerFile, AFileName) and (TriggerLine = ALine);
end;

{ TAtlasRuleState }

class function TAtlasRuleState.Start(const ARule: TAtlasBreakpointRule): TAtlasRuleState;
begin
  Result.Hits := 0;
  Result.Armed := not ARule.HasTrigger;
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
