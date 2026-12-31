/// <summary>Daten von „Alle Konfigurationen und Plattformen bauen“: Kombination und Ergebniszeile.</summary>
/// <remarks>
/// Daten von „Alle Konfigurationen und Plattformen bauen“ (#553): Kombination aus Konfiguration und Plattform und eine
/// Ergebniszeile je Kombination. Die Rechnung darauf steht in Atlas.IDE.Build.Framework.MatrixRows.Matrix, der Vertrag
/// des Moduls (Atlas.IDE.Build.Matrix.Contract) kennt nur diese Daten.
/// </remarks>
unit Atlas.IDE.Build.Framework.MatrixRows.Contract;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Zustand einer Zeile: wartet, wird gebaut, gelungen, fehlgeschlagen, nicht gebaut, abgebrochen,
  /// übersprungen (ein benötigtes Projekt fehlt).</summary>
  TAtlasMatrixState = (Pending, Building, Succeeded, Failed, NotBuilt, Cancelled, Skipped);
  {$SCOPEDENUMS OFF}

  TAtlasMatrixCombo = record
    Config: string;
    Platform: string;
    /// <summary>.dproj, wenn die Kombination zu einem Projekt der Gruppe gehört; '' = das aktive Projekt.</summary>
    Project: string;
  end;

  TAtlasMatrixRow = record
    Combo: TAtlasMatrixCombo;
    State: TAtlasMatrixState;
    /// <summary>Warum nicht gebaut wurde (State NotBuilt) bzw. welches Projekt fehlt (State Skipped), sonst ''.
    /// </summary>
    Reason: string;
    /// <summary>Gebaute Datei; '' = unbekannt.</summary>
    Output: string;
    /// <summary>Die Zeile gehört zu einem Testlauf nach dem Bau; Errors zählt dann die roten Tests.</summary>
    IsTestRun: Boolean;
    /// <summary>Bestandene Tests im Bericht (nur bei IsTestRun).</summary>
    TestsPassed: Integer;
    /// <summary>Tests im Bericht (nur bei IsTestRun).</summary>
    TestsTotal: Integer;
    DurationMs: Int64;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    Messages: TArray<TAtlasCompilerMessage>;
    /// <summary>Je Meldung: kommt nur in dieser Kombination vor (parallel zu Messages).</summary>
    OnlyHere: TArray<Boolean>;
    /// <summary>Zahl der Meldungen nur in dieser Kombination (Fehler, Warnungen, Hinweise).</summary>
    OnlyHereCount: Integer;
  end;

implementation

end.
