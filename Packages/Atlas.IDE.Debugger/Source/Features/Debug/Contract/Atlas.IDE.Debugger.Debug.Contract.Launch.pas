/// <summary>Startverbünde als Vertrag: Verbünde, Projekte, gestartete Programme, der Lauf IAtlasLaunchRun und
/// Logik.</summary>
/// <remarks>
/// Startverbünde (#867) als Vertrag für Logik und Hosting (#3093): Verbünde, Projekte, gestartete Programme, der Lauf
/// IAtlasLaunchRun, die Probe IAtlasLaunchProbe und die Logik IAtlasDebugLaunchLogic. Umgesetzt in
/// Atlas.IDE.Debugger.Debug.Internals.LaunchGroups, .LaunchProcesses, .LaunchPrograms und .LaunchProbe; das Hosting
/// erreicht sie über TAtlasDebugLaunchSlot (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Launch;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasLaunchWaitKind = (None, Seconds, Port, Window);
  TAtlasLaunchWaitState = (Waiting, Ready, TimedOut);
  TAtlasLaunchItemState = (Pending, Starting, Waiting, Running, Failed, Skipped);
  {$SCOPEDENUMS OFF}

  TAtlasLaunchItem = record
    /// <summary>Pfad der .dproj, wie in der Datei (relativ zum Ordner der .atlas).</summary>
    Project: string;
    /// <summary>Startprofil (#575); '' = Startoptionen des Projekts.</summary>
    Profile: string;
    Debug: Boolean;
    Wait: TAtlasLaunchWaitKind;
    /// <summary>Sekunden (Seconds) bzw. Port (Port); sonst 0.</summary>
    Value: Integer;
    TimeoutSeconds: Integer;
    /// <summary>Name für Leiste und Statusfeld: Dateiname ohne Endung ("Server").</summary>
    function Caption: string;
  end;

  TAtlasLaunchGroup = record
    Name: string;
    Items: TArray<TAtlasLaunchItem>;
  end;

  TAtlasLaunchGroupList = TArray<TAtlasLaunchGroup>;

  TAtlasLaunchTexts = record
    Done: string;
    Failed: string;
    Starting: string;
    Waiting: string;
  end;

  {$SCOPEDENUMS ON}
  TAtlasLaunchProcessState = (Running, Paused, Ended);
  {$SCOPEDENUMS OFF}

  TAtlasLaunchStarted = record
    Caption: string;
    Exe: string;
    Pid: Cardinal;
    Debug: Boolean;
  end;

  TAtlasLaunchStartedList = TArray<TAtlasLaunchStarted>;

  TAtlasLaunchStateTexts = record
    Running: string;
    Paused: string;
    Ended: string;
  end;

  /// <summary>Lauf eines Verbunds: Projekte nacheinander starten und auf ihre Bedingung warten.</summary>
  IAtlasLaunchRun = interface
    ['{2D7C9A15-8E43-4B6F-A1D0-5F3E92C7B684}']
    /// <summary>Nächstes Projekt beginnen (Zustand Starting); False, wenn keins mehr kommt oder der Lauf hält.
    /// </summary>
    function Advance(ANowMs: UInt64; out AIndex: Integer): Boolean;
    /// <summary>Laufendes Projekt ist gestartet: jetzt warten (oder gleich fertig ohne Bedingung).</summary>
    procedure Launched(ANowMs: UInt64);
    /// <summary>Wartebedingung prüfen; True, wenn das laufende Projekt fertig ist (der Lauf kann weiter).</summary>
    function Check(ANowMs: UInt64; APortOpen, AWindowFound: Boolean): Boolean;
    /// <summary>Laufendes Projekt gescheitert (Bauen, Start, Wartezeit): Der Lauf hält an.</summary>
    procedure Fail;
    /// <summary>„Trotzdem weiter“: Das gescheiterte Projekt bleibt gescheitert, der Lauf geht weiter.</summary>
    procedure Proceed;
    /// <summary>„Alle beenden“: Rest übersprungen.</summary>
    procedure Cancel;
    /// <summary>Verbund, den der Lauf startet.</summary>
    function Group: TAtlasLaunchGroup;
    /// <summary>Index des laufenden Projekts im Verbund; -1 vor dem ersten.</summary>
    function Current: Integer;
    /// <summary>Stand des Projekts AIndex (wartet, startet, läuft, fertig, gescheitert, übersprungen).</summary>
    function State(AIndex: Integer): TAtlasLaunchItemState;
    /// <summary>Wartet der Lauf auf eine Entscheidung nach einem Fehler?</summary>
    function Halted: Boolean;
    /// <summary>Alle Projekte gestartet oder übersprungen.</summary>
    function Finished: Boolean;
    /// <summary>Zeile für die Leiste aus den Texten ATexts: Verbund, Projekt und Stand.</summary>
    function Text(const ATexts: TAtlasLaunchTexts): string;
  end;

  /// <summary>Prüft im Hintergrund, worauf ein Lauf wartet: Port und Hauptfenster eines Prozesses. Die Freigabe
  /// beendet die Prüfung und wartet auf ihr Ende.</summary>
  IAtlasLaunchProbe = interface
    ['{F3AC8AF2-C7C8-4DD4-B1D4-85A7198F0BC9}']
    /// <summary>Nimmt der Port Verbindungen an?</summary>
    function PortOpen: Boolean;
    /// <summary>Hat der Prozess ein sichtbares Hauptfenster?</summary>
    function WindowFound: Boolean;
    /// <summary>Kennung des Prozesses nachtragen (beim Start mit Debugger erst später bekannt).</summary>
    procedure SetPid(APid: Cardinal);
  end;

  /// <summary>Verbünde aus dem JSON der Teamdatei; AProblems nennt übergangene Einträge.</summary>
  TAtlasLaunchParse = reference to function(const AJson: string; out AProblems: TArray<string>):
    TAtlasLaunchGroupList;
  /// <summary>Logik der Startverbünde für das Hosting.</summary>
  IAtlasDebugLaunchLogic = interface
    ['{4BC724AB-7E3C-4380-8E6E-4798BC53FD68}']
    /// <summary>Neuer Lauf für AGroup.</summary>
    function NewRun(const AGroup: TAtlasLaunchGroup): IAtlasLaunchRun;
    /// <summary>Verbünde aus dem Wert von "launchGroups" (JSON-Text); AProblems nennt übergangene Einträge
    /// (Pfad in der Datei, etwa "launchGroups[0].items[1].project").</summary>
    function Parse(const AJson: string; out AProblems: TArray<string>): TAtlasLaunchGroupList;
    /// <summary>Index des Verbunds AName; -1 ohne.</summary>
    function IndexOf(const AGroups: TAtlasLaunchGroupList; const AName: string): Integer;
    /// <summary>Zustand eines Programms: lebt es (AAlive) und steht es im Debugger (APaused)?</summary>
    function StateOf(AAlive, APaused: Boolean): TAtlasLaunchProcessState;
    /// <summary>Text des Statusfelds zu den gestarteten Programmen.</summary>
    function StatusText(const AStarted: TAtlasLaunchStartedList; const AStates: TArray<TAtlasLaunchProcessState>;
      const ATexts: TAtlasLaunchStateTexts): string;
    /// <summary>Läuft noch eins?</summary>
    function AnyRunning(const AStates: TArray<TAtlasLaunchProcessState>): Boolean;
    /// <summary>Gestartetes Programm mit APid unter Debugger.</summary>
    function FindDebugged(const AStarted: TAtlasLaunchStartedList; APid: Cardinal;
      out AFound: TAtlasLaunchStarted): Boolean;
    /// <summary>Index des nächsten Prozesses nach ACurrent.</summary>
    function NextIndex(const APids: TArray<Cardinal>; ACurrent: Cardinal): Integer;
    /// <summary>Braucht das Projekt die Probe (Port oder Fenster)?</summary>
    function NeedsProbe(const AItem: TAtlasLaunchItem; out APort: Integer): Boolean;
    /// <summary>Ist der Lauf lange genug fertig?</summary>
    function DoneLongEnough(var ADoneAt: UInt64; ANowMs, ADelayMs: UInt64): Boolean;
    /// <summary>Neue Probe für APort (0 = nicht) und das Hauptfenster von APid (0 = nicht); nil ohne Windows.</summary>
    function NewProbe(APort: Integer; APid: Cardinal): IAtlasLaunchProbe;
    /// <summary>Startet AExe ohne Debugger; 0 bei Fehler. AEnvironment (Variablen wie in den Startoptionen) ergänzt
    /// bzw. ersetzt die geerbte Umgebung.</summary>
    function StartProgram(const AExe, AArgs, AWorkingDir, AEnvironment: string): Cardinal;
    /// <summary>Beendet APid hart (TerminateProcess); False ohne Zugriff.</summary>
    function KillProgram(APid: Cardinal): Boolean;
    /// <summary>Läuft APid noch?</summary>
    function ProgramRunning(APid: Cardinal): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasLaunchItem }

function TAtlasLaunchItem.Caption: string;
begin
  Result := ChangeFileExt(ExtractFileName(StringReplace(Project, '/', '\', [rfReplaceAll])), '');
end;

end.
