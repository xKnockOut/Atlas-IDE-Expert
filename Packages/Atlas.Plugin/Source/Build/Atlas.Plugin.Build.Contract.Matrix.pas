/// <summary>Daten von „Alle Konfigurationen und Plattformen bauen“: Kombination und Ergebniszeile.</summary>
/// <remarks>
/// Daten von „Alle Konfigurationen und Plattformen bauen“ (#553): Kombination aus Konfiguration und Plattform und eine
/// Ergebniszeile je Kombination. Die Rechnung darauf steht in Atlas.Plugin.Build.Matrix, der Vertrag des Moduls
/// (Atlas.IDE.Build.Matrix.Contract) kennt nur diese Daten.
/// </remarks>
unit Atlas.Plugin.Build.Contract.Matrix;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasMatrixState = (Pending, Building, Succeeded, Failed, NotBuilt, Cancelled);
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
    /// <summary>Warum nicht gebaut wurde (State NotBuilt), sonst ''.</summary>
    Reason: string;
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
