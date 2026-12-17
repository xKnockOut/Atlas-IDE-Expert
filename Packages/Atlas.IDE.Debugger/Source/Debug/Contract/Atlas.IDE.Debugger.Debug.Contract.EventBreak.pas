/// <summary>Beim nächsten Ereignis anhalten als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Beim nächsten Ereignis anhalten (#856) als Datentypen und Verträge für Logik und Hosting (#3093). Handler lesen,
/// auswählen, Haltestellen und Absender zuordnen rechnen Atlas.IDE.Debugger.Debug.EventBreak und
/// Atlas.IDE.Debugger.Debug.EventBreakWatch; das Hosting erreicht das über TAtlasEventBreakLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.EventBreak;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.BreakLocations;

const
  /// <summary>Befehl des Servers für die Ereignis-Handler.</summary>
  cAtlasEventBreakCommand = 'atlas.server.eventHandlers';

type
  {$SCOPEDENUMS ON}
  TAtlasEventCategory = (Mouse, Keyboard, Timer, Window, Database, Actions, Other);
  TAtlasEventScope = (AllForms, VisibleForms, OneForm);
  {$SCOPEDENUMS OFF}

  TAtlasEventCategories = set of TAtlasEventCategory;

  TAtlasEventHandler = record
    Form: string;
    Component: string;
    ComponentClass: string;
    Event: string;
    Handler: string;
    Container: string;
    /// <summary>Im Code zugewiesen statt in der Formulardatei.</summary>
    Code: Boolean;
    FileName: string;
    /// <summary>Zeile (ab 0) des begin.</summary>
    Line: Integer;
    /// <summary>Zeile (ab 0) des Haltepunkts: erste Anweisung bzw. end, dort ist Sender schon auswertbar; ohne
    /// Angabe des Servers das begin.</summary>
    BreakLine: Integer;
    /// <summary>Interval in ms; -1 ohne Angabe.</summary>
    Interval: Integer;
  end;

  TAtlasEventAnswer = record
    Handlers: TArray<TAtlasEventHandler>;
    /// <summary>Handler ohne auffindbaren Rumpf.</summary>
    Unresolved: Integer;
  end;

  TAtlasEventChoice = record
    Categories: TAtlasEventCategories;
    /// <summary>Häufige Ereignisse und schnelle Timer einschließen.</summary>
    Frequent: Boolean;
    Scope: TAtlasEventScope;
    /// <summary>Formularklasse bei OneForm.</summary>
    Form: string;
    /// <summary>Vorgabe der Auswahl, wie der Dialog sie beim ersten Öffnen zeigt.</summary>
    class function Defaults: TAtlasEventChoice; static;
  end;

  /// <summary>Eine Haltestelle: Datei, Zeile und die Handler (Indizes in Items), die dort beginnen.</summary>
  TAtlasEventLocation = TAtlasBreakLocation;

  {$SCOPEDENUMS ON}
  TAtlasEventWatchPhase = (Idle, Pausing, Watching);
  /// <summary>Wie Atlas die Haltepunkte setzt: gleich (alle bzw. ein Formular), nach den sichtbaren Formularen
  /// des stehenden Programms, oder das laufende Programm erst anhalten.</summary>
  TAtlasEventArmWay = (Direct, VisibleNow, PauseFirst);
  TAtlasEventPauseOutcome = (Waiting, Stopped, TimedOut);
  /// <summary>Gefundene Stellen: keine, ungewöhnlich viele (Hinweis auf die Dauer), normal.</summary>
  TAtlasEventArmCount = (Empty, Many, Normal);
  {$SCOPEDENUMS OFF}

  TAtlasEventWatch = record
    Phase: TAtlasEventWatchPhase;
    PauseStarted: UInt64;
    SeenRunning: Boolean;
    StartFile: string;
    StartLine: Integer;
    /// <summary>Beobachtung beginnt; ohne Halt (AStopped = False) läuft das Programm schon.</summary>
    procedure Start(AStopped: Boolean; const AFileName: string; ALine: Integer);
    /// <summary>Programm läuft: Der nächste Halt ist neu.</summary>
    procedure Running;
    /// <summary>Halt an AFileName/ALine ist neu: Das Programm lief dazwischen oder steht woanders.</summary>
    function StoppedAnew(const AFileName: string; ALine: Integer): Boolean;
  end;

  /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
  TAtlasEventReadAnswer = reference to function(AJson: TJSONValue; out AAnswer: TAtlasEventAnswer): Boolean;
  /// <summary>Indizes der Handler zur Auswahl AChoice.</summary>
  TAtlasEventSelect = reference to function(const AHandlers: TArray<TAtlasEventHandler>;
    const AChoice: TAtlasEventChoice; const AExcluded, AVisibleForms: TArray<string>): TArray<Integer>;
  /// <summary>Haltestellen der gewählten Handler.</summary>
  TAtlasEventLocations = reference to function(const AHandlers: TArray<TAtlasEventHandler>;
    const ASelected: TArray<Integer>): TArray<TAtlasEventLocation>;
  /// <summary>Haltestelle an AFileName/ALine; -1 ohne.</summary>
  TAtlasEventLocationAt = reference to function(const ALocations: TArray<TAtlasEventLocation>;
    const AFileName: string; ALine: Integer): Integer;
  /// <summary>Handler an der Haltestelle zum Absender ASenderName; -1 ohne.</summary>
  TAtlasEventIdentify = reference to function(const AHandlers: TArray<TAtlasEventHandler>;
    const ALocation: TAtlasEventLocation; const ASenderName: string): Integer;
  /// <summary>Titel der Leiste zum Halt an ALocation.</summary>
  TAtlasEventCaption = reference to function(const AHandlers: TArray<TAtlasEventHandler>;
    const ALocation: TAtlasEventLocation; AIdentified: Integer): string;
  /// <summary>Wie die Handler scharf geschaltet werden.</summary>
  TAtlasEventArmWayOf = reference to function(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay;
  /// <summary>Ergebnis des Wartens auf den Halt vor dem Scharfschalten.</summary>
  TAtlasEventPauseOutcomeOf = reference to function(AStopped: Boolean; AElapsedMs: UInt64;
    ALimitMs: Integer): TAtlasEventPauseOutcome;
  /// <summary>Zahl der Formulare aus dem Ergebnis des Debuggers; False sonst.</summary>
  TAtlasEventFormCount = reference to function(const AValue: string; out ACount: Integer): Boolean;

  /// <summary>Logik von „Beim nächsten Ereignis anhalten“ für das Hosting.</summary>
  TAtlasEventBreakLogic = record
    /// <summary>Argumente für cAtlasEventBreakCommand zur Projekt-URI.</summary>
    Arguments: TFunc<string, string>;
    ReadAnswer: TAtlasEventReadAnswer;
    Select: TAtlasEventSelect;
    Locations: TAtlasEventLocations;
    LocationAt: TAtlasEventLocationAt;
    Identify: TAtlasEventIdentify;
    Caption: TAtlasEventCaption;
    /// <summary>Formulare der Handler, ohne Doppel.</summary>
    Forms: TFunc<TArray<TAtlasEventHandler>, TArray<string>>;
    /// <summary>Ausdruck für die Zahl der Formulare (Screen.FormCount).</summary>
    FormCountExpression: TFunc<string>;
    /// <summary>Ausdruck für die Klasse des Formulars mit dem Index.</summary>
    FormClassExpression: TFunc<Integer, string>;
    /// <summary>Ausdruck für die Sichtbarkeit des Formulars mit dem Index.</summary>
    FormVisibleExpression: TFunc<Integer, string>;
    /// <summary>Wert des Debuggers ohne Anführungszeichen.</summary>
    Unquote: TFunc<string, string>;
    ArmWay: TAtlasEventArmWayOf;
    PauseOutcome: TAtlasEventPauseOutcomeOf;
    /// <summary>Wie viele Haltestellen das Scharfschalten ergibt (leer, viele, normal).</summary>
    ArmCount: TFunc<Integer, TAtlasEventArmCount>;
    /// <summary>Auswahl für die Zählung im Dialog.</summary>
    CountChoice: TFunc<TAtlasEventChoice, TAtlasEventChoice>;
    /// <summary>Braucht die Haltestelle den Absender zur Zuordnung?</summary>
    NeedsSender: TFunc<TAtlasEventLocation, Boolean>;
    FormCount: TAtlasEventFormCount;
    /// <summary>Wert des Debuggers „True“?</summary>
    IsTrue: TFunc<string, Boolean>;
  end;

implementation

{ TAtlasEventChoice }

class function TAtlasEventChoice.Defaults: TAtlasEventChoice;
begin
  Result := Default(TAtlasEventChoice);
  Result.Categories := [TAtlasEventCategory.Mouse, TAtlasEventCategory.Keyboard, TAtlasEventCategory.Actions];
  Result.Scope := TAtlasEventScope.AllForms;
end;

{ TAtlasEventWatch }

procedure TAtlasEventWatch.Start(AStopped: Boolean; const AFileName: string; ALine: Integer);
begin
  Phase := TAtlasEventWatchPhase.Watching;
  SeenRunning := not AStopped;
  StartFile := '';
  StartLine := -1;
  if AStopped then
  begin
    StartFile := AFileName;
    StartLine := ALine;
  end;
end;

procedure TAtlasEventWatch.Running;
begin
  SeenRunning := True;
end;

function TAtlasEventWatch.StoppedAnew(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := SeenRunning or not SameText(AFileName, StartFile) or (ALine <> StartLine);
end;

end.
