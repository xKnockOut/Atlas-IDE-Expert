/// <summary>„Erneut anhängen“ als Vertrag: Prozesse eines Programms, Entscheidung und Logik.</summary>
/// <remarks>
/// Erneut anhängen (#2171) als Vertrag für Logik und Hosting (#3093): Prozesse eines Programms, die Entscheidung und
/// die Logik IAtlasDebugReattachLogic. Gerechnet wird in Atlas.IDE.Debugger.Debug.Internals.Reattach und .ReattachFlow,
/// abgefragt in .Processes; das Hosting erreicht sie über TAtlasDebugReattachSlot
/// (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Reattach;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Was „Erneut anhängen“ tut: sofort anhängen, auswählen lassen oder Warten anbieten.</summary>
  TAtlasReattachDecision = (Attach, Choose, Wait);
  {$SCOPEDENUMS OFF}

  TAtlasReattachProcess = record
    Pid: Cardinal;
    /// <summary>Vollständiger Pfad der EXE; '' ohne Zugriff.</summary>
    Path: string;
    /// <summary>Name der EXE, z. B. "Kunden.exe".</summary>
    Name: string;
    /// <summary>Startzeit (lokal); 0 = unbekannt.</summary>
    StartedAt: TDateTime;
    /// <summary>Befehlszeile; '' ohne Zugriff.</summary>
    CommandLine: string;
    /// <summary>Laufender Prozess mit Kennung APid, Pfad APath und Anzeigename AName.</summary>
    class function Create(APid: Cardinal; const APath, AName: string): TAtlasReattachProcess; static;
  end;

  TAtlasReattachProcesses = TArray<TAtlasReattachProcess>;

  /// <summary>Logik von „Erneut anhängen“ für das Hosting.</summary>
  IAtlasDebugReattachLogic = interface
    ['{FD14553F-08B0-4659-B89F-4663BF116825}']
    /// <summary>Name der EXE aus einem Pfad.</summary>
    function NameOf(const APath: string): string;
    /// <summary>Anhängen, wählen oder warten; ACandidates sind die passenden Prozesse.</summary>
    function Decide(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
      out ACandidates: TAtlasReattachProcesses): TAtlasReattachDecision;
    /// <summary>Kennungen der Prozesse.</summary>
    function Pids(const AProcesses: TAtlasReattachProcesses): TArray<Cardinal>;
    /// <summary>Erster neuer Prozess mit passendem Pfad (nicht in AKnown).</summary>
    function Arrival(const ATarget: string; const AProcesses: TAtlasReattachProcesses; const AKnown: TArray<Cardinal>;
      out AProcess: TAtlasReattachProcess): Boolean;
    /// <summary>Spalten der Auswahl.</summary>
    function Cells(const AProcess: TAtlasReattachProcess; const AFormat: TFormatSettings): TArray<string>;
    /// <summary>Hat die IDE das Programm der jetzt (ANow) beginnenden Sitzung gestartet? ALaunchedAt: letzter Start
    /// (0 = keiner), beide in ms. Ein Start, aus dem keine Sitzung wurde, zählt nur kurz.</summary>
    function Launched(ALaunchedAt, ANow: UInt64): Boolean;
    /// <summary>Bietet das Ende einer Sitzung „Warten auf Neustart“ an?</summary>
    function OffersWait(const APath: string; AWaiting: Boolean): Boolean;
    /// <summary>Zählt eine Meldung des Wartens noch (gleiche Generation, Warten läuft)?</summary>
    function Counts(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean;
    /// <summary>Hat die Projektgruppe gewechselt, während gewartet wird?</summary>
    function GroupLeft(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean;
    /// <summary>Gehört das Menü zu einer anderen Projektgruppe?</summary>
    function MenuStale(const AGroup, AMenuGroup: string): Boolean;
    /// <summary>Zuletzt gemerkter Eintrag des Verlaufs (der erste der Liste); '' ohne.</summary>
    function LastOf(const AItems: TArray<string>): string;
    /// <summary>Vorschlag der EXE: zuletzt gewählte, sonst Ziel des Projekts.</summary>
    function DefaultExe(const ALast, AProjectTarget: string): string;
    /// <summary>Laufende Prozesse mit dem Programmnamen AName ("Kunden.exe") ohne den eigenen; ADetails liest Startzeit
    /// und Befehlszeile. Auch aus einem Hintergrundthread. Leer ohne Windows.</summary>
    function Named(const AName: string; ADetails: Boolean): TAtlasReattachProcesses;
    /// <summary>Vollständiger Pfad der EXE von APid; '' ohne Zugriff.</summary>
    function PathOf(APid: Cardinal): string;
  end;

implementation

{ TAtlasReattachProcess }

class function TAtlasReattachProcess.Create(APid: Cardinal; const APath, AName: string): TAtlasReattachProcess;
begin
  Result := Default(TAtlasReattachProcess);
  Result.Pid := APid;
  Result.Path := APath;
  Result.Name := AName;
end;

end.
