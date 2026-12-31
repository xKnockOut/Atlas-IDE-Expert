/// <summary>Vertrag für Aufgaben vor dem Start und nach dem Ende des Programms: Plan, Lauf einer Aufgabe, Prozesse und
/// der Ablauf.</summary>
/// <remarks>
/// #2300. Umgesetzt in …Providers.Launch: Die Umsetzung kennt weder die IDE noch die Projektaufgaben; beides reicht die
/// Shell als TAtlasStartLaunchHost hinein.</remarks>
unit Atlas.IDE.Build.StartProfiles.Contract.Launch;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils;

type
  /// <summary>Kennungen der laufenden Prozesse des Programms AProgram (Dateiname ohne Pfad); leer ohne.</summary>
  TAtlasStartAfterPids = reference to function(const AProgram: string): TArray<Cardinal>;
  /// <summary>Das Programm ist beendet: Aufgabe ATask von AProject soll laufen (AProfile: Startprofil).</summary>
  TAtlasStartAfterEnded = reference to procedure(const AProject, AProfile, ATask, AProgram: string);

  /// <summary>Was der Wächter von der IDE braucht; setzt die Shell.</summary>
  TAtlasStartAfterHost = record
    Pids: TAtlasStartAfterPids;
    /// <summary>Übersetzt die IDE gerade?</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Millisekunden, steigend; ohne Angabe der Tickzähler (TAtlasTicks).</summary>
    Clock: TFunc<UInt64>;
    Ended: TAtlasStartAfterEnded;
  end;

  /// <summary>Was für den Start gerade gilt: das aktive Startprofil des aktiven Projekts.</summary>
  TAtlasStartPlan = record
    /// <summary>Projektdatei (.dproj).</summary>
    Project: string;
    Profile: string;
    /// <summary>Name der Aufgabe vor dem Start; '' ohne.</summary>
    Before: string;
    /// <summary>Name der Aufgabe nach dem Ende des Programms; '' ohne.</summary>
    After: string;
    /// <summary>Dateiname des Programms, das der Start erzeugt (Host-Anwendung des Profils, sonst Ziel des
    /// Projekts); '' unbekannt.</summary>
    ProgramName: string;
  end;

  /// <summary>Wie ein Lauf der Aufgabe endete; die Shell übersetzt aus dem Lauf des Läufers, der Ablauf kennt den
  /// Vertrag der Aufgaben nicht.</summary>
  TAtlasStartRunOutcome = (Finished, NotRun, TimedOut, Cancelled);

  /// <summary>Ein fertiger Lauf einer Aufgabe, soweit der Start ihn braucht.</summary>
  TAtlasStartRunEnd = record
    Name: string;
    /// <summary>Auslöser aus der Kopfzeile des Laufs.</summary>
    Trigger: string;
    Outcome: TAtlasStartRunOutcome;
    ExitCode: Integer;
    /// <summary>Grund, wenn die Aufgabe nicht lief (NotRun).</summary>
    Error: string;
    /// <summary>Beendet mit Exit-Code 0?</summary>
    function Clean: Boolean;
  end;

  /// <summary>Plan für den Start; False: nichts zu tun, das Programm startet wie sonst.</summary>
  TAtlasStartPlanFunc = reference to function(out APlan: TAtlasStartPlan): Boolean;
  /// <summary>Gibt es die Aufgabe AName im Projekt AProject?</summary>
  TAtlasStartTaskExists = reference to function(const AProject, AName: string): Boolean;
  /// <summary>Aufgabe AName im Projekt AProject mit Auslöser ATrigger starten; False mit Grund.</summary>
  TAtlasStartRunTask = reference to function(const AProject, AName, ATrigger: string; out AReason: string): Boolean;
  /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ der IDE ausführen wie ohne Atlas.</summary>
  TAtlasStartProceed = reference to procedure(ADebugger: Boolean);

  /// <summary>Was der Ablauf von der IDE braucht; setzt die Shell.</summary>
  TAtlasStartLaunchHost = record
    Plan: TAtlasStartPlanFunc;
    TaskExists: TAtlasStartTaskExists;
    RunTask: TAtlasStartRunTask;
    Proceed: TAtlasStartProceed;
    /// <summary>Meldung in der Meldungsansicht (Gruppe Atlas).</summary>
    Say: TProc<string>;
    /// <summary>Prozesse, Übersetzen und Uhr für das Ende des Programms; Ended setzt der Ablauf selbst.</summary>
    Watch: TAtlasStartAfterHost;
  end;

  /// <summary>Ablauf eines Starts mit Aufgaben; nur im Hauptthread.</summary>
  IAtlasStartLaunch = interface
    ['{A6F0C3D2-1B47-4E89-B5D6-0C9E72F4183A}']
    /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ wurde ausgelöst.</summary>
    procedure Intercept(ADebugger: Boolean);
    /// <summary>Ein Lauf ist fertig (Runner.OnFinished): das before, auf das der Start wartet, oder ein after.
    /// </summary>
    procedure TaskFinished(const ARun: TAtlasStartRunEnd);
    /// <summary>Takt der Shell: Ende des Programms prüfen.</summary>
    procedure Poll;
    /// <summary>Ein Prozess des Debuggers ist entstanden (Start mit Debugger).</summary>
    procedure DebugProcessCreated(APid: Cardinal);
    /// <summary>Ein Prozess des Debuggers ist beendet; gemeldet wird mit dem nächsten Poll.</summary>
    procedure DebugProcessDestroyed(APid: Cardinal);
    /// <summary>Braucht die Beobachtung den schnellen Takt (Programm ohne Debugger noch nicht erschienen)?</summary>
    function FastWatching: Boolean;
  end;

implementation

{ TAtlasStartRunEnd }

function TAtlasStartRunEnd.Clean: Boolean;
begin
  Result := (Outcome = TAtlasStartRunOutcome.Finished) and (ExitCode = 0);
end;

end.
