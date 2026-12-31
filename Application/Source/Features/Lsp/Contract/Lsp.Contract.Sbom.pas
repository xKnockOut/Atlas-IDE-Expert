/// <summary>Vertrag des Befehls atlas.server.sbom (#3617, Lsp.Internals.ProjectSbom): was der Befehl vom Host verlangt
/// und
/// bekommt; erfüllt vom Host-Adapter Adapters.Lsp.Sbom.</summary>
/// <remarks>
/// Contract des Befehls atlas.server.sbom (#3617, Lsp.Internals.ProjectSbom): was der Befehl vom Host verlangt und
/// bekommt. Der
/// Host-Adapter (Adapters.Lsp.Sbom) erfüllt ihn, der Befehl (Lsp.Internals.ProjectSbom) ruft ihn; beide kennen nur
/// diese Typen.
/// </remarks>
unit Lsp.Contract.Sbom;

interface

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Auftrag an den Host: das Projekt, Konfiguration und Plattform ('' = Vorgabe des Hosts), Format, und ob die
  /// Stückliste neben der exe geschrieben wird.</summary>
  TLspSbomRequest = record
    Project: string;
    Config: string;
    Platform: string;
    Format: TSbomFormat;
    Write: Boolean;
    /// <summary>Mit OSV.dev abgleichen, wenn sbom.vulnerabilities es erlaubt (#3616). Wer die Befunde nicht zeigt,
    /// lässt es aus: Sonst ginge umsonst etwas hinaus.</summary>
    CheckVulnerabilities: Boolean;
  end;

  /// <summary>Ergebnis des Hosts: die Stückliste, wohin sie kommt bzw. kam, und die Befunde an den Bibliotheken.
  /// </summary>
  TLspSbomResult = record
    Document: TSbomDocument;
    FileName: string;
    Written: Boolean;
    Problems: TArray<TSbomProblem>;
  end;

  /// <summary>Bildet die Stückliste; False mit Grund in AError, wenn das Projekt nicht geladen ist oder sich nicht
  /// lesen lässt.</summary>
  TLspSbomRunner = reference to function(const ARequest: TLspSbomRequest; out AResult: TLspSbomResult;
    out AError: string): Boolean;

implementation

end.
