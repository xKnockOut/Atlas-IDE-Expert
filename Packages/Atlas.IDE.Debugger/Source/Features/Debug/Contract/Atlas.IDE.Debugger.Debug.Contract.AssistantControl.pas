/// <summary>Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP): Grund des Halts und Logik.</summary>
/// <remarks>
/// Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP) für das Hosting (#3093): Grund des Halts und
/// die Logik IAtlasDebugAssistantControlLogic (umgesetzt in
/// Atlas.IDE.Debugger.Debug.Internals.AssistantControl). Dazu die Debug-Sitzung, die der Adapter der Steuerung
/// (Atlas.IDE.Debugger.Debug.Adapters.AssistantControl) braucht: IAtlasDebugAssistantSession, umgesetzt in
/// Atlas.IDE.Debugger.Debug.Hosting.AssistantSession.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.AssistantControl;

interface

uses
  System.SysUtils,
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type
  /// <summary>Was zum Halt geführt hat; Exception vor Haltepunkt vor Schritt.</summary>
  TAtlasDebugAssistantStop = (Pause, Step, Breakpoint, Exception);

  /// <summary>Logik der Steuerung des Debuggers durch einen Assistenten für das Hosting.</summary>
  IAtlasDebugAssistantControlLogic = interface
    ['{F2ADDAFC-08C7-4E34-AC76-582BEDBE891C}']
    /// <summary>Startparameter: ALaunch.Arguments, sonst AExisting (die des Projekts); mit ALaunch.Test dazu
    /// --run:&lt;Test&gt; und --exitbehavior:Continue (sonst wartet das Testprogramm am Ende auf Enter).</summary>
    function AssistantParameters(const AExisting: string; const ALaunch: TAtlasDebugControlLaunch): string;
    /// <summary>Braucht der Start vorübergehende Parameter (eigene Argumente oder ein Test)?</summary>
    function AssistantNeedsParameters(const ALaunch: TAtlasDebugControlLaunch): Boolean;
    /// <summary>Höchstens AMax Rahmen aus AFrames für den Vertrag.</summary>
    function AssistantFrames(const AFrames: TAtlasDebugFrames; AMax: Integer): TArray<TAtlasDebugControlFrame>;
    /// <summary>Erster Rahmen mit Quelltext; False ohne.</summary>
    function AssistantLocation(const AFrames: TAtlasDebugFrames; out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Grund des Halts aus den Beobachtungen der IDE-Schicht.</summary>
    function AssistantStopOf(AException, ABreakpoint, AStepped: Boolean): TAtlasDebugAssistantStop;
    /// <summary>Name des Grunds für den Vertrag (pause, step, breakpoint, exception).</summary>
    function AssistantStopName(AStop: TAtlasDebugAssistantStop): string;
    /// <summary>Fund der Haltepunkt-Prüfung (Zeilen ab 0) als Eintrag des Vertrags (Zeilen ab 1, NextLine 0 ohne);
    /// AText ist der Grund in der Sprache der Oberfläche.</summary>
    function AssistantWarning(const AProblem: TAtlasBreakpointProblem; const AText: string): TAtlasDebugControlWarning;
  end;

  /// <summary>Ergebnis eines Starts: kein Projekt, Start fehlgeschlagen, gestartet.</summary>
  TAtlasDebugAssistantStart = (NoProject, Failed, Started);

  /// <summary>Fund der Haltepunkt-Prüfung mit dem Grund in der Sprache der Oberfläche.</summary>
  TAtlasDebugAssistantProblem = record
    Problem: TAtlasBreakpointProblem;
    Text: string;
  end;

  /// <summary>Debug-Sitzung der IDE für die Steuerung durch einen Assistenten. Zeilen ab 1; nur im
  /// Hauptthread.</summary>
  IAtlasDebugAssistantSession = interface
    ['{8A3F07D4-2C5B-4E96-B1A8-6D90F3C7E25B}']
    /// <summary>Läuft ein Programm im Debugger (auch angehalten)?</summary>
    function ProcessAlive: Boolean;
    /// <summary>Macht das Projekt aus ALaunch aktiv (ohne Angabe das aktive), stellt Konfiguration und Plattform um
    /// und startet es ohne Dialog der Haltepunkt-Prüfung. AParameters liefert aus den Argumenten des Projekts die
    /// dieses Laufs, nil lässt sie stehen. AReason: Grund bei Failed.</summary>
    function StartProject(const ALaunch: TAtlasDebugControlLaunch; const AParameters: TFunc<string, string>;
      out AReason: string): TAtlasDebugAssistantStart;
    /// <summary>Beendet das laufende Programm.</summary>
    procedure Terminate;
    /// <summary>Lässt das angehaltene Programm weiterlaufen; False ohne Halt.</summary>
    function Resume: Boolean;
    /// <summary>Ein Schritt außer ToLine; False, wenn der Debugger ihn nicht annimmt.</summary>
    function Step(AKind: TAtlasDebugControlStep): Boolean;
    /// <summary>Ist „Bis hier ausführen“ eingeschaltet?</summary>
    function RunToEnabled: Boolean;
    /// <summary>Hat die Zeile ALine von AFileName ausführbaren Code?</summary>
    function CodeLine(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Lässt das Programm bis zur Zeile ALine laufen.</summary>
    procedure RunToLine(const AFileName: string; ALine: Integer);
    /// <summary>Steht in der Zeile ALine ein Haltepunkt?</summary>
    function HasBreakpoint(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Namen der lokalen Variablen aus dem Fenster Variablen; leer ohne das Fenster.</summary>
    function Locals: TArray<string>;
    /// <summary>Threads des Prozesses; leer ohne Prozess.</summary>
    function Threads: TArray<TAtlasDebugControlThread>;
    /// <summary>Funde der Haltepunkt-Prüfung beim letzten Start durch den Assistenten; nur einmal geliefert.</summary>
    function TakeProblems: TArray<TAtlasDebugAssistantProblem>;
    /// <summary>Setzt einen Haltepunkt in der Gruppe cAtlasDebugControlGroup; liefert seine Kennung, 0 wenn die IDE
    /// ihn nicht annimmt.</summary>
    function AddBreakpoint(const AFileName: string; ALine: Integer; const ACondition: string;
      APassCount: Integer): Integer;
    /// <summary>Entfernt den Haltepunkt AId; False, wenn es ihn nicht gibt.</summary>
    function RemoveBreakpoint(AId: Integer): Boolean;
    /// <summary>Entfernt alle Haltepunkte der Gruppe, auch aus einer früheren Sitzung; liefert ihre Zahl.</summary>
    function RemoveAllBreakpoints: Integer;
  end;

implementation

end.
