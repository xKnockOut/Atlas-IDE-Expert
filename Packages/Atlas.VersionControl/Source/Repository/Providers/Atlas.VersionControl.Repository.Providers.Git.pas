/// <summary>Umsetzung der Versionsverwaltung für Git über die Kommandozeile (#571).</summary>
/// <remarks>Jeder Aufruf läuft in der Wurzel des Repositorys mit
///   --no-optional-locks   status schreibt den Index nicht zurück und stört so
///                         nie ein gleichzeitiges git im Terminal oder Client
///   -c core.quotepath=off Pfade als UTF-8 statt Oktalfolgen
///   -c color.ui=false     keine Farbcodes
///   -c log.showSignature=false, -c i18n.logOutputEncoding=UTF-8
///                         log ohne die Zeilen von gpg und Nachrichten als UTF-8, gleich was der Benutzer eingestellt
///                         hat
/// Dateiinhalt und alte Nachrichten sind trotzdem nicht immer UTF-8: VcsMixedText.
/// Unter Windows kann ein Dateiname anders geschrieben sein als im Index (aus der IDE, nach dem Umbenennen): show,
/// blame und log -L fragen nach einem Fehler einmal mit der Schreibweise des Index (RunGitOnFile).
/// Endet ein schreibender Befehl am Zeitlimit oder mit der IDE, bliebe .git/index.lock liegen, und jeder weitere
/// scheiterte: RunGitWrite räumt die eigene Sperre weg, nie eine, die vorher schon da war.
/// Befehle:
///   Head      status --porcelain=v2 --branch -z --untracked-files=no
///   Changes   status --porcelain=v2 --branch -z --untracked-files=all
///   FileAt    show &lt;Revision&gt;:&lt;Pfad&gt;        (Revision '' = HEAD)
///   SubmoduleStatus submodule status --recursive (#1292, ohne Server)
///   TagsAtHead tag --no-column --points-at HEAD --sort=-version:refname (#2642)
///   IgnoredPaths ls-files --others --ignored --exclude-standard --directory -z (#2303)
///   Blame     blame --porcelain -- &lt;Pfad&gt;
/// Nicht gesicherte Arbeit (IAtlasVcsLocalWork, #762), ohne fetch:
///   Branches  for-each-ref --format=… refs/heads
///   Stashes   stash list --format=…
///   Remotes   remote
///   Outgoing  log --format=… --max-count=N refs/heads/&lt;Branch&gt; --not &lt;Upstream&gt;|--remotes
///   ChangesIn diff --name-status -z --no-renames &lt;Revision&gt;^1 &lt;Revision&gt;
///   Push      push --porcelain [--set-upstream] &lt;Remote&gt; refs/heads/&lt;Branch&gt;:&lt;Ref&gt;
///             (wie Fetch und Pull ohne Rückfrage; fehlt die Anmeldung,
///             LoginNeeded, #1287)
/// Eingehende Commits (IAtlasVcsIncoming, #755):
///   Resolve   rev-parse --verify --quiet &lt;Ref&gt;^{commit}
///   Incoming  log --format=… --name-only -z --no-renames --max-count=N &lt;Upstream&gt; --not &lt;Stände&gt;
///   Fetch     -c credential.interactive=never -c core.askPass= fetch --quiet --no-tags [&lt;Remote&gt;]
///             (Git Credential Manager fragt nicht, git selbst ruft kein
///             Kennwortfenster; dazu setzt der Prozessläufer
///             GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never. Fehlt die
///             Anmeldung, LoginNeeded statt Failed (#1287). Das Zeitlimit setzt
///             der Aufrufer.)
/// Holen (IAtlasVcsUpdate, #764):
///   Pull      wie git pull --ff-only, aber in zwei Schritten: fetch --quiet mit dem Zeitlimit des Aufrufers, dann
///             merge --ff-only --quiet &lt;Commit&gt; ohne Netz mit dem langen. Den Commit nennt .git/FETCH_HEAD.
///             Mit submodule.recurse danach submodule update --recursive.
/// Merge-Konflikte (IAtlasVcsConflicts, #1892), ohne Netz:
///   MarkResolved   add -- :(literal)&lt;Pfad&gt;
///   ConflictMarker ChangeMarker und der Zeitstempel von .git/index (kein Prozess): Dort stehen die Dateien im
///                  Konflikt, und merge, add und merge --abort schreiben ihn neu.
/// Branch für ein Issue (IAtlasVcsBranching, #765), ohne Netz:
///   BranchExists       for-each-ref --format=%(refname) refs/heads/&lt;Name&gt;
///   RemoteBranchExists for-each-ref --format=%(refname) refs/remotes/origin/&lt;Name&gt;
///   RunStep            Schritte aus Atlas.VersionControl.Repository.BranchPlan (#1288), z. B.
///                      checkout --quiet --no-track -b &lt;Name&gt; &lt;Basis&gt; --;
///                      mit Remote wie Fetch ohne Rückfrage
///   SwitchBranch       checkout --quiet &lt;Name&gt; --
///   HookFolders  rev-parse --git-path hooks --git-dir
/// Issues der Zeilenhistorie (IAtlasVcsLineHistory, #1275), ohne Netz:
///   Messages     log --no-walk=unsorted --format=… &lt;Commits&gt; --   (je 100 Commits ein Aufruf)
///   LineHistory  log --format=… --max-count=N --no-color --no-ext-diff -L&lt;a&gt;,&lt;b&gt;:&lt;Pfad&gt;
/// Ursprung einer Zeile hinter einem Merge (IAtlasVcsLineOrigin, #2588), ohne Netz: blame nennt schon den Commit im
/// Branch, einen Merge nur, wenn er die Zeile selbst geändert hat. LineOrigin nennt dazu den Merge, der ihn brachte:
///   log --ancestry-path --format=%H %P &lt;Commit&gt;..HEAD --
///   Das sind alle Commits, die den Commit enthalten; der älteste davon auf der Hauptlinie (immer erster Elternteil)
///   ist der Merge. --first-parent dazu fände ihn nur, wenn der Commit der letzte seines Branchs war.
/// Entwicklung zu einem Issue (IAtlasVcsHistory, #1269), ohne Netz:
///   SearchLog    log --all --fixed-strings --regexp-ignore-case --grep=&lt;Text&gt;
///                --format=… --name-status -z --no-renames --max-count=N
///   AllBranches  for-each-ref --format=… refs/heads refs/remotes
///   Distance     rev-list --left-right --count &lt;Basis&gt;...&lt;Branch&gt;
///   ContentOf    show &lt;Revision&gt;:&lt;Pfad&gt; bzw. show &lt;Revision&gt;^1:&lt;Pfad&gt;; scheitert es,
///                ls-tree -z --full-tree &lt;Revision&gt; -- &lt;Pfad&gt;: Ein Submodul hat
///                keinen Inhalt, nur seinen Commit
///                (neue Datei davor bzw. gelöschte danach: leer ohne Prozess)
/// Branch-Übersicht (IAtlasVcsBranchOverview, #2586), ohne Netz: ListBranches = for-each-ref und worktree list,
/// MeasureBranch = rev-list, dazu merge-tree und rev-parse für gleichwertig enthaltene (Argumente aus
/// Atlas.VersionControl.Repository.BranchCleanup).
/// Vergleichsbasis (IAtlasVcsComparison, #898, #2583), ohne Netz:
///   ResolveBase  Upstream: rev-parse --verify --quiet @{upstream}^{commit};
///                Branch: for-each-ref --format=… refs/heads/&lt;Name&gt; refs/remotes/&lt;Name&gt;
///                refs/remotes/origin/&lt;Name&gt; (der erste vorhandene gilt);
///                Abzweigpunkt: for-each-ref (origin vor lokal), dann merge-base HEAD &lt;Commit&gt;
///   ContentAt    show &lt;Commit&gt;:&lt;Pfad&gt;, bei einem Fehler dazu
///                ls-tree --name-only &lt;Commit&gt; -- &lt;Pfad&gt; (leer: Datei fehlt)
///   Fehlt der erste Vorgänger eines Commits: cat-file -p nennt ihn auch, wenn er nur im flachen Klon fehlt
/// Geänderte Dateien seit einem Stand (IAtlasVcsChangedFiles, #2055), ohne Netz:
///   ChangesSince diff --name-status -z -M &lt;Commit&gt; --, dann ls-files -z --others --exclude-standard
///   RenamedFrom  diff --name-status -z -M --diff-filter=R &lt;alt&gt; [&lt;neu&gt;] --
/// Staging (IAtlasVcsStaging, #898), ohne Netz:
///   StagedContent show :&lt;Pfad&gt;
///   StagedForm    check-attr -z working-tree-encoding text eol -- &lt;Pfad&gt;, dazu config core.autocrlf
///   StagePatch    apply --cached --whitespace=nowarn &lt;Temp-Datei&gt;
///   StagingMarker Zeitstempel von .git/index
///   StagedStamp   Hash über diff-index --cached --raw -z --no-renames --no-abbrev HEAD --
///   UnstagedPaths diff --name-only -z --no-renames --no-ext-diff
/// Inhalte vieler Dateien (IAtlasVcsContents): Atlas.VersionControl.Repository.Providers.Git.Internals.Contents.
/// Commits aufteilen (IAtlasVcsCommitSplit, #2589):
/// Atlas.VersionControl.Repository.Providers.Git.Internals.CommitSplit. ChangeMarker liest nur Dateien: .git/HEAD
/// (Inhalt und Zeitstempel), die Datei des Branchs unter refs/heads und packed-refs. In Worktrees und
/// Submodulen ist .git eine Datei mit "gitdir: …".</remarks>
unit Atlas.VersionControl.Repository.Providers.Git;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Contract.ChangedFiles,
  Atlas.VersionControl.Repository.Contract.Contents,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Providers.Git.Internals.CommitSplit,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>Zeilen- und Projektgeschichte, Branches, Tags und ignorierte Pfade von Git, Teil von
  /// TAtlasGitVersionControl: Wurzel und Befehl gehören dem Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasGitHistoryPart = class(TAggregatedObject, IAtlasVcsIncoming, IAtlasVcsLineHistory, IAtlasVcsLineOrigin,
    IAtlasVcsHistory, IAtlasVcsBranchOverview, IAtlasVcsTags, IAtlasVcsIgnored)
  public const
    /// <summary>Höchstens so viele Commits je Aufruf von Messages (Länge der Befehlszeile).</summary>
    cMessageBatch = 100;
  private
    FRoot: string;
    FCommand: TAtlasVcsCommand;
    /// <summary>git ohne Netz mit den festen Optionen (Kopf der Unit) in der Wurzel.</summary>
    function Git(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Ausgabe von git rev-list --left-right --count mit AArguments; leere Argumente (unsicherer Name)
    /// Failed, ohne Ergebnis -1.</summary>
    function CountDistance(const AArguments: TArray<string>; out AAhead, ABehind: Integer): TAtlasVcsOutcome;
    /// <summary>Ist APath in ARevision ein Submodul? AContent nennt dann seinen Commit wie git diff.</summary>
    function SubmoduleOf(const ARevision, APath: string; out AContent: TBytes): Boolean;
    /// <summary>Ein Merge von ABranch in ABase änderte nichts: gleichwertig enthalten (Squash oder Rebase).</summary>
    function SameTree(const ABase: string; const ABranch: TAtlasVcsBranchStatus): Boolean;
    /// <summary>Ändert der Branch seit dem Abzweig von ABase noch eine Datei? Nach Commit und Revert nicht.</summary>
    function HasOwnFiles(const ABase: string; const ABranch: TAtlasVcsBranchStatus): Boolean;
    /// <summary>Nennt .git/info/attributes einen Merge-Treiber? Dafür hat git keinen Schalter. Nicht lesbar heißt ja.
    /// </summary>
    function HasMergeDriver: Boolean;
  public
    /// <summary>Teil des Ganzen AController mit dessen Wurzel ARoot und Befehl ACommand (gehört dem Ganzen).</summary>
    constructor Create(const AController: IInterface; const ARoot: string; ACommand: TAtlasVcsCommand);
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
    { IAtlasVcsTags }
    /// <inheritdoc/>
    function TagsAtHead(out ATags: TArray<string>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
      out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Fetch(const ARemote: string): TAtlasVcsOutcome;
    { IAtlasVcsIgnored }
    /// <inheritdoc/>
    function IgnoredPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
  end;

  /// <summary>Vergleichsbasis, Staging-Bereich (#898), Merge-Konflikte (#1892) und Inhalte vieler Dateien von Git, Teil
  /// von TAtlasGitVersionControl: Wurzel und Befehl gehören dem Ganzen, das auch die Referenzen zählt.</summary>
  TAtlasGitComparisonPart = class(TAggregatedObject, IAtlasVcsComparison, IAtlasVcsStaging, IAtlasVcsChangedFiles,
    IAtlasVcsConflicts, IAtlasVcsContents)
  private
    FRoot: string;
    FCommand: TAtlasVcsCommand;
    /// <summary>Commit des ersten vorhandenen Refs aus ARefs (volle Namen) mit einem Aufruf; Failed ohne.</summary>
    function FirstCommit(const ARefs: TArray<string>; out ACommit: string): TAtlasVcsOutcome;
    /// <summary>Einzeilige Antwort von git (ein Hash); Failed, wenn sie leer ist.</summary>
    function OneLine(const AArguments: TArray<string>; out ALine: string): TAtlasVcsOutcome;
    /// <summary>Commit des Branchs AName: lokal, sonst Remote-Branch.</summary>
    function BranchCommit(const AName: string; out ACommit: string): TAtlasVcsOutcome;
    /// <summary>Gibt es den Commit ARevision, aber AFileName darin nicht?</summary>
    function FileMissing(const AFileName, ARevision: string): Boolean;
    /// <summary>Hat der Commit ACommit einen Vorgänger, auch wenn der im flachen Klon fehlt?</summary>
    function HasParent(const ACommit: string): Boolean;
    /// <summary>Gemeinsamer Vorgänger von HEAD und dem Hauptbranch AMainBranch ('' = main, sonst master).</summary>
    function BranchPoint(const AMainBranch: string; out ACommit: string): TAtlasVcsOutcome;
    /// <summary>Geänderte Dateien zwischen den Ständen AStands (einer: gegen die Arbeitskopie), Umbenennungen
    /// erkannt; AOptions kommt vor die Stände.</summary>
    function NameStatus(const AStands, AOptions: TArray<string>;
      out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
  public
    /// <summary>Teil des Ganzen AController mit dessen Wurzel ARoot und Befehl ACommand (gehört dem Ganzen).</summary>
    constructor Create(const AController: IInterface; const ARoot: string; ACommand: TAtlasVcsCommand);
    { IAtlasVcsComparison }
    /// <inheritdoc/>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
    { IAtlasVcsStaging }
    /// <inheritdoc/>
    function StagedContent(const AFileName: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function StagedForm(const AFileName: string): TAtlasVcsStagedForm;
    /// <inheritdoc/>
    function StagedPath(const AFileName: string): string;
    /// <inheritdoc/>
    function StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function StagingMarker: string;
    /// <inheritdoc/>
    function StagedStamp(out AStamp: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function UnstagedPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
    { IAtlasVcsChangedFiles }
    /// <inheritdoc/>
    function ChangesSince(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function RenamedFrom(const AFileName, AOldRevision, ANewRevision: string; out AOldName: string): TAtlasVcsOutcome;
    { IAtlasVcsConflicts }
    /// <inheritdoc/>
    function MarkResolved(const AFileName: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ConflictMarker: string;
    { IAtlasVcsContents }
    /// <inheritdoc/>
    function Contents(const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
      out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
  end;

  TAtlasGitVersionControl = class(TInterfacedObject, IAtlasVersionControl, IAtlasVcsLocalWork, IAtlasVcsIncoming,
    IAtlasVcsUpdate, IAtlasVcsBranching, IAtlasVcsSubmodules,
    IAtlasVcsLineHistory, IAtlasVcsLineOrigin,
    IAtlasVcsHistory, IAtlasVcsBranchOverview, IAtlasVcsTags, IAtlasVcsComparison, IAtlasVcsStaging,
    IAtlasVcsChangedFiles, IAtlasVcsCommitSplit, IAtlasVcsConflicts, IAtlasVcsIgnored, IAtlasVcsContents)
  public const
    /// <summary>Höchstens so viele Commits je Aufruf von Messages (Länge der Befehlszeile).</summary>
    cMessageBatch = TAtlasGitHistoryPart.cMessageBatch;
  private
    FRoot: string;
    FRunner: IAtlasVcsRunner;
    FCommand: TAtlasVcsCommand;
    FHistoryPart: TAtlasGitHistoryPart;
    FComparisonPart: TAtlasGitComparisonPart;
    FCommitSplitPart: TAtlasGitCommitSplitPart;
    /// <summary>git ohne Netz mit den festen Optionen (Kopf der Unit) in der Wurzel.</summary>
    function Git(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>git status --porcelain=v2 als Head und Änderungen; AUntracked nimmt unversionierte Dateien mit. Failed
    /// bei unlesbarer Ausgabe.</summary>
    function Status(AUntracked: Boolean; out AHead: TAtlasVcsHead;
      out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
  public
    /// <summary>ARoot: Ordner mit .git. AExecutable: vollständiger Pfad von git ('' = nicht installiert).</summary>
    constructor Create(const ARoot: string; const ARunner: IAtlasVcsRunner; const AExecutable: string;
      ATimeoutMs: Cardinal); overload;
    /// <summary>Wie oben mit dem Zeitlimit TAtlasVcsCommand.cDefaultTimeoutMs.</summary>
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
    /// <summary>SVN-Optionen (#1290) gelten hier nicht: wie oben.</summary>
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
    { IAtlasVcsSubmodules }
    /// <inheritdoc/>
    function SubmoduleStatus(out AText: string): TAtlasVcsOutcome;
    /// <summary>Ordner mit den Verwaltungsdaten: ARoot\.git oder das Ziel von "gitdir:"; '' ohne.</summary>
    class function GitDir(const ARoot: string): string; static;
    /// <summary>IAtlasVcsIncoming, IAtlasVcsLineHistory, IAtlasVcsLineOrigin, IAtlasVcsHistory,
    /// IAtlasVcsBranchOverview, IAtlasVcsTags und IAtlasVcsIgnored.</summary>
    property HistoryPart: TAtlasGitHistoryPart read FHistoryPart
      implements IAtlasVcsIncoming, IAtlasVcsLineHistory, IAtlasVcsLineOrigin, IAtlasVcsHistory,
      IAtlasVcsBranchOverview, IAtlasVcsTags, IAtlasVcsIgnored;
    /// <summary>IAtlasVcsComparison, IAtlasVcsStaging, IAtlasVcsChangedFiles, IAtlasVcsConflicts und
    /// IAtlasVcsContents.</summary>
    property ComparisonPart: TAtlasGitComparisonPart read FComparisonPart
      implements IAtlasVcsComparison, IAtlasVcsStaging, IAtlasVcsChangedFiles, IAtlasVcsConflicts,
      IAtlasVcsContents;
    /// <summary>IAtlasVcsCommitSplit.</summary>
    property CommitSplitPart: TAtlasGitCommitSplitPart read FCommitSplitPart implements IAtlasVcsCommitSplit;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Detection,
  Atlas.VersionControl.Repository.Internals.Text,
  Atlas.VersionControl.Repository.Internals.GitParser,
  Atlas.VersionControl.Repository.Providers.Git.Internals.Contents;

const
  /// <summary>Kürzester abgekürzter Hash (core.abbrev) und Länge eines SHA-256-Hashs.</summary>
  cShortHashLength = 7;
  cLongHashLength = 64;
  /// <summary>Anfang von .git/HEAD auf einem Branch.</summary>
  cHeadRef = 'ref: ';
  /// <summary>Aktueller Commit.</summary>
  cHead = 'HEAD';
  /// <summary>Volle Namen: lokale Branches, Remote-Branches und die von origin.</summary>
  cLocalRefs = 'refs/heads/';
  cRemoteRefs = 'refs/remotes/';
  cOriginRefs = 'refs/remotes/origin/';
  /// <summary>Trennt Hash und Ref in der Antwort; in Ref-Namen nicht erlaubt.</summary>
  cRefSeparator = ':';
  /// <summary>Befehle, die den Index sperren.</summary>
  cIndexWriters: array[0..4] of string = ('add', 'apply', 'checkout', 'merge', 'stash');
  /// <summary>So oft und mit dieser Pause versucht DeleteHeldFile die Sperre zu löschen: Der beendete Prozess hält sie
  /// noch einen Moment offen.</summary>
  cLockAttempts = 10;
  cLockPauseMs = 50;

function Stamp(const AFileName: string): string;
var
  mAge: TDateTime;
begin
  if FileAge(AFileName, mAge) then
  begin
    Result := FloatToStr(mAge, TFormatSettings.Invariant);
  end
  else
  begin
    Result := '-';
  end;
end;

{ TAtlasGitVersionControl }

constructor TAtlasGitVersionControl.Create(const ARoot: string; const ARunner: IAtlasVcsRunner;
  const AExecutable: string; ATimeoutMs: Cardinal);
begin
  inherited Create;
  FRoot := VcsNormalizeDir(ARoot);
  FRunner := ARunner;
  FCommand := TAtlasVcsCommand.Create(ARunner, AExecutable, FRoot, ATimeoutMs);
  FHistoryPart := TAtlasGitHistoryPart.Create(Self, FRoot, FCommand);
  FComparisonPart := TAtlasGitComparisonPart.Create(Self, FRoot, FCommand);
  FCommitSplitPart := TAtlasGitCommitSplitPart.Create(Self, FRoot, GitDir(FRoot), ARunner, AExecutable);
end;

constructor TAtlasGitVersionControl.Create(const ARoot: string; const ARunner: IAtlasVcsRunner;
  const AExecutable: string);
begin
  Create(ARoot, ARunner, AExecutable, TAtlasVcsCommand.cDefaultTimeoutMs);
end;

destructor TAtlasGitVersionControl.Destroy;
begin
  FreeAndNil(FCommitSplitPart);
  FreeAndNil(FComparisonPart);
  FreeAndNil(FHistoryPart);
  FCommand.Free;
  inherited;
end;

/// <summary>git mit dem Server: ohne Rückfrage nach Zugangsdaten, LoginNeeded statt Failed bei fehlender
/// Anmeldung.</summary>
function RunGitRemote(ACommand: TAtlasVcsCommand; const AArguments: TArray<string>;
  out AOutput: TBytes): TAtlasVcsOutcome;
begin
  // Mit dem Server (#1287): fehlt die Anmeldung, LoginNeeded statt Failed. Nie nachfragen: kein Fenster des
  // Credential Managers, kein Kennwortprogramm (dazu die Umgebung des Prozessläufers).
  Result := ACommand.RunRemote(TAtlasVcsKind.Git, ['--no-optional-locks', '-c', 'core.quotepath=off', '-c',
    'color.ui=false', '-c', 'credential.interactive=never', '-c', 'core.askPass='] + AArguments, AOutput);
end;

function TAtlasGitVersionControl.Status(AUntracked: Boolean; out AHead: TAtlasVcsHead;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mUntracked: string;
begin
  AHead := TAtlasVcsHead.Empty;
  AChanges := nil;
  if AUntracked then
  begin
    mUntracked := '--untracked-files=all';
  end
  else
  begin
    mUntracked := '--untracked-files=no';
  end;
  Result := Git(['status', '--porcelain=v2', '--branch', '-z', mUntracked], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    TAtlasGitParser.ParseStatus(VcsUtf8(mOutput), FRoot, AHead, AChanges);
  except
    on EAtlasVcsParse do
    begin
      AHead := TAtlasVcsHead.Empty;
      AChanges := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

/// <summary>git ohne Netz mit den festen Optionen (Kopf der Unit).</summary>
function RunGit(ACommand: TAtlasVcsCommand; const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := ACommand.Run(['--no-optional-locks', '-c', 'core.quotepath=off', '-c', 'color.ui=false', '-c',
    'log.showSignature=false', '-c', 'i18n.logOutputEncoding=UTF-8'] + AArguments, AOutput);
end;

/// <summary>Löscht AFileName, auch wenn ein gerade beendeter Prozess die Datei noch einen Moment offen hält.</summary>
procedure DeleteHeldFile(const AFileName: string);
var
  mAttempt: Integer;
begin
  for mAttempt := 1 to cLockAttempts do
  begin
    if not FileExists(AFileName) or System.SysUtils.DeleteFile(AFileName) then
    begin
      Exit;
    end;
    Sleep(cLockPauseMs);
  end;
end;

/// <summary>Ist die Einstellung AName von git eingeschaltet? Nicht gesetzt oder nicht lesbar gilt als aus.</summary>
function ConfigFlag(ACommand: TAtlasVcsCommand; const AName: string): Boolean;
var
  mOutput: TBytes;
begin
  Result := (RunGit(ACommand, ['config', '--type=bool', '--get', AName], mOutput) = TAtlasVcsOutcome.Ok) and
    (Trim(VcsUtf8(mOutput)) = 'true');
end;

/// <summary>Wie RunGit für einen Befehl, der den Index von ARoot schreibt: Wird er abgebrochen, räumt er seine Sperre
/// weg. Eine, die es vorher schon gab, bleibt.</summary>
function RunGitWrite(ACommand: TAtlasVcsCommand; const ARoot: string; const AArguments: TArray<string>;
  out AOutput: TBytes): TAtlasVcsOutcome;
var
  mDir, mLock: string;
  mForeign: Boolean;
begin
  mDir := TAtlasGitVersionControl.GitDir(ARoot);
  mLock := IncludeTrailingPathDelimiter(mDir) + 'index.lock';
  mForeign := (mDir = '') or FileExists(mLock);
  Result := RunGit(ACommand, AArguments, AOutput);
  if (Result in [TAtlasVcsOutcome.TimedOut, TAtlasVcsOutcome.Cancelled]) and not mForeign then
  begin
    DeleteHeldFile(mLock);
  end;
end;

/// <summary>Schreibweise von ARelative im Index, wenn genau eine nur in Groß- und Kleinschreibung abweicht; sonst ''.
/// Auf einem Dateisystem, das beides unterscheidet, sind es zwei Dateien: dort immer ''.</summary>
function IndexSpelling(ACommand: TAtlasVcsCommand; const ARelative: string): string;
var
  mOutput: TBytes;
  mPaths: TArray<string>;
  mPath, mFound: string;
begin
  Result := '';
  if RunGit(ACommand, ['ls-files', '-z', '--', ':(icase,literal)' + ARelative], mOutput) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mPaths := VcsUtf8(mOutput).Split([#0], TStringSplitOptions.ExcludeEmpty);
  if mPaths = nil then
  begin
    Exit;
  end;
  mFound := mPaths[0];
  for mPath in mPaths do
  begin
    // Eine Datei im Konflikt steht mit jeder ihrer Fassungen da.
    if mPath <> mFound then
    begin
      Exit;
    end;
  end;
  if (mFound <> ARelative) and SameText(mFound, ARelative) and
    ((PathDelim = '\') or ConfigFlag(ACommand, 'core.ignorecase')) then
  begin
    Result := mFound;
  end;
end;

/// <summary>git mit AArguments und zuletzt APrefix und dem Pfad ARelative; scheitert es, noch einmal mit der
/// Schreibweise des Index.</summary>
function RunGitOnFile(ACommand: TAtlasVcsCommand; const AArguments: TArray<string>; const APrefix, ARelative: string;
  out AOutput: TBytes): TAtlasVcsOutcome;
var
  mStored: string;
begin
  Result := RunGit(ACommand, AArguments + TArray<string>.Create(APrefix + ARelative), AOutput);
  if Result = TAtlasVcsOutcome.Failed then
  begin
    mStored := IndexSpelling(ACommand, ARelative);
    if mStored <> '' then
    begin
      Result := RunGit(ACommand, AArguments + TArray<string>.Create(APrefix + mStored), AOutput);
    end;
  end;
end;

function TAtlasGitVersionControl.Git(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := RunGit(FCommand, AArguments, AOutput);
end;

{ TAtlasGitHistoryPart }

constructor TAtlasGitHistoryPart.Create(const AController: IInterface; const ARoot: string;
  ACommand: TAtlasVcsCommand);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FCommand := ACommand;
end;

function TAtlasGitHistoryPart.Git(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := RunGit(FCommand, AArguments, AOutput);
end;

{ TAtlasGitVersionControl }

/// <summary>Gibt es den Ref ARef mit vollem Namen (z. B. refs/heads/main)? Fehlt er, Ok mit AExists False.
/// </summary>
function RefExists(ACommand: TAtlasVcsCommand; const ARef: string; out AExists: Boolean): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mLine: string;
begin
  AExists := False;
  // for-each-ref mit vollem Namen: genau dieser Ref oder nichts; nie ein Fehler, wenn er fehlt.
  Result := RunGit(ACommand, ['for-each-ref', '--format=%(refname)', ARef], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  for mLine in TAtlasGitParser.ParseLines(VcsUtf8(mOutput)) do
  begin
    if mLine = ARef then
    begin
      AExists := True;
    end;
  end;
end;

function TAtlasGitVersionControl.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TAtlasGitVersionControl.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := FRoot;
end;

function TAtlasGitVersionControl.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
var
  mIgnored: TArray<TAtlasVcsChange>;
begin
  Result := Status(False, AHead, mIgnored);
end;

function TAtlasGitVersionControl.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mIgnored: TAtlasVcsHead;
begin
  Result := Status(True, mIgnored, AChanges);
end;

/// <summary>git show &lt;ARevision&gt;:&lt;Pfad&gt; für AFileName unter ARoot; ARevision '' = Staging-Bereich.
/// </summary>
function ShowFile(ACommand: TAtlasVcsCommand; const ARoot, AFileName, ARevision: string;
  out AContent: TBytes): TAtlasVcsOutcome;
var
  mRelative: string;
begin
  AContent := nil;
  // Eine Revision, die mit "-" beginnt, wäre eine Option.
  if not VcsRelativePath(ARoot, AFileName, mRelative) or ARevision.StartsWith('-') then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := RunGitOnFile(ACommand, ['show'], ARevision + ':', mRelative, AContent);
end;

/// <summary>ARevision ohne Leerraum, leer = HEAD.</summary>
function RevisionOrHead(const ARevision: string): string;
begin
  Result := Trim(ARevision);
  if Result = '' then
  begin
    Result := cHead;
  end;
end;

function TAtlasGitVersionControl.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  Result := ShowFile(FCommand, FRoot, AFileName, RevisionOrHead(ARevision), AContent);
end;

/// <summary>Hash aus blame: 7 bis 64 Hexziffern.</summary>
function IsHash(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(AText) >= cShortHashLength) and (Length(AText) <= cLongHashLength);
  if Result then
  begin
    for mIndex := 1 to Length(AText) do
    begin
      if not CharInSet(AText[mIndex], ['0'..'9', 'a'..'f', 'A'..'F']) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

/// <summary>Name, der nicht als Option missverstanden werden kann und keine Leer- oder Steuerzeichen hat.</summary>
function SafeName(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AName <> '') and (AName[1] <> '-');
  if Result then
  begin
    for mIndex := 1 to Length(AName) do
    begin
      if AName[mIndex] <= ' ' then
      begin
        Exit(False);
      end;
    end;
  end;
end;

function TAtlasGitHistoryPart.Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ARevision := '';
  if not SafeName(ARef) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := Git(['rev-parse', '--verify', '--quiet', ARef + '^{commit}'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  ARevision := Trim(VcsUtf8(mOutput));
  if ARevision = '' then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasGitHistoryPart.Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
  out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
  mOutput: TBytes;
  mLimit: Integer;
  mRevision: string;
  mExcluded: Boolean;
begin
  ACommits := nil;
  if not SafeName(AUpstream) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mLimit := AMax;
  if mLimit < 1 then
  begin
    mLimit := 1;
  end;
  mArguments := ['log', '--format=' + TAtlasGitParser.cIncomingFormat, '--name-only', '-z', '--no-renames',
    '--max-count=' + IntToStr(mLimit), AUpstream];
  mExcluded := False;
  for mRevision in AExclude do
  begin
    if mRevision = '' then
    begin
      Continue;
    end;
    if not SafeName(mRevision) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
    if not mExcluded then
    begin
      mArguments := mArguments + ['--not'];
    end;
    mExcluded := True;
    mArguments := mArguments + [mRevision];
  end;
  Result := Git(mArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ACommits := TAtlasGitParser.ParseIncoming(VcsMixedText(mOutput), FRoot);
  except
    on EAtlasVcsParse do
    begin
      ACommits := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitHistoryPart.Fetch(const ARemote: string): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
  mOutput: TBytes;
begin
  if (ARemote <> '') and not SafeName(ARemote) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mArguments := ['fetch', '--quiet', '--no-tags'];
  if ARemote <> '' then
  begin
    mArguments := mArguments + [ARemote];
  end;
  Result := RunGitRemote(FCommand, mArguments, mOutput);
end;

function TAtlasGitHistoryPart.Messages(const AFileName: string; const ARevisions: TArray<string>;
  out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
var
  mRevision: string;
  mArguments: TArray<string>;
  mOutput: TBytes;
  mStart, mIndex: Integer;
begin
  AMessages := nil;
  for mRevision in ARevisions do
  begin
    if not IsHash(mRevision) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
  end;
  Result := TAtlasVcsOutcome.Ok;
  mStart := 0;
  while mStart < Length(ARevisions) do
  begin
    mArguments := ['log', '--no-walk=unsorted', '--format=' + TAtlasGitParser.cMessageFormat];
    for mIndex := mStart to Min(mStart + cMessageBatch, Length(ARevisions)) - 1 do
    begin
      mArguments := mArguments + [ARevisions[mIndex]];
    end;
    Inc(mStart, cMessageBatch);
    Result := Git(mArguments + ['--'], mOutput);
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      Break;
    end;
    try
      AMessages := AMessages + TAtlasGitParser.ParseMessages(VcsMixedText(mOutput));
    except
      on EAtlasVcsParse do
      begin
        Result := TAtlasVcsOutcome.Failed;
        Break;
      end;
    end;
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    AMessages := nil;
  end;
end;

function TAtlasGitHistoryPart.LineHistory(const AFileName: string; AFirstLine, ALastLine,
  AMaxRevisions: Integer; out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
begin
  ACommits := nil;
  if not VcsRelativePath(FRoot, AFileName, mRelative) or (AFirstLine < 1) or (ALastLine < AFirstLine) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Eine gesetzte color.diff ginge color.ui vor: --no-color.
  Result := RunGitOnFile(FCommand, ['log', '--format=' + TAtlasGitParser.cLineLogFormat,
    '--max-count=' + IntToStr(Max(1, AMaxRevisions)), '--no-color', '--no-ext-diff'],
    '-L' + IntToStr(AFirstLine) + ',' + IntToStr(ALastLine) + ':', mRelative, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ACommits := TAtlasGitParser.ParseLineLog(VcsMixedText(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ACommits := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.Blame(const AFileName: string;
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
  Result := RunGitOnFile(FCommand, ['blame', '--porcelain', '--'], '', mRelative, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ALines := TAtlasGitParser.ParseBlame(VcsMixedText(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ALines := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.ChangeMarker: string;
var
  mDir, mHeadText, mRef: string;
begin
  mDir := GitDir(FRoot);
  if mDir = '' then
  begin
    Exit('');
  end;
  mDir := IncludeTrailingPathDelimiter(mDir);
  mHeadText := VcsSmallFile(mDir + 'HEAD');
  Result := mHeadText + '|' + Stamp(mDir + 'HEAD');
  if mHeadText.StartsWith(cHeadRef) then
  begin
    mRef := Trim(Copy(mHeadText, Length(cHeadRef) + 1, MaxInt));
    Result := Result + '|' + VcsSmallFile(mDir + StringReplace(mRef, '/', PathDelim, [rfReplaceAll]));
    // Worktrees: Branches liegen im gemeinsamen Ordner (commondir).
    if FileExists(mDir + 'commondir') then
    begin
      Result := Result + '|' + VcsSmallFile(VcsFullPath(mDir, VcsSmallFile(mDir + 'commondir')) + PathDelim +
        StringReplace(mRef, '/', PathDelim, [rfReplaceAll]));
    end;
  end;
  Result := Result + '|' + Stamp(mDir + 'packed-refs');
end;

function TAtlasGitVersionControl.Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ABranches := nil;
  Result := Git(['for-each-ref', '--format=' + TAtlasGitParser.cBranchFormat, 'refs/heads'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ABranches := TAtlasGitParser.ParseBranches(VcsUtf8(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ABranches := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AStashes := nil;
  Result := Git(['stash', 'list', '--format=' + TAtlasGitParser.cStashFormat], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AStashes := TAtlasGitParser.ParseStashes(VcsMixedText(mOutput));
  except
    on EAtlasVcsParse do
    begin
      AStashes := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ANames := nil;
  Result := Git(['remote'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ANames := TAtlasGitParser.ParseLines(VcsUtf8(mOutput));
  end;
end;

function TAtlasGitVersionControl.Outgoing(const ABranch, AUpstream: string; AMax: Integer;
  out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
  mOutput: TBytes;
  mLimit: Integer;
begin
  ACommits := nil;
  if not SafeName(ABranch) or ((AUpstream <> '') and not SafeName(AUpstream)) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mLimit := AMax;
  if mLimit < 1 then
  begin
    mLimit := 1;
  end;
  mArguments := ['log', '--format=' + TAtlasGitParser.cLogFormat, '--max-count=' + IntToStr(mLimit),
    'refs/heads/' + ABranch, '--not'];
  // Ohne Upstream: Commits, die auf keinem Remote liegen.
  if AUpstream = '' then
  begin
    mArguments := mArguments + ['--remotes'];
  end
  else
  begin
    mArguments := mArguments + [AUpstream];
  end;
  Result := Git(mArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ACommits := TAtlasGitParser.ParseLog(VcsMixedText(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ACommits := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.ChangesIn(const ARevision: string;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AChanges := nil;
  if not SafeName(ARevision) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Stash: erster Vorgänger ist der Stand beim Anlegen; der Unterschied ist die gesicherte Arbeit.
  Result := Git(['diff', '--name-status', '-z', '--no-renames', ARevision + '^1', ARevision], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AChanges := TAtlasGitParser.ParseNameStatus(VcsUtf8(mOutput), FRoot);
  except
    on EAtlasVcsParse do
    begin
      AChanges := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitVersionControl.Push(const ABranch, ARemote, ARemoteRef: string;
  ASetUpstream: Boolean): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
  mOutput: TBytes;
begin
  if not SafeName(ABranch) or not SafeName(ARemote) or not SafeName(ARemoteRef) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  mArguments := ['push', '--porcelain'];
  if ASetUpstream then
  begin
    mArguments := mArguments + ['--set-upstream'];
  end;
  mArguments := mArguments + [ARemote, 'refs/heads/' + ABranch + ':' + ARemoteRef];
  Result := RunGitRemote(FCommand, mArguments, mOutput);
end;

{ IAtlasVcsBranching (#765) }

/// <summary>Der eine Commit, den fetch laut FETCH_HEAD in AGitDir zum Zusammenführen geholt hat; '' ohne (kein
/// verfolgter Branch) oder bei mehreren.</summary>
function FetchedCommit(const AGitDir: string): string;
var
  mFileName, mLine, mCommit: string;
begin
  Result := '';
  mFileName := IncludeTrailingPathDelimiter(AGitDir) + 'FETCH_HEAD';
  if (AGitDir = '') or not FileExists(mFileName) then
  begin
    Exit;
  end;
  // Zeile: Hash, Tab, "not-for-merge" oder leer, Tab, Herkunft.
  for mLine in VcsMixedText(TFile.ReadAllBytes(mFileName)).Split([#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    mCommit := mLine.Split([#9])[0];
    if mLine.StartsWith(mCommit + #9#9) then
    begin
      if (Result <> '') or not IsHash(mCommit) then
      begin
        Exit('');
      end;
      Result := mCommit;
    end;
  end;
end;

function TAtlasGitVersionControl.Pull: TAtlasVcsOutcome;
var
  mCommit: string;
  mOutput: TBytes;
begin
  // Getrennt statt git pull: Das Zeitlimit für das Netz träfe sonst auch das Auschecken und ließe eine halb
  // geschriebene Arbeitskopie zurück.
  Result := RunGitRemote(FCommand, ['fetch', '--quiet'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    mCommit := FetchedCommit(GitDir(FRoot));
  except
    on EStreamError do
      mCommit := '';
    on EInOutError do
      mCommit := '';
  end;
  if mCommit = '' then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Nur vorwärts: kein Merge-Commit; weicht der Branch ab, endet git mit Fehler.
  Result := RunStep(TAtlasVcsBranchStep.Make(['merge', '--ff-only', '--quiet', mCommit], False, False, True));
  if (Result = TAtlasVcsOutcome.Ok) and FileExists(IncludeTrailingPathDelimiter(FRoot) + '.gitmodules') and
    ConfigFlag(FCommand, 'submodule.recurse') then
  begin
    Result := RunStep(TAtlasVcsBranchStep.Make(['submodule', 'update', '--recursive'], True, False, True));
  end;
end;

function TAtlasGitVersionControl.BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := False;
  if not VcsSafeBranchName(AName) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := RefExists(FCommand, cLocalRefs + AName, AExists);
end;

function TAtlasGitVersionControl.BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AExists: Boolean): TAtlasVcsOutcome;
begin
  Result := BranchExists(AName, AExists);
end;

function TAtlasGitVersionControl.RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := False;
  if not VcsSafeBranchName(AName) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := RefExists(FCommand, cOriginRefs + AName, AExists);
end;

function TAtlasGitVersionControl.ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
begin
  // Git braucht für die Basis keinen Server: Der Stand von origin/<Branch> ist der des letzten Abrufs.
  ARevision := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasGitVersionControl.HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
begin
  AHas := False;
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasGitVersionControl.RepositoryPath(out APath: string): TAtlasVcsOutcome;
begin
  APath := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasGitVersionControl.RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mCommand: TAtlasVcsCommand;
begin
  if Length(AStep.Arguments) = 0 then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Eigener Befehl: FCommand gehört allen Threads.
  mCommand := TAtlasVcsCommand.Create(FRunner, FCommand.Executable, FRoot, AStep.TimeoutMs(FCommand.TimeoutMs));
  try
    if AStep.Remote then
    begin
      Result := RunGitRemote(mCommand, AStep.Arguments, mOutput);
    end
    else if IndexStr(AStep.Arguments[0], cIndexWriters) >= 0 then
    begin
      Result := RunGitWrite(mCommand, FRoot, AStep.Arguments, mOutput);
    end
    else
    begin
      Result := RunGit(mCommand, AStep.Arguments, mOutput);
    end;
  finally
    mCommand.Free;
  end;
end;

function TAtlasGitVersionControl.SwitchBranch(const AName: string): TAtlasVcsOutcome;
begin
  if not VcsSafeBranchName(AName) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := RunStep(TAtlasVcsBranchStep.Make(['checkout', '--quiet', AName, '--'], False, False, True));
end;

function TAtlasGitVersionControl.SwitchBranch(const AName: string;
  const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
begin
  Result := SwitchBranch(AName);
end;

function TAtlasGitVersionControl.HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mLines: TArray<string>;
begin
  AHooks := '';
  AGitDir := '';
  // Zwei Zeilen, relativ zur Wurzel oder vollständig: Hooks (mit core.hooksPath und commondir) und der eigene
  // Verwaltungsordner.
  Result := Git(['rev-parse', '--git-path', 'hooks', '--git-dir'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mLines := TAtlasGitParser.ParseLines(VcsUtf8(mOutput));
  if (Length(mLines) < 2) or (Trim(mLines[0]) = '') or (Trim(mLines[1]) = '') then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  AHooks := VcsAbsolutePath(FRoot, Trim(mLines[0]));
  AGitDir := VcsAbsolutePath(FRoot, Trim(mLines[1]));
end;

{ IAtlasVcsHistory (#1269) }

{ IAtlasVcsLineOrigin (#2588) }

function TAtlasGitHistoryPart.LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
  out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
begin
  AOrigin := Default(TAtlasVcsLineOrigin);
  if not VcsRelativePath(FRoot, AFileName, mRelative) or (ALine < 1) or not IsHash(ARevision) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := Git(['log', '--ancestry-path', '--format=' + TAtlasGitParser.cParentsFormat, ARevision + '..' + cHead,
    '--'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AOrigin.Merge := TAtlasGitParser.MergeOf(VcsUtf8(mOutput), ARevision);
  end;
end;

function TAtlasGitHistoryPart.SearchLog(const AText: string; AMax: Integer;
  out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mLimit: Integer;
  mIndex: Integer;
begin
  AEntries := nil;
  // Ein Zeilenende im Suchtext wäre ein zweites Muster; leer fände alles.
  if Trim(AText) = '' then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] < ' ' then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
  end;
  mLimit := AMax;
  if mLimit < 1 then
  begin
    mLimit := 1;
  end;
  // --grep=<Text> in einem Argument: Der Text kann nie als Option gelesen werden.
  Result := Git(['log', '--all', '--fixed-strings', '--regexp-ignore-case', '--grep=' + AText,
    '--format=' + TAtlasGitParser.cHistoryFormat, '--name-status', '-z', '--no-renames',
    '--max-count=' + IntToStr(mLimit)], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AEntries := TAtlasGitParser.ParseHistory(VcsMixedText(mOutput), FRoot);
  except
    on EAtlasVcsParse do
    begin
      AEntries := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitHistoryPart.AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ABranches := nil;
  Result := Git(['for-each-ref', '--format=' + TAtlasGitParser.cRefFormat, 'refs/heads', 'refs/remotes'], mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    ABranches := TAtlasGitParser.ParseRefs(VcsUtf8(mOutput));
  except
    on EAtlasVcsParse do
    begin
      ABranches := nil;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitHistoryPart.CountDistance(const AArguments: TArray<string>;
  out AAhead, ABehind: Integer): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AAhead := -1;
  ABehind := -1;
  if AArguments = nil then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := Git(AArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    TAtlasGitParser.ParseDistance(VcsUtf8(mOutput), AAhead, ABehind);
  except
    on EAtlasVcsParse do
    begin
      AAhead := -1;
      ABehind := -1;
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitHistoryPart.Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AAhead, ABehind: Integer): TAtlasVcsOutcome;
var
  mArguments: TArray<string>;
begin
  mArguments := nil;
  if SafeName(ABranch) and SafeName(ABase) then
  begin
    mArguments := ['rev-list', '--left-right', '--count', ABase + '...' + ABranch, '--'];
  end;
  Result := CountDistance(mArguments, AAhead, ABehind);
end;

function TAtlasGitHistoryPart.ListBranches(const AOptions: TAtlasVcsSvnBranchOptions;
  out ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ABranches := nil;
  Result := Git(TAtlasVcsBranchCleanup.GitRefsArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  ABranches := TAtlasVcsBranchCleanup.ParseGitRefs(VcsUtf8(mOutput));
  // Ohne die Worktrees wäre ein dort ausgecheckter Branch scheinbar löschbar.
  Result := Git(TAtlasVcsBranchCleanup.GitWorktreeArguments, mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    TAtlasVcsBranchCleanup.ApplyWorktrees(ABranches, TAtlasVcsBranchCleanup.ParseWorktrees(VcsUtf8(mOutput)), FRoot);
    // Ohne Antwort (noch kein Commit) braucht das Löschen die eigene Bestätigung für git branch -D.
    if Git(TAtlasVcsBranchCleanup.GitInHeadArguments, mOutput) = TAtlasVcsOutcome.Ok then
    begin
      TAtlasVcsBranchCleanup.ApplyInHead(ABranches, VcsUtf8(mOutput));
    end;
    TAtlasVcsBranchCleanup.ApplyHeld(ABranches);
  end
  else
  begin
    ABranches := nil;
  end;
end;

function TAtlasGitHistoryPart.SameTree(const ABase: string; const ABranch: TAtlasVcsBranchStatus): Boolean;
var
  mMerged, mBase: TBytes;
begin
  // Ein Konflikt und git vor 2.41 enden mit Fehler: Dann gilt der Branch als nicht gemergt.
  Result := (Git(TAtlasVcsBranchCleanup.GitBaseTreeArguments(ABase), mBase) = TAtlasVcsOutcome.Ok) and
    (Git(TAtlasVcsBranchCleanup.GitMergeTreeArguments(ABase, ABranch, VcsUtf8(mBase)), mMerged) =
    TAtlasVcsOutcome.Ok) and
    TAtlasVcsBranchCleanup.EquivalentTree(VcsUtf8(mMerged), VcsUtf8(mBase)) and not HasMergeDriver and
    HasOwnFiles(ABase, ABranch);
end;

function TAtlasGitHistoryPart.HasOwnFiles(const ABase: string; const ABranch: TAtlasVcsBranchStatus): Boolean;
var
  mFiles: TBytes;
begin
  Result := (Git(TAtlasVcsBranchCleanup.GitOwnFilesArguments(ABase, ABranch), mFiles) = TAtlasVcsOutcome.Ok) and
    (Trim(VcsUtf8(mFiles)) <> '');
end;

function TAtlasGitHistoryPart.HasMergeDriver: Boolean;
var
  mOutput: TBytes;
  mFileName, mLine: string;
begin
  Result := True;
  if Git(['rev-parse', '--git-path', 'info/attributes'], mOutput) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mFileName := VcsAbsolutePath(FRoot, Trim(VcsUtf8(mOutput)));
  try
    if FileExists(mFileName) then
    begin
      for mLine in VcsMixedText(TFile.ReadAllBytes(mFileName)).Split([#10]) do
      begin
        if not mLine.TrimLeft.StartsWith('#') and (Pos('merge', mLine) > 0) then
        begin
          Exit;
        end;
      end;
    end;
    Result := False;
  except
    on EStreamError do
      Result := True;
    on EInOutError do
      Result := True;
  end;
end;

function TAtlasGitHistoryPart.MeasureBranch(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
  var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
begin
  Result := CountDistance(TAtlasVcsBranchCleanup.GitDistanceArguments(ABase, ABranch), ABranch.Ahead, ABranch.Behind);
  ABranch.State := TAtlasVcsBranchCleanup.StateOf(ABranch.Ahead,
    (ABranch.Ahead > 0) and SameTree(ABase, ABranch));
end;

function TAtlasGitHistoryPart.CheckServer(var ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
var
  mBranch: TAtlasVcsBranchStatus;
  mAsked: THashSet<string>;
  mArguments: TArray<string>;
  mOutput: TBytes;
begin
  Result := TAtlasVcsOutcome.Ok;
  mAsked := THashSet<string>.Create;
  try
    for mBranch in ABranches do
    begin
      mArguments := TAtlasVcsBranchCleanup.GitServerArguments(mBranch.RemoteName);
      if not mBranch.Remote or (mArguments = nil) or not mAsked.Add(mBranch.RemoteName) then
      begin
        Continue;
      end;
      Result := RunGitRemote(FCommand, mArguments, mOutput);
      if Result <> TAtlasVcsOutcome.Ok then
      begin
        Break;
      end;
      TAtlasVcsBranchCleanup.ApplyServer(ABranches, mBranch.RemoteName, VcsUtf8(mOutput));
    end;
  finally
    mAsked.Free;
  end;
end;

function TAtlasGitHistoryPart.BranchesFolder(const AOptions: TAtlasVcsSvnBranchOptions;
  out AFolder: string): TAtlasVcsOutcome;
begin
  AFolder := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TAtlasGitHistoryPart.SubmoduleOf(const ARevision, APath: string; out AContent: TBytes): Boolean;
const
  cSubmodule = '160000 commit ';
  // Wie git diff.
  cSubproject = 'Subproject commit ';
var
  mOutput: TBytes;
  mText: string;
begin
  AContent := nil;
  Result := Git(['ls-tree', '-z', '--full-tree', ARevision, '--', APath], mOutput) = TAtlasVcsOutcome.Ok;
  if not Result then
  begin
    Exit;
  end;
  mText := VcsUtf8(mOutput);
  Result := mText.StartsWith(cSubmodule);
  if Result then
  begin
    AContent := TEncoding.UTF8.GetBytes(cSubproject + mText.Substring(Length(cSubmodule)).Split([#9])[0]);
  end;
end;

function TAtlasGitHistoryPart.ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile;
  ABefore: Boolean; out AContent: TBytes): TAtlasVcsOutcome;
var
  mRevision: string;
begin
  AContent := nil;
  if not SafeName(ARevision) or (AFile.RepositoryPath = '') then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  // Was es auf der Seite nicht gibt, ist leer.
  if (ABefore and (AFile.Kind = TAtlasVcsChangeKind.Added)) or
    (not ABefore and (AFile.Kind = TAtlasVcsChangeKind.Deleted)) then
  begin
    Exit(TAtlasVcsOutcome.Ok);
  end;
  mRevision := ARevision;
  if ABefore then
  begin
    mRevision := mRevision + '^1';
  end;
  Result := Git(['show', mRevision + ':' + AFile.RepositoryPath], AContent);
  if (Result = TAtlasVcsOutcome.Failed) and SubmoduleOf(mRevision, AFile.RepositoryPath, AContent) then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TAtlasGitHistoryPart.TagsAtHead(out ATags: TArray<string>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ATags := nil;
  Result := Git(['tag', '--no-column', '--points-at', 'HEAD', '--sort=-version:refname'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    ATags := TAtlasGitParser.ParseLines(VcsUtf8(mOutput));
  end;
end;

function TAtlasGitHistoryPart.IgnoredPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  APaths := nil;
  Result := Git(['ls-files', '--others', '--ignored', '--exclude-standard', '--directory', '-z'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    APaths := TAtlasGitParser.ParsePaths(VcsUtf8(mOutput));
  end;
end;

function TAtlasGitVersionControl.SubmoduleStatus(out AText: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AText := '';
  Result := Git(['submodule', 'status', '--recursive'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AText := VcsUtf8(mOutput);
  end;
end;

class function TAtlasGitVersionControl.GitDir(const ARoot: string): string;
begin
  Result := TAtlasVcsDetection.GitDir(ARoot);
end;

{ TAtlasGitComparisonPart (#898, #2583) }

constructor TAtlasGitComparisonPart.Create(const AController: IInterface; const ARoot: string;
  ACommand: TAtlasVcsCommand);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FCommand := ACommand;
end;

function TAtlasGitComparisonPart.Contents(const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
  out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mPart: TAtlasGitContentsPart;
begin
  mPart := TAtlasGitContentsPart.Create(Controller, FRoot, FCommand);
  try
    Result := mPart.Contents(AAsks, AMaxBytes, AContents);
  finally
    mPart.Free;
  end;
end;

function TAtlasGitComparisonPart.FirstCommit(const ARefs: TArray<string>; out ACommit: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mLines: TArray<string>;
  mRef, mLine: string;
begin
  ACommit := '';
  // Fehlende Refs sind kein Fehler: git nennt nur die vorhandenen, auch solche unter dem Namen.
  Result := RunGit(FCommand, ['for-each-ref', '--format=%(objectname)' + cRefSeparator + '%(refname)'] + ARefs,
    mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mLines := TAtlasGitParser.ParseLines(VcsUtf8(mOutput));
  for mRef in ARefs do
  begin
    for mLine in mLines do
    begin
      if (ACommit = '') and mLine.EndsWith(cRefSeparator + mRef) then
      begin
        ACommit := mLine.Substring(0, Length(mLine) - Length(mRef) - 1);
      end;
    end;
  end;
  if ACommit = '' then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasGitComparisonPart.OneLine(const AArguments: TArray<string>; out ALine: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  ALine := '';
  Result := RunGit(FCommand, AArguments, mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  ALine := Trim(VcsUtf8(mOutput));
  if ALine = '' then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasGitComparisonPart.BranchCommit(const AName: string; out ACommit: string): TAtlasVcsOutcome;
begin
  ACommit := '';
  if not VcsSafeBranchName(AName) then
  begin
    Exit(TAtlasVcsOutcome.Failed);
  end;
  Result := FirstCommit([cLocalRefs + AName, cRemoteRefs + AName, cOriginRefs + AName], ACommit);
end;

function TAtlasGitComparisonPart.BranchPoint(const AMainBranch: string; out ACommit: string): TAtlasVcsOutcome;
var
  mRefs, mNames: TArray<string>;
  mName, mMain: string;
begin
  ACommit := '';
  mNames := ['main', 'master'];
  if Trim(AMainBranch) <> '' then
  begin
    mNames := [Trim(AMainBranch)];
  end;
  mRefs := nil;
  for mName in mNames do
  begin
    if not VcsSafeBranchName(mName) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
    // origin vor lokal: Ein liegen gebliebener lokaler Hauptbranch läge vor dem Abzweigpunkt.
    mRefs := mRefs + [cOriginRefs + mName, cLocalRefs + mName];
  end;
  Result := FirstCommit(mRefs, mMain);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := OneLine(['merge-base', cHead, mMain], ACommit);
  end;
end;

function TAtlasGitComparisonPart.HasParent(const ACommit: string): Boolean;
var
  mOutput: TBytes;
  mLine: string;
begin
  Result := False;
  if RunGit(FCommand, ['cat-file', '-p', ACommit + '^{commit}'], mOutput) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  for mLine in VcsUtf8(mOutput).Split([#10]) do
  begin
    if mLine = '' then
    begin
      // Dahinter steht die Nachricht.
      Break;
    end;
    Result := Result or mLine.StartsWith('parent ');
  end;
end;

function TAtlasGitComparisonPart.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
const
  /// <summary>Zusatz für den ersten Vorgänger.</summary>
  cFirstParent = '^1';
begin
  AStand := TAtlasVcsBaseStand.Make('', '');
  Result := TAtlasVcsOutcome.Ok;
  case ABase.Kind of
    TAtlasVcsBaseKind.WorkingCopy:
      ; // HEAD: der leere Stand.
    TAtlasVcsBaseKind.Upstream:
      Result := OneLine(['rev-parse', '--verify', '--quiet', '@{upstream}^{commit}'], AStand.Revision);
    TAtlasVcsBaseKind.Branch:
      Result := BranchCommit(ABase.Name, AStand.Revision);
    TAtlasVcsBaseKind.BranchPoint:
      Result := BranchPoint(AMainBranch, AStand.Revision);
    TAtlasVcsBaseKind.Revision:
      if SafeName(ABase.Name) then
      begin
        Result := OneLine(['rev-parse', '--verify', '--quiet', ABase.Name + '^{commit}'], AStand.Revision);
        AStand.Shallow := (Result = TAtlasVcsOutcome.Failed) and ABase.Name.EndsWith(cFirstParent) and
          HasParent(ABase.Name.Substring(0, Length(ABase.Name) - Length(cFirstParent)));
      end
      else
      begin
        Result := TAtlasVcsOutcome.Failed;
      end;
  end;
end;

function TAtlasGitComparisonPart.FileMissing(const AFileName, ARevision: string): Boolean;
var
  mRelative: string;
  mOutput: TBytes;
begin
  // git übersetzt seine Meldungen: Statt sie zu lesen, zeigt der Baum des Commits, was fehlt.
  Result := VcsRelativePath(FRoot, AFileName, mRelative) and not ARevision.StartsWith('-') and
    (RunGit(FCommand, ['ls-tree', '--name-only', ARevision, '--', mRelative], mOutput) = TAtlasVcsOutcome.Ok) and
    (Length(mOutput) = 0);
end;

function TAtlasGitComparisonPart.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand;
  out AContent: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
var
  mRevision: string;
begin
  mRevision := RevisionOrHead(AStand.Revision);
  Result := ShowFile(FCommand, FRoot, AFileName, mRevision, AContent);
  AFound := Result = TAtlasVcsOutcome.Ok;
  if (Result = TAtlasVcsOutcome.Failed) and FileMissing(AFileName, mRevision) then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TAtlasGitComparisonPart.StagedContent(const AFileName: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  Result := ShowFile(FCommand, FRoot, AFileName, '', AContent);
end;

/// <summary>Wert des Attributs AName aus der Antwort AFields von check-attr -z (je Attribut Pfad, Name, Wert); ''
/// ohne.</summary>
function AttributeOf(const AFields: TArray<string>; const AName: string): string;
const
  cFieldCount = 3;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Length(AFields) div cFieldCount - 1 do
  begin
    if AFields[mIndex * cFieldCount + 1] = AName then
    begin
      Result := AFields[mIndex * cFieldCount + 2];
    end;
  end;
  if Result = 'unspecified' then
  begin
    Result := '';
  end;
end;

function TAtlasGitComparisonPart.StagedPath(const AFileName: string): string;
var
  mStored: string;
begin
  Result := '';
  if VcsRelativePath(FRoot, AFileName, Result) then
  begin
    mStored := IndexSpelling(FCommand, Result);
    if mStored <> '' then
    begin
      Result := mStored;
    end;
  end;
end;

function TAtlasGitComparisonPart.StagedForm(const AFileName: string): TAtlasVcsStagedForm;
const
  cEncoding = 'working-tree-encoding';
  cText = 'text';
  cEndOfLine = 'eol';
  cUnset = 'unset';
var
  mRelative, mEncoding, mText, mAutoCrLf: string;
  mOutput: TBytes;
  mFields: TArray<string>;
begin
  Result := Default(TAtlasVcsStagedForm);
  if not VcsRelativePath(FRoot, AFileName, mRelative) or (RunGit(FCommand,
    ['check-attr', '-z', cEncoding, cText, cEndOfLine, '--', mRelative], mOutput) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  mFields := VcsUtf8(mOutput).Split([#0]);
  mEncoding := AttributeOf(mFields, cEncoding);
  Result.Utf8 := (mEncoding <> '') and (mEncoding <> cUnset);
  mText := AttributeOf(mFields, cText);
  if mText <> '' then
  begin
    Result.LineFeeds := mText <> cUnset;
  end
  else if AttributeOf(mFields, cEndOfLine) <> '' then
  begin
    // eol allein erklärt die Datei schon zum Text.
    Result.LineFeeds := True;
  end
  else
  begin
    Result.LineFeeds := (OneLine(['config', '--get', 'core.autocrlf'], mAutoCrLf) = TAtlasVcsOutcome.Ok) and
      (SameText(mAutoCrLf, 'true') or SameText(mAutoCrLf, 'input'));
  end;
end;

function TAtlasGitComparisonPart.StagingMarker: string;
var
  mDir: string;
begin
  Result := '';
  mDir := TAtlasGitVersionControl.GitDir(FRoot);
  if mDir <> '' then
  begin
    Result := Stamp(IncludeTrailingPathDelimiter(mDir) + 'index');
  end;
end;

function TAtlasGitComparisonPart.StagedStamp(out AStamp: string): TAtlasVcsOutcome;
var
  mOutput: TBytes;
begin
  AStamp := '';
  Result := RunGit(FCommand, TAtlasVcsSplitContent.StagedArguments, mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AStamp := TAtlasVcsSplitContent.Stamp(mOutput);
  end;
end;

function TAtlasGitComparisonPart.UnstagedPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
var
  mOutput: TBytes;
  mIndex: Integer;
begin
  APaths := nil;
  // Die Einstellung entscheidet, ob git Dateien mit gleichem Inhalt weglässt.
  Result := RunGit(FCommand, ['-c', 'diff.autoRefreshIndex=true', 'diff', '--name-only', '-z', '--no-renames',
    '--no-ext-diff'], mOutput);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    APaths := VcsUtf8(mOutput).Split([#0], TStringSplitOptions.ExcludeEmpty);
    for mIndex := 0 to High(APaths) do
    begin
      APaths[mIndex] := VcsFullPath(FRoot, APaths[mIndex]);
    end;
  end;
end;

function TAtlasGitComparisonPart.MarkResolved(const AFileName: string): TAtlasVcsOutcome;
var
  mRelative: string;
  mOutput: TBytes;
begin
  Result := TAtlasVcsOutcome.Failed;
  mRelative := StagedPath(AFileName);
  if mRelative <> '' then
  begin
    // Ohne (literal) läse Git eckige Klammern als Muster: „A[1].pas“ nähme A1.pas mit auf.
    Result := RunGitWrite(FCommand, FRoot, ['add', '--', ':(literal)' + mRelative], mOutput);
  end;
end;

function TAtlasGitComparisonPart.ConflictMarker: string;
var
  mDir: string;
begin
  Result := (Controller as IAtlasVersionControl).ChangeMarker;
  mDir := TAtlasGitVersionControl.GitDir(FRoot);
  if mDir <> '' then
  begin
    Result := Result + '|' + Stamp(IncludeTrailingPathDelimiter(mDir) + 'index');
  end;
end;

function TAtlasGitComparisonPart.StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
var
  mFileName: string;
  mOutput: TBytes;
begin
  Result := TAtlasVcsOutcome.Failed;
  if Length(APatch) = 0 then
  begin
    Exit;
  end;
  // git liest den Patch aus einer Datei: Run gibt keine Standardeingabe weiter.
  mFileName := TPath.Combine(TPath.GetTempPath, 'Atlas-' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.patch');
  try
    TFile.WriteAllBytes(mFileName, APatch);
    try
      Result := RunGitWrite(FCommand, FRoot, ['apply', '--cached', '--whitespace=nowarn', mFileName], mOutput);
    finally
      TFile.Delete(mFileName);
    end;
  except
    on EInOutError do
      Result := TAtlasVcsOutcome.Failed;
    on EOSError do
      Result := TAtlasVcsOutcome.Failed;
    on EStreamError do
      Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasGitComparisonPart.NameStatus(const AStands, AOptions: TArray<string>;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mStand: string;
  mOutput: TBytes;
begin
  AChanges := nil;
  for mStand in AStands do
  begin
    if not SafeName(mStand) then
    begin
      Exit(TAtlasVcsOutcome.Failed);
    end;
  end;
  Result := RunGit(FCommand, TArray<string>.Create('diff', '--name-status', '-z', '-M') + AOptions + AStands +
    TArray<string>.Create('--'), mOutput);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  try
    AChanges := TAtlasGitParser.ParseNameStatus(VcsUtf8(mOutput), FRoot);
  except
    on EAtlasVcsParse do
      Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TAtlasGitComparisonPart.ChangesSince(const ARevision: string;
  out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
var
  mPath: string;
  mOutput: TBytes;
  mFound: TArray<TAtlasVcsChange>;
  mChanges: TList<TAtlasVcsChange>;
  mDeleted: TDictionary<string, Integer>;
  mChange: TAtlasVcsChange;
  mIndex: Integer;
begin
  AChanges := nil;
  Result := NameStatus(TArray<string>.Create(RevisionOrHead(ARevision)), nil, mFound);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := RunGit(FCommand, ['ls-files', '-z', '--others', '--exclude-standard'], mOutput);
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mChanges := TList<TAtlasVcsChange>.Create;
  mDeleted := TDictionary<string, Integer>.Create;
  try
    mChanges.AddRange(mFound);
    for mIndex := 0 to High(mFound) do
    begin
      if mFound[mIndex].Kind = TAtlasVcsChangeKind.Deleted then
      begin
        mDeleted.AddOrSetValue(mFound[mIndex].Path, mIndex);
      end;
    end;
    mChange := Default(TAtlasVcsChange);
    mChange.Kind := TAtlasVcsChangeKind.Untracked;
    mChange.Unstaged := True;
    for mPath in VcsUtf8(mOutput).Split([#0], TStringSplitOptions.ExcludeEmpty) do
    begin
      mChange.Path := VcsFullPath(FRoot, mPath);
      if mDeleted.TryGetValue(mChange.Path, mIndex) then
      begin
        // Nur aus dem Index entfernt (git rm --cached): Die Datei liegt noch da.
        mFound[mIndex].Kind := TAtlasVcsChangeKind.Modified;
        mFound[mIndex].Unstaged := True;
        mChanges[mIndex] := mFound[mIndex];
      end
      else
      begin
        mChanges.Add(mChange);
      end;
    end;
    AChanges := mChanges.ToArray;
  finally
    mDeleted.Free;
    mChanges.Free;
  end;
end;

function TAtlasGitComparisonPart.RenamedFrom(const AFileName, AOldRevision, ANewRevision: string;
  out AOldName: string): TAtlasVcsOutcome;
var
  mStands: TArray<string>;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  AOldName := '';
  mStands := TArray<string>.Create(RevisionOrHead(AOldRevision));
  if ANewRevision <> '' then
  begin
    mStands := mStands + TArray<string>.Create(ANewRevision);
  end;
  Result := NameStatus(mStands, TArray<string>.Create('--diff-filter=R'), mChanges);
  for mChange in mChanges do
  begin
    if TPathKeys.Same(mChange.Path, AFileName) then
    begin
      AOldName := mChange.OldPath;
    end;
  end;
end;

end.
