/// <summary>Vertrag von „Laufzeitdateien ermitteln“ zwischen Kern und IDE-Seite: Bericht, Kopierplan, Logik und
/// Dienste.</summary>
/// <remarks>
/// „Laufzeitdateien ermitteln“ (#573): Vertrag zwischen dem Kern (Atlas.IDE.Build.RuntimeFiles.Providers.View: Antwort
/// lesen, Argumente bauen, Liste und Kopierplan) und der IDE-Seite (Hosting). Welche Dateien ein Programm zur Laufzeit
/// braucht und wo sie liegen, ermittelt der Server (atlas.server.runtimeFiles); das Plugin liest nur die Antwort.
/// </remarks>
unit Atlas.IDE.Build.RuntimeFiles.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wo die Datei auf diesem Rechner liegt; NotFound = nirgends.</summary>
  TAtlasRuntimeLocation = (NotFound, ProgramFolder, SystemFolder, SearchPath, Installation);
  {$SCOPEDENUMS OFF}

  TAtlasRuntimeFile = record
    Name: string;
    /// <summary>'package' oder 'library'.</summary>
    Kind: string;
    Reason: string;
    /// <summary>Gefundener Pfad; '' bei NotFound.</summary>
    FilePath: string;
    Location: TAtlasRuntimeLocation;
    Version: string;
    /// <summary>Darf „neben die exe kopieren“ sie anbieten (liegt nicht schon beim Programm oder im System)?
    /// </summary>
    CanCopy: Boolean;
  end;

  TAtlasRuntimeReport = record
    Project: string;
    Config: string;
    Platform: string;
    /// <summary>Ordner der exe; dorthin kopiert „neben die exe kopieren“.</summary>
    ExeFolder: string;
    /// <summary>Fehler beim Lesen einer eigenen Tabelle (atlas-runtimefiles.json); '' ohne.</summary>
    TableError: string;
    Files: TArray<TAtlasRuntimeFile>;
  end;

  /// <summary>Eine Kopie, die „neben die exe kopieren“ vorschlägt.</summary>
  TAtlasRuntimeCopy = record
    Source: string;
    Destination: string;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasRuntimeFilesRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Aktives Projekt mit Konfiguration und Plattform; Project = '' ohne.</summary>
  TAtlasRuntimeFilesTarget = reference to procedure(out AProject, AConfig, APlatform: string);

  /// <summary>Meldet nach einem erfolgreichen Release-Build, welche Laufzeitdateien fehlen.</summary>
  TAtlasRuntimeFilesAfterRelease = reference to procedure(const AProject, AConfig, APlatform: string);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasRuntimeFilesLogic = interface
    ['{E5FA573E-8596-4974-8EE2-5ECE9DD96EBF}']
    /// <summary>Liest die Antwort AText in AReport; False bei ungültigem JSON.</summary>
    function Read(const AText: string; out AReport: TAtlasRuntimeReport): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei, Konfiguration, Plattform.</summary>
    function Arguments(const AProject, AConfig, APlatform: string): string;
    /// <summary>Was „neben die exe kopieren“ kopieren würde: Dateien mit CanCopy, die dort noch nicht liegen.
    /// </summary>
    function Copies(const AReport: TAtlasRuntimeReport;
      const AExists: TFunc<string, Boolean>): TArray<TAtlasRuntimeCopy>;
    /// <summary>Eine Zeile je Datei (Name, Ort, Pfad, Grund) für die Zwischenablage.</summary>
    function ListText(const AReport: TAtlasRuntimeReport): string;
    /// <summary>Zählt die Dateien in AReport, die fehlen (AMissing) und die im Installationsordner liegen
    /// (AInstallation).</summary>
    procedure Counts(const AReport: TAtlasRuntimeReport; out AMissing, AInstallation: Integer);
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasRuntimeFilesServices = record
    Logic: IAtlasRuntimeFilesLogic;
    Run: TAtlasRuntimeFilesRun;
    Target: TAtlasRuntimeFilesTarget;
    /// <summary>Datei kopieren (ohne Überschreiben); False bei Fehler.</summary>
    Copy: TFunc<string, string, Boolean>;
    Exists: TFunc<string, Boolean>;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
