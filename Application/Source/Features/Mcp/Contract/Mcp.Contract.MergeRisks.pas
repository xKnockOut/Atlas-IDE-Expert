/// <summary>Was get_merge_risks vom Host braucht: Fehler, die erst beim Zusammenführen zweier Branches
/// entstehen.</summary>
/// <remarks>
/// Was get_merge_risks (#3637) vom Host braucht: Fehler finden, die erst beim Zusammenführen zweier Branches
/// entstehen, ohne Textkonflikt. Der Host führt probeweise mit Git zusammen und liest die Units je Stand
/// (Adapters.Mcp.MergeRisks, Core.MergeRisks); geprüft werden sie über TMcpMergeRiskCheck aus dem Feature Mcp
/// (Mcp.Internals.MergeRiskCheck). Die MCP-Werkzeuge kennen nur diese Unit.</remarks>
unit Mcp.Contract.MergeRisks;

interface

type
  /// <summary>Anfrage aus den Argumenten von get_merge_risks.</summary>
  TMcpMergeRiskQuery = record
    /// <summary>Arbeitsordner des Servers (im Repository).</summary>
    Root: string;
    /// <summary>Eigener Branch; '' = aktueller.</summary>
    Branch: string;
    /// <summary>Ziel; '' = Vorgabe des Hosts (Hauptbranch aus .atlas oder Projects, sonst origin/HEAD, origin/main,
    /// origin/master, main, master).</summary>
    Target: string;
    /// <summary>Zuordnungen aus vcs.projects der Einstellungen (JSON-Liste); '' = keine.</summary>
    Projects: string;
    /// <summary>Ebenen der Nutzer geänderter Units.</summary>
    Depth: Integer;
    /// <summary>Antwort als JSON statt als Text.</summary>
    Json: Boolean;
  end;

  /// <summary>Unit eines Stands: Pfad relativ zur Wurzel mit "/", vollständiger Dateiname und Text; eine im Stand
  /// fehlende Unit ist mit Missing dabei.</summary>
  TMcpMergeRiskUnit = record
    /// <summary>Pfad relativ zur Wurzel mit „/“.</summary>
    Path: string;
    /// <summary>Vollständiger Dateiname in der Arbeitskopie.</summary>
    FileName: string;
    /// <summary>Text im Stand, ohne BOM.</summary>
    Text: string;
    /// <summary>Die Unit gibt es in diesem Stand nicht, auch wenn der Index sie aus der Arbeitskopie kennt.</summary>
    Missing: Boolean;
  end;

  /// <summary>Befund der Prüfung eines Stands.</summary>
  TMcpMergeRiskFinding = record
    /// <summary>Pfad wie in TMcpMergeRiskUnit.Path.</summary>
    Path: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Kennung der Prüfregel.</summary>
    Rule: string;
    /// <summary>Betroffener Name.</summary>
    Name: string;
    /// <summary>Meldung der Regel.</summary>
    Message: string;
    /// <summary>Namen aus den Units des Stands, deren Änderung den Befund ausgelöst haben kann, in der Reihenfolge der
    /// Suche nach dem Commit; leer = Name.</summary>
    Related: TArray<string>;
  end;

  /// <summary>Prüft die Units eines Stands zusammen; False, wenn die Prüfung nicht aussagekräftig ist.</summary>
  TMcpMergeRiskCheck = reference to function(const AUnits: TArray<TMcpMergeRiskUnit>;
    out AFindings: TArray<TMcpMergeRiskFinding>): Boolean;

  /// <summary>get_merge_risks im Host: Git, Vergleich der Stände und Bericht.</summary>
  IMcpMergeRisks = interface
    ['{8B3E1D52-6A4C-4F97-B2D8-1C5E9A7F3B64}']
    /// <summary>Bericht der Prüfung mit ACheck je Stand; AFailed bei einem Fehler des Laufs (kein Repository,
    /// unbekannter Stand).</summary>
    function Run(const AQuery: TMcpMergeRiskQuery; const ACheck: TMcpMergeRiskCheck; out AFailed: Boolean): string;
  end;

  /// <summary>Prüfung eines Stands, wie get_merge_risks sie nutzt, für den Lauf auf der Kommandozeile
  /// (--merge-risks).</summary>
  IMcpMergeRiskChecks = interface
    ['{E1C0A3A6-0B57-4D3A-8D0B-6E8E5E0F1B27}']
    /// <summary>Prüfung über den Index des Arbeitsbereichs; gilt, solange der Anbieter lebt.</summary>
    function Check: TMcpMergeRiskCheck;
  end;

implementation

end.
