/// <summary>Was check_ci vom Host braucht: die CI-Prüfungen der Plugin-Packages lokal ausführen.</summary>
/// <remarks>
/// Was check_ci (#3854) vom Host braucht: die CI-Prüfungen der Plugin-Packages lokal ausführen und berichten. Der Host
/// fragt Git und startet je Package einen Prüflauf des Servers (Adapters.Mcp.CheckCi, Core.CheckCi); die
/// MCP-Werkzeuge kennen nur diese Unit. Dazu get_generated_files (#3855): erzeugte Dateien samt Skript und
/// Änderungsstand gegenüber dem Integrationsbranch (Core.GeneratedFiles).</remarks>
unit Mcp.Contract.CheckCi;

interface

type
  /// <summary>Anfrage aus den Argumenten von check_ci.</summary>
  TMcpCheckCiQuery = record
    /// <summary>Arbeitsordner des Servers (im Repository).</summary>
    Root: string;
    /// <summary>Branch, Tag oder Commit, dessen Abzweig zählt; '' = nächster Integrationsbranch.</summary>
    Since: string;
    /// <summary>Nur diese Plugin-Packages; nil = alle geänderten.</summary>
    Packages: TArray<string>;
    /// <summary>Antwort als JSON statt als Text.</summary>
    Json: Boolean;
  end;

  IMcpCheckCi = interface
    ['{7C0F1E8A-3B54-4D2E-9A61-5E2B8C4F7D13}']
    /// <summary>Bericht wie AtlasServer --check-ci; AFailed bei einem Fehler des Laufs (Git, Tabelle, Prüflauf)
    /// und wenn etwas Verlangtes ungeprüft blieb.</summary>
    function Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
    /// <summary>Erzeugte Dateien (get_generated_files) unter AQuery.Root seit AQuery.Since; AQuery.Packages
    /// bleibt unbeachtet. AFailed ohne Repository oder bei unlesbarer Liste.</summary>
    function GeneratedFiles(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
  end;

implementation

end.
