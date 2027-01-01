/// <summary>Was measure_test_coverage vom Host braucht: eine Teilmessung der Testabdeckung.</summary>
/// <remarks>
/// Was measure_test_coverage (#4052) vom Host braucht: eine Teilmessung der Testabdeckung (Tools/Linux/
/// Measure-Coverage.sh für einen Bereich oder eine Liste von Testunits) im Hintergrund starten und ihren Stand nennen.
/// Der Host startet das Skript und liest seine Dateien (Adapters.Mcp.CoverageMeasure, Core.CoverageMeasure); die
/// MCP-Werkzeuge kennen nur diese Unit.</remarks>
unit Mcp.Contract.CoverageMeasure;

interface

type
  /// <summary>Anfrage aus den Argumenten von measure_test_coverage.</summary>
  TMcpCoverageMeasureQuery = record
    /// <summary>Arbeitsordner des Servers (Wurzel des Repositorys).</summary>
    Root: string;
    /// <summary>Bereich wie in CoverageBaseline.json; '' = Tests.</summary>
    Area: string;
    /// <summary>Testunits wie in FpcTests.txt, wenn Area leer ist.</summary>
    Tests: TArray<string>;
    /// <summary>Zeitgrenze des Laufs unter Callgrind in Minuten.</summary>
    TimeoutMinutes: Integer;
    /// <summary>Nur den Stand nennen, nichts starten.</summary>
    StatusOnly: Boolean;
    /// <summary>Antwort als JSON statt als Markdown.</summary>
    Json: Boolean;
  end;

  IMcpCoverageMeasure = interface
    ['{8C3F1A52-6D4E-4B7A-9E21-3F5B7C9D0A64}']
    /// <summary>Startet die Messung im Hintergrund oder nennt den Stand; AFailed bei Aufruffehlern (unbekannter
    /// Bereich, Bereich ohne Testunits), die Antwort ist dann die Meldung.</summary>
    function Run(const AQuery: TMcpCoverageMeasureQuery; out AFailed: Boolean): string;
  end;

implementation

end.
