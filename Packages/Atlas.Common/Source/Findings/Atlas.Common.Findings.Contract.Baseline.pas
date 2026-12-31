/// <summary>Vertrag der Baseline: bekannte Treffer einer Datei und ihr Zustand gegenüber neuen Läufen (#97).</summary>
/// <remarks>
/// IRuleBaseline setzt Atlas.Common.Findings.Baseline um, das auch Dateien liest und neu schreibt.</remarks>
unit Atlas.Common.Findings.Contract.Baseline;

interface

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes;

type
  /// <summary>Zustand eines Treffers gegenüber der Baseline, wie SARIF baselineState; None ohne Baseline.</summary>
  TBaselineState = (None, New, Unchanged, Absent);

  /// <summary>Wodurch ein Treffer einem Eintrag zugeordnet wurde.</summary>
  TBaselineMatch = (Unmatched, Exact, Legacy, Renamed);

  /// <summary>Treffer mit Fingerabdrücken und Zustand. Bei Absent stammen Regel, Routine und Fingerabdrücke aus
  /// dem Eintrag; Range und Meldung sind leer.</summary>
  TBaselineMark = record
    Finding: TRuleFinding;
    Routine: string;
    /// <summary>Fingerabdruck der Zeile.</summary>
    Fingerprint: string;
    /// <summary>Fingerabdruck des Codekontexts.</summary>
    Context: string;
    State: TBaselineState;
    Match: TBaselineMatch;
  end;

  /// <summary>Ein Eintrag der Datei: Treffer gleicher Datei, Regel, Routine und Fingerabdrücke mit Anzahl.
  /// </summary>
  TBaselineEntry = record
    Path: string;
    RuleId: string;
    Routine: string;
    Fingerprint: string;
    Context: string;
    Count: Integer;
  end;

  /// <summary>Unveränderlich nach dem Laden, daher aus mehreren Threads lesbar.</summary>
  IRuleBaseline = interface
    ['{6C1D8C3E-3A0B-4C59-9E0A-2F0F7B7D5A11}']
    /// <summary>Treffer aus AFindings, die nicht in der Baseline stehen. Parst AText, wenn Einträge eine Routine
    /// tragen.</summary>
    function Filter(const ARelativePath, AText: string; const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
      overload;
    /// <summary>Wie oben mit den schon bekannten Routinen der Datei.</summary>
    function Filter(const ARelativePath, AText: string; const AScopes: TFindingScopes;
      const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>; overload;
    /// <summary>Jeder Treffer als New oder Unchanged in der Reihenfolge von AFindings, danach je nicht mehr
    /// gefundenem Eintrag der Datei ein Absent.</summary>
    function Classify(const ARelativePath, AText: string; const AScopes: TFindingScopes;
      const AFindings: TArray<TRuleFinding>): TArray<TBaselineMark>;
    /// <summary>Alle Einträge einer Datei als Absent, z. B. für eine Datei, die es nicht mehr gibt.</summary>
    function AbsentOf(const ARelativePath: string): TArray<TBaselineMark>;
    /// <summary>Anzahl der festgehaltenen Treffer.</summary>
    function Count: Integer;
    /// <summary>Festgehaltene Treffer einer Datei.</summary>
    function CountOf(const ARelativePath: string): Integer;
    /// <summary>Treffer aus Einträgen ohne Routine (ältere Datei).</summary>
    function LegacyCount: Integer;
    /// <summary>Pfade mit Einträgen, wie in der Datei (mit "/"), sortiert.</summary>
    function Paths: TArray<string>;
    /// <summary>Alle Einträge in der Reihenfolge der Datei.</summary>
    function Entries: TArray<TBaselineEntry>;
  end;

implementation

end.
