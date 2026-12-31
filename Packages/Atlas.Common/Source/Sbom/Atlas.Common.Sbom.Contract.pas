/// <summary>Contract des Framework-Features Sbom (#3613): Werte und Host-Schnittstellen der Stückliste eines
/// Delphi-Projekts.</summary>
/// <remarks>
/// Contract des Framework-Features Sbom (#3613): Software Bill of Materials eines Delphi-Projekts. Die Stückliste
/// entsteht aus der uses-Hülle des Projekts (Quelltexte, Projektoptionen, bedingte Symbole der gewählten
/// Konfiguration und Plattform) und wird optional mit der detaillierten Map-Datei des Linkers abgeglichen.
/// Komponenten bilden sich nach dem Fundort der Units: Installation je Bibliotheksgruppe, Bibliothekspfad je
/// Bibliothekswurzel, Projektgruppe je Package; dazu kommen die Laufzeitdateien (RuntimeFiles, #573).
/// Der Dateizugriff kommt vom Host (ISbomFiles), damit alles ohne Platte und ohne Windows testbar bleibt.</remarks>
unit Atlas.Common.Sbom.Contract;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.RuntimeFiles.Contract;

{$SCOPEDENUMS ON}

const
  /// <summary>Vorgabe von sbom.vulnerabilityCacheHours (#3616): eine Abfrage am Tag je Bibliothek.</summary>
  cDefaultVulnerabilityCacheHours = 24;

