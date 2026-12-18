/// <summary>Was get_sbom vom Host braucht: die Stückliste eines Projekts bilden und schreiben.</summary>
/// <remarks>
/// Was get_sbom (#3613) vom Host braucht: die Stückliste eines Projekts bilden und schreiben. Der Host lädt das
/// Projekt, wählt die Delphi-Installation und schreibt die Datei (Adapters.Mcp.Sbom, Core.Sbom); die MCP-Werkzeuge
/// kennen nur diese Unit.</remarks>
unit Mcp.Contract.Sbom;

interface

type
  /// <summary>Anfrage aus den Argumenten von get_sbom.</summary>
  TMcpSbomQuery = record
    /// <summary>Arbeitsordner des Servers; relative Pfade gelten dazu.</summary>
    Root: string;
    /// <summary>.dproj oder .groupproj; '' = die Projektdatei im Arbeitsordner.</summary>
    Project: string;
    /// <summary>Konfiguration; '' = Release.</summary>
    Config: string;
    /// <summary>Plattform; '' = Win32.</summary>
    Platform: string;
    /// <summary>cyclonedx oder spdx; '' = cyclonedx.</summary>
    Format: string;
    /// <summary>Zieldatei (bei einer Gruppe ein Ordner); '' = neben der exe.</summary>
    Output: string;
    /// <summary>Map-Datei des Linkers; '' = neben der exe suchen.</summary>
    Map: string;
    /// <summary>Nur bilden und berichten, nichts schreiben.</summary>
    DryRun: Boolean;
  end;

  IMcpSbom = interface
    ['{5D261311-B25E-40F7-9FE9-B71EB16F6B7D}']
    /// <summary>Bildet die Stückliste und schreibt sie (außer bei DryRun). AText fasst zusammen, was entstanden
    /// ist (Quelle, Komponenten, Datei) und gibt dieselben Angaben als JSON. False mit dem Grund in AError, wenn
    /// das Projekt fehlt, das Format unbekannt ist oder die Datei sich nicht schreiben lässt.</summary>
    function Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
  end;

implementation

end.
