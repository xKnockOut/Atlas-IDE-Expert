/// <summary>Der MCP-Dienst, wie ihn der Host nach dem Start sieht: Aufrufstatistik der Sitzung.</summary>
/// <remarks>
/// Die Methoden des Protokolls meldet der Dienst beim Anlegen selbst am Dispatcher an (Mcp.Providers.Service).</remarks>
unit Mcp.Contract.Service;

interface

type
  /// <summary>Abschluss der Aufrufstatistik einer Sitzung (#2611).</summary>
  TMcpSessionSummary = record
    /// <summary>Wurde gezählt (mcp.statistics)? Sonst sind die übrigen Felder leer.</summary>
    Counted: Boolean;
    /// <summary>Aufrufe insgesamt.</summary>
    Calls: Integer;
    /// <summary>Davon fehlgeschlagen.</summary>
    Errors: Integer;
    /// <summary>Steht die Sitzung im Verlauf?</summary>
    Written: Boolean;
  end;

  /// <summary>Laufender MCP-Dienst einer Sitzung.</summary>
  IMcpService = interface
    ['{7E0A5B1C-2C5E-4E4B-A6C1-93D1C2B7F508}']
    /// <summary>Aufrufstatistik der Sitzung als JSON für die Statusdatei; '' ohne mcp.statistics (nach dem Stand der
    /// Einstellungen beim Aufruf).</summary>
    function StatisticsJson: string;
    /// <summary>Beendet die Aufrufstatistik und hängt sie im Ordner AStatusFolder für den Prozess APid an den Verlauf an.
    /// </summary>
    function FinishStatistics(const AStatusFolder: string; APid: Cardinal): TMcpSessionSummary;
  end;

implementation

end.
