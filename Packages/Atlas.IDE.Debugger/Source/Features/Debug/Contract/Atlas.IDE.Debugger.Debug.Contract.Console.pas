/// <summary>Konsole im Fenster als Vertrag: Zeilen, Start und Anhängen, Puffer IAtlasConsoleBuffer und Logik.</summary>
/// <remarks>
/// Konsole im Fenster (#581) als Vertrag für Logik und Hosting (#3093): Datentypen der Zeilen, des Starts und des
/// Anhängens, der Puffer IAtlasConsoleBuffer, das gestartete Programm IAtlasConsoleProcess und die Logik
/// IAtlasDebugConsoleLogic. Gerechnet wird in Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture und .ConsoleLocations,
/// gestartet und gelesen in .ConsoleProcess; das Hosting erreicht sie über TAtlasDebugConsoleSlot
/// (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Console;

interface

uses
  System.SysUtils;

const
  /// <summary>Höchstzahl der Zeilen im Puffer des Fensters.</summary>
  cAtlasConsoleMaxLines = 20000;

type
  {$SCOPEDENUMS ON}
  /// <summary>Herkunft einer Zeile: Ausgabe (stdout), Fehler (stderr), Eingabe, Hinweis von Atlas.</summary>
  TAtlasConsoleStream = (Output, Error, Input, Note);
  /// <summary>Art der EXE nach dem PE-Kopf.</summary>
  TAtlasImageKind = (Unknown, Console, Gui);
  /// <summary>Wer startet: die IDE wie immer, Atlas mit Pipes, oder niemand (ein Lauf ist noch im Fenster).</summary>
  TAtlasConsoleLaunchChoice = (Ide, Capture, Busy);
  /// <summary>Nach dem Anhängen: weiter warten, fortsetzen, nach der Wartezeit trotzdem fortsetzen, Prozess weg.
  /// </summary>
  TAtlasConsoleAttachStep = (Wait, Resume, ResumeLate, Gone);
  {$SCOPEDENUMS OFF}

  TAtlasConsoleLine = record
    Text: string;
    Stream: TAtlasConsoleStream;
    /// <summary>Bei einer Eingabe: Länge der Frage des Programms davor (in der Farbe der Ausgabe).</summary>
    PromptLength: Integer;
  end;

  /// <summary>Fundstelle in einer Zeile; Line und Column 1-basiert (Column 0 = keine), Start 1-basiert im Text.
  /// </summary>
  TAtlasConsoleLocation = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    Start: Integer;
    Length: Integer;
  end;

  /// <summary>Was vor dem Start bekannt ist.</summary>
  TAtlasConsoleLaunchFacts = record
    Enabled: Boolean;
    /// <summary>Plattform des Projekts (Win32, Win64, Win64x, Linux64 …).</summary>
    Platform: string;
    Kind: TAtlasImageKind;
    /// <summary>Host-Anwendung aus den Startoptionen ('' = keine).</summary>
    Host: string;
    /// <summary>Ein Lauf im Fenster läuft noch.</summary>
    Busy: Boolean;
  end;

  /// <summary>Stand nach dem Anhängen.</summary>
  TAtlasConsoleAttachFacts = record
    ElapsedMs: UInt64;
    TimeoutMs: UInt64;
    /// <summary>Der Debugger der IDE führt den Prozess und er läuft oder steht (Anhängen fertig).</summary>
    IdeReady: Boolean;
    /// <summary>Der Prozess lebt noch.</summary>
    Alive: Boolean;
  end;

  /// <summary>Zeilen eines Laufs im Fenster: Bytes aus stdout und stderr, Eingaben und Hinweise.</summary>
  IAtlasConsoleBuffer = interface
    ['{6B0E2C41-3A57-4F0D-9E2B-7C1D58A4F903}']
    /// <summary>Bytes aus stdout (Output) bzw. stderr (Error); Ergebnis: Zahl der neuen fertigen Zeilen.</summary>
    function Add(AStream: TAtlasConsoleStream; const ABytes: TBytes; ACount: Integer): Integer;
    /// <summary>Eingabe AText (ohne Zeilenende): schließt eine angefangene Zeile der Ausgabe ab.</summary>
    procedure AddInput(const AText: string);
    /// <summary>Hinweis von Atlas (Start, Ende mit Exit-Code).</summary>
    procedure AddNote(const AText: string);
    /// <summary>Prozess beendet: angefangene Zeilen werden fertige.</summary>
    procedure Finish;
    /// <summary>Leert den Puffer samt angefangener Zeilen und Zähler der weggefallenen.</summary>
    procedure Clear;
    /// <summary>Anzahl der fertigen Zeilen im Puffer.</summary>
    function Count: Integer;
    /// <summary>Fertige Zeile AIndex (ab 0, älteste zuerst).</summary>
    function Line(AIndex: Integer): TAtlasConsoleLine;
    /// <summary>Angefangene Zeilen von stdout und stderr, ohne leere.</summary>
    function PendingLines: TArray<TAtlasConsoleLine>;
    /// <summary>Alle Zeilen als Text (Kopieren), angefangene am Ende.</summary>
    function Text: string;
    /// <summary>Lesezugriff für Dropped.</summary>
    function GetDropped: Integer;
    /// <summary>Wegen der Höchstzahl weggefallene Zeilen.</summary>
    property Dropped: Integer read GetDropped;
  end;

  /// <summary>Gelesene Bytes aus stdout (Output) bzw. stderr (Error).</summary>
  TAtlasConsoleChunk = record
    Stream: TAtlasConsoleStream;
    Data: TBytes;
  end;

  /// <summary>Was gestartet wird; WorkingDir '' = Ordner der EXE, Environment '' = nur die Umgebung der IDE.</summary>
  TAtlasConsoleStart = record
    Exe: string;
    Arguments: string;
    WorkingDir: string;
    /// <summary>Zusätzliche Variablen, geschrieben wie in den Startoptionen des Projekts.</summary>
    Environment: string;
    /// <summary>Erster Thread angehalten, bis Resume (zum Anhängen des Debuggers).</summary>
    Suspended: Boolean;
  end;

  /// <summary>Gestartetes Konsolenprogramm mit umgeleiteter Ein- und Ausgabe; im Hauptthread verwenden. Die Freigabe
  /// beendet das Lesen, nicht das Programm.</summary>
  IAtlasConsoleProcess = interface
    ['{CF8DC62C-CC1F-42C1-851C-83874112B17C}']
    /// <summary>Starten; False mit dem Windows-Fehler in AError.</summary>
    function Start(const AStart: TAtlasConsoleStart; out AError: Cardinal): Boolean;
    /// <summary>Angehaltenen ersten Thread fortsetzen (nur nach Start mit Suspended, einmal).</summary>
    function Resume: Boolean;
    /// <summary>Bisher gelesene Stücke in Reihenfolge; danach ist die Ablage leer.</summary>
    function TakeChunks: TArray<TAtlasConsoleChunk>;
    /// <summary>Prozess beendet und alles gelesen; AExitCode wie GetExitCodeProcess.</summary>
    function Ended(out AExitCode: Cardinal): Boolean;
    /// <summary>Eine Zeile an stdin; False, wenn stdin zu ist oder das Programm nicht mehr liest.</summary>
    function Send(const AText: string): Boolean;
    /// <summary>Schließt die Eingabe des Programms.</summary>
    procedure CloseInput;
    /// <summary>Programm hart beenden (TerminateProcess).</summary>
    function Terminate: Boolean;
    /// <summary>Lebt das Programm noch?</summary>
    function Alive: Boolean;
    /// <summary>Prozesskennung.</summary>
    function Pid: Cardinal;
  end;

  /// <summary>Farbe (TAtlasColor) für AStream auf ABackground; ADefault ist die Schrift der Liste.</summary>
  TAtlasConsoleColorFor = reference to function(AStream: TAtlasConsoleStream; ABackground, ADefault: Cardinal):
    Cardinal;
  /// <summary>Erste Fundstelle in AText; False ohne.</summary>
  TAtlasConsoleFindLocation = reference to function(const AText: string; out ALocation: TAtlasConsoleLocation):
    Boolean;

  /// <summary>Logik der Konsole für das Hosting.</summary>
  IAtlasDebugConsoleLogic = interface
    ['{CA9C08A3-9A80-4041-8579-58F4B8A099E2}']
    /// <summary>Neuer Puffer; ACodePage für Ausgaben, die kein UTF-8 sind (0 = nur UTF-8).</summary>
    function NewBuffer(ACodePage, AMaxLines: Integer): IAtlasConsoleBuffer;
    /// <summary>Art der EXE AFileName.</summary>
    function KindOfFile(const AFileName: string): TAtlasImageKind;
    /// <summary>Wer startet.</summary>
    function Choose(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice;
    /// <summary>Exit-Code als Text.</summary>
    function ExitCodeText(ACode: Cardinal): string;
    /// <summary>Nächster Schritt nach dem Anhängen.</summary>
    function AttachNext(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep;
    /// <summary>Farbe für AStream auf ABackground; ADefault ist die Schrift der Liste (Ausgabe).</summary>
    function ColorFor(AStream: TAtlasConsoleStream; ABackground, ADefault: Cardinal): Cardinal;
    /// <summary>Erste Fundstelle in AText; False ohne.</summary>
    function FindLocation(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean;
    /// <summary>Datei einer Fundstelle: wie angegeben, sonst in den Ordnern AFolders der Reihe nach.</summary>
    function ResolveFile(const AFileName: string; const AFolders: TArray<string>): string;
    /// <summary>Neues, noch nicht gestartetes Programm; ACodePage ist die Codepage seiner Eingabe. nil ohne Windows.
    /// </summary>
    function NewProcess(ACodePage: Integer): IAtlasConsoleProcess;
  end;

implementation

end.
