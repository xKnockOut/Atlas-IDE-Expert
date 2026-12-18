/// <summary>Vertrag des Befehls atlas.server.sbom (#3617, Lsp.ProjectSbom): was der Befehl vom Host verlangt und
/// bekommt; erfüllt vom Host-Adapter Adapters.Lsp.Sbom.</summary>
/// <remarks>
/// Contract des Befehls atlas.server.sbom (#3617, Lsp.ProjectSbom): was der Befehl vom Host verlangt und bekommt. Der
/// Host-Adapter (Adapters.Lsp.Sbom) erfüllt ihn, der Befehl (Lsp.ProjectSbom) ruft ihn; beide kennen nur diese Typen.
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
