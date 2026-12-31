/// <summary>„Erneut anhängen“ als Vertrag: Prozesse eines Programms, Entscheidung und Logik.</summary>
/// <remarks>
/// Erneut anhängen (#2171) als Vertrag für Logik und Hosting (#3093): Prozesse eines Programms, die Entscheidung und
/// die Logik TAtlasDebugReattachLogic. Gerechnet wird in Atlas.IDE.Debugger.Debug.Internals.Reattach und .ReattachFlow; das
/// Hosting erreicht sie über TAtlasDebugReattachSlot (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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

  /// <summary>Name der EXE aus einem Pfad.</summary>
  TAtlasReattachNameOf = reference to function(const APath: string): string;
  /// <summary>Anhängen, wählen oder warten; ACandidates sind die passenden Prozesse.</summary>
  TAtlasReattachDecide = reference to function(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
    out ACandidates: TAtlasReattachProcesses): TAtlasReattachDecision;
  /// <summary>Kennungen der Prozesse.</summary>
  TAtlasReattachPids = reference to function(const AProcesses: TAtlasReattachProcesses): TArray<Cardinal>;
  /// <summary>Erster neuer Prozess mit passendem Pfad (nicht in AKnown).</summary>
  TAtlasReattachArrival = reference to function(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
    const AKnown: TArray<Cardinal>; out AProcess: TAtlasReattachProcess): Boolean;
  /// <summary>Spalten der Auswahl.</summary>
  TAtlasReattachCells = reference to function(const AProcess: TAtlasReattachProcess;
    const AFormat: TFormatSettings): TArray<string>;
  /// <summary>Bietet das Ende einer Sitzung „Warten auf Neustart“ an?</summary>
  TAtlasReattachOffersWait = reference to function(const APath: string; AWaiting: Boolean): Boolean;
  /// <summary>Zählt eine Meldung des Wartens noch (gleiche Generation, Warten läuft)?</summary>
  TAtlasReattachCounts = reference to function(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean;
  /// <summary>Hat die Projektgruppe gewechselt, während gewartet wird?</summary>
  TAtlasReattachGroupLeft = reference to function(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean;
  /// <summary>Gehört das Menü zu einer anderen Projektgruppe?</summary>
  TAtlasReattachMenuStale = reference to function(const AGroup, AMenuGroup: string): Boolean;
  /// <summary>Letzter Eintrag des Verlaufs; '' ohne.</summary>
  TAtlasReattachLastOf = reference to function(const AItems: TArray<string>): string;
  /// <summary>Vorschlag der EXE: zuletzt gewählte, sonst Ziel des Projekts.</summary>
  TAtlasReattachDefaultExe = reference to function(const ALast, AProjectTarget: string): string;

  /// <summary>Logik von „Erneut anhängen“ für das Hosting.</summary>
  TAtlasDebugReattachLogic = record
    NameOf: TAtlasReattachNameOf;
    Decide: TAtlasReattachDecide;
    Pids: TAtlasReattachPids;
    Arrival: TAtlasReattachArrival;
    Cells: TAtlasReattachCells;
    OffersWait: TAtlasReattachOffersWait;
    Counts: TAtlasReattachCounts;
    GroupLeft: TAtlasReattachGroupLeft;
    MenuStale: TAtlasReattachMenuStale;
    LastOf: TAtlasReattachLastOf;
    DefaultExe: TAtlasReattachDefaultExe;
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