type
  /// <summary>Eintrag aus sbom.components (#3614): Angaben zu einer Bibliothek, die der Erkennung vorgehen.</summary>
  TSbomComponentSetting = record
    /// <summary>Maske auf den Ordner der Bibliothek wie ein Glob (* ohne Trenner, ** über Ordner, ? ein Zeichen), "/"
    /// wie "\", ohne Groß-/Kleinschreibung; Makros wie $(BDSCatalogRepository) löst der Host vorher auf.</summary>
    Match: string;
    Name: string;
    /// <summary>'' = nicht angegeben (die Erkennung gilt).</summary>
    Version: string;
    /// <summary>SPDX-Ausdruck in der Schreibweise der SPDX-Liste (MIT, MPL-1.1 OR LGPL-2.1-or-later); '' = nicht
    /// angegeben.</summary>
    License: string;
    Supplier: string;
    /// <summary>Package-URL (pkg:github/pyscripter/synedit@2.1.6); '' = nicht angegeben.</summary>
    Purl: string;
  end;

  /// <summary>Datenbank für den Abgleich der Stückliste mit bekannten Schwachstellen (sbom.vulnerabilities, #3616): Off
  /// (Vorgabe) = kein Netzzugriff, Osv = OSV.dev.</summary>
  TSbomVulnerabilitySource = (Off, Osv);

  /// <summary>Eintrag aus sbom.knownLibraries (#3616): Git-Repository und Tag einer mitgelieferten DLL, die Atlas
  /// nicht selbst kennt.</summary>
  TSbomKnownLibrarySetting = record
  public const
    /// <summary>Platzhalter in Tag: die Dateiversion ohne Build (3.45.1; mit, wenn der Build nicht 0 ist) und ihre
    /// vier Stellen.</summary>
    cVersion = '{version}';
    cMajor = '{major}';
    cMinor = '{minor}';
    cPatch = '{patch}';
    cBuild = '{build}';
  public
    /// <summary>Dateiname ohne Ordner, auch als Maske (* und ?), ohne Groß-/Kleinschreibung (zlib1.dll).</summary>
    FileMask: string;
    /// <summary>Name des Produkts für Meldungen (zlib).</summary>
    Product: string;
    /// <summary>Adresse des Git-Repositorys (https://github.com/madler/zlib).</summary>
    Repository: string;
    /// <summary>Tag der Fassung mit Platzhaltern aus der Dateiversion: {version}, {major}, {minor}, {patch}, {build}
    /// (v{version}).</summary>
    Tag: string;
    /// <summary>Tag nennt mindestens einen Platzhalter und keinen unbekannten.</summary>
    function HasValidTag: Boolean;
  end;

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
    /// <summary>True, wenn der Ordner existiert; Grundlage für die Kennzeichen von Bibliothekswurzeln (.git,
    /// .svn).</summary>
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

  /// <summary>Hinweise einer Komponente (TSbomComponent.Notes): Was fehlt und woher die Angaben kommen. Sie stehen
  /// in der Stückliste (atlas:note) und sind Daten, deshalb englisch.</summary>
  TSbomNotes = record
  public const
    cVersionUnknown = 'version unknown';
    cLicenseUnknown = 'license unknown';
    cFileNotFound = 'file not found';
    cVersionFromTag = 'version from git tag';
    cVersionFromCommit = 'version from git commit';
    /// <summary>Angaben aus sbom.components in atlas.json.</summary>
    cFromSettings = 'details from sbom.components';
    /// <summary>Vorder- und Hinterteil von cLicenseFromFile.</summary>
    cLicenseFromFilePrefix = 'license from ';
    cLicenseFromFileSuffix = ' (text match)';
    /// <summary>Format: license from LICENSE (text match).</summary>
    cLicenseFromFile = cLicenseFromFilePrefix + '%s' + cLicenseFromFileSuffix;
    /// <summary>Format: Dateien mit "Name: Kennung", z. B. LICENSE: MPL-2.0; COPYING: GPL-2.0-only.</summary>
    cSeveralLicenses = 'several license files, no choice made (%s)';
    /// <summary>Format: Namen der Lizenzdateien, deren Text keiner bekannten Lizenz entspricht.</summary>
    cLicenseNotRecognised = 'license text not recognised (%s)';
    /// <summary>Name der Datei, aus der die Lizenz erkannt wurde (cLicenseFromFile); '' ohne so einen Hinweis.
    /// </summary>
    class function LicenseFileOf(const ANotes: TArray<string>): string; static;
  end;

  /// <summary>Stand einer Arbeitskopie (nur lesen): wo der ausgecheckte Stand einer Bibliothek herkommt.</summary>
  TSbomRepositoryState = record
    /// <summary>Tag, der genau auf dem ausgecheckten Commit liegt (git describe --tags --exact-match); '' ohne.
    /// </summary>
    Tag: string;
    /// <summary>Der ausgecheckte Commit (volle Kennung); '' ohne.</summary>
    Commit: string;
  end;

  /// <summary>Zugriff auf die Versionsverwaltung für die Version der Bibliotheken (#3614). Jeder Aufruf kann einen
  /// Prozess starten.</summary>
  ISbomRepository = interface
    ['{B4E27A91-0C5D-4F38-9A6E-2D81C7F40B53}']
    /// <summary>Stand der Arbeitskopie, in der AFolder liegt; False ohne Arbeitskopie (ZIP, GetIt) oder wenn sich
    /// der Stand nicht lesen lässt.</summary>
    function StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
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
    /// <summary>Einträge der uses-Listen (ohne requires) aus dem Quelltext, wie die Hülle sie gelesen hat (aktive
    /// Zweige); gilt nur mit UsesKnown (#3618: Atlas.Common.Sbom.Usage liest die Datei dann nicht noch einmal).
    /// </summary>
    UsedUnits: TArray<string>;
    UsesKnown: Boolean;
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
    /// <summary>SPDX-Kennung oder -Ausdruck der Lizenz (MIT, MPL-1.1 OR LGPL-2.1-or-later); '' = unbekannt oder keine
    /// Kennung (siehe LicenseName).</summary>
    LicenseId: string;
    /// <summary>Name der Lizenz, wo es keine SPDX-Kennung gibt (Embarcadero EULA).</summary>
    LicenseName: string;
    /// <summary>Package-URL (pkg:github/pyscripter/synedit@2.1.6) aus sbom.components; '' ohne.</summary>
    Purl: string;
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
    /// <summary>Unit, die die Datei lädt (Laufzeitdateien, #3616); '' ohne.</summary>
    LoadedBy: string;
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
    /// <summary>Versionsverwaltung für die Version der Bibliotheken; nil = keine Version aus Git.</summary>
    Repository: ISbomRepository;
    /// <summary>Angaben je Bibliothek aus sbom.components (#3614), Projekt vor global; sie gehen der Erkennung vor.
    /// Die Masken sind schon ohne Makros.</summary>
    Settings: TArray<TSbomComponentSetting>;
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

  /// <summary>Art eines Befunds an der Stückliste (#3617): an einer Bibliothek; Vulnerability = eine Komponente mit
  /// bekannten Schwachstellen oder ohne Updates (#3616), VulnerabilitiesUnchecked = der Abgleich bekam keine Antwort
  /// oder nur eine alte aus dem Zwischenspeicher.</summary>
  TSbomProblemKind = (VersionMissing, LicenseMissing, LicenseDenied, LicenseReview, Vulnerability,
    VulnerabilitiesUnchecked);

  /// <summary>Ein Befund an der Stückliste (#3617): Bibliothek ohne Version oder Lizenz, eine verbotene Lizenz oder
  /// eine zur Prüfung (sbom.licenses.deny und .review), eine Komponente mit bekannten Schwachstellen (#3616).
  /// </summary>
  TSbomProblem = record
    Kind: TSbomProblemKind;
    /// <summary>Name der Komponente in der Stückliste; '' bei VulnerabilitiesUnchecked.</summary>
    Component: string;
    /// <summary>Unit, die die Laufzeitdatei lädt (bei Vulnerability); '' sonst.</summary>
    LoadedBy: string;
    /// <summary>Bei Vulnerability die ganze Meldung, bei VulnerabilitiesUnchecked der Grund; '' sonst.</summary>
    Detail: string;
    /// <summary>Wurzelordner der Bibliothek (absolut).</summary>
    Folder: string;
    /// <summary>Lizenzausdruck der Bibliothek; '' bei LicenseMissing.</summary>
    License: string;
    /// <summary>Kennung, die die Stufe bestimmt (bei LicenseDenied und LicenseReview), sonst ''.</summary>
    LicenseId: string;
    /// <summary>Muster aus sbom.licenses.deny bzw. .review, das auf LicenseId zutrifft; '' sonst.</summary>
    Pattern: string;
  end;

  /// <summary>Schweregrad einer bekannten Sicherheitslücke (#3616) nach der Angabe der Datenbank bzw. CVSS;
  /// Unknown ohne Angabe.</summary>
  TSbomSeverity = (Unknown, Low, Medium, High, Critical);

  /// <summary>Eine bekannte Sicherheitslücke einer Komponente (#3616).</summary>
  TSbomVulnerability = record
    /// <summary>Kennung in der Datenbank (CVE-2023-0286, GHSA-…).</summary>
    Id: string;
    /// <summary>Weitere Kennungen derselben Schwachstelle: Über sie finden die Treffer mehrerer Quellen zusammen.
    /// </summary>
    Aliases: TArray<string>;
    /// <summary>Kurzbeschreibung aus der Datenbank (englisch); '' ohne.</summary>
    Summary: string;
    Severity: TSbomSeverity;
    /// <summary>Kennung des Schweregrads in JSON: unknown, low, medium, high, critical.</summary>
    function SeverityKey: string;
    /// <summary>Schweregrad zur Kennung AKey; Unknown bei anderem Text.</summary>
    class function SeverityOfKey(const AKey: string): TSbomSeverity; static;
  end;

  /// <summary>Gemerkte Antwort der Datenbank auf eine Abfrage (#3616).</summary>
  TSbomCachedVulnerabilities = record
    /// <summary>Abfrage wie TSbomLookup.Key.</summary>
    Package: string;
    /// <summary>Zeitpunkt der Abfrage (UTC).</summary>
    CheckedAt: TDateTime;
    Vulnerabilities: TArray<TSbomVulnerability>;
    /// <summary>Kennungen der Treffer, die OSV.dev zum Repository nannte, ohne die Fassung selbst aufzuführen; sie
    /// zählen nicht.</summary>
    Unlisted: TArray<string>;
  end;

  /// <summary>Zwischenspeicher der Antworten (#3616). Threadsicher; vom Host, damit Tests ohne Platte laufen.
  /// </summary>
  ISbomVulnerabilityCache = interface
    ['{8C1E5D47-2F6A-4B93-9D70-E4A8B2C61F35}']
    /// <summary>Gemerkte Antwort zur Abfrage APackage, gleich wie alt; False ohne.</summary>
    function TryGet(const APackage: string; out AEntry: TSbomCachedVulnerabilities): Boolean;
    /// <summary>Merkt AEntry; ein vorhandener Eintrag zur selben Abfrage wird ersetzt.</summary>
    procedure Put(const AEntry: TSbomCachedVulnerabilities);
  end;

  /// <summary>Eine Abfrage bei OSV.dev (#3616). Nur diese Angaben gehen hinaus, nie Pfade, Namen des Projekts oder
  /// Quelltext.</summary>
  TSbomLookup = record
  public
    const
      /// <summary>Ökosystem der Git-Repositorys: Name ist die Adresse, Version ein Tag.</summary>
      cGit = 'GIT';
      /// <summary>Ökosystem der von Bitnami verpackten Programme; OSV.dev vergleicht dort Bereiche von Fassungen.
      /// </summary>
      cBitnami = 'Bitnami';
  public
    /// <summary>cGit oder cBitnami; '' = Name ist eine Package-URL mit Version.</summary>
    Ecosystem: string;
    /// <summary>Adresse des Repositorys, Name des Pakets bzw. Package-URL.</summary>
    Name: string;
    /// <summary>Tag bzw. Fassung, nach der gefragt wird; '' bei einer Package-URL.</summary>
    Version: string;
    /// <summary>Nur bei cGit: Schreibweisen des Tags. Ein Treffer zählt, wenn er eine davon als betroffen aufführt.
    /// </summary>
    Tags: TArray<string>;
    /// <summary>Abfrage des Git-Repositorys ARepository nach ATags[0]. OSV.dev führt die Adressen klein geschrieben
    /// und findet sie nur so.</summary>
    class function Git(const ARepository: string; const ATags: TArray<string>): TSbomLookup; static;
    /// <summary>Abfrage des Pakets AName von Bitnami in der Fassung AVersion.</summary>
    class function Bitnami(const AName, AVersion: string): TSbomLookup; static;
    /// <summary>Abfrage der Package-URL APurl mit Version.</summary>
    class function PackageUrl(const APurl: string): TSbomLookup; static;
    /// <summary>Eindeutiger Text für den Zwischenspeicher: Repository@Tag, Bitnami:sqlite@3.45.1 bzw. die
    /// Package-URL.</summary>
    function Key: string;
    /// <summary>Wonach gefragt wird, für den Bericht: Tag in allen Schreibweisen (1.3.1 / v1.3.1), „Bitnami sqlite
    /// 3.45.1“ bzw. die Package-URL.</summary>
    function Asked: string;
  end;

  /// <summary>Paketkennung einer Komponente für den Abgleich (#3616).</summary>
  TSbomPackageId = record
    /// <summary>Package-URL mit Version (pkg:nuget/newtonsoft.json@13.0.1); '' bei einer DLL.</summary>
    Purl: string;
    /// <summary>Abfragen, deren Treffer zusammen gelten: Oft kennt eine Quelle Schwachstellen oder Fassungen, die der
    /// anderen fehlen. nil = OSV.dev kann die Paketkennung nicht beantworten.</summary>
    Lookups: TArray<TSbomLookup>;
    /// <summary>Produkt (OpenSSL), '' bei Purl.</summary>
    Product: string;
    /// <summary>Version des Produkts (1.0.2u); '' bei Purl.</summary>
    Version: string;
    /// <summary>OSV.dev ordnet die Fassungen dieses Produkts ungenau zu (OpenSSL): Ein Treffer ist ein Hinweis, kein
    /// Beleg.</summary>
    Imprecise: Boolean;
    /// <summary>Zu dieser Fassung fehlen bei OSV.dev bekannte Schwachstellen oder stehen behobene als offen da
    /// (OpenSSL 1.0.2 und 1.1.x, MySQL): Der Bericht sagt das dazu, mit und ohne Treffer.</summary>
    Unreliable: Boolean;
    /// <summary>Die Komponente ist nur der Client des Produkts (libpq.dll, libmysql.dll), die Treffer gelten für das
    /// ganze samt Server: Ein Treffer ist ein Hinweis, kein Beleg.</summary>
    WholeProduct: Boolean;
    /// <summary>Eindeutiger Text: Purl bzw. die Schlüssel der Abfragen.</summary>
    function Key: string;
  end;

  /// <summary>Lebensende einer Fassung ohne öffentliche Updates (#3616), z. B. OpenSSL 1.0.2.</summary>
  TSbomEndOfLife = record
    /// <summary>Produkt und Fassung (OpenSSL 1.0.2); '' = kein bekanntes Lebensende.</summary>
    Branch: string;
    /// <summary>Erster Tag ohne öffentliche Updates.</summary>
    Since: TDateTime;
  end;

  /// <summary>Stand des Abgleichs einer Komponente: abgefragt, mindestens eine Abfrage schlug fehl, oder OSV.dev kann
  /// ihre Paketkennung nicht beantworten und wird nicht gefragt (Unsupported).</summary>
  TSbomCheckState = (Checked, Failed, Unsupported);

  /// <summary>Abgleich einer Komponente mit Paketkennung (#3616).</summary>
  TSbomComponentCheck = record
    /// <summary>Name und Version der Komponente in der Stückliste (libeay32.dll, 1.0.2.21).</summary>
    Component: string;
    ComponentVersion: string;
    /// <summary>Unit, die die Laufzeitdatei lädt; '' ohne.</summary>
    LoadedBy: string;
    /// <summary>Wo der Quelltext die Komponente einbindet: Ordner der Bibliothek bzw. Datei der Unit LoadedBy; ''
    /// unbekannt.</summary>
    Place: string;
    Package: TSbomPackageId;
    State: TSbomCheckState;
    /// <summary>Grund bei Failed (kein Netz, Antwort nicht lesbar) und Unsupported; bei Stale, warum keine neue
    /// Antwort kam.</summary>
    Error: string;
    /// <summary>Zeitpunkt der Antwort (UTC), bei mehreren Abfragen der älteste; 0 ohne.</summary>
    CheckedAt: TDateTime;
    /// <summary>Mindestens eine Antwort ist älter als erlaubt, eine neue kam nicht (kein Netz).</summary>
    Stale: Boolean;
    /// <summary>Treffer, nach Schweregrad (höchster zuerst) und Kennung sortiert. Auch bei Failed nicht leer, wenn nur
    /// eine von mehreren Abfragen fehlschlug.</summary>
    Vulnerabilities: TArray<TSbomVulnerability>;
    /// <summary>Zahl der Schwachstellen, die OSV.dev zum Repository nannte, ohne die Fassung selbst aufzuführen; sie
    /// zählen nicht.</summary>
    Unlisted: Integer;
    EndOfLife: TSbomEndOfLife;
    /// <summary>Es gibt etwas zu melden: bekannte Schwachstellen oder das Lebensende der Fassung.</summary>
    function HasFinding: Boolean;
  end;

  /// <summary>Ergebnis des Abgleichs einer Stückliste (#3616).</summary>
  TSbomVulnerabilityReport = record
    /// <summary>Je Komponente mit Paketkennung ein Eintrag, in der Reihenfolge der Stückliste.</summary>
    Checks: TArray<TSbomComponentCheck>;
    /// <summary>Der Abgleich hat stattgefunden; False = nicht verlangt.</summary>
    Done: Boolean;
    /// <summary>Zahl aller Komponenten der Stückliste.</summary>
    Components: Integer;
    /// <summary>Grund der ersten Komponente, die ohne Antwort blieb; '' = alle haben eine.</summary>
    function FirstError: string;
    /// <summary>Zahl der Komponenten mit Paketkennung, die ohne Antwort blieben.</summary>
    function Unanswered: Integer;
    /// <summary>Zahl der Komponenten, deren Paketkennung OSV.dev nicht beantworten kann.</summary>
    function Unsupported: Integer;
    /// <summary>Zahl der Komponenten, für die nur eine zu alte Antwort gilt, weil keine neue kam.</summary>
    function Outdated: Integer;
  end;

  /// <summary>Ausgang einer Anfrage an OSV.dev (#3616).</summary>
  TSbomHttpOutcome = (
    /// <summary>Eine Antwort kam.</summary>
    Answered,
    /// <summary>Der Dienst lehnt diese eine Anfrage ab (HTTP 4xx); andere können gelingen.</summary>
    Rejected,
    /// <summary>In der gegebenen Zeit kam keine Antwort.</summary>
    TimedOut,
    /// <summary>Kein Netz, kein curl oder ein überlasteter Dienst (HTTP 429, 5xx): Weiterfragen hilft nicht.
    /// </summary>
    Unreachable);

  /// <summary>Netzzugriff für den Abgleich (#3616): POST mit JSON. Vom Host, damit Tests ohne Netz laufen.</summary>
  ISbomHttp = interface
    ['{3F7C2A18-9B4E-4D61-A0C5-7E92B1D84F36}']
    /// <summary>Schickt ABody an AUrl und wartet höchstens ATimeoutMs; ohne Antwort steht der Grund in AError.
    /// </summary>
    function Post(const AUrl, ABody: string; ATimeoutMs: Integer; out AResponse, AError: string): TSbomHttpOutcome;
  end;

  /// <summary>Womit der Abgleich einer Stückliste arbeitet (#3616).</summary>
  TSbomCheckOptions = record
    /// <summary>Netzzugriff; nil = nur der Zwischenspeicher.</summary>
    Http: ISbomHttp;
    /// <summary>Gemerkte Antworten; nil = immer abfragen.</summary>
    Cache: ISbomVulnerabilityCache;
    /// <summary>So lange gilt eine gemerkte Antwort, in Stunden.</summary>
    CacheHours: Integer;
    /// <summary>Höchstdauer aller Anfragen zusammen in Millisekunden: Jede bekommt nur den Rest; ist er verbraucht,
    /// bleiben die übrigen Komponenten bei der gemerkten Antwort bzw. ohne. 0 = ohne Grenze.</summary>
    LimitMs: Integer;
    /// <summary>Jetzt (UTC), für das Alter der Antworten und das Lebensende.</summary>
    Now: TDateTime;
    /// <summary>DLLs aus sbom.knownLibraries, vor der mitgelieferten Tabelle.</summary>
    KnownLibraries: TArray<TSbomKnownLibrarySetting>;
  end;

