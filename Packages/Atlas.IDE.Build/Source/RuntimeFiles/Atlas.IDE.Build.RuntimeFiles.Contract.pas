/// <summary>Vertrag von „Laufzeitdateien ermitteln“ zwischen Kern und IDE-Seite: Bericht, Kopierplan, Logik und
/// Dienste.</summary>
/// <remarks>
/// „Laufzeitdateien ermitteln“ (#573): Vertrag zwischen dem Kern (Atlas.IDE.Build.RuntimeFiles.View: Antwort lesen,
/// Argumente bauen, Liste und Kopierplan) und der IDE-Seite (Hosting). Welche Dateien ein Programm zur Laufzeit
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

  TAtlasRuntimeFilesRead = reference to function(const AText: string; out AReport: TAtlasRuntimeReport): Boolean;
  TAtlasRuntimeFilesArguments = reference to function(const AProject, AConfig, APlatform: string): string;
  TAtlasRuntimeFilesCopies = reference to function(const AReport: TAtlasRuntimeReport;
    const AExists: TFunc<string, Boolean>): TArray<TAtlasRuntimeCopy>;
  TAtlasRuntimeFilesListText = reference to function(const AReport: TAtlasRuntimeReport): string;
  /// <summary>Zahl der Dateien, die nirgends liegen (NotFound) und der Dateien, die nur in der Installation
  /// liegen.</summary>
  TAtlasRuntimeFilesCounts = reference to procedure(const AReport: TAtlasRuntimeReport; out AMissing,
    AInstallation: Integer);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  TAtlasRuntimeFilesLogic = record
    Read: TAtlasRuntimeFilesRead;
    Arguments: TAtlasRuntimeFilesArguments;
    Copies: TAtlasRuntimeFilesCopies;
    ListText: TAtlasRuntimeFilesListText;
    Counts: TAtlasRuntimeFilesCounts;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasRuntimeFilesServices = record
    Logic: TAtlasRuntimeFilesLogic;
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
