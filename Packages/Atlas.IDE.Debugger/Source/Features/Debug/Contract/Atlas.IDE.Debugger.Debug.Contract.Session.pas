/// <summary>Phasen der Debug-Sitzung als Vertrag für das Hosting und die Logik dazu.</summary>
/// <remarks>
/// Phasen der Debug-Sitzung als Vertrag für das Hosting (#3093): Atlas.IDE.Debugger.Debug.Hosting.Session übersetzt
/// den Notifier der IDE in die Ereignisse von IAtlasDebugPhases; umgesetzt sind sie ohne Open Tools API in
/// TAtlasDebugPhases (Atlas.IDE.Debugger.Debug.Internals.Phases). Das Hosting erhält sie über IAtlasDebugSessionLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Session;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Uhr für die Laufzeit in Mikrosekunden (monoton).</summary>
  TAtlasDebugClock = reference to function: Int64;

  /// <summary>Kennung eines Halts über Sitzungen hinweg: Die Nummer des Halts beginnt je Sitzung neu (#4573).
  /// </summary>
  TAtlasDebugStopId = record
    /// <summary>IAtlasDebugPhases.SessionNumber; 0 = keiner.</summary>
    Session: Integer;
    /// <summary>IAtlasDebugPhases.StopCount.</summary>
    Stop: Integer;
    /// <summary>Halt AStop der Sitzung ASession.</summary>
    class function Create(ASession, AStop: Integer): TAtlasDebugStopId; static;
    /// <summary>Derselbe Halt derselben Sitzung? Ohne Sitzung nie.</summary>
    function Same(const AOther: TAtlasDebugStopId): Boolean;
    /// <summary>Halt, an dem ein jetzt gestarteter Schritt („Bis zum Cursor“ zählt dazu) endet: der nächste. Ohne
    /// Prozess (AActive False) startet der Schritt das Programm, also der erste Halt der nächsten Sitzung.</summary>
    function StepEnd(AActive: Boolean): TAtlasDebugStopId;
  end;

  /// <summary>Phasen einer Debug-Sitzung: Prozesse zählen, Halt, Weiterlaufen, Ende, Filter, Zuhörer.</summary>
  IAtlasDebugPhases = interface
    ['{5C0E7B2D-93A1-4F6E-B8D4-21E6A0F37C95}']
    /// <summary>Lesezugriff für Clock.</summary>
    function GetClock: TAtlasDebugClock;
    /// <summary>Schreibzugriff für Clock.</summary>
    procedure SetClock(const AClock: TAtlasDebugClock);
    /// <summary>Stand des Debuggers übernehmen (Notifier gerade angemeldet).</summary>
    procedure Attach;
    /// <summary>Zuhörer vergessen, Zähler zurück (Notifier abgemeldet); Filter und StopCount bleiben.</summary>
    procedure Reset;
    /// <summary>Meldet AListener für die Ereignisse der Sitzung an; doppelt angemeldet zählt einmal.</summary>
    procedure AddListener(const AListener: IAtlasDebugListener);
    /// <summary>Meldet AListener ab; nicht angemeldet: nichts.</summary>
    procedure RemoveListener(const AListener: IAtlasDebugListener);
    /// <summary>Anzahl der angemeldeten Zuhörer.</summary>
    function ListenerCount: Integer;
    /// <summary>Kopie der Zuhörer; ein Zuhörer darf sich beim Ereignis ab- oder einen anderen anmelden.</summary>
    function Listeners: TArray<IAtlasDebugListener>;
    /// <summary>AEvent für jeden noch angemeldeten Zuhörer, jeder einzeln über IAtlasDebugTarget.Run.</summary>
    procedure Notify(const AEvent: TProc<IAtlasDebugListener>);
    /// <summary>Filter für Halte ohne Namen (nil = keiner); wie SetNamedStopFilter('', AFilter).</summary>
    procedure SetStopFilter(const AFilter: TAtlasDebugStopFilter);
    /// <summary>Filter für Halte unter AName setzen bzw. ersetzen; nil entfernt ihn.</summary>
    procedure SetNamedStopFilter(const AName: string; const AFilter: TAtlasDebugStopFilter);
    /// <summary>Anzahl der gesetzten Filter.</summary>
    function StopFilterCount: Integer;
    /// <summary>Erster Prozess bzw. weiterer Prozess angelegt.</summary>
    procedure ProcessCreated;
    /// <summary>Prozess abgebaut.</summary>
    procedure ProcessDestroyed;
    /// <summary>Zustand des aktuellen Prozesses geändert.</summary>
    procedure StateChanged(AState: TAtlasDebugProcessState);
    /// <summary>Nach RequestTick: einen noch gültigen Halt melden.</summary>
    procedure Tick;
    /// <summary>Eigene Auswertung beginnt; Zustandswechsel bis EndInternal zählen nicht.</summary>
    procedure BeginInternal;
    /// <summary>Eigene Auswertung endet.</summary>
    procedure EndInternal;
    /// <summary>Den Halt melden, den eine eigene Auswertung zuletzt verdeckt hat: Ihr Aufruf hielt selbst an und
    /// kommt nicht zurück. Läuft noch eine Auswertung, geschieht das mit deren Ende; ohne verdeckten Halt nichts.
    /// </summary>
    procedure CatchUpStop;
    /// <summary>Läuft eine Debug-Sitzung (mindestens ein Prozess)?</summary>
    function Active: Boolean;
    /// <summary>Angehalten nach dem zuletzt gezählten Halt?</summary>
    function Stopped: Boolean;
    /// <summary>Halt Nummer n der Sitzung (zählt jeden Halt); 0 vor dem ersten.</summary>
    function StopCount: Integer;
    /// <summary>Nummer der Sitzung: zählt mit jeder neuen Sitzung und mit jedem Attach, weil Atlas davor eine
    /// verpasst haben kann; 0 vor der ersten. Woran sich etwas je Sitzung Gemerktes erkennen lässt (#4573).
    /// </summary>
    function SessionNumber: Integer;
    /// <summary>Laufzeit in Mikrosekunden vor dem zuletzt gemeldeten Halt (#579); 0 ohne Uhr.</summary>
    function RunTimeBeforeStop: Int64;
    /// <summary>Uhr für die Laufzeit; nil = keine Messung.</summary>
    property Clock: TAtlasDebugClock read GetClock write SetClock;
  end;

  /// <summary>Logik der Debug-Sitzung für das Hosting.</summary>
  IAtlasDebugSessionLogic = interface
    ['{9512F5E9-96E8-401A-BB16-DE278B510C00}']
    /// <summary>Neue Phasen (TAtlasDebugPhases).</summary>
    function NewPhases(const ATarget: IAtlasDebugTarget): IAtlasDebugPhases;
  end;

implementation

{ TAtlasDebugStopId }

class function TAtlasDebugStopId.Create(ASession, AStop: Integer): TAtlasDebugStopId;
begin
  Result.Session := ASession;
  Result.Stop := AStop;
end;

function TAtlasDebugStopId.Same(const AOther: TAtlasDebugStopId): Boolean;
begin
  Result := (Session > 0) and (Session = AOther.Session) and (Stop = AOther.Stop);
end;

function TAtlasDebugStopId.StepEnd(AActive: Boolean): TAtlasDebugStopId;
begin
  if AActive then
  begin
    Result := Create(Session, Stop + 1);
  end
  else
  begin
    Result := Create(Session + 1, 1);
  end;
end;

end.
