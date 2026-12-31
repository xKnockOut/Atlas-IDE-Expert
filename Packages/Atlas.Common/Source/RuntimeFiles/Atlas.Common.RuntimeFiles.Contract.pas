/// <summary>Contract des Framework-Features RuntimeFiles (#573, #3613): Laufzeitdateien eines Programms und der
/// Dateizugriff dafür.</summary>
/// <remarks>
/// Contract des Framework-Features RuntimeFiles (#573, #3613): Dateien, die ein Programm zur Laufzeit neben sich
/// braucht (Laufzeit-Packages, DLLs), und der Dateizugriff, über den sie ermittelt werden. Die SBOM (#3613) und das
/// Plugin (#573) teilen sich diese Ermittlung; der Dateizugriff kommt vom Host, damit sie ohne Platte testbar
/// bleibt.</remarks>
unit Atlas.Common.RuntimeFiles.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Laufzeitdatei: Laufzeit-Package (.bpl) oder Bibliothek (.dll).</summary>
  TRuntimeFileKind = (Package, Library_);

  /// <summary>Fundort einer Laufzeitdatei auf diesem Rechner, in der Suchreihenfolge von Windows (#573): Ordner des
  /// Programms, System, Suchpfad (PATH); Installation: nur im Ordner der Delphi-Installation, dort liegt sie beim
  /// Kunden nicht.</summary>
  TRuntimeLocation = (NotFound, ProgramFolder, SystemFolder, SearchPath, Installation);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Bibliothek, die eine Unit zur Laufzeit lädt: external-Deklaration mit festem Namen oder
  /// LoadLibrary mit Stringliteral.</summary>
  TDeclaredLibrary = record
    /// <summary>Dateiname ohne Pfad, wie im Quelltext; ".dll" ergänzt, wenn er ohne Endung steht.</summary>
    Name: string;
    UnitName: string;
    /// <summary>"external" oder Name der aufgerufenen Routine (LoadLibrary, SafeLoadLibrary).</summary>
    Declaration: string;
    /// <summary>Zeile der Deklaration, ab 1.</summary>
    Line: Integer;
  end;

  /// <summary>Version und Herkunft laut Versionsressource einer PE-Datei (.dll, .bpl, .exe).</summary>
  TRuntimeVersion = record
    /// <summary>Die Datei enthält eine lesbare Versionsressource.</summary>
    Valid: Boolean;
    /// <summary>FileVersion der Zeichenfolgentabelle, sonst die feste Dateiversion (z. B. "1.0.2.21").</summary>
    FileVersion: string;
    ProductVersion: string;
    CompanyName: string;
    ProductName: string;
    FileDescription: string;
  end;

  /// <summary>Eine Laufzeitdatei mit Grund, Fundort und den Angaben aus ihrer Datei.</summary>
  TRuntimeFile = record
    /// <summary>Dateiname ohne Pfad.</summary>
    Name: string;
    Kind: TRuntimeFileKind;
    /// <summary>Warum die Datei gebraucht wird: Unit und Deklaration, "next to the exe" oder das Package.</summary>
    Reason: string;
    /// <summary>Unit, deren Deklaration die Datei lädt; '' ohne (neben der exe gefunden, Packages).</summary>
    LoadedBy: string;
    /// <summary>Gefundener Pfad; '' = nicht gefunden.</summary>
    FileName: string;
    Version: string;
    Supplier: string;
    ProductName: string;
    /// <summary>SHA-256 des Inhalts in Kleinbuchstaben; '' ohne Datei.</summary>
    Sha256: string;
  end;

  /// <summary>Ordner, in denen Windows nach einer Laufzeitdatei sucht (#573); der Host füllt sie für die Plattform des
  /// Programms.</summary>
  TRuntimeSearch = record
    /// <summary>Ordner der exe (Ausgabeordner); '' ohne.</summary>
    ProgramFolder: string;
    /// <summary>Systemordner (System32 bzw. SysWOW64, Windows) in der Reihenfolge der Suche.</summary>
    SystemFolders: TArray<string>;
    /// <summary>Ordner aus der Umgebungsvariablen PATH in ihrer Reihenfolge.</summary>
    PathFolders: TArray<string>;
    /// <summary>Wurzel der Delphi-Installation; Dateien darunter gelten als nur dort vorhanden; '' ohne.</summary>
    InstallationRoot: string;
    /// <summary>Ordner der Installation mit Laufzeit-Packages (bin, bin64), auch wenn PATH sie nicht nennt.</summary>
    InstallationFolders: TArray<string>;
  end;

  /// <summary>Begleitdatei einer Unit (#573): wer die Unit einbindet, braucht die Dateien neben der exe.</summary>
  TRuntimeCompanion = record
    /// <summary>Name der Unit; mit * am Ende ein Namensraum (FireDAC.Phys.MySQL*).</summary>
    UnitName: string;
    /// <summary>Unit, die die Datei überflüssig macht (MidasLib für midas.dll); '' ohne.</summary>
    UnlessUnit: string;
    Files: TArray<string>;
    /// <summary>Win32 oder Win64; '' = beide.</summary>
    Platform: string;
    Reason: string;
  end;

  /// <summary>Eine Laufzeitdatei mit Fundort auf diesem Rechner.</summary>
  TRuntimeReportItem = record
    Info: TRuntimeFile;
    Location: TRuntimeLocation;
    /// <summary>Die Datei darf neben die exe kopiert werden: gefunden, nicht dort und keine Systemdatei.</summary>
    CanCopy: Boolean;
  end;

  /// <summary>Dateizugriff für die Ermittlung der Laufzeitdateien; der Host liefert die Umsetzung.</summary>
  IRuntimeFileSystem = interface
    ['{CF7D5EE1-5318-45CD-A58F-00295D08B492}']
    /// <summary>True, wenn die Datei AFileName (vollständiger Pfad) existiert.</summary>
    function FileExists(const AFileName: string): Boolean;
    /// <summary>Dateien (vollständige Pfade) in AFolder, die AMask erfüllen (z. B. "*.dll"), nach Namen sortiert;
    /// leer, wenn der Ordner fehlt.</summary>
    function ListFiles(const AFolder, AMask: string): TArray<string>;
    /// <summary>Inhalt der Datei; False, wenn sie sich nicht lesen lässt.</summary>
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    /// <summary>SHA-256 des Inhalts in Kleinbuchstaben; '' ohne lesbare Datei.</summary>
    function Sha256(const AFileName: string): string;
  end;

implementation

end.
