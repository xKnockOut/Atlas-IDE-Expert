/// <summary>Contract der Fundorte einer Unit in Suchreihenfolge und des Berichts „Suchpfad-Doktor“ (#2624).</summary>
/// <remarks>
/// Alle Fundorte einer Unit in der Suchreihenfolge des Compilers und der Bericht „Suchpfad-Doktor“ (#2624). Eigene
/// Unit, damit Aufrufer den Bericht lesen können, ohne die Suche (TUnitLookup) zu importieren.</remarks>
unit Atlas.Common.Projects.Contract.UnitSources;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Woher ein Fund stammt, in der Reihenfolge, in der der Compiler sucht: die Datei, mit der das Projekt die
  /// Unit einträgt (DCCReference, „in 'Pfad'“), dann Projektordner, Suchpfade, DCU-Ausgabeordner und
  /// Bibliothekspfade.</summary>
  TUnitHitOrigin = (ProjectFile, ProjectFolder, SearchPath, DcuOutput, Library_);
  /// <summary>Was an einer Unit auffällt: in mehreren Ordnern gefunden, nur als .dcu ohne .pas im Pfad (obwohl sie zum
  /// Projekt oder zur Projektgruppe gehört) oder eine .dcu, die vor einer neueren .pas gefunden wird.</summary>
  TUnitSourceIssue = (Multiple, CompiledWithoutSource, CompiledOlder);
{$SCOPEDENUMS OFF}
  TUnitSourceIssues = set of TUnitSourceIssue;

  /// <summary>Eine Fassung der Unit an einem Fundort: Datei, Änderungszeit und Größe.</summary>
  TUnitFileFacts = record
    /// <summary>Pfad der Datei; '' = diese Fassung gibt es dort nicht.</summary>
    FileName: string;
    /// <summary>Änderungszeit und Größe wurden gelesen (Stamp und Size gelten).</summary>
    Known: Boolean;
    Stamp: TDateTime;
    Size: Int64;
    /// <summary>Diese Fassung gibt es am Fundort (FileName nicht leer).</summary>
    function Exists: Boolean;
  end;

  /// <summary>Ein Ordner der Suchreihenfolge, der die Unit enthält.</summary>
  TUnitHit = record
    Origin: TUnitHitOrigin;
    /// <summary>Ordner wie in der Suchreihenfolge; bei ProjectFile der Ordner der Datei.</summary>
    Folder: string;
    /// <summary>Name der gefundenen Datei ohne Endung, mit Namespace, wenn die Unit nur so heißt
    /// (System.SysUtils für SysUtils).</summary>
    UnitName: string;
    /// <summary>Die .pas-Datei dort.</summary>
    Source: TUnitFileFacts;
    /// <summary>Die .dcu-Datei dort.</summary>
    Compiled: TUnitFileFacts;
  end;
  TUnitHits = TArray<TUnitHit>;

  /// <summary>Alle Fundorte einer Unit; die Reihenfolge ist die des Compilers, der erste gewinnt.</summary>
  IUnitHits = interface
    ['{BF790299-D385-4CC5-85EA-43433000A560}']
    /// <summary>Alle Fundorte von AUnitName (wie in uses); der erste ist der, den TUnitLookup.Find zuerst findet. Ein
    /// Eintrag des Projekts mit Pfad gilt allein: Der Compiler sucht dann nicht weiter.</summary>
    function Hits(const AUnitName: string): TUnitHits;
    /// <summary>Gehört die Unit zum Projekt oder zur Projektgruppe (nicht zur Installation oder zu einer fremden
    /// Bibliothek)?</summary>
    function IsOwnUnit(const AUnitName: string): Boolean;
    /// <summary>Ordner der Suchreihenfolge mit offenem Makro „$(…)“: Sie lassen sich nicht lesen, Funde dort fehlen.
    /// </summary>
    function OpenFolders: TArray<string>;
    /// <summary>Das Projekt, für das gesucht wird (Datei, Konfiguration, Plattform).</summary>
    function Project: TProjectInfo;
  end;

  /// <summary>Eine Unit des Berichts mit allen Fundorten und dem, was auffällt.</summary>
  TUnitSourceEntry = record
    /// <summary>Name wie in uses.</summary>
    UnitName: string;
    /// <summary>Alle Fundorte in Compiler-Reihenfolge; der erste gewinnt.</summary>
    Hits: TUnitHits;
    Issues: TUnitSourceIssues;
  end;
  TUnitSourceEntries = TArray<TUnitSourceEntry>;

  /// <summary>Bericht „Suchpfad-Doktor“ (#2624).</summary>
  TUnitSourceReport = record
    /// <summary>Pfad der .dproj; '' ohne Projekt.</summary>
    ProjectFile: string;
    Config: string;
    Platform: string;
    /// <summary>Zahl der geprüften Units.</summary>
    Examined: Integer;
    /// <summary>Units mit Auffälligkeiten (oder alle Units mit Fundort, wenn alle verlangt waren).</summary>
    Entries: TUnitSourceEntries;
    /// <summary>Ordner mit offenem Makro: Der Bericht ist dann „unsicher“, Funde dort fehlen.</summary>
    OpenFolders: TArray<string>;
    /// <summary>Zahl der Units mit mindestens einer Auffälligkeit.</summary>
    IssueCount: Integer;
    /// <summary>Der Bericht ist unsicher, weil Ordner mit offenem Makro vorkommen.</summary>
    function IsUncertain: Boolean;
  end;

implementation

{ TUnitFileFacts }

function TUnitFileFacts.Exists: Boolean;
begin
  Result := FileName <> '';
end;

{ TUnitSourceReport }

function TUnitSourceReport.IsUncertain: Boolean;
begin
  Result := Length(OpenFolders) > 0;
end;

end.