implementation

{ TSbomKnownLibrarySetting }

function TSbomKnownLibrarySetting.HasValidTag: Boolean;
var
  mRest: string;
  mPlaceholder: string;
begin
  mRest := Tag;
  for mPlaceholder in TArray<string>.Create(cVersion, cMajor, cMinor, cPatch, cBuild) do
  begin
    mRest := StringReplace(mRest, mPlaceholder, '', [rfReplaceAll]);
  end;
  Result := (mRest <> Tag) and (Pos('{', mRest) = 0) and (Pos('}', mRest) = 0);
end;

const
  cSeverityKeys: array[TSbomSeverity] of string = ('unknown', 'low', 'medium', 'high', 'critical');

{ TSbomVulnerability }

function TSbomVulnerability.SeverityKey: string;
begin
  Result := cSeverityKeys[Severity];
end;

class function TSbomVulnerability.SeverityOfKey(const AKey: string): TSbomSeverity;
var
  mSeverity: TSbomSeverity;
begin
  Result := TSbomSeverity.Unknown;
  for mSeverity := Low(TSbomSeverity) to High(TSbomSeverity) do
  begin
    if cSeverityKeys[mSeverity] = AKey then
    begin
      Result := mSeverity;
    end;
  end;
end;

{ TSbomLookup }

