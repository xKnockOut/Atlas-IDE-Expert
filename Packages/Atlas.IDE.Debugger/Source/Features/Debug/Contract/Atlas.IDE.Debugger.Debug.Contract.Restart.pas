/// <summary>„Neu starten“ als Vertrag: Schritte, ihr Stand, der Lauf IAtlasRestartRun und Logik.</summary>
/// <remarks>
/// Neu starten (#872) als Vertrag für Logik und Hosting (#3093): Schritte, ihr Stand, der Lauf IAtlasRestartRun und
/// die Logik IAtlasDebugRestartLogic. Gerechnet wird in Atlas.IDE.Debugger.Debug.Internals.Restart; das Hosting
/// erreicht sie über TAtlasDebugRestartSlot (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Restart;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasRestartStep = (Stop, Build, Start, Return);
  TAtlasRestartState = (Waiting, Running, Done, Failed, Skipped);
  {$SCOPEDENUMS OFF}

  TAtlasRestartStepInfo = record
    Step: TAtlasRestartStep;
    State: TAtlasRestartState;
    StartedMs: UInt64;
    FinishedMs: UInt64;
    /// <summary>Dauer des Schritts in Millisekunden; 0, solange er nicht beendet ist.</summary>
    function DurationMs: UInt64;
  end;

  TAtlasRestartCaptions = array[TAtlasRestartStep] of string;

  /// <summary>Ablauf eines Neustarts: anhalten, bauen, starten, zur Stelle zurück.</summary>
  IAtlasRestartRun = interface
    ['{4C2B7E90-1D6A-4F38-95E3-A07B1C8D2F56}']
    /// <summary>Nächsten Schritt beginnen; False, wenn keiner mehr kommt oder der Lauf abgebrochen ist.</summary>
    function Advance(ANowMs: UInt64; out AStep: TAtlasRestartStep): Boolean;
    /// <summary>Laufenden Schritt beenden; AOk False bricht den Lauf ab.</summary>
    procedure Finish(AOk: Boolean; ANowMs: UInt64);
    /// <summary>Kommt der Schritt im Lauf vor?</summary>
    function Has(AStep: TAtlasRestartStep): Boolean;
    /// <summary>Laufender Schritt.</summary>
    function Current: TAtlasRestartStep;
    /// <summary>Läuft gerade ein Schritt?</summary>
    function Running: Boolean;
    /// <summary>Sind alle Schritte erledigt?</summary>
    function Done: Boolean;
    /// <summary>Ist ein Schritt gescheitert (Lauf abgebrochen)?</summary>
    function Failed: Boolean;
    /// <summary>Alle Schritte des Laufs mit Stand und Zeiten.</summary>
    function Steps: TArray<TAtlasRestartStepInfo>;
    /// <summary>Zeile für die Leiste; ADone und AFailed sind die Zeichen für fertig und gescheitert. Dauern mit dem
    /// Dezimaltrenner aus NumberFormat.</summary>
    function Text(const ACaptions: TAtlasRestartCaptions; const ADone, AFailed: string): string;
  end;

  /// <summary>Haltepunkte, die nach dem Neustart wieder einzuschalten sind.</summary>
  TAtlasRestartToReenable = reference to function(const AEnabledAtStart, ANowDisabled: TArray<string>):
    TArray<string>;

  /// <summary>Logik des Neustarts für das Hosting.</summary>
  IAtlasDebugRestartLogic = interface
    ['{FA3B1916-AA59-444F-ACC1-BB661A176596}']
    /// <summary>Neuer Lauf; ARunning: Sitzung läuft (anhalten nötig), AChanged: Quelltext geändert (bauen nötig).
    /// </summary>
    function NewRun(ARunning, AChanged: Boolean): IAtlasRestartRun;
    /// <summary>Schlüssel eines Haltepunkts.</summary>
    function KeyOf(const AFileName: string; ALine: Integer): string;
    /// <summary>Haltepunkte aus AEnabledAtStart, die in ANowDisabled stehen.</summary>
    function ToReenable(const AEnabledAtStart, ANowDisabled: TArray<string>): TArray<string>;
  end;

implementation

{ TAtlasRestartStepInfo }

function TAtlasRestartStepInfo.DurationMs: UInt64;
begin
  Result := 0;
  if FinishedMs > StartedMs then
  begin
    Result := FinishedMs - StartedMs;
  end;
end;

end.
