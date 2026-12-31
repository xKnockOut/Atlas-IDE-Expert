/// <summary>Vertrag von „Größe der exe nach Units“ zwischen Kern und IDE-Seite: Bericht, Änderungen, Zeilen, Logik und
/// Dienste.</summary>
/// <remarks>
/// „Größe der exe nach Units“ (#559): Vertrag zwischen dem Kern (Atlas.IDE.Build.ExeSize.Providers.View: Antwort lesen,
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

  /// <summary>Meldet nach einem erfolgreichen Build die Größe des Programms.</summary>
  TAtlasExeSizeAfterBuild = reference to procedure(const AProject, AConfig, APlatform: string);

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

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasExeSizeLogic = interface
    ['{FABDE8CD-75BC-4114-82CA-D4647034B0A6}']
    /// <summary>Liest die Antwort AText in AReport; False bei ungültigem JSON.</summary>
    function Read(const AText: string; out AReport: TAtlasExeSizeReport): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei, Konfiguration, Plattform.</summary>
    function Arguments(const AProject, AConfig, APlatform: string): string;
    /// <summary>Änderungen je Unit gegenüber APrevious, die größte Zunahme zuerst; unveränderte Units fehlen.
    /// </summary>
    function Compare(const APrevious, ACurrent: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>;
    /// <summary>Haben beide dieselben Größen (Summe und Zahl der Units)?</summary>
    function Same(const ALeft, ARight: TAtlasExeSizeReport): Boolean;
    /// <summary>Eine Zeile je Unit (Name, Größe, Herkunft, Änderung) für die Zwischenablage.</summary>
    function ListText(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>): string;
    /// <summary>Größe lesbar: unter 1 MB in KB, sonst in MB mit einer Nachkommastelle.</summary>
    function SizeText(ABytes: Int64): string;
    /// <summary>Mit Vorzeichen: „+1,2 MB“, „-40 KB“.</summary>
    function DeltaText(ADelta: Int64): string;
    /// <summary>Zeilen nach Spalte AColumn (0 Unit, 1 Size nach Bytes, 2 Origin, 3 Note, 4 Change; Text ohne
    /// Groß-/Kleinschreibung), bei Gleichstand nach Unit aufsteigend und zuletzt nach Index. Sortierte Kopie.
    /// </summary>
    function SortRows(const ARows: TArray<TAtlasExeSizeRow>; AColumn: Integer;
      ADescending: Boolean): TArray<TAtlasExeSizeRow>;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasExeSizeServices = record
    Logic: IAtlasExeSizeLogic;
    Run: TAtlasExeSizeRun;
    Target: TAtlasExeSizeTarget;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