class function TSbomLookup.Git(const ARepository: string; const ATags: TArray<string>): TSbomLookup;
begin
  Result := Default(TSbomLookup);
  Result.Ecosystem := cGit;
  Result.Name := LowerCase(ARepository);
  Result.Version := ATags[0];
  Result.Tags := ATags;
end;

class function TSbomLookup.Bitnami(const AName, AVersion: string): TSbomLookup;
begin
  Result := Default(TSbomLookup);
  Result.Ecosystem := cBitnami;
  Result.Name := AName;
  Result.Version := AVersion;
end;

class function TSbomLookup.PackageUrl(const APurl: string): TSbomLookup;
begin
  Result := Default(TSbomLookup);
  Result.Name := APurl;
end;

function TSbomLookup.Key: string;
begin
  Result := Name;
  if Ecosystem = cGit then
  begin
    Result := Name + '@' + string.Join('|', Tags);
  end
  else if Ecosystem <> '' then
  begin
    Result := Ecosystem + ':' + Name + '@' + Version;
  end;
end;

function TSbomLookup.Asked: string;
begin
  Result := Name;
  if Ecosystem = cGit then
  begin
    Result := string.Join(' / ', Tags);
  end
  else if Ecosystem <> '' then
  begin
    Result := Ecosystem + ' ' + Name + ' ' + Version;
  end;
