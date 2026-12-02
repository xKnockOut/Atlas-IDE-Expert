unit Atlas.IDE.Debugger.Debug.Contract.Restart;

// Neu starten (#872) als Vertrag für Logik und Hosting (#3093): Schritte, ihr Stand, der Lauf IAtlasRestartRun und
// die Logik TAtlasDebugRestartLogic. Gerechnet wird in Atlas.IDE.Debugger.Debug.Restart; das Hosting erreicht sie
// über TAtlasDebugRestartSlot (Atlas.IDE.Debugger.Debug.Hosting.Logic).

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
    function Current: TAtlasRestartStep;
    function Running: Boolean;
    function Done: Boolean;
    function Failed: Boolean;
    function Steps: TArray<TAtlasRestartStepInfo>;
    /// <summary>Zeile für die Leiste; ADone und AFailed sind die Zeichen für fertig und gescheitert. Dauern mit dem
    /// Dezimaltrenner aus NumberFormat.</summary>
    function Text(const ACaptions: TAtlasRestartCaptions; const ADone, AFailed: string): string;
  end;

  /// <summary>Neuer Lauf; ARunning: Sitzung läuft (anhalten nötig), AChanged: Quelltext geändert (bauen nötig).
  /// </summary>
  TAtlasRestartNewRun = reference to function(ARunning, AChanged: Boolean): IAtlasRestartRun;
  /// <summary>Schlüssel eines Haltepunkts.</summary>
  TAtlasRestartKeyOf = reference to function(const AFileName: string; ALine: Integer): string;
  /// <summary>Haltepunkte, die nach dem Neustart wieder einzuschalten sind.</summary>
  TAtlasRestartToReenable = reference to function(const AEnabledAtStart, ANowDisabled: TArray<string>):
    TArray<string>;

  /// <summary>Logik des Neustarts für das Hosting.</summary>
  TAtlasDebugRestartLogic = record
    NewRun: TAtlasRestartNewRun;
    KeyOf: TAtlasRestartKeyOf;
    ToReenable: TAtlasRestartToReenable;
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
