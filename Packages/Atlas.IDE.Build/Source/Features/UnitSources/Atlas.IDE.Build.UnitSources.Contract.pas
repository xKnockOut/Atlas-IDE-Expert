/// <summary>Suchpfad-Doktor: Vertrag zwischen Kern und IDE-Seite.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624): Vertrag zwischen dem Kern (Atlas.IDE.Build.UnitSources.Providers.Logic: Antwort lesen,
/// Suchpfad umbauen) und der IDE-Seite (Hosting). Den Bericht liefert der Server
/// (atlas.server.unitSources): je Unit des Projekts alle Fundorte in der Reihenfolge des Compilers mit Datum und
/// Größe von .pas und .dcu und die Auffälligkeiten; das Plugin kennt weder die Unit-Suche noch die Projektdateien.
/// </remarks>
unit Atlas.IDE.Build.UnitSources.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Größe einer Datei, die der Bericht nicht nennt.</summary>
  cNoFileSize = -1;

type
  /// <summary>Wo im Suchweg des Compilers ein Fund liegt (wie im Bericht des Servers).</summary>
  TAtlasUnitHitOrigin = (ProjectFile, ProjectFolder, SearchPath, DcuOutput, Library_);

  /// <summary>Was an einer Unit auffällt.</summary>
  TAtlasUnitIssue = (Multiple, CompiledWithoutSource, CompiledOlder);
  TAtlasUnitIssues = set of TAtlasUnitIssue;

  /// <summary>Eine Datei (.pas oder .dcu) an einem Fundort; Exists = False: es gibt sie dort nicht.</summary>
  TAtlasUnitFile = record
    Exists: Boolean;
    FileName: string;
    /// <summary>Änderungszeit in UTC wie der Server sie nennt (ISO 8601); '' ohne Angabe.</summary>
    Stamp: string;
    /// <summary>Größe in Bytes; -1 ohne Angabe.</summary>
    Size: Int64;
  end;

  /// <summary>Ein Fundort einer Unit.</summary>
  TAtlasUnitHit = record
    Origin: TAtlasUnitHitOrigin;
    Folder: string;
    UnitName: string;
    Source: TAtlasUnitFile;
    Compiled: TAtlasUnitFile;
  end;

  TAtlasUnitEntry = record
    UnitName: string;
    Issues: TAtlasUnitIssues;
    /// <summary>Alle Fundorte in der Reihenfolge des Compilers; der erste gewinnt.</summary>
    Hits: TArray<TAtlasUnitHit>;
  end;

  TAtlasUnitSourcesReport = record
    Project: string;
    Config: string;
    Platform: string;
    /// <summary>Wie viele Units untersucht wurden.</summary>
    Examined: Integer;
    /// <summary>Wie viele davon auffallen.</summary>
    IssueCount: Integer;
    /// <summary>Ein Ordner mit offenem Makro blieb ungelesen: Der Bericht ist unsicher.</summary>
    Uncertain: Boolean;
    OpenFolders: TArray<string>;
    Entries: TArray<TAtlasUnitEntry>;
  end;

  /// <summary>Was mit einem Ordner im Suchpfad des Projekts geschehen soll.</summary>
  TAtlasSearchPathAction = (Remove, MoveFirst, MoveLast);

  /// <summary>Ausgang einer Änderung am Suchpfad.</summary>
  TAtlasSearchPathOutcome = (Done, NotInPath, Failed);

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasUnitSourcesRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdatei des Berichts (das aktive Projekt); '' ohne Projekt.</summary>
  TAtlasUnitSourcesProject = reference to function: string;

  /// <summary>Ordner im Explorer öffnen.</summary>
  TAtlasUnitSourcesOpenFolder = reference to procedure(const AFolder: string);

  /// <summary>Ordner im Suchpfad des aktiven Projekts nehmen oder verschieben: über die Projektoptionen der IDE, in
  /// jeder Ebene (Basis und Konfigurationen), in der er steht; die IDE kann es rückgängig machen.</summary>
  TAtlasUnitSourcesChangePath = reference to function(const AProject, AFolder: string;
    AAction: TAtlasSearchPathAction): TAtlasSearchPathOutcome;

  /// <summary>Datei löschen (nach der Rückfrage des Dialogs); False, wenn sie bleibt.</summary>
  TAtlasUnitSourcesDeleteFile = reference to function(const AFileName: string): Boolean;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasUnitSourcesLogic = interface
    ['{26B84395-4256-46AF-A615-5148706DE217}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out AReport: TAtlasUnitSourcesReport): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt und all.</summary>
    function Arguments(const AProject: string; AAll: Boolean): string;
    /// <summary>Baut die Einträge einer Ebene um: AResolved[i] ist AEntries[i] mit eingesetzten Makros. False, wenn
    /// AFolder in keinem Eintrag steht oder die Liste schon so aussieht (Abgleich vorn bzw. hinten); ANew bleibt dann
    /// gleich AEntries.</summary>
    function ApplyPath(const AEntries, AResolved: TArray<string>; const AFolder: string;
      AAction: TAtlasSearchPathAction; out ANew: TArray<string>): Boolean;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasUnitSourcesServices = record
    Logic: IAtlasUnitSourcesLogic;
    Run: TAtlasUnitSourcesRun;
    Project: TAtlasUnitSourcesProject;
    OpenFolder: TAtlasUnitSourcesOpenFolder;
    ChangePath: TAtlasUnitSourcesChangePath;
    DeleteFile: TAtlasUnitSourcesDeleteFile;
    /// <summary>Rückfrage mit Ja und Nein (Tests, Einbettung); nil: die Meldung der VCL.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
