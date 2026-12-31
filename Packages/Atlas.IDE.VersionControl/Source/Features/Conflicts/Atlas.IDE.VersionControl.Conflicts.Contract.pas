/// <summary>Vertrag der Merge-Konflikte im Editor: Entscheidungen, die Suche nach Marken in Dateien und die Dateien im
/// Konflikt laut Versionsverwaltung.</summary>
/// <remarks>
/// Vertrag des Features Merge-Konflikte (#1892): die Entscheidungen als IAtlasConflictPlan (Providers.Plan), die
/// Suche nach Konfliktblöcken in Dateien als IAtlasConflictScan (Providers.Scan) und die Dateien im Konflikt laut
/// Versionsverwaltung als IAtlasConflictCopies (Providers.Copies). Die Shell setzt sie beim Start
/// zusammen mit den Diensten von Base ein. Erkannt werden die Blöcke wie im Server von
/// Atlas.Text.ConflictMarkers.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Contract;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Lsp.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Knöpfe über einem Block, in der Reihenfolge der Anzeige.</summary>
  TAtlasConflictButton = (Mine, Theirs, Both, Compare);

  /// <summary>Wozu eine Zeile des Editors gehört.</summary>
  TAtlasConflictPart = (None, Marker, Mine, Base, Theirs);

  /// <summary>Was nach dem letzten Block einer Datei geschieht.</summary>
  TAtlasConflictResolve = (
    /// <summary>Nichts: noch Blöcke da, Datei nicht im Konflikt oder ausgeschaltet.</summary>
    Skip,
    /// <summary>Fragen, ob die Datei als gelöst gelten soll.</summary>
    Ask,
    /// <summary>Ohne Frage als gelöst markieren.</summary>
    Mark);

  /// <summary>Datei mit Konflikt und die Anfangszeilen ihrer Blöcke.</summary>
  TAtlasConflictFile = record
    /// <summary>Voller Pfad der Datei.</summary>
    FileName: string;
    /// <summary>0-basiert, aufsteigend; leer: keine Marken mehr, aber noch nicht als gelöst markiert.</summary>
    Lines: TArray<Integer>;
  end;

  /// <summary>Arbeitskopie und ihre Dateien im Konflikt beim letzten Blick.</summary>
  TAtlasConflictCopy = record
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Marke der Arbeitskopie (IAtlasVcsConflicts.ConflictMarker) vor der Abfrage.</summary>
    Marker: string;
    /// <summary>Dateien im Konflikt, sortiert.</summary>
    Conflicted: TArray<string>;
    /// <summary>Die letzte Abfrage misslang; Conflicted ist noch der Stand davor.</summary>
    Failed: Boolean;
  end;

  /// <summary>Sprungziel: Datei und Anfangszeile (0-basiert) eines Blocks.</summary>
  TAtlasConflictSpot = record
    /// <summary>Voller Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Anfangszeile des Blocks (0-basiert).</summary>
    Line: Integer;
  end;

  /// <summary>Eine Seite einer Zeile im Vergleich.</summary>
  TAtlasConflictCell = record
    /// <summary>False: Lücke, die Zeile gibt es auf dieser Seite nicht.</summary>
    Has: Boolean;
    /// <summary>Text der Zeile; leer in einer Lücke.</summary>
    Text: string;
    /// <summary>Weicht von der Basis ab, ohne Basis von der anderen Seite.</summary>
    Changed: Boolean;
  end;

  /// <summary>Zeile des Vergleichs; ohne Basis im Block ist Base immer eine Lücke.</summary>
  TAtlasConflictRow = record
    /// <summary>Eigene Fassung.</summary>
    Mine: TAtlasConflictCell;
    /// <summary>Basis.</summary>
    Base: TAtlasConflictCell;
    /// <summary>Andere Fassung.</summary>
    Theirs: TAtlasConflictCell;
  end;

  /// <summary>Text einer im Editor offenen Datei; False, wenn sie nicht offen ist.</summary>
  TAtlasConflictOpenText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Entscheidungen zu Merge-Konflikten; ohne VCL und Open Tools API.</summary>
  IAtlasConflictPlan = interface
    ['{5E0B7C14-93D2-4A6F-8C1B-2F64D9A7E035}']
    /// <summary>Vollständige Blöcke in AText.</summary>
    function Blocks(const AText: string): TArray<TConflictBlock>;
    /// <summary>Wozu Zeile ALine (0-basiert) in ABlocks gehört.</summary>
    function PartOf(const ABlocks: TArray<TConflictBlock>; ALine: Integer): TAtlasConflictPart;
    /// <summary>Block, dessen erste Marke in Zeile ALine steht; -1 ohne.</summary>
    function BlockStartingAt(const ABlocks: TArray<TConflictBlock>; ALine: Integer): Integer;
    /// <summary>Textänderungen, die den Block ab Zeile ALine von AText nach AButton auflösen; keine für Compare und
    /// ohne Block dort. Endet die Datei mit der letzten Marke, bleibt der Umbruch davor stehen.</summary>
    function Edits(const AText: string; ALine: Integer; AButton: TAtlasConflictButton): TArray<TLspTextEdit>;
    /// <summary>Zeilen für den Vergleich beider Fassungen, mit Basis an ihr ausgerichtet.</summary>
    function Rows(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>;
    /// <summary>Dateien aus AChanges, die im Konflikt stehen, sortiert und ohne Doppelte.</summary>
    function Conflicted(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
    /// <summary>Jede Datei aus AConflicted mit ihren Blöcken aus AFound; ohne Blöcke dort mit leeren Lines.</summary>
    function Listing(const AConflicted: TArray<string>;
      const AFound: TArray<TAtlasConflictFile>): TArray<TAtlasConflictFile>;
    /// <summary>AFiles mit den Blöcken der offenen Datei AFileName aus ihrem Puffer; ohne Blöcke bleibt sie nur, wenn
    /// sie schon in AFiles steht.</summary>
    function WithOpen(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string;
      const ABlocks: TArray<TConflictBlock>): TArray<TAtlasConflictFile>;
    /// <summary>Zahl der Blöcke in AFiles.</summary>
    function Count(const AFiles: TArray<TAtlasConflictFile>): Integer;
    /// <summary>Nächster Block hinter Zeile ALine von AFileName, reihum durch AFiles; False ohne Blöcke.
    /// Projektdateien (.dproj, .groupproj) zählen nicht: Die IDE zeigt sie nicht als Text.</summary>
    function Next(const AFiles: TArray<TAtlasConflictFile>; const AFileName: string; ALine: Integer;
      out ASpot: TAtlasConflictSpot): Boolean;
    /// <summary>Erste Zeile (0-basiert) in AText mit einer Marke, die zu keinem vollständigen Block gehört (etwa weil
    /// ihr Gegenstück von Hand gelöscht wurde); -1 ohne.</summary>
    function StrayLine(const AText: string): Integer;
    /// <summary>Was nach dem Auflösen zu tun ist: ASetting ist vcs.conflicts.markResolved (ask, never, always), AText
    /// der Text der Datei, AConflicted der Zustand in der Versionsverwaltung. Mit irgendeiner Marke in AText
    /// nichts.</summary>
    function AfterResolving(const ASetting, AText: string; AConflicted: Boolean): TAtlasConflictResolve;
    /// <summary>Hält Atlas den Compile der Art AKind bei Konflikten an? Nicht für Bereinigen, Syntaxprüfung und die
    /// eigene Prüfung im Hintergrund (ABackground).</summary>
    function ChecksBuild(AKind: TAtlasCompileKind; ABackground: Boolean): Boolean;
    /// <summary>Was der Compiler aus AFiles (Projektdatei und Dateien der Module) liest, ob es die Datei gibt oder
    /// nicht: zur .dproj ihr Projektquelltext (.dpr, .dpk), zu jeder .pas auch ihre Formulare (.dfm, .fmx).</summary>
    function BuildSources(const AFiles: TArray<string>): TArray<string>;
    /// <summary>Mögliche Formulare der Unit AFileName; leer für andere Dateien.</summary>
    function FormsOf(const AFileName: string): TArray<string>;
    /// <summary>Projektdatei (.dproj), die die IDE mit dem Projektquelltext AFileName (.dpr, .dpk) speichert; '' für
    /// andere Dateien.</summary>
    function ProjectFileOf(const AFileName: string): string;
  end;

  /// <summary>Fragt die Versionsverwaltung nach Dateien im Konflikt. Ohne eigenen Zustand, in jedem Thread.</summary>
  IAtlasConflictCopies = interface
    ['{0D8E6A35-7B1C-4F92-A3C4-58D17E2B9F60}']
    /// <summary>Arbeitskopien zu AFolders, jede Wurzel einmal. Fragt eine Arbeitskopie nur, wenn sich ihre Marke seit
    /// AKnown geändert hat, wenn die letzte Abfrage misslang oder mit AForced; sonst gilt AKnown. Startet Prozesse:
    /// nur im Hintergrund.</summary>
    function Look(const AFolders: TArray<string>; const AKnown: TArray<TAtlasConflictCopy>;
      AForced: Boolean): TArray<TAtlasConflictCopy>;
    /// <summary>Dateien im Konflikt aller ACopies, jede einmal.</summary>
    function Files(const ACopies: TArray<TAtlasConflictCopy>): TArray<string>;
    /// <summary>Ist in ACopies eine Abfrage misslungen?</summary>
    function AnyFailed(const ACopies: TArray<TAtlasConflictCopy>): Boolean;
  end;

  /// <summary>Sucht Konfliktblöcke in Dateien und merkt sich unveränderte; ein Exemplar je Thread.</summary>
  IAtlasConflictScan = interface
    ['{B7D31F62-0A4E-4C95-9E28-61F5C8037DA4}']
    /// <summary>Dateien aus AFiles mit vollständigen Blöcken: offene aus dem Puffer (AOpen, nil ohne), sonst von der
    /// Platte. Fehlende, gesperrte, binäre und übergroße Dateien zählen nicht. Nur im Hauptthread.</summary>
    function Find(const AFiles: TArray<string>; const AOpen: TAtlasConflictOpenText): TArray<TAtlasConflictFile>;
    /// <summary>Hat AFileName auf der Platte weder Blöcke noch einzelne Marken? Auch True für eine gelöschte Datei,
    /// False für eine nicht lesbare. In jedem Thread.</summary>
    function IsClean(const AFileName: string): Boolean;
  end;

implementation

end.
