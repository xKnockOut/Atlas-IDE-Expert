/// <summary>Vertrag des Ablaufs je Halt: Phase, Anfrage und Takt einer Anzeige, die Werte des Halts
/// auswertet.</summary>
/// <remarks>
/// Vertrag des Ablaufs je Halt (StopProgress): Phase, Anfrage und Takt einer Anzeige, die Werte des Halts
/// auswertet. Die Logik reicht die Composition über IAtlasDebugStopProgressLogic an das Hosting.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.StopProgress;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Phase je Halt: nichts tun, Ausführungspunkt lesen, auf die Antwort warten, auswerten.</summary>
  TAtlasStopPhase = (Idle, Location, Request, Evaluate);

  /// <summary>Ausführungspunkt lesen: aufgeben, später noch einmal, Datei und Zeile da.</summary>
  TAtlasStopLocation = (GiveUp, Retry, Ready);

  /// <summary>Was ein Takt tut: Takt anhalten, Takt anhalten und den Ausführungspunkt lesen, ein Stück
  /// auswerten (der Takt läuft weiter).</summary>
  TAtlasStopTick = (Pause, Locate, Evaluate);

  /// <summary>Stand einer Anzeige je Halt (Phase, Halt, jüngste Anfrage, Nachfragen).</summary>
  TAtlasStopProgress = record
    Phase: TAtlasStopPhase;
    /// <summary>Halt Nummer, für den die Anzeige gilt.</summary>
    Stop: Integer;
    /// <summary>Nummer der jüngsten Anfrage an den Server.</summary>
    Request: Integer;
    Retries: Integer;
  end;

  /// <summary>Logik des Ablaufs je Halt für das Hosting.</summary>
  IAtlasDebugStopProgressLogic = interface
    ['{AF409109-DA9F-4B30-A8AA-50732CE20A4C}']
    /// <summary>Neuer Halt AStop: zuerst Datei und Zeile lesen.</summary>
    procedure StopRestart(var AProgress: TAtlasStopProgress; AStop: Integer);
    /// <summary>Laufende Anfragen verwerfen, nichts mehr tun.</summary>
    procedure StopDiscard(var AProgress: TAtlasStopProgress);
    /// <summary>Nummer der nächsten Anfrage.</summary>
    function StopNextRequest(var AProgress: TAtlasStopProgress): Integer;
    /// <summary>Ausführungspunkt: Ohne Stapel (AStackGone) oder ohne Quelltext (AWithoutSource) gibt Atlas auf;
    /// fehlt der Editor der Datei (oder der Stapel kommt verzögert), fragt Atlas höchstens AMaxRetries-mal nach.
    /// Ready setzt die Phase auf Request, GiveUp auf Idle.</summary>
    function StopLocate(var AProgress: TAtlasStopProgress; AStackGone, AWithoutSource, AHasBuffer: Boolean;
      AMaxRetries: Integer): TAtlasStopLocation;
    /// <summary>Antwort ARequest ist die jüngste.</summary>
    function StopIsNewest(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
    /// <summary>Antwort ARequest ist die jüngste, und Atlas wartet auf sie.</summary>
    function StopAccepts(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
    /// <summary>Besteht derselbe Halt noch (AStopCount der Session, angehaltener Thread da)?</summary>
    function StopStillAt(const AProgress: TAtlasStopProgress; AStopCount: Integer; AHasThread: Boolean): Boolean;
    /// <summary>Schritt des nächsten Takts. In der Phase Location liest Atlas den Ausführungspunkt nur, solange
    /// derselbe Halt besteht (AStillAtStop); sonst geht die Phase auf Idle.</summary>
    function StopNext(var AProgress: TAtlasStopProgress; AStillAtStop: Boolean): TAtlasStopTick;
  end;

implementation

end.
