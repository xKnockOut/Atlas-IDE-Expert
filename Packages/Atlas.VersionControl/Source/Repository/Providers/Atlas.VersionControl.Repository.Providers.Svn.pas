/// <summary>Umsetzung der Versionsverwaltung für SVN über die Kommandozeile svn.</summary>
/// <remarks>
/// SVN über die Kommandozeile svn (#571; TortoiseSVN mit
/// Kommandozeilenwerkzeugen genügt). Dieselbe Umsetzung nutzt der Server für
/// --changed mit SVN (#276, Core.VersionControlChanges). Jeder Aufruf läuft in der Wurzel
/// der Arbeitskopie mit --non-interactive (nie eine Rückfrage nach Kennwort
/// oder Zertifikat) und, wo möglich, --xml (UTF-8 unabhängig von der Konsole).
/// Befehle; Head und Changes lesen nur die Arbeitskopie, FileAt ohne Revision auch:
///   Head      info --xml
///   Changes   status --xml
///   FileAt    cat -r &lt;Revision&gt; &lt;Pfad&gt;      (Revision '' = BASE, sonst mit dem Server)
///   Blame     blame --xml &lt;Pfad&gt;            (Blame spricht mit dem Server)
/// Nicht gesicherte Arbeit (IAtlasVcsLocalWork, #762): SVN kennt weder lokale
/// Commits noch Stashes oder lokale Branches; was nicht übertragen ist, sind
/// die geänderten Dateien (Changes). Branches, Stashes, Remotes und Outgoing
/// liefern deshalb ohne Prozess Ok mit leerer Liste, ChangesIn und Push Failed.
/// Eingehende Commits (IAtlasVcsIncoming, #755): SVN hält keinen lokalen
/// Stand des Servers; Resolve liefert '', Incoming eine leere Liste, Fetch tut
/// nichts (alle Ok ohne Prozess).
/// Holen (IAtlasVcsUpdate, #764): Pull = update . (spricht mit dem Server).
/// update und switch holen die ganze Arbeitskopie und haben deshalb das lange Zeitlimit. Endet es oder die IDE,
/// bliebe die Arbeitskopie gesperrt (E155004), und jeder weitere Aufruf scheiterte: danach cleanup
/// --include-externals . im selben Ordner (svn vor 1.9 ohne --include-externals).
/// Branch für ein Issue (IAtlasVcsBranching, #765), alle mit dem Server:
///   BranchExists   info ^/branches/&lt;Name&gt;@
///   ServerRevision info --show-item revision --non-interactive ^/&lt;Pfad&gt;@
///   RunStep        Schritte aus Atlas.VersionControl.Repository.BranchPlan (#1288), z. B.
///                  copy ^/&lt;Basis&gt;@&lt;Revision&gt; ^/branches/&lt;Name&gt;@ --parents -m &lt;Nachricht&gt;
///                  und switch ^/branches/&lt;Name&gt;@ .
///   SwitchBranch   switch ^/branches/&lt;Name&gt;@ .
/// Gesamt-Checkout (#3410, Wurzel ohne Layout wie ^/ oder ^/Kasse mit trunk
/// und branches darunter): Mit dem gefragten Ordner (Scope) gelten Ort,
/// RepositoryPath und die Schritte dem Branch-Ordner, in dem er liegt
/// (info --show-item relative-url &lt;Scope&gt;, z. B. ^/trunk/Src → …\trunk);
/// switch läuft dann dort, nie an der Wurzel.
/// Seit #1290 mit Optionen (vcs.branch.svn.*): BranchExists und SwitchBranch
/// suchen am selben Ort, an dem der Plan anlegt (TAtlasSvnLayout, Vorgabe
/// {projektwurzel}/branches/&lt;Name&gt;); die Projektwurzel kommt aus
/// info --show-item relative-url (ohne Server). Schritte mit Long (switch,
/// checkout) laufen mit dem langen Zeitlimit (TAtlasVcsBranchStep.TimeoutMs).
/// IAtlasVcsSvnWorkingCopy: WorkingRevisions = svnversion . bzw. svnversion
/// &lt;Ordner&gt; (Programm neben svn, ohne Server); ExternalsXml (#1291) =
/// propget svn:externals --xml -R ., RepositoryRoot = info --show-item
/// repos-root-url ., ToolVersion = --version --quiet. RunStep schreibt vor
/// einem Schritt mit InputFile dessen Inhalt (UTF-8 ohne BOM, LF), etwa für
/// propset svn:externals --encoding UTF-8 -F: Ohne --encoding liest svn die Datei in der Codepage des Systems und
/// lehnt Umlaute ab oder verfälscht sie.
/// IAtlasVcsSvnDeletedPaths (#2587): DeletedPaths = status -v --xml &lt;Pfade&gt; (je 100 Pfade ein Aufruf,
/// ohne Server).
/// IAtlasVcsSvnLock (#513): Locked = status --xml --depth empty --ignore-externals . (ohne Server; svn status setzt
/// selbst keine Sperre).
/// IAtlasVcsSvnExternals (#1292): StatusXml = status --xml . (samt Externals),
/// Update = update . [--ignore-externals] (Pull = Update(False)),
/// CommitsSince = log -q --xml -r HEAD:&lt;Rev&gt; ^/&lt;Pfad&gt;@HEAD (Server; gezählt
/// werden Einträge nach &lt;Rev&gt;), SetExternals = propset svn:externals
/// --encoding UTF-8 -F &lt;Temp-Datei&gt; &lt;Ordner&gt;@ (nur Arbeitskopie).
/// IAtlasVcsConflicts (#1892): MarkResolved = resolve --accept working
/// &lt;Pfad&gt;@ (ohne Server; svn entfernt .mine und .rNNN selbst), ConflictMarker = ChangeMarker.
/// IAtlasVcsIgnored (#2303): IgnoredPaths = status --xml --no-ignore ., davon
/// die Einträge mit item="ignored" (ohne Server).
/// Ohne Server: HasExternals propget svn:externals -R . (nicht leer = ja),
/// RepositoryPath info --show-item relative-url . (ohne "^/"),
/// RemoteBranchExists und HookFolders ohne Prozess (Ok mit False bzw. '').
/// Issues der Zeilenhistorie (IAtlasVcsLineHistory, #1275), mit dem Server:
///   Messages     log --xml -c &lt;r1,r2,…&gt; &lt;Pfad&gt;@        (je 100 Revisionen ein Aufruf)
///   LineHistory  log --xml -l N &lt;Pfad&gt;@ und log --diff --internal-diff -l N &lt;Pfad&gt;@, dann
///                rückwärts verfolgt (Atlas.VersionControl.Repository.Internals.LineTrace). Statt
///                je Revision „svn blame -r“ reichen so zwei Aufrufe für N
///                Revisionen; 200 Revisionen bleiben weit unter 5 s.
/// Ursprung einer Zeile hinter einem Merge (IAtlasVcsLineOrigin, #2588), mit dem Server:
///   LineOrigin   info --xml . und log -g -v --xml -c &lt;Merge&gt; ^/&lt;Projekt&gt;@&lt;Merge&gt;: was der Merge
///                übernommen hat; nur dann cat &lt;Pfad&gt;@BASE und je Branch cat und blame --xml ^/&lt;Pfad im
///                Branch&gt;@&lt;letzte übernommene Revision&gt; (Internals.SvnMerge)
/// Entwicklung zu einem Issue (IAtlasVcsHistory, #1269), alle mit dem Server:
///   SearchLog    info --xml . (Pfad der Arbeitskopie), dann
///                log --xml -v --search &lt;Text&gt; -l N ^/ (ganzes Repository,
///                damit auch Commits in Branches gefunden werden)
///   AllBranches  info --show-item relative-url . (aktueller Branch), list --xml
///                ^/&lt;Ort&gt; aus vcs.branch.svn.location (#2586)
///   Distance     mergeinfo --show-revs eligible ^/&lt;Branch&gt;@ ^/&lt;Hauptbranch&gt;@
///                (voraus) und umgekehrt (zurück)
///   ContentOf    cat ^/&lt;Pfad&gt;@&lt;Revision&gt; bzw. @&lt;Revision − 1&gt;
/// Branch-Übersicht (IAtlasVcsBranchOverview, #2586): ListBranches wie AllBranches, MeasureBranch wie Distance.
/// Vergleichsbasis (IAtlasVcsComparison, #898, #2583), außer dem Pfad mit dem
/// Server:
///   ResolveBase  Upstream: HEAD ohne Prozess; Branch: info --show-item
///                revision ^/&lt;Projekt&gt;/branches/&lt;Name&gt;@HEAD (bzw. trunk);
///                Abzweigpunkt: log --stop-on-copy -q -v --xml -r 1:HEAD -l 1
///                ^/&lt;Pfad&gt;@HEAD (erste Revision des Branchs); nur wenn sie ihn als Kopie anlegt
///   ContentAt    cat -r &lt;Revision&gt; &lt;Pfad&gt;@ bzw. cat ^/&lt;Branch&gt;/&lt;Pfad&gt;@&lt;Revision&gt;;
///                dasselbe unter dem eigenen Branch, wenn die Arbeitskopie die Datei nicht mehr kennt. Liegt der
///                eigene Branch in einem Ordner (branches/features/x), zählt die Wurzel der Arbeitskopie als Branch
/// Geänderte Dateien seit einem Stand (IAtlasVcsChangedFiles, #2055), mit dem Server:
///   ChangesSince diff --summarize --xml -r &lt;Revision&gt; . (gegen die Arbeitskopie), dann status --xml .
///                für die unversionierten Dateien; im Gesamt-Checkout beide nur für den Branch-Ordner
/// Änderungen auf Änderungslisten verteilen (IAtlasVcsCommitSplit, #2589), ohne Server:
/// Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit.
/// ChangeMarker: Zeitstempel und Größe von .svn/wc.db; svn update und
/// svn switch schreiben die Datenbank.</remarks>
unit Atlas.VersionControl.Repository.Providers.Svn;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Contract.ChangedFiles,
  Atlas.VersionControl.Repository.Internals.SvnMerge,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.Providers.Svn.Internals.CommitSplit,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>Gemeinsames der Teile von TAtlasSvnVersionControl, die eigene Schnittstellen umsetzen: Wurzel,
  /// Aufrufer und Befehl gehören dem Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasSvnPart = class(TAggregatedObject)
  private
    /// <summary>Schreibt die Eingabedatei von AStep, wenn er eine hat; False, wenn das scheitert.</summary>
    function WriteInput(const AStep: TAtlasVcsBranchStep): Boolean;
    /// <summary>Hebt die Sperren auf, die ein mit AOutcome abgebrochenes svn in ADir und den Externals hinterlassen
    /// hat; auch wenn die IDE gerade endet, dann aber nur kurz.</summary>
    procedure CleanUp(const ADir: string; AOutcome: TAtlasVcsOutcome);
  protected
    FRoot: string;
    FRunner: IAtlasVcsRunner;
    FCommand: TAtlasVcsCommand;
    /// <summary>svn mit --non-interactive in der Wurzel.</summary>
    function Svn(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
  public
    /// <summary>Teil des Ganzen AController mit dessen Wurzel, Aufrufer und Befehl (gehört dem Ganzen).</summary>
    constructor Create(const AController: IInterface; const ARoot: string; const ARunner: IAtlasVcsRunner;
      ACommand: TAtlasVcsCommand);
    /// <summary>Schritt eines Plans ausführen (IAtlasVcsBranching.RunStep).</summary>
    function RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
    /// <summary>Wie RunStep im Ordner ADir statt der Wurzel (#3410, Branch-Ordner im Gesamt-Checkout).</summary>
    function RunStepIn(const AStep: TAtlasVcsBranchStep; const ADir: string): TAtlasVcsOutcome;
  end;

  /// <summary>Arbeitskopie, Externals, Merge-Konflikte und ignorierte Pfade von SVN.</summary>
  TAtlasSvnWorkingCopyPart = class(TAtlasSvnPart, IAtlasVcsSvnWorkingCopy, IAtlasVcsSvnExternals,
    IAtlasVcsSvnDeletedPaths, IAtlasVcsSvnLock, IAtlasVcsConflicts, IAtlasVcsIgnored)
  public const
    /// <summary>Höchstens so viele Pfade je Aufruf von DeletedPaths: Die Befehlszeile ist unter Windows begrenzt.
    /// </summary>
    cPathBatch = 100;
  public
    { IAtlasVcsSvnWorkingCopy }
    /// <inheritdoc/>
    function WorkingRevisions(out AText: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function ExternalsXml(out AText: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ToolVersion(out AVersion: string): TAtlasVcsOutcome;
    { IAtlasVcsSvnDeletedPaths }
    /// <inheritdoc/>
    function DeletedPaths(const APaths: TArray<string>; out ADeleted: TArray<string>): TAtlasVcsOutcome;
    { IAtlasVcsSvnLock }
    /// <inheritdoc/>
    function Locked(out ALocked: Boolean): TAtlasVcsOutcome;
    { IAtlasVcsSvnExternals }
    /// <inheritdoc/>
    function StatusXml(out AText: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Update(AIgnoreExternals: Boolean): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function CommitsSince(const APath, ARevision: string; out ACount: Integer): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function SetExternals(const AOwner, AText: string): TAtlasVcsOutcome;
    { IAtlasVcsConflicts }
    /// <inheritdoc/>
    function MarkResolved(const AFileName: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ConflictMarker: string;
    { IAtlasVcsIgnored }
    /// <inheritdoc/>
    function IgnoredPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
  end;

  /// <summary>Zeilen- und Projektgeschichte von SVN.</summary>
  TAtlasSvnHistoryPart = class(TAtlasSvnPart, IAtlasVcsIncoming, IAtlasVcsLineHistory, IAtlasVcsLineOrigin,
    IAtlasVcsHistory, IAtlasVcsBranchOverview)
  public const
    /// <summary>Höchstens so viele Revisionen je Aufruf von Messages.</summary>
    cMessageBatch = 100;
  private
    /// <summary>Gefragter Ordner im Gesamt-Checkout (#3410); '' ohne.</summary>
    FScope: string;
    /// <summary>Relative URL der Arbeitskopie im Repository (svn info --xml, etwa "^/trunk"); Failed bei unlesbarer
    /// Ausgabe.</summary>
    function Info(out ARelativeUrl: string): TAtlasVcsOutcome;
    /// <summary>Liest, was der Merge ARevision übernommen hat; ARelativeUrl ist der Pfad der Arbeitskopie.</summary>
    function MergeLog(const ARelativeUrl, ARevision: string; out ALog: TAtlasSvnMergeLog): TAtlasVcsOutcome;
    /// <summary>Zeilen der Datei ATarget (svn cat); nil, wenn sie sich nicht lesen lässt.</summary>
    function LinesOf(const ATarget: string): TArray<string>;
    /// <summary>Setzt AOrigin auf die älteste übernommene Revision, aus der die Zeile AText in einem der ASources
    /// stammt; ohne Treffer bleibt es leer.</summary>
    procedure FindOrigin(const ALog: TAtlasSvnMergeLog; const ASources: TArray<TAtlasSvnMergeSource>;
      const AText: string; var AOrigin: TAtlasVcsLineOrigin);
    /// <summary>svn log --xml und svn log --diff für den Zeilenverlauf.</summary>
    function ReadLineLog(const ARelative, ALimit: string; out ALog: TArray<TAtlasVcsLineCommit>;
      out ADiffs: TArray<TAtlasSvnLogDiff>): TAtlasVcsOutcome;
    /// <summary>Pfad der Arbeitskopie bzw. des Branch-Ordners im Gesamt-Checkout und Ort der Branches aus AOptions,
    /// beide ohne "^/"; Failed, wenn der Ort daraus nicht folgt.</summary>
    function BranchPlace(const AOptions: TAtlasVcsSvnBranchOptions; out APath, AFolder: string): TAtlasVcsOutcome;
    /// <summary>Anzahl der Revisionen, die svn mergeinfo mit AArguments nennt; -1 ohne Ergebnis, Failed ohne
    /// AArguments.</summary>
    function CountRevisions(const AArguments: TArray<string>; out ACount: Integer): TAtlasVcsOutcome;
    /// <summary>Pfade des Branchs ABranch und des Hauptbranchs ABase ('' = trunk) im Repository, beide ohne "^/";
    /// Failed bei unsicherem Namen oder ohne Ort der Branches.</summary>
    function ComparedPaths(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranchPath, AMainPath: string): TAtlasVcsOutcome;
    /// <summary>Stand Unused für einen Branch ohne eigene Revision, von dem ABase auch nichts übernommen hat: Auch ihm
    /// fehlt nichts in der Basis, gemergt ist er aber nicht. Ohne Antwort Unknown.</summary>
    function CheckOwnRevisions(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
  public
    /// <summary>Teil des Ganzen AController; AScope ist der gefragte Ordner im Gesamt-Checkout ('' ohne).</summary>
    constructor Create(const AController: IInterface; const ARoot, AScope: string; const ARunner: IAtlasVcsRunner;
      ACommand: TAtlasVcsCommand);
    { IAtlasVcsLineHistory }
    /// <inheritdoc/>
    function Messages(const AFileName: string; const ARevisions: TArray<string>;
      out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function LineHistory(const AFileName: string; AFirstLine, ALastLine, AMaxRevisions: Integer;
      out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
    { IAtlasVcsLineOrigin }
    /// <inheritdoc/>
    function LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
      out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
    { IAtlasVcsHistory }
    /// <inheritdoc/>
    function SearchLog(const AText: string; AMax: Integer; out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AAhead, ABehind: Integer): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile; ABefore: Boolean;
      out AContent: TBytes): TAtlasVcsOutcome;
    { IAtlasVcsBranchOverview }
    /// <inheritdoc/>
    function ListBranches(const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function MeasureBranch(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function CheckServer(var ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function BranchesFolder(const AOptions: TAtlasVcsSvnBranchOptions; out AFolder: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
      out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Fetch(const ARemote: string): TAtlasVcsOutcome;
  end;

  /// <summary>Vergleichsbasis von SVN (#898, #2583).</summary>
  TAtlasSvnComparisonPart = class(TAtlasSvnPart, IAtlasVcsComparison, IAtlasVcsChangedFiles)
  private
    FScope: string;
    /// <summary>svn mit dem Server: LoginNeeded statt Failed bei fehlender Anmeldung.</summary>
    function Remote(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Pfad des aktuellen Branchs im Repository (Gesamt-Checkout: der Branch-Ordner, #3410).</summary>
    function BranchPath(out APath: string): TAtlasVcsOutcome;
    /// <summary>Spitze des Branchs AName neben dem Trunk des Projekts; "trunk" ist der Trunk selbst.</summary>
    function BranchStand(const AName: string; out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <summary>Revision, in der der aktuelle Branch kopiert wurde; auf dem Trunk ''.</summary>
    function CopyRevision(out ARevision: string): TAtlasVcsOutcome;
    /// <summary>Datei APath (ihr Pfad im Repository) im Branch AStand, wenn die Wurzel der Arbeitskopie selbst ein
    /// Branch in einem Ordner unter APrefix ist (branches/features/x); sonst nicht gefunden.</summary>
    function ContentInNested(const APath, APrefix: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
    /// <summary>Inhalt von AFileName in ARevision, wenn ihre Löschung schon übertragen ist: Die Arbeitskopie kennt sie
    /// dann nicht mehr, wohl aber ihre Adresse im Repository.</summary>
    function CatForgotten(const AFileName, ARevision: string; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
  public
    /// <summary>Teil des Ganzen AController; AScope wie dort (gefragter Ordner, '' = Wurzel).</summary>
    constructor Create(const AController: IInterface; const ARoot: string; const ARunner: IAtlasVcsRunner;
      ACommand: TAtlasVcsCommand; const AScope: string);
    { IAtlasVcsComparison }
    /// <inheritdoc/>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
    { IAtlasVcsChangedFiles }
    /// <inheritdoc/>
    function ChangesSince(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RenamedFrom(const AFileName, AOldRevision, ANewRevision: string; out AOldName: string): TAtlasVcsOutcome;
  end;

  TAtlasSvnVersionControl = class(TInterfacedObject, IAtlasVersionControl, IAtlasVcsLocalWork, IAtlasVcsIncoming,
    IAtlasVcsUpdate, IAtlasVcsBranching, IAtlasVcsSvnWorkingCopy, IAtlasVcsSvnDeletedPaths, IAtlasVcsSvnExternals,
    IAtlasVcsConflicts, IAtlasVcsLineHistory, IAtlasVcsLineOrigin,
    IAtlasVcsHistory, IAtlasVcsBranchOverview, IAtlasVcsComparison, IAtlasVcsChangedFiles, IAtlasVcsCommitSplit,
    IAtlasVcsIgnored, IAtlasVcsSvnLock)
  public const
    /// <summary>Höchstens so viele Revisionen je Aufruf von Messages.</summary>
    cMessageBatch = TAtlasSvnHistoryPart.cMessageBatch;
  private
    FRoot: string;
    FRunner: IAtlasVcsRunner;
    FCommand: TAtlasVcsCommand;
    FWorkingCopyPart: TAtlasSvnWorkingCopyPart;
    FHistoryPart: TAtlasSvnHistoryPart;
    FComparisonPart: TAtlasSvnComparisonPart;
    FCommitSplitPart: TAtlasSvnCommitSplitPart;
    /// <summary>Gefragter Ordner unter der Wurzel ('' = Wurzel, #3410). Branch-Ordner und Pfad werden je Aufruf
    /// neu gelesen: switch ändert sie.</summary>
    FScope: string;
  public
    /// <summary>ARoot: Ordner mit .svn. AExecutable: vollständiger Pfad von svn ('' = nicht installiert).
    /// AScope: gefragter Ordner unter ARoot (#3410, '' = Wurzel).</summary>
    constructor Create(const ARoot: string; const ARunner: IAtlasVcsRunner; const AExecutable: string;
      ATimeoutMs: Cardinal; const AScope: string); overload;
    /// <summary>Wie oben mit dem Zeitlimit TAtlasVcsCommand.cDefaultTimeoutMs, für die ganze Arbeitskopie (AScope
    /// '').</summary>
    constructor Create(const ARoot: string; const ARunner: IAtlasVcsRunner; const AExecutable: string); overload;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Kind: TAtlasVcsKind;
    /// <inheritdoc/>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <inheritdoc/>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangeMarker: string;
    { IAtlasVcsLocalWork }
    /// <inheritdoc/>
    function Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Outgoing(const ABranch, AUpstream: string; AMax: Integer;
      out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangesIn(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Push(const ABranch, ARemote, ARemoteRef: string; ASetUpstream: Boolean): TAtlasVcsOutcome;
    { IAtlasVcsIncoming }
    { IAtlasVcsUpdate }
    /// <inheritdoc/>
    function Pull: TAtlasVcsOutcome;
    { IAtlasVcsBranching }
    /// <inheritdoc/>
    function BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RepositoryPath(out APath: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function SwitchBranch(const AName: string): TAtlasVcsOutcome; overload;
    /// <inheritdoc/>
    function SwitchBranch(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
      overload;
    /// <inheritdoc/>
    function HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
    /// <summary>IAtlasVcsSvnWorkingCopy, IAtlasVcsSvnDeletedPaths, IAtlasVcsSvnExternals, IAtlasVcsConflicts,
    /// IAtlasVcsIgnored und IAtlasVcsSvnLock.</summary>
    property WorkingCopyPart: TAtlasSvnWorkingCopyPart read FWorkingCopyPart
      implements IAtlasVcsSvnWorkingCopy, IAtlasVcsSvnDeletedPaths, IAtlasVcsSvnExternals, IAtlasVcsConflicts,
      IAtlasVcsIgnored, IAtlasVcsSvnLock;
    /// <summary>IAtlasVcsLineHistory, IAtlasVcsLineOrigin, IAtlasVcsHistory und IAtlasVcsBranchOverview.</summary>
    property HistoryPart: TAtlasSvnHistoryPart read FHistoryPart implements IAtlasVcsIncoming, IAtlasVcsLineHistory,
      IAtlasVcsLineOrigin, IAtlasVcsHistory, IAtlasVcsBranchOverview;
    /// <summary>IAtlasVcsComparison.</summary>
    property ComparisonPart: TAtlasSvnComparisonPart read FComparisonPart
      implements IAtlasVcsComparison, IAtlasVcsChangedFiles;
    /// <summary>IAtlasVcsCommitSplit.</summary>
    property CommitSplitPart: TAtlasSvnCommitSplitPart read FCommitSplitPart implements IAtlasVcsCommitSplit;
  end;

implementation

uses
  System.IOUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.Uris,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.Internals.Text,
  Atlas.VersionControl.Repository.Internals.SvnLayout,
  Atlas.VersionControl.Repository.Internals.LineTrace;

const
  /// <summary>So viele Branches eines Merges fragt LineOrigin höchstens; jeder kostet zwei Aufrufe mit
  /// Server.</summary>
  cMaxMergeSources = 3;
  /// <summary>Ordner des Hauptbranchs und der Branches im Repository.</summary>
  cTrunk = 'trunk';
  cBranches = 'branches';

/// <summary>Zeitstempel und Größe von .svn/wc.db der Arbeitskopie ARoot; leer ohne die Datei.</summary>
function DatabaseMarker(const ARoot: string): string;
var
  mDatabase: string;
  mAge: TDateTime;
  mInfo: TSearchRec;
begin
  mDatabase := IncludeTrailingPathDelimiter(ARoot) + '.svn' + PathDelim + 'wc.db';
  if not FileAge(mDatabase, mAge) then
  begin
    Exit('');
  end;
  Result := FloatToStr(mAge, TFormatSettings.Invariant);
  if FindFirst(mDatabase, faAnyFile, mInfo) = 0 then
  try
    Result := Result + '|' + IntToStr(mInfo.Size);
  finally
    FindClose(mInfo);
  end;
end;

{ TAtlasSvnPart }

constructor TAtlasSvnPart.Create(const AController: IInterface; const ARoot: string; const ARunner: IAtlasVcsRunner;
  ACommand: TAtlasVcsCommand);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FRunner := ARunner;
  FCommand := ACommand;
end;

/// <summary>svn mit --non-interactive in der Wurzel.</summary>
function RunSvn(ACommand: TAtlasVcsCommand; const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := ACommand.Run(AArguments + ['--non-interactive'], AOutput);
end;

function TAtlasSvnPart.Svn(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := RunSvn(FCommand, AArguments, AOutput);
end;

{ TAtlasSvnVersionControl }

constructor TAtlasSvnVersionControl.Create(const ARoot: string; const ARunner: IAtlasVcsRunner;
  const AExecutable: string; ATimeoutMs: Cardinal; const AScope: string);
var
  mRelative: string;
begin
  inherited Create;
  FRoot := VcsNormalizeDir(ARoot);
  FScope := '';
  if (Trim(AScope) <> '') and VcsRelativePath(FRoot, VcsNormalizeDir(AScope), mRelative) then
  begin
    FScope := VcsNormalizeDir(AScope);
  end;
  FRunner := ARunner;
  FCommand := TAtlasVcsCommand.Create(ARunner, AExecutable, FRoot, ATimeoutMs);
  FWorkingCopyPart := TAtlasSvnWorkingCopyPart.Create(Self, FRoot, FRunner, FCommand);
  FHistoryPart := TAtlasSvnHistoryPart.Create(Self, FRoot, FScope, FRunner, FCommand);
  FComparisonPart := TAtlasSvnComparisonPart.Create(Self, FRoot, FRunner, FCommand, FScope);
  FCommitSplitPart := TAtlasSvnCommitSplitPart.Create(Self, FRoot, FRunner, AExecutable);
end;

constructor TAtlasSvnVersionControl.Create(const ARoot: string; const ARunner: IAtlasVcsRunner;
  const AExecutable: string);
begin
  Create(ARoot, ARunner, AExecutable, TAtlasVcsCommand.cDefaultTimeoutMs, '');
end;

destructor TAtlasSvnVersionControl.Destroy;
begin
  FreeAndNil(FCommitSplitPart);
  FreeAndNil(FComparisonPart);
  FreeAndNil(FHistoryPart);
  FreeAndNil(FWorkingCopyPart);
  FCommand.Free;
  inherited;
end;

function TAtlasSvnVersionControl.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Svn;
end;

function TAtlasSvnVersionControl.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result.Kind := TAtlasVcsKind.Svn;
  Result.Root := FRoot;
end;

function TAtlasSvnVersionControl.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mInfo: TAtlasSvnInfo;
begin
  AHead := TAtlasVcsHead.Empty;
  Result := RunSvn(FCommand, ['info', '--xml', '.'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    mInfo := TAtlasSvnParser.ParseInfo(VcsUtf8(mOutput));
    AHead.Branch := TAtlasSvnParser.BranchOf(mInfo.RelativeUrl);
    AHead.Path := mInfo.RelativeUrl;
    AHead.Revision := mInfo.Revision;
  except
    on EAtlasVcsParse do
    begin
      AHead := TAtlasVcsHead.Empty;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

/// <summary>Einträge aus svn status --xml mit AArguments; Failed bei unlesbarer Ausgabe.</summary>
function ReadStatus(ACommand: TAtlasVcsCommand; const ARoot: string; const AArguments: TArray<string>;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AChanges := nil;
  Result := RunSvn(ACommand, TArray<string>.Create('status', '--xml') + AArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AChanges := TAtlasSvnParser.ParseStatus(VcsUtf8(mOutput), ARoot);
  except
    on EAtlasVcsParse do
    begin
      AChanges := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasSvnVersionControl.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  Result := ReadStatus(FCommand, FRoot, ['.'], AChanges);
end;

/// <summary>svn cat -r ARevision ('' = BASE) für AFileName unter ARoot.</summary>
function CatFile(ACommand: TAtlasVcsCommand; const ARoot, AFileName, ARevision: string;
  out AContent: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
var
  mRelative, mRevision: string;
begin
  AContent := nil;
  AFound := False;
  mRevision := Trim(ARevision);
  if mRevision = '' then
  begin
    mRevision := 'BASE';
  end;
  if not VcsRelativePath(ARoot, AFileName, mRelative) or (mRevision[1] = '-') then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := ACommand.RunSvnCat(['cat', '-r', mRevision, VcsSvnTarget(mRelative), '--non-interactive'], AContent,
    AFound);
end;

function TAtlasSvnVersionControl.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
var
  mFound: Boolean;
begin
  Result := CatFile(FCommand, FRoot, AFileName, ARevision, AContent, mFound);
  if (Result = TAtlasVcsOutcome.Ok) and not mFound then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnVersionControl.Blame(const AFileName: string;
  out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
begin
  ALines := nil;
  if not VcsRelativePath(FRoot, AFileName, mRelative) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := RunSvn(FCommand, ['blame', '--xml', VcsSvnTarget(mRelative)], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ALines := TAtlasSvnParser.ParseBlame(VcsUtf8(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ALines := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

{ IAtlasVcsLocalWork: in SVN gibt es nichts davon }

function TAtlasSvnVersionControl.ChangeMarker: string;
begin
  Result := DatabaseMarker(FRoot);
end;

function TAtlasSvnVersionControl.Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
begin
  ABranches := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnVersionControl.Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
begin
  AStashes := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnVersionControl.Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
begin
  ANames := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnVersionControl.Outgoing(const ABranch, AUpstream: string; AMax: Integer;
  out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnVersionControl.ChangesIn(const ARevision: string;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

{ IAtlasVcsIncoming (#755) }

function TAtlasSvnVersionControl.Push(const ABranch, ARemote, ARemoteRef: string;
  ASetUpstream: Boolean): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Failed;
end;

{ IAtlasVcsUpdate (#764) }

{ IAtlasVcsBranching (#765) }

function TAtlasSvnVersionControl.Pull: TAtlasVcsOutcome;
begin
  // svn update holt die Externals mit (#1292: Update(True) ohne).
  Result := FWorkingCopyPart.Update(False);
end;

/// <summary>Pfad von ATarget im Repository ohne "^/" ('' = Wurzel des Repositorys).</summary>
function SvnRelativeUrl(ACommand: TAtlasVcsCommand; const ATarget: string; out APath: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  APath := '';
  Result := RunSvn(ACommand, ['info', '--show-item', 'relative-url', ATarget], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  APath := Trim(VcsUtf8(mOutput));
  if Copy(APath, 1, 2) = '^/' then
  begin
    Delete(APath, 1, 2);
  end;
end;

/// <summary>Ordner und Pfad des Branchs: die Wurzel ARoot, im Gesamt-Checkout der Branch-Ordner über dem
/// gefragten Ordner AScope (#3410); Failed an der Wurzel des Repositorys ohne Branch-Ordner.</summary>
function SvnBranchTarget(ACommand: TAtlasVcsCommand; const ARoot, AScope: string;
  out ADir, APath: string): TAtlasVcsOutcome;
var
  mProject, mScopePath, mPrefix, mDir, mRelative: string;
  mDepth, mIndex: Integer;
begin
  ADir := ARoot;
  Result := SvnRelativeUrl(ACommand, '.', APath);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  // Gesamt-Checkout (#3410): Hat die Wurzel kein Layout, gilt der Branch-Ordner über dem gefragten Ordner.
  if (AScope <> '') and not TAtlasSvnLayout.ProjectRoot(APath, mProject) and
    (SvnRelativeUrl(ACommand, AScope, mScopePath) = TAtlasVcsOutcome.Ok) and
    TAtlasSvnLayout.BranchPart(mScopePath, mPrefix, mDepth) then
  begin
    mDir := AScope;
    for mIndex := 1 to mDepth do
    begin
      mDir := ExtractFileDir(mDir);
    end;
    if VcsRelativePath(ARoot, mDir, mRelative) then
    begin
      ADir := mDir;
      APath := mPrefix;
    end;
  end;
  if APath = '' then
  begin
    ADir := ARoot;
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

/// <summary>Ort für AName nach AOptions (#1290) in der Arbeitskopie ARoot mit dem gefragten Ordner AScope; Failed
/// ohne auflösbaren Ort.</summary>
function SvnBranchLocation(ACommand: TAtlasVcsCommand; const ARoot, AScope, AName: string;
  const AOptions: TAtlasVcsSvnBranchOptions; out APath: string): TAtlasVcsOutcome;
var
  mDir, mUrl: string;
begin
  APath := '';
  if not VcsSafeBranchName(AName) or not TAtlasSvnLayout.ValidPattern(AOptions.Location) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mUrl := '';
  // Die Projektwurzel nur, wenn das Muster sie braucht (ein fester Ort wie ^/branches/{name} ohne Aufruf).
  if TAtlasSvnLayout.NeedsRoot(AOptions.Location) then
  begin
    Result := SvnBranchTarget(ACommand, ARoot, AScope, mDir, mUrl);
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      Exit;
    end;
  end;
  if TAtlasSvnLayout.Resolve(AOptions, mUrl, AName, APath) then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end
  else
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnVersionControl.BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  Result := BranchExists(AName, TAtlasVcsSvnBranchOptions.Legacy, AExists);
end;

function TAtlasSvnVersionControl.BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AExists: Boolean): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mPath: string;
begin
  AExists := False;
  Result := SvnBranchLocation(FCommand, FRoot, FScope, AName, AOptions, mPath);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  // "@" am Ende: ein "@" im Namen ist dann keine Revision.
  Result := RunSvn(FCommand, ['info', '^/' + mPath + '@'], mOutput);
  AExists := Result = TAtlasVcsOutcome.Ok;
  // Fehlt der Branch, endet svn mit Fehler; das ist die Antwort, kein Fehler.
  if Result = TAtlasVcsOutcome.Failed then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TAtlasSvnVersionControl.RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  // SVN hält keinen lokalen Stand des Servers.
  AExists := False;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnVersionControl.ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ARevision := '';
  if not VcsSafeBranchName(APath) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := FCommand.RunRemote(TAtlasVcsKind.Svn, ['info', '--show-item', 'revision', '--non-interactive',
    '^/' + APath + '@'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  ARevision := Trim(VcsUtf8(mOutput));
  if (ARevision = '') or (StrToIntDef(ARevision, -1) < 0) then
  begin
    ARevision := '';
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnVersionControl.HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AHas := False;
  Result := RunSvn(FCommand, ['propget', 'svn:externals', '-R', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AHas := Trim(VcsUtf8(mOutput)) <> '';
  end;
end;

function TAtlasSvnVersionControl.RepositoryPath(out APath: string): TAtlasVcsOutcome;
var
  mDir: string;
begin
  Result := SvnBranchTarget(FCommand, FRoot, FScope, mDir, APath);
end;

function TAtlasSvnVersionControl.RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
var
  mDir, mPath: string;
begin
  // Gesamt-Checkout (#3410): switch "." gilt dem Branch-Ordner, nie der Wurzel.
  mDir := FRoot;
  if (FScope <> '') and (SvnBranchTarget(FCommand, FRoot, FScope, mDir, mPath) <> TAtlasVcsOutcome.Ok) then
  begin
    mDir := FRoot;
  end;
  Result := FWorkingCopyPart.RunStepIn(AStep, mDir);
end;

function TAtlasSvnPart.RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
begin
  Result := RunStepIn(AStep, FRoot);
end;

function TAtlasSvnPart.WriteInput(const AStep: TAtlasVcsBranchStep): Boolean;
begin
  Result := True;
  if AStep.InputFile = '' then
  begin
    Exit;
  end;
  // Eingabe für den Schritt (#1291, propset -F): svn:*-Eigenschaften sind UTF-8 mit LF.
  try
    ForceDirectories(ExtractFileDir(AStep.InputFile));
    TFile.WriteAllBytes(AStep.InputFile, TEncoding.UTF8.GetBytes(StringReplace(AStep.InputText, #13#10, #10,
      [rfReplaceAll])));
  except
    on EInOutError do
      Result := False;
    on EOSError do
      Result := False;
  end;
end;

procedure TAtlasSvnPart.CleanUp(const ADir: string; AOutcome: TAtlasVcsOutcome);
var
  mCommand: TAtlasVcsCommand;
  mTimeoutMs: Cardinal;
  mOutput: TBytes;
begin
  mTimeoutMs := TAtlasVcsBranchStep.cLongTimeoutMs;
  if AOutcome = TAtlasVcsOutcome.Cancelled then
  begin
    mTimeoutMs := TAtlasVcsCommand.cDefaultTimeoutMs;
  end;
  mCommand := TAtlasVcsCommand.Create(FRunner, FCommand.Executable, ADir, mTimeoutMs);
  // Endet die IDE, startete der Prozessläufer sonst nichts mehr.
  TAtlasVcsCancellation.Block;
  try
    if RunSvn(mCommand, ['cleanup', '--include-externals', '.'], mOutput) = TAtlasVcsOutcome.Failed then
    begin
      RunSvn(mCommand, ['cleanup', '.'], mOutput);
    end;
  finally
    TAtlasVcsCancellation.Unblock;
    mCommand.Free;
  end;
end;

function TAtlasSvnPart.RunStepIn(const AStep: TAtlasVcsBranchStep; const ADir: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mCommand: TAtlasVcsCommand;
begin
  if (Length(AStep.Arguments) = 0) or not WriteInput(AStep) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mCommand := FCommand;
  // switch und checkout holen die ganze Arbeitskopie samt Externals: eigenes, langes Zeitlimit (#1290); im
  // Branch-Ordner eines Gesamt-Checkouts (#3410) ein eigener Befehl dort.
  if (AStep.Long and (FCommand.TimeoutMs < TAtlasVcsBranchStep.cLongTimeoutMs)) or (ADir <> FRoot) then
  begin
    mCommand := TAtlasVcsCommand.Create(FRunner, FCommand.Executable, ADir, AStep.TimeoutMs(FCommand.TimeoutMs));
  end;
  try
    // Wie Svn: nie nachfragen (--non-interactive hängt die Umsetzung an, der Plan zeigt es nicht).
    if AStep.Remote then
    begin
      Result := mCommand.RunRemote(TAtlasVcsKind.Svn, AStep.Arguments + ['--non-interactive'], mOutput);
    end
    else
    begin
      Result := mCommand.Run(AStep.Arguments + ['--non-interactive'], mOutput);
    end;
  finally
    if mCommand <> FCommand then
    begin
      mCommand.Free;
    end;
  end;
  if (Result in [TAtlasVcsOutcome.TimedOut, TAtlasVcsOutcome.Cancelled]) and
    MatchStr(AStep.Arguments[0], ['update', 'switch']) then
  begin
    CleanUp(ADir, Result);
  end;
end;

function TAtlasSvnVersionControl.SwitchBranch(const AName: string): TAtlasVcsOutcome;
begin
  Result := SwitchBranch(AName, TAtlasVcsSvnBranchOptions.Legacy);
end;

function TAtlasSvnVersionControl.SwitchBranch(const AName: string;
  const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
var
  mPath: string;
begin
  // Nie die Wurzel des Repositorys umschalten (#3410): In einem Gesamt-Checkout (trunk, branches und tags in
  // einer Arbeitskopie) stellte switch sonst alles auf den Branch. RepositoryPath liefert dort den Branch-Ordner
  // über dem gefragten Ordner (RunStep schaltet nur ihn um) und scheitert ohne ihn; ein Muster mit Projektwurzel
  // fragt ihn in SvnBranchLocation ohnehin.
  if not TAtlasSvnLayout.NeedsRoot(AOptions.Location) then
  begin
    Result := RepositoryPath(mPath);
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      Exit;
    end;
  end;
  Result := SvnBranchLocation(FCommand, FRoot, FScope, AName, AOptions, mPath);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  Result := RunStep(TAtlasVcsBranchStep.Make(TArray<string>.Create('switch', '^/' + mPath + '@', '.'), True, False,
    True));
end;

{ TAtlasSvnWorkingCopyPart }

function TAtlasSvnWorkingCopyPart.WorkingRevisions(out AText: string): TAtlasVcsOutcome;
begin
  Result := WorkingRevisions('.', AText);
end;

function TAtlasSvnWorkingCopyPart.WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mCommand: TAtlasVcsCommand;
  mExecutable: string;
begin
  AText := '';
  if FCommand.Executable = '' then
  begin
    Exit(TAtlasVcsOutcome.ToolMissing);
  end;
  // svnversion liegt bei allen üblichen Paketen (TortoiseSVN, SlikSVN, CollabNet) neben svn.
  // Fehlt es, meldet der Prozessläufer ToolMissing.
  mExecutable := ExtractFilePath(FCommand.Executable) + 'svnversion' + ExtractFileExt(FCommand.Executable);
  mCommand := TAtlasVcsCommand.Create(FRunner, mExecutable, FRoot, FCommand.TimeoutMs);
  try
    Result := mCommand.Run([AFolder], mOutput);
  finally
    mCommand.Free;
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AText := Trim(VcsUtf8(mOutput));
  end;
end;

function TAtlasSvnWorkingCopyPart.ExternalsXml(out AText: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AText := '';
  Result := Svn(['propget', 'svn:externals', '--xml', '-R', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AText := VcsUtf8(mOutput);
  end;
end;

function TAtlasSvnWorkingCopyPart.RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AUrl := '';
  Result := Svn(['info', '--show-item', 'repos-root-url', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AUrl := Trim(VcsUtf8(mOutput));
  end;
  if (Result = TAtlasVcsOutcome.Ok) and (AUrl = '') then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnWorkingCopyPart.ToolVersion(out AVersion: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AVersion := '';
  Result := FCommand.Run(['--version', '--quiet'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AVersion := Trim(VcsUtf8(mOutput));
  end;
end;

function TAtlasSvnWorkingCopyPart.Locked(out ALocked: Boolean): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ALocked := False;
  // Nur der Eintrag der Wurzel; ohne Sperre fehlt das Attribut.
  Result := Svn(['status', '--xml', '--depth', 'empty', '--ignore-externals', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ALocked := VcsUtf8(mOutput).Contains('wc-locked="true"');
  end;
end;

{ IAtlasVcsSvnExternals (#1292) }

function TAtlasSvnWorkingCopyPart.DeletedPaths(const APaths: TArray<string>;
  out ADeleted: TArray<string>): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mRelative: string;
  mStart, mIndex: Integer;
begin
  ADeleted := nil;
  Result := TAtlasVcsOutcome.Ok;
  mStart := 0;
  while (Result = TAtlasVcsOutcome.Ok) and (mStart < Length(APaths)) do
  begin
    mArguments := TArray<string>.Create('-v');
    for mIndex := mStart to Min(mStart + cPathBatch, Length(APaths)) - 1 do
    begin
      if not VcsRelativePath(FRoot, APaths[mIndex], mRelative) then
      begin
        ADeleted := nil;
        Exit(TAtlasVcsOutcome.Failed);
      end;
      mArguments := mArguments + [VcsSvnTarget(mRelative)];
    end;
    Result := ReadStatus(FCommand, FRoot, mArguments, mChanges);
    for mChange in mChanges do
    begin
      if mChange.Kind in [TAtlasVcsChangeKind.Deleted, TAtlasVcsChangeKind.Missing] then
      begin
        ADeleted := ADeleted + [mChange.Path];
      end;
    end;
    Inc(mStart, cPathBatch);
  end;
end;

function TAtlasSvnWorkingCopyPart.StatusXml(out AText: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AText := '';
  Result := Svn(['status', '--xml', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AText := VcsUtf8(mOutput);
  end;
end;

function TAtlasSvnWorkingCopyPart.IgnoredPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  APaths := nil;
  Result := Svn(['status', '--xml', '--no-ignore', '.'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    APaths := TAtlasSvnParser.ParseIgnored(VcsUtf8(mOutput));
  end;
end;

function TAtlasSvnWorkingCopyPart.Update(AIgnoreExternals: Boolean): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
begin
  mArguments := TArray<string>.Create('update', '.');
  if AIgnoreExternals then
  begin
    mArguments := mArguments + ['--ignore-externals'];
  end;
  // Mit dem Server (#1287): fehlt die Anmeldung, LoginNeeded statt Failed. Langes Zeitlimit wie switch: Anders als
  // bei Git gehören Netz und Schreiben zum selben Aufruf.
  Result := RunStep(TAtlasVcsBranchStep.Make(mArguments, True, False, True));
end;

function TAtlasSvnWorkingCopyPart.CommitsSince(const APath, ARevision: string; out ACount: Integer): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mReader: TAtlasVcsXmlReader;
  mBase: Integer;
begin
  ACount := 0;
  mBase := StrToIntDef(ARevision, -1);
  // Ein Leerzeichen im Pfad ist erlaubt; svn kodiert es selbst.
  if (mBase < 0) or not VcsSafeBranchName(StringReplace(APath, ' ', '%20', [rfReplaceAll])) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := FCommand.RunRemote(TAtlasVcsKind.Svn, ['log', '-q', '--xml', '-r', 'HEAD:' + ARevision,
    '^/' + APath + '@HEAD', '--non-interactive'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  // Die Revision selbst steht mit drin, wenn sie den Pfad geändert hat; gezählt wird nur, was danach kam.
  mReader := TAtlasVcsXmlReader.Create(VcsUtf8(mOutput));
  try
    try
      while mReader.Next do
      begin
        if (mReader.Node = TAtlasVcsXmlNode.StartTag) and (mReader.Name = 'logentry') and
          (StrToIntDef(mReader.Attr('revision'), -1) > mBase) then
        begin
          Inc(ACount);
        end;
      end;
    except
      on EAtlasVcsParse do
      begin
        ACount := 0;
        Result := TAtlasVcsOutcome.Failed;
      end;
    end;
  finally
    mReader.Free;
  end;
end;

function TAtlasSvnWorkingCopyPart.SetExternals(const AOwner, AText: string): TAtlasVcsOutcome;
var
  mStep: TAtlasVcsBranchStep;
  mTarget: string;
begin
  mTarget := '.';
  if Trim(AOwner) <> '' then
  begin
    mTarget := VcsSvnTarget(Trim(AOwner));
  end;
  mStep := TAtlasVcsBranchStep.Make(nil, False, False);
  mStep.InputFile := TPath.Combine(TPath.GetTempPath, 'Atlas-Externals-' + TGUID.NewGuid.ToString + '.txt');
  mStep.InputText := AText;
  mStep.Arguments := TArray<string>.Create('propset', 'svn:externals', '--encoding', 'UTF-8', '-F', mStep.InputFile,
    mTarget);
  Result := RunStep(mStep);
  try
    if TFile.Exists(mStep.InputFile) then
    begin
      TFile.Delete(mStep.InputFile);
    end;
  except
    // Ein Rest im Temp-Ordner stört nicht.
    on EInOutError do
      ;
    on EOSError do
      ;
  end;
end;

function TAtlasSvnWorkingCopyPart.ConflictMarker: string;
begin
  // wc.db ändert sich mit jedem update, merge, switch und resolve.
  Result := DatabaseMarker(FRoot);
end;

function TAtlasSvnWorkingCopyPart.MarkResolved(const AFileName: string): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
begin
  Result := TAtlasVcsOutcome.Failed;
  if VcsRelativePath(FRoot, AFileName, mRelative) then
  begin
    Result := Svn(['resolve', '--accept', 'working', VcsSvnTarget(mRelative)], mOutput);
  end;
end;

function TAtlasSvnVersionControl.HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
begin
  AHooks := '';
  AGitDir := '';
  Result := TAtlasVcsOutcome.Ok;
end;

{ IAtlasVcsLineHistory (#1275) }

const
  /// <summary>Höchstzahl der Ziffern einer Revisionsnummer: Neun Ziffern passen immer in Integer.</summary>
  cMaxRevisionDigits = 9;

/// <summary>Revisionsnummer: nur Ziffern, höchstens neun.</summary>
function IsRevision(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AText <> '') and (Length(AText) <= cMaxRevisionDigits);
  if Result then
  begin
    for mIndex := 1 to Length(AText) do
    begin
      if not CharInSet(AText[mIndex], ['0'..'9']) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

/// <summary>Taugt jede Revision für svn log -c?</summary>
function AllRevisions(const ARevisions: TArray<string>): Boolean;
var
  mRevision: string;
begin
  for mRevision in ARevisions do
  begin
    if not IsRevision(mRevision) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Höchstens ACount Revisionen ab AStart, mit Komma getrennt.</summary>
function RevisionList(const ARevisions: TArray<string>; AStart, ACount: Integer): string;
begin
  Result := string.Join(',', Copy(ARevisions, AStart, ACount));
end;

{ TAtlasSvnHistoryPart }

constructor TAtlasSvnHistoryPart.Create(const AController: IInterface; const ARoot, AScope: string;
  const ARunner: IAtlasVcsRunner; ACommand: TAtlasVcsCommand);
begin
  inherited Create(AController, ARoot, ARunner, ACommand);
  FScope := AScope;
end;

function TAtlasSvnHistoryPart.Info(out ARelativeUrl: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ARelativeUrl := '';
  Result := Svn(['info', '--xml', '.'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ARelativeUrl := TAtlasSvnParser.ParseInfo(VcsUtf8(mOutput)).RelativeUrl;
  except
    on EAtlasVcsParse do
      Result := TAtlasVcsOutcome.Failed;
  end;
end;

/// <summary>Commits aus ALog zu den Revisionen der Unterschiede, die den Bereich berühren, mit ihrem Unterschied;
/// beide Aufrufe liefern dieselben Revisionen in derselben Reihenfolge, neueste zuerst.</summary>
function TracedCommits(const ALog: TArray<TAtlasVcsLineCommit>; const ADiffs: TArray<TAtlasSvnLogDiff>;
  AFirstLine, ALastLine: Integer): TArray<TAtlasVcsLineCommit>;
var
  mPatches: TArray<TArray<string>>;
  mIndex, mLogIndex: Integer;
begin
  Result := nil;
  SetLength(mPatches, Length(ADiffs));
  for mIndex := 0 to High(ADiffs) do
  begin
    mPatches[mIndex] := ADiffs[mIndex].Patch;
  end;
  for mIndex in TAtlasVcsLineTrace.Trace(mPatches, AFirstLine, ALastLine) do
  begin
    for mLogIndex := 0 to High(ALog) do
    begin
      if ALog[mLogIndex].Revision = ADiffs[mIndex].Revision then
      begin
        Result := Result + [ALog[mLogIndex]];
        Result[High(Result)].Patch := ADiffs[mIndex].Patch;
        Break;
      end;
    end;
  end;
end;

function TAtlasSvnHistoryPart.ReadLineLog(const ARelative, ALimit: string; out ALog: TArray<TAtlasVcsLineCommit>;
  out ADiffs: TArray<TAtlasSvnLogDiff>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ALog := nil;
  ADiffs := nil;
  Result := Svn(['log', '--xml', '-l', ALimit, VcsSvnTarget(ARelative)], mOutput);
  try
    if Result = TAtlasVcsOutcome.Ok then
    begin
      ALog := TAtlasSvnParser.ParseLog(VcsUtf8(mOutput));
      // Ein diff-cmd des Benutzers (Beyond Compare, WinMerge) öffnete sonst je Revision ein Fenster.
      Result := Svn(['log', '--diff', '--internal-diff', '-l', ALimit, VcsSvnTarget(ARelative)], mOutput);
    end;
    if Result = TAtlasVcsOutcome.Ok then
    begin
      ADiffs := TAtlasSvnParser.ParseLogDiff(VcsConsoleText(mOutput));
    end;
  except
    on EAtlasVcsParse do
      Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnHistoryPart.Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
begin
  ARevision := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnHistoryPart.Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
  out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnHistoryPart.Fetch(const ARemote: string): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasSvnHistoryPart.Messages(const AFileName: string; const ARevisions: TArray<string>;
  out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
  mStart: Integer;
  mCommit: TAtlasVcsLineCommit;
  mMessage: TAtlasVcsRevisionMessage;
begin
  AMessages := nil;
  if not VcsRelativePath(FRoot, AFileName, mRelative) or not AllRevisions(ARevisions) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := TAtlasVcsOutcome.Ok;
  mStart := 0;
  while (Result = TAtlasVcsOutcome.Ok) and (mStart < Length(ARevisions)) do
  begin
    Result := Svn(['log', '--xml', '-c', RevisionList(ARevisions, mStart, cMessageBatch), VcsSvnTarget(mRelative)],
      mOutput);
    Inc(mStart, cMessageBatch);
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      Break;
    end;
    try
      for mCommit in TAtlasSvnParser.ParseLog(VcsUtf8(mOutput)) do
      begin
        mMessage.Revision := mCommit.Revision;
        mMessage.Message := mCommit.Message;
        AMessages := AMessages + [mMessage];
      end;
    except
      on EAtlasVcsParse do
        Result := TAtlasVcsOutcome.Failed;
    end;
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    AMessages := nil;
  end;
end;

{ IAtlasVcsHistory (#1269) }

function TAtlasSvnHistoryPart.LineHistory(const AFileName: string; AFirstLine, ALastLine,
  AMaxRevisions: Integer; out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
var
  mRelative: string;
  mLog: TArray<TAtlasVcsLineCommit>;
  mDiffs: TArray<TAtlasSvnLogDiff>;
begin
  ACommits := nil;
  if not VcsRelativePath(FRoot, AFileName, mRelative) or (AFirstLine < 1) or (ALastLine < AFirstLine) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := ReadLineLog(mRelative, IntToStr(Max(1, AMaxRevisions)), mLog, mDiffs);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ACommits := TracedCommits(mLog, mDiffs, AFirstLine, ALastLine);
  end;
end;

{ IAtlasVcsLineOrigin (#2588) }

function TAtlasSvnHistoryPart.MergeLog(const ARelativeUrl, ARevision: string;
  out ALog: TAtlasSvnMergeLog): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mRoot: string;
begin
  ALog := Default(TAtlasSvnMergeLog);
  // Der Ordner mit trunk und branches: Die Ziele des Merges müssen darunter liegen.
  if not TAtlasSvnLayout.ProjectRoot(ARelativeUrl, mRoot) then
  begin
    mRoot := ARelativeUrl;
  end;
  Result := Svn(['log', '-g', '-v', '--xml', '-c', ARevision, '^/' + mRoot.Trim(['/']) + '@' + ARevision], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ALog := TAtlasSvnParser.ParseMergeLog(VcsUtf8(mOutput));
  end;
end;

function TAtlasSvnHistoryPart.LinesOf(const ATarget: string): TArray<string>;
var
  mOutput: TBytes;
begin
  Result := nil;
  if Svn(['cat', ATarget], mOutput) = TAtlasVcsOutcome.Ok then
  begin
    Result := VcsConsoleText(mOutput).Replace(#13#10, #10).Split([#10]);
  end;
end;

procedure TAtlasSvnHistoryPart.FindOrigin(const ALog: TAtlasSvnMergeLog;
  const ASources: TArray<TAtlasSvnMergeSource>; const AText: string; var AOrigin: TAtlasVcsLineOrigin);
var
  mSource: TAtlasSvnMergeSource;
  mTarget: string;
  mOutput: TBytes;
  mFound: Integer;
begin
  for mSource in Copy(ASources, 0, cMaxMergeSources) do
  begin
    mTarget := '^' + mSource.Path + '@' + IntToStr(mSource.Revision);
    if Svn(['blame', '--xml', mTarget], mOutput) <> TAtlasVcsOutcome.Ok then
    begin
      Continue;
    end;
    mFound := TAtlasSvnMergeTrace.LineRevision(ALog, AText, LinesOf(mTarget),
      TAtlasSvnParser.ParseBlame(VcsUtf8(mOutput)));
    // Ein Branch kann aus einem anderen übernommen haben: Die ältere Revision ist die, in der die Zeile entstand.
    if (mFound >= 0) and (StrToInt(ALog.Merged[mFound].Commit.Revision) < StrToIntDef(AOrigin.Revision, MaxInt)) then
    begin
      AOrigin.Revision := ALog.Merged[mFound].Commit.Revision;
      AOrigin.Author := ALog.Merged[mFound].Commit.Author;
      AOrigin.Date := ALog.Merged[mFound].Commit.Date;
      AOrigin.Message := ALog.Merged[mFound].Commit.Message;
      AOrigin.Path := mSource.Path;
    end;
  end;
end;

function TAtlasSvnHistoryPart.LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
  out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
var
  mRelative, mRelativeUrl: string;
  mLog: TAtlasSvnMergeLog;
  mSources: TArray<TAtlasSvnMergeSource>;
  mLines: TArray<string>;
begin
  AOrigin := Default(TAtlasVcsLineOrigin);
  if not VcsRelativePath(FRoot, AFileName, mRelative) or (ALine < 1) or not IsRevision(ARevision) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := Info(mRelativeUrl);
  try
    if Result = TAtlasVcsOutcome.Ok then
    begin
      Result := MergeLog(mRelativeUrl, ARevision, mLog);
    end;
    if (Result <> TAtlasVcsOutcome.Ok) or (mLog.Merged = nil) then
    begin
      Exit;
    end;
    mSources := TAtlasSvnMergeTrace.Sources(mLog, ('/' + TTextUris.PercentDecode(mRelativeUrl)).TrimRight(['/']) +
      '/' + mRelative);
    if mSources = nil then
    begin
      Exit;
    end;
    mLines := LinesOf(VcsSvnTarget(mRelative) + 'BASE');
    if ALine <= Length(mLines) then
    begin
      FindOrigin(mLog, mSources, mLines[ALine - 1], AOrigin);
    end;
    if AOrigin.Revision <> '' then
    begin
      AOrigin.Merge := ARevision;
    end;
  except
    on EAtlasVcsParse do
      Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasSvnHistoryPart.SearchLog(const AText: string; AMax: Integer;
  out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mRelativeUrl: string;
  mLimit, mIndex: Integer;
begin
  AEntries := nil;
  if Trim(AText) = '' then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Glob-Zeichen hätten in --search eine Bedeutung; Kennungen haben keine.
  for mIndex := 1 to Length(AText) do
  begin
    if (AText[mIndex] < ' ') or CharInSet(AText[mIndex], ['*', '?', '[', ']', '\']) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
  end;
  Result := Info(mRelativeUrl);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mLimit := AMax;
  if mLimit < 1 then
  begin
    mLimit := 1;
  end;
  Result := Svn(['log', '--xml', '-v', '--search', AText, '-l', IntToStr(mLimit), '^/'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AEntries := TAtlasSvnParser.ParseLog(VcsUtf8(mOutput), FRoot, TTextUris.PercentDecode(mRelativeUrl));
  except
    on EAtlasVcsParse do
    begin
      AEntries := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasSvnHistoryPart.BranchPlace(const AOptions: TAtlasVcsSvnBranchOptions;
  out APath, AFolder: string): TAtlasVcsOutcome;
var
  mDir: string;
begin
  AFolder := '';
  Result := SvnBranchTarget(FCommand, FRoot, FScope, mDir, APath);
  // An der Wurzel des Repositorys (Pfad leer) gilt weiter ein Ort, der mit "^/" beginnt.
  if Result in [TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Failed] then
  begin
    Result := TAtlasVcsOutcome.Failed;
    if TAtlasVcsBranchCleanup.SvnBranchesFolder(AOptions.Location, APath, AFolder) then
    begin
      Result := TAtlasVcsOutcome.Ok;
    end;
  end;
end;

function TAtlasSvnHistoryPart.AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mPath, mFolder: string;
begin
  ABranches := nil;
  // Derselbe Ort wie beim Beginnen (#1290): vcs.branch.svn.location.
  Result := BranchPlace(AOptions, mPath, mFolder);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := Svn(['list', '--xml', '^/' + mFolder], mOutput);
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    // svn info schreibt den Pfad mit %XX, svn list die Namen im Klartext.
    ABranches := TAtlasSvnParser.ParseList(VcsUtf8(mOutput),
      TTextUris.PercentDecode(TAtlasVcsBranchCleanup.SvnNameUnder(mFolder, mPath)));
  except
    on EAtlasVcsParse do
    begin
      ABranches := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasSvnHistoryPart.CountRevisions(const AArguments: TArray<string>;
  out ACount: Integer): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ACount := -1;
  Result := TAtlasVcsOutcome.Failed;
  if AArguments <> nil then
  begin
    Result := Svn(AArguments, mOutput);
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ACount := TAtlasVcsBranchCleanup.ParseEligible(VcsUtf8(mOutput));
    if ACount < 0 then
    begin
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasSvnHistoryPart.ComparedPaths(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranchPath, AMainPath: string): TAtlasVcsOutcome;
var
  mPath, mFolder, mRoot: string;
  mLayout: Boolean;
begin
  ABranchPath := '';
  AMainPath := '';
  if not VcsSafeBranchName(ABranch) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := BranchPlace(AOptions, mPath, mFolder);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  AMainPath := Trim(ABase);
  if AMainPath = '' then
  begin
    AMainPath := cTrunk;
  end;
  mLayout := TAtlasSvnLayout.ProjectRoot(mPath, mRoot);
  AMainPath := TAtlasSvnLayout.MainPath(AMainPath, mLayout, mRoot);
  ABranchPath := mFolder + '/' + ABranch;
end;

function TAtlasSvnHistoryPart.Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AAhead, ABehind: Integer): TAtlasVcsOutcome;
var
  mMain, mBranch: string;
begin
  AAhead := -1;
  ABehind := -1;
  Result := ComparedPaths(ABranch, ABase, AOptions, mBranch, mMain);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := CountRevisions(TAtlasVcsBranchCleanup.SvnEligibleArguments(mBranch, mMain), AAhead);
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := CountRevisions(TAtlasVcsBranchCleanup.SvnEligibleArguments(mMain, mBranch), ABehind);
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    AAhead := -1;
  end;
end;

function TAtlasSvnHistoryPart.ListBranches(const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
var
  mRefs: TArray<TAtlasVcsRef>;
  mIndex: Integer;
begin
  ABranches := nil;
  Result := AllBranches(AOptions, mRefs);
  SetLength(ABranches, Length(mRefs));
  for mIndex := 0 to High(mRefs) do
  begin
    ABranches[mIndex].Name := mRefs[mIndex].Name;
    ABranches[mIndex].LocalName := mRefs[mIndex].LocalName;
    ABranches[mIndex].Remote := True;
    ABranches[mIndex].Current := mRefs[mIndex].Current;
    ABranches[mIndex].Tip := mRefs[mIndex].Revision;
    ABranches[mIndex].TipDate := mRefs[mIndex].TipDate;
    ABranches[mIndex].Author := mRefs[mIndex].Author;
    ABranches[mIndex].Ahead := -1;
    ABranches[mIndex].Behind := -1;
  end;
end;

function TAtlasSvnHistoryPart.MeasureBranch(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
begin
  Result := Distance(ABranch.Name, ABase, AOptions, ABranch.Ahead, ABranch.Behind);
  ABranch.State := TAtlasVcsBranchCleanup.StateOf(ABranch.Ahead, False);
  if ABranch.State = TAtlasVcsBranchMergeState.Contained then
  begin
    Result := CheckOwnRevisions(ABase, AOptions, ABranch);
  end;
end;

function TAtlasSvnHistoryPart.CheckOwnRevisions(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
var
  mPath, mMain: string;
  mOutput: TBytes;
  mMerged: Integer;
begin
  Result := ComparedPaths(ABranch.Name, ABase, AOptions, mPath, mMain);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := Svn(TAtlasVcsBranchCleanup.SvnOwnArguments(mPath), mOutput);
  end;
  if (Result = TAtlasVcsOutcome.Ok) and not TAtlasVcsBranchCleanup.HasOwnRevisions(VcsUtf8(mOutput)) then
  begin
    // Nach dem Umbenennen des Branchs oder eines Ordners darüber endet der Verlauf an der Kopie.
    Result := CountRevisions(TAtlasVcsBranchCleanup.SvnMergedArguments(mPath, mMain), mMerged);
    if mMerged = 0 then
    begin
      ABranch.State := TAtlasVcsBranchMergeState.Unused;
    end;
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    ABranch.State := TAtlasVcsBranchMergeState.Unknown;
  end;
end;

function TAtlasSvnHistoryPart.CheckServer(var ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
var
  mIndex, mRevision: Integer;
  mOutput: TBytes;
begin
  Result := Svn(['info', '--show-item', 'revision', '^/'], mOutput);
  if (Result <> TAtlasVcsOutcome.Ok) or not TryStrToInt(Trim(VcsUtf8(mOutput)), mRevision) or (mRevision <= 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ABranches) do
  begin
    ABranches[mIndex].Peg := IntToStr(mRevision);
  end;
end;

function TAtlasSvnHistoryPart.BranchesFolder(const AOptions: TAtlasVcsSvnBranchOptions;
  out AFolder: string): TAtlasVcsOutcome;
var
  mPath: string;
begin
  Result := BranchPlace(AOptions, mPath, AFolder);
end;

function TAtlasSvnHistoryPart.ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile;
  ABefore: Boolean; out AContent: TBytes): TAtlasVcsOutcome;
var
  mRevision: Integer;
begin
  AContent := nil;
  if not TryStrToInt(ARevision, mRevision) or (mRevision <= 0) or (Copy(AFile.RepositoryPath, 1, 1) <> '/') then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  if (ABefore and (AFile.Kind = TAtlasVcsChangeKind.Added)) or
    (not ABefore and (AFile.Kind = TAtlasVcsChangeKind.Deleted)) then
  begin
    Exit(TAtlasVcsOutcome.Ok);
  end;
  if ABefore then
  begin
    Dec(mRevision);
  end;
  if mRevision <= 0 then
  begin
    Exit(TAtlasVcsOutcome.Ok);
  end;
  // Peg-Revision: der Pfad, wie er in dieser Revision hieß.
  Result := Svn(['cat', '^' + AFile.RepositoryPath + '@' + IntToStr(mRevision)], AContent);
end;

{ TAtlasSvnComparisonPart (#898, #2583) }

constructor TAtlasSvnComparisonPart.Create(const AController: IInterface; const ARoot: string;
  const ARunner: IAtlasVcsRunner; ACommand: TAtlasVcsCommand; const AScope: string);
begin
  inherited Create(AController, ARoot, ARunner, ACommand);
  FScope := AScope;
end;

function TAtlasSvnComparisonPart.Remote(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := FCommand.RunRemote(TAtlasVcsKind.Svn, AArguments + ['--non-interactive'], AOutput);
end;

function TAtlasSvnComparisonPart.BranchPath(out APath: string): TAtlasVcsOutcome;
var
  mDir: string;
begin
  Result := SvnBranchTarget(FCommand, FRoot, FScope, mDir, APath);
end;

function TAtlasSvnComparisonPart.BranchStand(const AName: string; out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
var
  mPath, mProject, mRevision: string;
  mOutput: TBytes;
begin
  AStand := TAtlasVcsBaseStand.Make('', '');
  if not VcsSafeBranchName(AName) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := BranchPath(mPath);
  if (Result = TAtlasVcsOutcome.Ok) and not TAtlasSvnLayout.ProjectRoot(mPath, mProject) then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mPath := AName;
  if mPath <> cTrunk then
  begin
    mPath := cBranches + '/' + mPath;
  end;
  if mProject <> '' then
  begin
    mPath := mProject + '/' + mPath;
  end;
  Result := Remote(['info', '--show-item', 'revision', '^/' + mPath + '@HEAD'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    mRevision := Trim(VcsUtf8(mOutput));
    AStand := TAtlasVcsBaseStand.Make(mRevision, mPath);
  end;
end;

/// <summary>Legt AXml (svn log -v --xml) APath oder einen Ordner darüber als Kopie an?</summary>
function IsCopied(const AXml, APath: string): Boolean;
var
  mReader: TAtlasVcsXmlReader;
  mCopied: Boolean;
begin
  Result := False;
  mCopied := False;
  mReader := TAtlasVcsXmlReader.Create(AXml);
  try
    while mReader.Next do
    begin
      if mReader.Node = TAtlasVcsXmlNode.StartTag then
      begin
        mCopied := (mReader.Name = 'path') and (mReader.Attr('copyfrom-path') <> '');
      end
      else if mCopied and (mReader.Node = TAtlasVcsXmlNode.Text) then
      begin
        Result := Result or ('/' + APath + '/').StartsWith(mReader.Value + '/');
      end;
    end;
  finally
    mReader.Free;
  end;
end;

function TAtlasSvnComparisonPart.CopyRevision(out ARevision: string): TAtlasVcsOutcome;
var
  mPath, mPrefix, mText: string;
  mDepth: Integer;
  mCopied: Boolean;
  mOutput: TBytes;
  mLog: TArray<TAtlasVcsLineCommit>;
begin
  ARevision := '';
  Result := BranchPath(mPath);
  // Auch ein Unterordner von trunk zweigt nirgends ab.
  if (Result <> TAtlasVcsOutcome.Ok) or (TAtlasSvnLayout.BranchPart(mPath, mPrefix, mDepth) and
    ('/' + mPrefix).EndsWith('/' + cTrunk)) then
  begin
    Exit;
  end;
  Result := Remote(['log', '--stop-on-copy', '-q', '-v', '--xml', '-r', '1:HEAD', '-l', '1', '^/' + mPath + '@HEAD'],
    mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mCopied := False;
  try
    mText := VcsUtf8(mOutput);
    mLog := TAtlasSvnParser.ParseLog(mText);
    mCopied := IsCopied(mText, TTextUris.PercentDecode(mPath));
  except
    on EAtlasVcsParse do
      mLog := nil;
  end;
  if Length(mLog) = 0 then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Ein Ordner, der einfach angelegt wurde, hat keinen Abzweigpunkt.
  if mCopied then
  begin
    ARevision := mLog[0].Revision;
  end;
end;

function TAtlasSvnComparisonPart.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
var
  mRevision: Integer;
begin
  AStand := TAtlasVcsBaseStand.Make('', '');
  Result := TAtlasVcsOutcome.Ok;
  case ABase.Kind of
    TAtlasVcsBaseKind.WorkingCopy:
      ; // BASE: der leere Stand.
    TAtlasVcsBaseKind.Upstream:
      AStand.Revision := 'HEAD';
    TAtlasVcsBaseKind.Branch:
      Result := BranchStand(ABase.Name, AStand);
    TAtlasVcsBaseKind.BranchPoint:
      Result := CopyRevision(AStand.Revision);
    TAtlasVcsBaseKind.Revision:
      if TryStrToInt(ABase.Name.TrimLeft(['r', 'R']), mRevision) and (mRevision > 0) then
      begin
        AStand.Revision := IntToStr(mRevision);
      end
      else
      begin
        Result := TAtlasVcsOutcome.Failed;
      end;
  end;
end;

function TAtlasSvnComparisonPart.CatForgotten(const AFileName, ARevision: string; out AContent: TBytes;
  out AFound: Boolean): TAtlasVcsOutcome;
var
  mRelative, mPath: string;
begin
  AContent := nil;
  AFound := False;
  Result := TAtlasVcsOutcome.Failed;
  if VcsRelativePath(FRoot, AFileName, mRelative) then
  begin
    Result := SvnRelativeUrl(FCommand, '.', mPath);
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    if mPath <> '' then
    begin
      mPath := mPath + '/';
    end;
    Result := FCommand.RunSvnCat(['cat', '^/' + mPath + mRelative + '@' + ARevision, '--non-interactive'], AContent,
      AFound);
  end;
end;

function TAtlasSvnComparisonPart.ContentInNested(const APath, APrefix: string; const AStand: TAtlasVcsBaseStand;
  out AContent: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
var
  mRoot: string;
  mOutput: TBytes;
begin
  AContent := nil;
  AFound := False;
  Result := SvnRelativeUrl(FCommand, '.', mRoot);
  if (Result <> TAtlasVcsOutcome.Ok) or not mRoot.StartsWith(APrefix + '/') then
  begin
    Exit;
  end;
  // Die Wurzel liegt tiefer als branches/<Ordner>. Gibt es ihren Rest auch im anderen Branch, ist sie ein Ordner des
  // Projekts, und die Datei fehlt dort; gibt es ihn nicht, ist sie selbst der Branch.
  Result := Remote(['info', '^/' + AStand.Path + mRoot.Substring(Length(APrefix)) + '@' + AStand.Revision], mOutput);
  if Result <> TAtlasVcsOutcome.Failed then
  begin
    Exit;
  end;
  Result := FCommand.RunSvnCat(['cat', '^/' + AStand.Path + APath.Substring(Length(mRoot)) + '@' + AStand.Revision,
    '--non-interactive'], AContent, AFound);
end;

function TAtlasSvnComparisonPart.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand;
  out AContent: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
var
  mRelative, mPath, mPrefix: string;
  mDepth: Integer;
begin
  if AStand.Path = '' then
  begin
    Result := CatFile(FCommand, FRoot, AFileName, AStand.Revision, AContent, AFound);
    if (Result = TAtlasVcsOutcome.Ok) and not AFound and (AStand.Revision <> '') then
    begin
      Result := CatForgotten(AFileName, AStand.Revision, AContent, AFound);
    end;
    Exit;
  end;
  AContent := nil;
  AFound := False;
  Result := TAtlasVcsOutcome.Failed;
  if VcsRelativePath(FRoot, AFileName, mRelative) then
  begin
    Result := SvnRelativeUrl(FCommand, VcsSvnTarget(mRelative), mPath);
  end;
  if (Result = TAtlasVcsOutcome.Ok) and not TAtlasSvnLayout.BranchPart(mPath, mPrefix, mDepth) then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    // Derselbe Pfad unter dem anderen Branch.
    Result := FCommand.RunSvnCat(['cat', '^/' + AStand.Path + mPath.Substring(Length(mPrefix)) + '@' +
      AStand.Revision, '--non-interactive'], AContent, AFound);
    if (Result = TAtlasVcsOutcome.Ok) and not AFound then
    begin
      Result := ContentInNested(mPath, mPrefix, AStand, AContent, AFound);
    end;
  end;
end;

function TAtlasSvnComparisonPart.ChangesSince(const ARevision: string;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
const
  cBase = 'BASE';
var
  mRevision, mDir, mPath, mRelative, mTarget: string;
  mNumber: Integer;
  mOutput: TBytes;
  mLocal: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  AChanges := nil;
  mRevision := cBase;
  if ARevision <> '' then
  begin
    if not TryStrToInt(ARevision, mNumber) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
    mRevision := IntToStr(mNumber);
  end;
  mTarget := '.';
  if (FScope <> '') and (SvnBranchTarget(FCommand, FRoot, FScope, mDir, mPath) = TAtlasVcsOutcome.Ok) and
    VcsRelativePath(FRoot, mDir, mRelative) then
  begin
    mTarget := VcsSvnTarget(mRelative);
  end;
  Result := Remote(['diff', '--summarize', '--xml', '-r', mRevision, mTarget], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := ReadStatus(FCommand, FRoot, [mTarget], mLocal);
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AChanges := TAtlasSvnParser.ParseSummary(VcsUtf8(mOutput), FRoot);
  except
    on EAtlasVcsParse do
      Exit(TAtlasVcsOutcome.Failed);
  end;
  for mChange in mLocal do
  begin
    if mChange.Kind = TAtlasVcsChangeKind.Untracked then
    begin
      AChanges := AChanges + [mChange];
    end;
  end;
end;

function TAtlasSvnComparisonPart.RenamedFrom(const AFileName, AOldRevision, ANewRevision: string;
  out AOldName: string): TAtlasVcsOutcome;
begin
  AOldName := '';
  Result := TAtlasVcsOutcome.Ok;
end;

end.
