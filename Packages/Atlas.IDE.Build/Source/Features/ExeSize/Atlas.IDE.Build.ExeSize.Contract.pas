/// <summary>Vertrag von „Größe der exe nach Units“ zwischen Kern und IDE-Seite: Bericht, Änderungen, Zeilen, Logik und
/// Dienste.</summary>
/// <remarks>
/// „Größe der exe nach Units“ (#559): Vertrag zwischen dem Kern (Atlas.IDE.Build.ExeSize.View: Antwort lesen,
/// Argumente bauen, Vergleich mit dem letzten Build, Liste) und der IDE-Seite (Hosting). Die Größen je Unit liest der
/// Server aus der detaillierten Map-Datei (atlas.server.exeSize); das Plugin liest nur die Antwort.</remarks>
unit Atlas.IDE.Build.ExeSize.Contract;

interface

uses
  System.SysUtils;

type
  TAtlasExeSizeUnit = record
    Name: string;
    /// <summary>'project', 'library', 'installation' oder 'unknown'.</summary>
    Origin: string;
    Code: Int64;
    Data: Int64;
    Bss: Int64;
    Tls: Int64;
    Total: Int64;
    /// <summary>Unter der Schwelle: wahrscheinlich nur wegen eines uses-Eintrags im Programm.</summary>
    Small: Boolean;
    /// <summary>Klein und mit initialization-Abschnitt: wohl nur wegen dessen Wirkung eingebunden.</summary>
    InitOnly: Boolean;
  end;

  /// <summary>Summe je Herkunft.</summary>
  TAtlasExeSizeGroup = record
    Origin: string;
    Units: Integer;
    Total: Int64;
  end;

  TAtlasExeSizeReport = record
    Project: string;
    Config: string;
    Platform: string;
    /// <summary>'ok', 'noMap', 'notDetailed' oder 'unreadable'.</summary>
    State: string;
    /// <summary>Die Map-Datei ist älter als der Quelltext des Projekts.</summary>
    Stale: Boolean;
    MapFile: string;
    Total: Int64;
    Threshold: Int64;
    Groups: TArray<TAtlasExeSizeGroup>;
    /// <summary>Absteigend nach Größe.</summary>
    Units: TArray<TAtlasExeSizeUnit>;
  end;

  /// <summary>Änderung einer Unit gegenüber dem letzten Build; Before = 0: neu, Now = 0: entfallen.</summary>
  TAtlasExeSizeChange = record
    Name: string;
    Before: Int64;
    Now: Int64;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasExeSizeRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Aktives Projekt mit Konfiguration und Plattform; Project = '' ohne.</summary>
  TAtlasExeSizeTarget = reference to procedure(out AProject, AConfig, APlatform: string);

  TAtlasExeSizeRead = reference to function(const AText: string; out AReport: TAtlasExeSizeReport): Boolean;
  TAtlasExeSizeArguments = reference to function(const AProject, AConfig, APlatform: string): string;
  /// <summary>Änderungen gegenüber dem vorigen Stand, die größte Zunahme zuerst.</summary>
  TAtlasExeSizeCompare = reference to function(const APrevious, ACurrent: TAtlasExeSizeReport):
    TArray<TAtlasExeSizeChange>;
  /// <summary>Gleiche Größen (dann ist es derselbe Build, nicht der nächste)?</summary>
  TAtlasExeSizeSame = reference to function(const ALeft, ARight: TAtlasExeSizeReport): Boolean;
  TAtlasExeSizeListText = reference to function(const AReport: TAtlasExeSizeReport;
    const AChanges: TArray<TAtlasExeSizeChange>): string;

  /// <summary>Größe lesbar (KB oder MB) bzw. mit Vorzeichen für die Änderung.</summary>
  TAtlasExeSizeText = reference to function(ABytes: Int64): string;

  /// <summary>Eine Zeile der Liste im Dialog, wie sie angezeigt wird; Index ist die Stelle in Report.Units.
  /// </summary>
  TAtlasExeSizeRow = record
    Index: Integer;
    Name: string;
    Size: Int64;
    Origin: string;
    Note: string;
    Change: string;
  end;

  /// <summary>Zeilen nach Spalte AColumn (Spalten wie im Dialog: 0 Unit, 1 Size, 2 Origin, 3 Note, 4 Change),
  /// bei Gleichstand nach Unit aufsteigend; liefert eine sortierte Kopie.</summary>
  TAtlasExeSizeSort = reference to function(const ARows: TArray<TAtlasExeSizeRow>; AColumn: Integer;
    ADescending: Boolean): TArray<TAtlasExeSizeRow>;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  TAtlasExeSizeLogic = record
    Read: TAtlasExeSizeRead;
    Arguments: TAtlasExeSizeArguments;
    Compare: TAtlasExeSizeCompare;
    Same: TAtlasExeSizeSame;
    ListText: TAtlasExeSizeListText;
    SizeText: TAtlasExeSizeText;
    DeltaText: TAtlasExeSizeText;
    SortRows: TAtlasExeSizeSort;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasExeSizeServices = record
    Logic: TAtlasExeSizeLogic;
    Run: TAtlasExeSizeRun;
    Target: TAtlasExeSizeTarget;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