end;

{ TSbomPackageId }

function TSbomPackageId.Key: string;
const
  cSeparator = ' + ';
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  Result := Purl;
  if Result = '' then
  begin
    SetLength(mKeys, Length(Lookups));
    for mIndex := 0 to High(Lookups) do
    begin
      mKeys[mIndex] := Lookups[mIndex].Key;
    end;
    Result := string.Join(cSeparator, mKeys);
  end;
end;

{ TSbomComponentCheck }

function TSbomComponentCheck.HasFinding: Boolean;
begin
  Result := (Vulnerabilities <> nil) or (EndOfLife.Branch <> '');
end;

{ TSbomVulnerabilityReport }

function TSbomVulnerabilityReport.FirstError: string;
var
  mCheck: TSbomComponentCheck;
begin
  for mCheck in Checks do
  begin
    if mCheck.State = TSbomCheckState.Failed then
    begin
      Exit(mCheck.Error);
    end;
  end;
  Result := '';
end;

/// <summary>Zahl der Einträge von AChecks im Stand AState.</summary>
function CountOf(const AChecks: TArray<TSbomComponentCheck>; AState: TSbomCheckState): Integer;
var
  mCheck: TSbomComponentCheck;
begin
  Result := 0;
  for mCheck in AChecks do
  begin
    if mCheck.State = AState then
    begin
      Inc(Result);
    end;
  end;
end;

function TSbomVulnerabilityReport.Unanswered: Integer;
begin
  Result := CountOf(Checks, TSbomCheckState.Failed);
end;

function TSbomVulnerabilityReport.Unsupported: Integer;
begin
  Result := CountOf(Checks, TSbomCheckState.Unsupported);
end;

function TSbomVulnerabilityReport.Outdated: Integer;
var
  mCheck: TSbomComponentCheck;
begin
  Result := 0;
  for mCheck in Checks do
  begin
    if mCheck.Stale then
    begin
      Inc(Result);
    end;
  end;
end;

{ TSbomNotes }

class function TSbomNotes.LicenseFileOf(const ANotes: TArray<string>): string;
var
  mNote: string;
begin
  for mNote in ANotes do
  begin
    if mNote.StartsWith(cLicenseFromFilePrefix) and mNote.EndsWith(cLicenseFromFileSuffix) then
    begin
      Exit(Copy(mNote, Length(cLicenseFromFilePrefix) + 1,
        Length(mNote) - Length(cLicenseFromFilePrefix) - Length(cLicenseFromFileSuffix)));
    end;
  end;
  Result := '';
end;

end.
