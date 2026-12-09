unit Atlas.Common.Sbom.Contract;

// Contract des Platform-Features Sbom (#3613): Software Bill of Materials eines Delphi-Projekts. Die Stückliste
// entsteht aus der uses-Hülle des Projekts (Quelltexte, Projektoptionen, bedingte Symbole der gewählten
// Konfiguration und Plattform) und wird optional mit der detaillierten Map-Datei des Linkers abgeglichen.
// Komponenten bilden sich nach dem Fundort der Units: Installation je Bibliotheksgruppe, Bibliothekspfad je
// Bibliothekswurzel, Projektgruppe je Package; dazu kommen die Laufzeitdateien (RuntimeFiles, #573).
// Der Dateizugriff kommt vom Host (ISbomFiles), damit alles ohne Platte und ohne Windows testbar bleibt.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.RuntimeFiles.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Ausgabeformat der Stückliste.</summary>
  TSbomFormat = (CycloneDx, Spdx);

  /// <summary>Fundort einer Unit; bestimmt die Komponente. Unknown: ohne Datei und ohne bekannten Namensraum.</summary>
  TSbomUnitOrigin = (Unknown, Installation, Library_, GroupProject, Project);

  /// <summary>Ergebnis des Abgleichs einer Unit mit der Map-Datei.</summary>
  TSbomUnitLink = (NotChecked, Linked, NotLinked, MapOnly);

  /// <summary>Stand der Map-Datei beim Abgleich.</summary>
  TSbomMapState = (NotUsed, Reconciled, Stale, NotFound, Unreadable);

  /// <summary>Art einer Komponente der Stückliste; Application und Package nur für das Projekt selbst.</summary>
  TSbomComponentKind = (Application, Package, Installation, Library_, GroupPackage, RuntimePackage, RuntimeLibrary);

  /// <summary>Rückruf je Zeile einer Textdatei; False beendet das Lesen.</summary>
  TSbomLineVisitor = reference to function(const ALine: string): Boolean;

  /// <summary>Dateizugriff der Stückliste: die Laufzeitdateien (Auflisten, Bytes, SHA-256) und das Lesen von
  /// Quelltexten und Map-Dateien.</summary>
  ISbomFiles = interface(IRuntimeFileSystem)
    ['{6D1B8E52-3A47-4C09-B5F0-81C7E4A92D36}']
    function FolderExists(const AFolder: string): Boolean;
    /// <summary>Inhalt als Text (Kodierung wie im Editor); False, wenn die Datei fehlt oder sich nicht lesen
    /// lässt.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Ruft AVisitor je Zeile auf (große Map-Dateien nicht als Ganzes lesen); False, wenn die Datei sich
    /// nicht lesen lässt.</summary>
    function ReadLines(const AFileName: string; const AVisitor: TSbomLineVisitor): Boolean;
    /// <summary>Zeitpunkt der letzten Änderung (UTC); False, wenn die Datei fehlt.</summary>
    function FileStamp(const AFileName: string; out AStamp: TDateTime): Boolean;
  end;

  /// <summary>Eine Unit der uses-Hülle.</summary>
  TSbomUnit = record
    /// <summary>Name wie die Datei ihn trägt (System.SysUtils), ohne Datei der Name aus der uses-Liste.</summary>
    Name: string;
    /// <summary>Gefundene Quelldatei; '' ohne.</summary>
    FileName: string;
    Origin: TSbomUnitOrigin;
    Link: TSbomUnitLink;
    /// <summary>Bibliotheksgruppe der Installation (Delphi RTL, Delphi VCL …; Origin = Installation); sonst ''.
    /// </summary>
    Group: string;
    /// <summary>Projekt der Projektgruppe, zu dem die Unit gehört (Origin = GroupProject); sonst ''.</summary>
    GroupProject: string;
    /// <summary>Wurzel der Bibliothek (Origin = Library_); '' = nicht bestimmt, Roots.Merge bildet sie.</summary>
    Root: string;
  end;

  /// <summary>Eine Komponente der Stückliste.</summary>
  TSbomComponent = record
    /// <summary>Stabile Kennung innerhalb des Dokuments (bom-ref).</summary>
    Ref: string;
    Kind: TSbomComponentKind;
    Name: string;
    /// <summary>'' = unbekannt.</summary>
    Version: string;
    Supplier: string;
    /// <summary>SPDX-Kennung der Lizenz; '' = unbekannt oder keine Kennung (siehe LicenseName).</summary>
    LicenseId: string;
    /// <summary>Name der Lizenz, wo es keine SPDX-Kennung gibt (Embarcadero EULA).</summary>
    LicenseName: string;
    /// <summary>Quelle der Angaben und Hinweise, was fehlt ("version unknown"), in fester Reihenfolge.</summary>
    Notes: TArray<string>;
    /// <summary>Datei der Komponente (Laufzeitdateien); '' ohne.</summary>
    FileName: string;
    Sha256: string;
    /// <summary>Ordner der Bibliothekswurzel; '' sonst.</summary>
    Folder: string;
    /// <summary>Zahl der Units der Komponente (atlas:units); 0 bei Dateien.</summary>
    UnitCount: Integer;
    /// <summary>Warum die Datei gebraucht wird (atlas:reason).</summary>
    Reason: string;
    /// <summary>Kennungen der Komponenten, von denen diese abhängt (dependencies).</summary>
    DependsOn: TArray<string>;
  end;

  /// <summary>Eingaben für die Stückliste eines Projekts. Alle Pfade sind absolut.</summary>
  TSbomInputs = record
    /// <summary>Das ausgewertete Projekt mit Konfiguration und Plattform (TDprojReader).</summary>
    Project: TProjectInfo;
    /// <summary>Bedingte Symbole für die uses-Hülle: Projekt, Compiler und Plattform (TIndexProjectFiles.Defines).
    /// </summary>
    Defines: TArray<string>;
    /// <summary>Bedingte Symbole für Units der Installation: nur Compiler und Plattform, ohne die des Projekts
    /// (TIndexProjectFiles.LibraryDefines).</summary>
    LibraryDefines: TArray<string>;
    LibraryPaths: TArray<string>;
    /// <summary>Wurzel der Delphi-Installation ($(BDS)); '' ohne Installation.</summary>
    BdsRoot: string;
    /// <summary>BDS-Version der Installation, z. B. "37.0"; '' ohne.</summary>
    BdsVersion: string;
    /// <summary>Die anderen Projekte der Projektgruppe (.dproj), ausgewertet mit derselben Konfiguration und
    /// Plattform.</summary>
    GroupProjects: TArray<TProjectInfo>;
    /// <summary>Gewünschte Map-Datei; '' = neben der exe suchen.</summary>
    MapFile: string;
    Files: ISbomFiles;
    /// <summary>Name und Version des erzeugenden Werkzeugs (metadata.tools).</summary>
    ToolName: string;
    ToolVersion: string;
    /// <summary>Zeitpunkt der Erzeugung (UTC); der einzige Zeitstempel im Ergebnis.</summary>
    Timestamp: TDateTime;
  end;

  /// <summary>Die fertige Stückliste, unabhängig vom Ausgabeformat.</summary>
  TSbomDocument = record
    /// <summary>Das Programm bzw. Package selbst (metadata.component).</summary>
    Root: TSbomComponent;
    /// <summary>Komponenten in fester Reihenfolge: Installation, Bibliotheken, Projektgruppe, Laufzeitdateien.
    /// </summary>
    Components: TArray<TSbomComponent>;
    /// <summary>Alle Units der Hülle, nach Namen sortiert.</summary>
    Units: TArray<TSbomUnit>;
    Config: string;
    Platform: string;
    /// <summary>Units, die weder im Quelltext noch in der Installation zu finden waren.</summary>
    UnresolvedUnits: TArray<string>;
    MapState: TSbomMapState;
    MapFile: string;
    /// <summary>Änderungszeit der Map-Datei (UTC); 0 ohne.</summary>
    MapStamp: TDateTime;
    /// <summary>Zahl der Units nur in der Map bzw. nur im Index (Abgleich).</summary>
    MapOnlyUnits: Integer;
    NotLinkedUnits: Integer;
    ToolName: string;
    ToolVersion: string;
    Timestamp: TDateTime;
  end;

implementation

end.
