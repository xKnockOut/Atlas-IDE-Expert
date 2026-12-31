/// <summary>Stichproben-Profiler als Vertrag: Befehle und Antworten des Servers, Ziel, Tabelle, Knopf und
/// Logik.</summary>
/// <remarks>
/// Stichproben-Profiler (#2057) als Vertrag für Logik und Hosting (#3093): Befehle und Antworten des Servers, Ziel,
/// Zeilen der Tabelle, der Knopf Start/Stopp und die Logik IAtlasDebugProfilerLogic. Gerechnet wird in
/// Atlas.IDE.Debugger.Debug.Internals.Profiler und .ProfilerFlow; das Hosting erreicht sie über TAtlasDebugProfilerSlot
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Profiler;

interface

uses
  System.SysUtils,
  Atlas.Text.Profile.Contract;

const
  cAtlasProfilerStartCommand = 'atlas.server.profilerStart';
  cAtlasProfilerStatusCommand = 'atlas.server.profilerStatus';
  cAtlasProfilerStopCommand = 'atlas.server.profilerStop';
  /// <summary>Argumente der Befehle ohne Angaben.</summary>
  cAtlasProfilerEmptyArguments = '[{}]';

type
  TAtlasProfilerStartAnswer = record
    Started: Boolean;
    MapFile: string;
    /// <summary>Routinen in der Map; 0 = keine Map, die Rahmen bleiben Module.</summary>
    Routines: Integer;
  end;

  TAtlasProfilerStatusAnswer = record
    Running: Boolean;
    ProcessId: Cardinal;
    ElapsedMs: Int64;
    Samples: Integer;
    /// <summary>Zuletzt geschriebene Profildatei; '' ohne.</summary>
    LastFile: string;
  end;

  TAtlasProfilerStopAnswer = record
    FileName: string;
    Path: string;
    Samples: Integer;
    DurationMs: Int64;
  end;

  TAtlasProfilerTarget = record
    ProcessId: Cardinal;
    IntervalMs: Integer;
    ProgramName: string;
    Project: string;
    Platform: string;
  end;

  TAtlasProfileRow = record
    Routine: string;
    FileName: string;
    /// <summary>Zeile für den Sprung; 0 = Datei ohne Zeile.</summary>
    Line: Integer;
    IsLibrary: Boolean;
    Cells: TArray<string>;
  end;

  {$SCOPEDENUMS ON}
  TAtlasProfilerToggle = (Ignore, Stop, NoProcess, Start);

  {$SCOPEDENUMS OFF}

  /// <summary>Antwort auf den Start lesen.</summary>
  TAtlasProfilerReadStart = reference to function(const AJson: string; out AAnswer: TAtlasProfilerStartAnswer):
    Boolean;
  /// <summary>Antwort auf die Statusfrage lesen.</summary>
  TAtlasProfilerReadStatus = reference to function(const AJson: string; out AAnswer: TAtlasProfilerStatusAnswer):
    Boolean;
  /// <summary>Antwort auf das Stoppen lesen.</summary>
  TAtlasProfilerReadStop = reference to function(const AJson: string; out AAnswer: TAtlasProfilerStopAnswer):
    Boolean;
  /// <summary>Was der Knopf tut.</summary>
  TAtlasProfilerToggleOf = reference to function(ABusy, ARunning: Boolean; AProcessId: Cardinal):
    TAtlasProfilerToggle;

  /// <summary>Logik des Profilers für das Hosting.</summary>
  IAtlasDebugProfilerLogic = interface
    ['{FF6C9A68-2C97-49E0-9D2A-1952A4A26873}']
    /// <summary>Argumente des Starts für ATarget.</summary>
    function StartArguments(const ATarget: TAtlasProfilerTarget): string;
    /// <summary>False bei leerer oder kaputter Antwort.</summary>
    function ReadStart(const AJson: string; out AAnswer: TAtlasProfilerStartAnswer): Boolean;
    /// <summary>Liest die Antwort von atlas.server.profilerStatus; False bei ungültigem JSON.</summary>
    function ReadStatus(const AJson: string; out AAnswer: TAtlasProfilerStatusAnswer): Boolean;
    /// <summary>False auch ohne Datei (path und file leer).</summary>
    function ReadStop(const AJson: string; out AAnswer: TAtlasProfilerStopAnswer): Boolean;
    /// <summary>Zeilen je Methode; AOwnOnly ohne Bibliotheken.</summary>
    function MethodRows(const AProfile: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
    /// <summary>Zeilen des Vergleichs zweier Läufe.</summary>
    function CompareRows(const ABefore, AAfter: TAtlasProfile; AOwnOnly: Boolean;
      const AFormat: TFormatSettings): TArray<TAtlasProfileRow>;
    /// <summary>Lauf vor ACurrent; '' ohne.</summary>
    function PreviousRun(const AFiles: TArray<string>; const ACurrent: string): string;
    /// <summary>Titel eines Laufs aus dem Dateinamen.</summary>
    function RunTitle(const AFileName: string): string;
    /// <summary>Was der Knopf „Messen“ gerade tut: starten, beenden oder nichts (beschäftigt bzw. ohne
    /// Prozess).</summary>
    function Toggle(ABusy, ARunning: Boolean; AProcessId: Cardinal): TAtlasProfilerToggle;
    /// <summary>Wirkt der Befehl als Umschalter?</summary>
    function ActsAsToggle(ABusy, ARunning: Boolean): Boolean;
    /// <summary>Index des zu wählenden Laufs.</summary>
    function SelectedRun(const ARuns: TArray<string>; const ASelect: string): Integer;
    /// <summary>Datei des Ergebnisses.</summary>
    function ResultFile(const APath, AFileName: string): string;
    /// <summary>Ist APath schon geladen?</summary>
    function IsLoaded(const ALoadedPath, APath: string): Boolean;
    /// <summary>Zeile im Editor zur Zeile der Tabelle.</summary>
    function EditorLine(ALine: Integer): Integer;
  end;

implementation

end.
