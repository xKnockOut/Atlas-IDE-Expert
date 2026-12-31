/// <summary>Vertrag der Stückliste im Release-Build: Ziel, Antwort des Servers und seine Abfrage.</summary>
/// <remarks>Ziel und Antwort des Serverbefehls atlas.server.sbom (#3617). Die Abfrage setzt
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.Sbom um; wann gefragt und geschrieben wird, bestimmt die Shell
/// (Atlas.IDE.BuildPipeline.Shell.Sbom), was ein Befund bedeutet, der Release-Wächter.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Sbom;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Antwort des Servers auf atlas.server.sbom.</summary>
  TAtlasSbomAnswer = record
    /// <summary>Format mit Version, z. B. „CycloneDX 1.6“.</summary>
    Format: string;
    Components: Integer;
    /// <summary>Zieldatei der Stückliste (neben der exe).</summary>
    FileName: string;
    Written: Boolean;
    Problems: TArray<TAtlasReleaseSbomProblem>;
  end;

  /// <summary>Ziel der Abfrage: Projekt (.dproj), Konfiguration, Plattform und Format (cyclonedx oder spdx).</summary>
  TAtlasSbomTarget = record
    Project: string;
    Configuration: string;
    Platform: string;
    Format: string;
  end;

  /// <summary>Abfrage der Stückliste beim laufenden Server.</summary>
  IAtlasSbomServer = interface
    ['{DB4AB6FA-E5CB-4ECF-8AB6-958B00E5506C}']
    /// <summary>Argumente des Befehls als JSON-Text; AWrite schreibt die Datei neben die exe.</summary>
    function ArgumentsJson(const ATarget: TAtlasSbomTarget; AWrite: Boolean): string;
    /// <summary>Liest den JSON-Text einer asynchronen Antwort; False, wenn sie sich nicht lesen lässt.</summary>
    function AnswerOfText(const AText: string; out AResult: TAtlasSbomAnswer): Boolean;
    /// <summary>Befunde für den Release-Wächter: die des Servers; ohne brauchbare Antwort der Hinweis NotChecked,
    /// damit eine ausgefallene Prüfung nicht wie eine saubere Stückliste aussieht.</summary>
    function Problems(const ATarget: TAtlasSbomTarget): TArray<TAtlasReleaseSbomProblem>;
  end;

implementation

end.
