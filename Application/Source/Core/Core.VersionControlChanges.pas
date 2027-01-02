/// <summary>Geänderte Dateien und Zeilen aus der Versionsverwaltung für --changed und --diff.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Dateien und Zeilen aus der Versionsverwaltung für
/// --changed und --diff. Startet git über den gemeinsamen Zugang (TGitCall) und
/// svn über IProcessRunner und wertet die Ausgabe mit TChangedFiles aus. TVcsChanges.Detect wählt wie das Plugin
/// über die gemeinsame Schnittstelle der Versionsverwaltung (#571,
/// Atlas.VersionControl.Repository.*): die nächstliegende Arbeitskopie (.git oder .svn, bei
/// Gleichstand Git) nach vcs.provider (auto/git/svn/off).
/// vcs.git.path und vcs.svn.path (#1285): derselbe eigene Pfad wie im Plugin
/// (TAtlasVcsTools.Probe); fehlt die Datei dort, bricht --changed mit dieser
/// Ursache ab, statt ein anderes Programm zu nehmen. vcs.timeoutSeconds gilt je
/// Aufruf von git bzw. svn, mal vier, weil die Kommandozeile warten darf; ein
/// Aufruf über dem Zeitlimit wird beendet und ist ein Fehler.
///
/// Git (#157):
///   git rev-parse --show-toplevel              Wurzel des Repositorys; über eine Verknüpfung
///                                              geöffnet unter dem angegebenen Pfad
///   git for-each-ref --format=%(refname) …     welchen der möglichen Hauptzweige es gibt
///   git merge-base &lt;Basis&gt; HEAD                bei --changed
///   git diff --name-status -M &lt;Ref&gt; [HEAD]     geänderte Dateien; ohne HEAD mit
///                                              Index und Arbeitsverzeichnis
///   git ls-files --others --exclude-standard   neue Dateien bei --include-uncommitted
///   git diff -U0 &lt;Ref&gt; [HEAD]                  geänderte Zeilen (TGitCalls.Patch); ist die Ausgabe größer, als
///                                              der Prozessläufer annimmt, je Datei einzeln
///
/// SVN (#276): Änderungen liegen immer in der Arbeitskopie. Wurzel, geänderte
/// und neue Dateien kommen aus derselben Umsetzung wie im Plugin
/// (TAtlasSvnVersionControl: svn status --xml); nur die Vergleiche mit einer
/// Revision laufen hier:
///   svn diff --summarize -r &lt;Rev&gt;              --diff &lt;Rev&gt; bzw. --changed &lt;Rev&gt;
///   svn diff [-r &lt;Rev&gt;]                        geänderte Zeilen
/// --include-uncommitted nimmt bei SVN die unversionierten Dateien ("?") dazu. Ordner, die svn status nur als Ganzes
/// nennt (neu, verschoben, gelöscht), zerlegt Core.VersionControlFolders in ihre Dateien (#2587).
///
/// Items nennt je Datei die Art der Änderung und den alten Namen, BaseText ihren Inhalt im verglichenen Stand; ihn
/// liest die gemeinsame Umsetzung als Bytes, dekodiert wird wie beim Lesen von der Platte (#2587). EVcsChanges.Reason
/// sagt, warum es keine Änderungen gibt (#2585).</remarks>
unit Core.VersionControlChanges;

interface

uses
  System.SysUtils,
  Atlas.Common.CommitMessage.Progress,
  Atlas.Common.Process.Contract,
  Atlas.Common.History.ChangedFiles,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Contents,
  Core.GitCall,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum sich keine Änderungen ermitteln lassen (#2585): NoWorkingCopy = keine Arbeitskopie nach
  /// vcs.provider, ToolMissing = git bzw. svn fehlt oder lässt sich nicht starten, Failed = alles andere.</summary>
  TVcsFailure = (Failed, NoWorkingCopy, ToolMissing);
{$SCOPEDENUMS OFF}

  EVcsChanges = class(Exception)
  private
    FReason: TVcsFailure;
  public
    /// <summary>Ausnahme mit der Meldung AMessage und dem Grund AReason; Create allein bedeutet Failed.</summary>
    constructor CreateFor(AReason: TVcsFailure; const AMessage: string);
    /// <summary>Grund für Aufrufer, die ihn unterscheiden.</summary>
    property Reason: TVcsFailure read FReason;
  end;

  /// <summary>Öffnet die gemeinsame Umsetzung der Versionsverwaltung (Atlas.VersionControl.Repository) für
  /// eine Arbeitskopie.</summary>
  TCoreVcsOpen = reference to function(const AWorkingCopy: TAtlasVcsWorkingCopy; const ARunner: IAtlasVcsRunner;
    const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;

  /// <summary>Zugriff auf git und svn, den die Shell zusammensetzt (TShellPlatformAdapters.VcsAccess): Prozess für
  /// svn, Prozessläufer für git und die gemeinsame Umsetzung (der Hauptthread darf warten, ohne Abbruch) und ihr
  /// Erzeuger. Host-Core erzeugt keine Adapter selbst (docs/Architektur.md, „Importregeln“).</summary>
  TCoreVcsAccess = record
    Process: IProcessRunner;
    Runner: IAtlasVcsRunner;
    Open: TCoreVcsOpen;
    /// <summary>Will niemand mehr das Ergebnis? Vor jedem Aufruf von git bzw. svn gefragt, dann EProcessCancelled;
    /// nil = nie. TVcsChanges.BaseText fragt nicht: Wer die Änderungen behält, liest die Vorversion auch noch, wenn
    /// die Anfrage dazu längst beendet ist.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Vorgabe-Kodierungen, mit denen der verglichene Stand gelesen wird wie die Datei auf der Platte; nil =
    /// UTF-8.</summary>
    Encodings: IFileEncodings;
  end;

  /// <summary>Text einer Datei im verglichenen Stand.</summary>
  TVcsBaseText = record
    /// <summary>Gibt es die Datei dort, und ließ sie sich lesen?</summary>
    Found: Boolean;
    /// <summary>Inhalt; nur mit Found.</summary>
    Text: string;
  end;

  TVcsChanges = class
  private
    FProcess: IProcessRunner;
    FCancelled: TFunc<Boolean>;
    FWorkingDir: string;
    /// <summary>Zeitlimit je Aufruf in Millisekunden; 0 = keines.</summary>
    FTimeoutMs: Cardinal;
    FEncodings: IFileEncodings;
    /// <summary>AFileName unter der Wurzel, die FVcs kennt: git kann RepoRoot anders schreiben als die gefundene
    /// (Verknüpfung, subst). Unverändert außerhalb der Arbeitskopie.</summary>
    function VcsPath(const AFileName: string): string;
    /// <summary>Inhalte der Dateien AFileNames im verglichenen Stand mit einem Aufruf von Read; EVcsChanges, wenn git
    /// bzw. svn scheitert.</summary>
    function ReadBase(const AFileNames: TArray<string>): TArray<TAtlasVcsContent>;
  protected
    FRepoRoot: string;
    FFiles: TArray<string>;
    /// <summary>Geänderte Dateien mit ihrer Art, vollständige Pfade.</summary>
    FItems: TArray<TChangedFile>;
    FLines: TArray<TChangedLines>;
    /// <summary>Verglichener Stand nach Load: Commit bei Git, Revision (BASE) bei SVN (#2587).</summary>
    FBase: string;
    /// <summary>Gemeinsame Umsetzung für die Arbeitskopie; liest Inhalte als Bytes.</summary>
    FVcs: IAtlasVersionControl;
    /// <summary>Startet AExecutable (svn) und wartet höchstens FTimeoutMs; Ausnahme, wenn es länger läuft, mit ACheck
    /// auch bei Exit-Code &lt;&gt; 0. Abgebrochen startet nichts mehr (EProcessCancelled).</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; ACheck: Boolean;
      out AExitCode: Integer): TArray<string>;
    /// <summary>AItems mit vollständigen Pfaden statt der Pfade unterhalb der Wurzel der Arbeitskopie.</summary>
    function FullItems(const AItems: TArray<TChangedFile>): TArray<TChangedFile>;
    /// <summary>Setzt Items auf AItems und Files auf die Dateien darunter, die es noch gibt.</summary>
    procedure SetItems(const AItems: TArray<TChangedFile>);
    /// <summary>Nimmt die neuen Dateien APaths (relativ zur Wurzel) auf; sie gelten als vollständig geändert.</summary>
    procedure AddWholeFiles(const APaths: TArray<string>);
  public
    /// <summary>Prozessläufer und gemeinsame Umsetzung aus AAccess für die Arbeitskopie AWorkingCopy, gestartet in
    /// AWorkingDir; AExecutable: Pfad von git bzw. svn, ATimeoutMs: Zeitlimit je Aufruf (0 = keines).</summary>
    constructor Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
      const AWorkingCopy: TAtlasVcsWorkingCopy; const AExecutable: string; ATimeoutMs: Cardinal);
    /// <summary>Git oder SVN für AWorkingDir nach vcs.provider (AProvider: auto, git, svn, off); Ausnahme,
    /// wenn keins passt, die Versionsverwaltung abgeschaltet ist oder svn fehlt.</summary>
    class function Detect(const AAccess: TCoreVcsAccess; const AWorkingDir, AProvider: string): TVcsChanges;
      overload; static;
    /// <summary>Wie oben mit eigenen Programmpfaden (vcs.git.path, vcs.svn.path; '' = automatisch suchen) und
    /// Zeitlimit je Aufruf in Sekunden (vcs.timeoutSeconds, #1285).</summary>
    class function Detect(const AAccess: TCoreVcsAccess; const AWorkingDir, AProvider, AGitPath,
      ASvnPath: string; ATimeoutSeconds: Integer): TVcsChanges; overload; static;
    /// <summary>Programm für AKind nach dem eigenen Pfad AConfigured ('' = PATH und bekannte Ordner); Ausnahme,
    /// wenn ein eigener Pfad gesetzt ist und die Datei fehlt. '' ohne Fund.</summary>
    class function ToolFor(AKind: TAtlasVcsKind; const AConfigured: string): string; static;
    /// <summary>Wie oben mit vcs.provider = auto.</summary>
    class function Detect(const AAccess: TCoreVcsAccess; const AWorkingDir: string): TVcsChanges; overload;
      static;
    /// <summary>Programm aus PATH, ohne Endung anzugeben (git, svn); AName, wenn nicht gefunden.</summary>
    class function FindProgram(const AName: string): string; static;
    /// <summary>Ermittelt die Änderungen. ADefaultBase: --changed ohne eigene Basis.</summary>
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
      virtual; abstract;
    /// <summary>Name für Meldungen, z. B. "Git".</summary>
    function Name: string; virtual; abstract;
    /// <summary>Stand, den das Projekt vor ADays Tagen (von ANow aus) hatte, als Basis für Load (#2405, „letzte N
    /// Tage“): bei Git der letzte Commit davor, ohne einen solchen der leere Baum (dann ist alles neu), bei SVN die
    /// Datumsrevision.</summary>
    function RefBefore(ADays: Integer; ANow: TDateTime): string; virtual; abstract;
    /// <summary>Name des letzten Stands, mit dem das Arbeitsverzeichnis verglichen wird: HEAD bei Git, BASE bei SVN.
    /// </summary>
    function HeadRef: string; virtual; abstract;
    /// <summary>Basis für Load, wenn das Arbeitsverzeichnis mit dem letzten Stand verglichen wird: HeadRef; bei Git vor
    /// dem ersten Commit der leere Baum (dann ist alles neu), weil HEAD noch kein Ziel hat.</summary>
    function WorkingRef: string; virtual;
    /// <summary>Gibt es einen Abzweig vom Hauptzweig (Merge-Base)? Git ja, SVN nicht.</summary>
    function HasMergeBase: Boolean; virtual; abstract;
    /// <summary>Ist der verglichene Stand nach Load der letzte übertragene (#2053)? Hier immer False.</summary>
    function BaseIsHead: Boolean; virtual;
    /// <summary>Erster Zweig aus ANames, den es gibt, als Basis für Load: je Name zuerst der von origin
    /// ("origin/main"), dann der lokale ("main"); ein Name darf selbst mit "origin/" beginnen. '' ohne; hier
    /// immer.</summary>
    function ExistingBranch(const ANames: TArray<string>): string; virtual;
    /// <summary>Text der Datei AFileName (voller Pfad, bei umbenannten der alte) im verglichenen Stand nach Load
    /// (#2587), dekodiert wie die Datei auf der Platte; False, wenn es sie dort nicht gibt oder git bzw. svn
    /// scheitert. Unabhängig von TCoreVcsAccess.Cancelled, das Zeitlimit gilt je Aufruf.</summary>
    function BaseText(const AFileName: string; out AText: string): Boolean; virtual;
    /// <summary>Wie BaseText für viele Dateien, in der Reihenfolge von AFileNames; Git liest sie gebündelt.
    /// AStep (nil erlaubt) hört, wie viele gelesen sind. EVcsChanges, wenn git bzw. svn scheitert oder zu lange
    /// braucht.</summary>
    function BaseTexts(const AFileNames: TArray<string>; const AStep: TCommitStep = nil): TArray<TVcsBaseText>;
      virtual;
    /// <summary>Gemeinsame Umsetzung (Git oder SVN) für die Arbeitskopie; schon vor Load.</summary>
    property Vcs: IAtlasVersionControl read FVcs;
    /// <summary>Vorgabe-Kodierungen aus TCoreVcsAccess; nil = UTF-8.</summary>
    property Encodings: IFileEncodings read FEncodings;
    /// <summary>Wurzel der Arbeitskopie, geschrieben wie beim Aufrufer.</summary>
    property RepoRoot: string read FRepoRoot;
    /// <summary>Geänderte Dateien als vollständige Pfade.</summary>
    property Files: TArray<string> read FFiles;
    /// <summary>Geänderte Dateien mit Art und altem Namen, gelöschte eingeschlossen, als vollständige Pfade (#2587).
    /// </summary>
    property Items: TArray<TChangedFile> read FItems;
    /// <summary>Geänderte Zeilen je Datei.</summary>
    property Lines: TArray<TChangedLines> read FLines;
  end;

  TGitChanges = class(TVcsChanges)
  private
    FGit: string;
    /// <summary>Wurzel der gefundenen Arbeitskopie, geschrieben wie der angegebene Ordner.</summary>
    FFoundRoot: string;
    /// <summary>git im Arbeitsordner mit dem Zeitlimit und dem Abbruch aus AAccess.</summary>
    FCall: TGitCall;
    /// <summary>Gibt es im Repository schon einen Commit, mit dem sich vergleichen lässt? Vor dem ersten hat HEAD
    /// kein Ziel.</summary>
    function HasCommit: Boolean;
    /// <summary>Ausnahme, wenn AResult des Aufrufs ACommand kein Ergebnis hat (abgebrochen, git startet nicht,
    /// Zeitlimit), mit ACheck auch bei Exit-Code &lt;&gt; 0.</summary>
    procedure CheckResult(const AResult: TToolResult; const ACommand: string; ACheck: Boolean);
    /// <summary>Führt git mit AArguments aus; Ausnahme ohne Ergebnis, den Exit-Code wertet der Aufrufer aus.</summary>
    function Call(const AArguments: TArray<string>): TToolResult;
    /// <summary>Ausgabezeilen von git mit AArguments; Ausnahme bei Exit-Code &lt;&gt; 0.</summary>
    function Git(const AArguments: TArray<string>): TArray<string>;
    /// <summary>Erste Zeile davon ohne Leerzeichen am Rand; '' ohne Ausgabe.</summary>
    function FirstLine(const AArguments: TArray<string>): string;
    /// <summary>Geänderte Zeilen im Bereich ARange. Ist der Unterschied für einen Aufruf zu groß, je Datei aus AItems
    /// (Pfade unterhalb der Wurzel); passt auch der einer einzelnen Datei nicht, gilt sie als vollständig
    /// geändert.</summary>
    function LinesIn(const ARange: TArray<string>; const AItems: TArray<TChangedFile>): TArray<TChangedLines>;
    /// <summary>Wurzel der Arbeitskopie zu ATopLevel aus "rev-parse --show-toplevel", geschrieben wie die gefundene,
    /// wenn beide derselbe Ordner sind.</summary>
    function RootOf(const ATopLevel: string): string;
    /// <summary>Hash des leeren Baums im Hashformat des Repositorys; git kennt ihn nur unter diesem.</summary>
    function EmptyTree: string;
  public const
    /// <summary>Der leere Baum von Git (SHA-1): wer damit vergleicht, sieht jede Zeile als neu.</summary>
    cEmptyTree = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';
    /// <summary>Derselbe in Repositorys mit SHA-256.</summary>
    cEmptyTreeSha256 = '6ef19b41225c5369f1c104d45d8d85efa9b057b53b14b4b9b939dd74decc5321';
  public
    /// <summary>AWorkingCopy: gefundene Git-Arbeitskopie; AGit: vollständiger Pfad von git, '' = git aus PATH;
    /// ATimeoutMs: Zeitlimit je Aufruf.</summary>
    constructor Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
      const AWorkingCopy: TAtlasVcsWorkingCopy; const AGit: string; ATimeoutMs: Cardinal);
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean); override;
    function Name: string; override;
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    function HeadRef: string; override;
    function HasMergeBase: Boolean; override;
    /// <inheritdoc/>
    function BaseIsHead: Boolean; override;
    /// <inheritdoc/>
    function WorkingRef: string; override;
    /// <summary>Ist ARef der leere Baum, gleich in welchem Hashformat?</summary>
    class function IsEmptyTree(const ARef: string): Boolean; static;
    /// <inheritdoc/>
    function ExistingBranch(const ANames: TArray<string>): string; override;
  end;

  TSvnChanges = class(TVcsChanges)
  private
    FSvn: string;
    /// <summary>Gelöschte Dateien zu den gelöschten Pfaden APaths, Ordner zerlegt; APaths selbst, wenn svn sie nicht
    /// nennt.</summary>
    function DeletedFiles(const APaths: TArray<string>): TArray<string>;
    /// <summary>Führt svn mit AArguments (nicht interaktiv) aus; Ausgabezeilen.</summary>
    function Svn(const AArguments: TArray<string>): TArray<string>;
  public
    /// <summary>AWorkingCopy: gefundene SVN-Arbeitskopie; ASvn: vollständiger Pfad von svn; ATimeoutMs: Zeitlimit
    /// je Aufruf.</summary>
    constructor Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
      const AWorkingCopy: TAtlasVcsWorkingCopy; const ASvn: string; ATimeoutMs: Cardinal);
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean); override;
    function Name: string; override;
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    function HeadRef: string; override;
    function HasMergeBase: Boolean; override;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Process.LimitedRun,
  Atlas.VersionControl.Repository.Contents,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Localization.Texts,
  Core.VersionControlFolders;

type
{$SCOPEDENUMS ON}
  TVcsChangesText = (Failed, NotFound, NoSvn, NoWorkingCopy, NoProviderCopy, NoGit, NoMergeBase, SvnStatus,
    TimedOut, Cancelled, BaseUnreadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TVcsChangesText] of TAtlasText = (
    (De: '%s %s ist fehlgeschlagen (Exit-Code %d): %s'; En: '%s %s failed (exit code %d): %s'),
    (De: '%s nicht gefunden unter %s (vcs.%s.path)'; En: '%s not found at %s (vcs.%s.path)'),
    (De: '%s liegt in einer SVN-Arbeitskopie, aber svn ist nicht installiert (TortoiseSVN mit ' +
    'Kommandozeilenwerkzeugen genügt)';
    En: '%s is in an SVN working copy, but svn is not installed (TortoiseSVN with command-line tools is enough)'),
    (De: '%s liegt weder in einem Git-Repository noch in einer SVN-Arbeitskopie';
    En: '%s is neither in a Git repository nor in an SVN working copy'),
    (De: '%s liegt in keiner Arbeitskopie für vcs.provider = %s';
    En: '%s is in no working copy for vcs.provider = %s'),
    (De: 'Kein Git-Repository'; En: 'No Git repository'),
    (De: 'Keine Merge-Base mit %s'; En: 'No merge base with %s'),
    (De: 'svn status ist fehlgeschlagen (%s)'; En: 'svn status failed (%s)'),
    (De: '%s %s lief länger als %d Sekunden und wurde beendet (vcs.timeoutSeconds)';
    En: '%s %s ran for more than %d seconds and was stopped (vcs.timeoutSeconds)'),
    (De: 'Abgebrochen'; En: 'Cancelled'),
    (De: 'Der Stand vor den Änderungen lässt sich nicht lesen (%s)';
    En: 'The state before the changes cannot be read (%s)'));
  /// <summary>Volle Namen der Zweige: von origin und lokal.</summary>
  cOriginRefs = 'refs/remotes/origin/';
  /// <summary>Anfang des kurzen Namens eines Zweigs von origin.</summary>
  cOrigin = 'origin/';
  cLocalRefs = 'refs/heads/';

{ EVcsChanges }

constructor EVcsChanges.CreateFor(AReason: TVcsFailure; const AMessage: string);
begin
  inherited Create(AMessage);
  FReason := AReason;
end;

{ TVcsChanges }

constructor TVcsChanges.Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
  const AWorkingCopy: TAtlasVcsWorkingCopy; const AExecutable: string; ATimeoutMs: Cardinal);
begin
  inherited Create;
  FProcess := AAccess.Process;
  FCancelled := AAccess.Cancelled;
  FEncodings := AAccess.Encodings;
  FWorkingDir := AWorkingDir;
  FTimeoutMs := ATimeoutMs;
  FVcs := AAccess.Open(AWorkingCopy, AAccess.Runner, AExecutable, ATimeoutMs);
end;

function TVcsChanges.Run(const AExecutable: string; const AArguments: TArray<string>; ACheck: Boolean;
  out AExitCode: Integer): TArray<string>;
var
  mRequest: TProcessRequest;
  mLimits: TRunLimits;
  mRun: TLimitedRun;
begin
  if Assigned(FCancelled) and FCancelled() then
  begin
    raise EProcessCancelled.Create(cTexts[TVcsChangesText.Cancelled].Text);
  end;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := FindProgram(AExecutable);
  mRequest.Arguments := AArguments;
  mRequest.WorkingDir := FWorkingDir;
  mLimits := TRunLimits.Make(FTimeoutMs, nil);
  mLimits.KeepLines := 0;
  try
    mRun := TLimitedRuns.Run(FProcess, mRequest, mLimits);
  except
    // svn lässt sich nicht starten: Aufrufer kennen nur EVcsChanges.
    on E: EProcessError do
    begin
      Exception.RaiseOuterException(EVcsChanges.CreateFor(TVcsFailure.ToolMissing, E.Message));
    end;
  end;
  if mRun.EndKind = TLimitedRunEnd.TimedOut then
  begin
    raise EVcsChanges.Create(cTexts[TVcsChangesText.TimedOut].Fmt([AExecutable, string.Join(' ', AArguments),
      Integer(FTimeoutMs div 1000)]));
  end;
  // Beendet, aber nicht vom Zeitlimit: Der Server fährt herunter.
  if mRun.ExitCode = TLimitedRun.cNoExitCode then
  begin
    raise EProcessCancelled.Create(string.Join(' ', mRun.Output));
  end;
  AExitCode := mRun.ExitCode;
  Result := mRun.Output;
  if ACheck and (AExitCode <> 0) then
  begin
    raise EVcsChanges.Create(cTexts[TVcsChangesText.Failed].Fmt([AExecutable, string.Join(' ', AArguments),
      AExitCode, string.Join(' ', Result)]));
  end;
end;

function TVcsChanges.FullItems(const AItems: TArray<TChangedFile>): TArray<TChangedFile>;
var
  mIndex: Integer;
begin
  Result := Copy(AItems);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Path := TChangedFiles.FullPath(FRepoRoot, Result[mIndex].Path);
    if Result[mIndex].OldPath <> '' then
    begin
      Result[mIndex].OldPath := TChangedFiles.FullPath(FRepoRoot, Result[mIndex].OldPath);
    end;
  end;
end;

procedure TVcsChanges.SetItems(const AItems: TArray<TChangedFile>);
var
  mItem: TChangedFile;
  mCount: Integer;
begin
  FItems := AItems;
  FFiles := nil;
  SetLength(FFiles, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if mItem.Kind <> TChangedFileKind.Removed then
    begin
      FFiles[mCount] := mItem.Path;
      Inc(mCount);
    end;
  end;
  SetLength(FFiles, mCount);
end;

procedure TVcsChanges.AddWholeFiles(const APaths: TArray<string>);
var
  mIndex, mItems, mFiles, mLines: Integer;
begin
  // Neue Dateien können viele sein (ausgepackter Ordner): Platz einmal belegen.
  mItems := Length(FItems);
  mFiles := Length(FFiles);
  mLines := Length(FLines);
  SetLength(FItems, mItems + Length(APaths));
  SetLength(FFiles, mFiles + Length(APaths));
  SetLength(FLines, mLines + Length(APaths));
  for mIndex := 0 to High(APaths) do
  begin
    FFiles[mFiles + mIndex] := TChangedFiles.FullPath(FRepoRoot, APaths[mIndex]);
    FItems[mItems + mIndex] := TChangedFile.Create(FFiles[mFiles + mIndex], TChangedFileKind.Added);
    FLines[mLines + mIndex] := TChangedFiles.WholeFile(APaths[mIndex]);
  end;
end;

class function TVcsChanges.Detect(const AAccess: TCoreVcsAccess; const AWorkingDir, AProvider: string): TVcsChanges;
begin
  Result := Detect(AAccess, AWorkingDir, AProvider, '', '', TAtlasVcsCommand.cDefaultTimeoutMs div 1000);
end;

class function TVcsChanges.Detect(const AAccess: TCoreVcsAccess; const AWorkingDir, AProvider, AGitPath,
  ASvnPath: string; ATimeoutSeconds: Integer): TVcsChanges;
var
  mProvider: TAtlasVcsProvider;
  mWorkingCopy: TAtlasVcsWorkingCopy;
  mSvnExe: string;
  mTimeoutMs: Cardinal;
begin
  mTimeoutMs := TAtlasVcsCommand.cDefaultTimeoutMs;
  if (ATimeoutSeconds >= 1) and (ATimeoutSeconds <= 300) then
  begin
    mTimeoutMs := Cardinal(ATimeoutSeconds) * 1000;
  end;
  mProvider := AtlasVcsProviderOf(AProvider);
  if mProvider = TAtlasVcsProvider.Off then
  begin
    raise EVcsChanges.CreateFor(TVcsFailure.NoWorkingCopy, 'Versionsverwaltung abgeschaltet (vcs.provider = off)');
  end;
  mWorkingCopy := TAtlasVcsDetection.Find(AWorkingDir, mProvider);
  case mWorkingCopy.Kind of
    TAtlasVcsKind.Git:
      Result := TGitChanges.Create(AAccess, AWorkingDir, mWorkingCopy, ToolFor(TAtlasVcsKind.Git, AGitPath),
        mTimeoutMs * 4);
    TAtlasVcsKind.Svn:
      begin
        mSvnExe := ToolFor(TAtlasVcsKind.Svn, ASvnPath);
        if mSvnExe = '' then
        begin
          raise EVcsChanges.CreateFor(TVcsFailure.ToolMissing, cTexts[TVcsChangesText.NoSvn].Fmt([AWorkingDir]));
        end;
        Result := TSvnChanges.Create(AAccess, AWorkingDir, mWorkingCopy, mSvnExe, mTimeoutMs * 4);
      end;
  else
    if mProvider = TAtlasVcsProvider.Auto then
    begin
      raise EVcsChanges.CreateFor(TVcsFailure.NoWorkingCopy,
        cTexts[TVcsChangesText.NoWorkingCopy].Fmt([AWorkingDir]));
    end
    else
    begin
      raise EVcsChanges.CreateFor(TVcsFailure.NoWorkingCopy,
        cTexts[TVcsChangesText.NoProviderCopy].Fmt([AWorkingDir, AtlasVcsProviderText(mProvider)]));
    end;
  end;
end;

class function TVcsChanges.ToolFor(AKind: TAtlasVcsKind; const AConfigured: string): string;
var
  mLocation: TAtlasVcsToolLocation;
begin
  // Ohne eigenen Pfad der gemerkte Fund (auch TAtlasVcsTools.Preset), sonst neu suchen.
  if AConfigured = '' then
  begin
    mLocation := TAtlasVcsTools.Where(AKind);
  end
  else
  begin
    mLocation := TAtlasVcsTools.Probe(AKind, AConfigured);
  end;
  if mLocation.Source = TAtlasVcsToolSource.ConfiguredMissing then
  begin
    raise EVcsChanges.CreateFor(TVcsFailure.ToolMissing,
      cTexts[TVcsChangesText.NotFound].Fmt([TAtlasVcsTools.ProgramName(AKind), mLocation.Configured,
      TAtlasVcsTools.ProgramName(AKind)]));
  end;
  Result := mLocation.Executable;
end;

class function TVcsChanges.Detect(const AAccess: TCoreVcsAccess; const AWorkingDir: string): TVcsChanges;
begin
  Result := Detect(AAccess, AWorkingDir, 'auto');
end;

class function TVcsChanges.FindProgram(const AName: string): string;
var
  mDir: string;
begin
  // Der Prozessläufer übergibt den Programmnamen direkt an CreateProcess, das PATH nicht durchsucht.
  for mDir in GetEnvironmentVariable('PATH').Split([PathSep]) do
  begin
    if (mDir <> '') and TFile.Exists(TPath.Combine(mDir.Trim(['"']), AName + '.exe')) then
    begin
      Exit(TPath.Combine(mDir.Trim(['"']), AName + '.exe'));
    end;
  end;
  Result := AName;
end;

function TVcsChanges.BaseIsHead: Boolean;
begin
  Result := False;
end;

function TVcsChanges.WorkingRef: string;
begin
  Result := HeadRef;
end;

function TVcsChanges.ExistingBranch(const ANames: TArray<string>): string;
begin
  Result := '';
end;

function TVcsChanges.VcsPath(const AFileName: string): string;
var
  mRelative: string;
begin
  Result := AFileName;
  if TAtlasVcsDetection.RelativePath(FRepoRoot, AFileName, mRelative) then
  begin
    Result := TChangedFiles.FullPath(FVcs.WorkingCopy.Root, mRelative);
  end;
end;

/// <summary>ABytes der Datei AFileName als Text, dekodiert wie die Datei auf der Platte.</summary>
function DecodedText(const AFileName: string; const ABytes: TBytes; const AEncodings: IFileEncodings): string;
var
  mFormat: TFileFormat;
begin
  Result := TFileEncoding.DecodeFor(AFileName, ABytes, AEncodings, mFormat);
end;

function TVcsChanges.BaseText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := FVcs.FileAt(VcsPath(AFileName), FBase, mBytes) = TAtlasVcsOutcome.Ok;
  if Result then
  begin
    AText := DecodedText(AFileName, mBytes, FEncodings);
  end;
end;

function TVcsChanges.ReadBase(const AFileNames: TArray<string>): TArray<TAtlasVcsContent>;
var
  mAsks: TArray<TAtlasVcsContentAsk>;
  mOutcome: TAtlasVcsOutcome;
  mIndex: Integer;
begin
  mAsks := nil;
  SetLength(mAsks, Length(AFileNames));
  for mIndex := 0 to High(AFileNames) do
  begin
    mAsks[mIndex] := TAtlasVcsContentAsk.InRevision(VcsPath(AFileNames[mIndex]), FBase);
  end;
  mOutcome := TAtlasVcsContentReader.Read(FVcs, mAsks, MaxInt, Result);
  if mOutcome <> TAtlasVcsOutcome.Ok then
  begin
    raise EVcsChanges.Create(cTexts[TVcsChangesText.BaseUnreadable].Fmt([AtlasVcsOutcomeName(mOutcome)]));
  end;
end;

function TVcsChanges.BaseTexts(const AFileNames: TArray<string>; const AStep: TCommitStep): TArray<TVcsBaseText>;
var
  mContents: TArray<TAtlasVcsContent>;
  mFrom, mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFileNames));
  mFrom := 0;
  while mFrom < Length(AFileNames) do
  begin
    TCommitProgress.Report(AStep, TCommitStage.Reading, mFrom, Length(AFileNames));
    mContents := ReadBase(Copy(AFileNames, mFrom, TAtlasVcsContentReader.BatchSize(FVcs)));
    for mIndex := 0 to High(mContents) do
    begin
      Result[mFrom + mIndex].Found := mContents[mIndex].Found and not mContents[mIndex].TooLarge;
      if Result[mFrom + mIndex].Found then
      begin
        Result[mFrom + mIndex].Text := DecodedText(AFileNames[mFrom + mIndex], mContents[mIndex].Bytes,
          FEncodings);
      end;
    end;
    Inc(mFrom, Length(mContents));
  end;
end;

{ TGitChanges }

constructor TGitChanges.Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
  const AWorkingCopy: TAtlasVcsWorkingCopy; const AGit: string; ATimeoutMs: Cardinal);
begin
  inherited Create(AAccess, AWorkingDir, AWorkingCopy, AGit, ATimeoutMs);
  FGit := AGit;
  if FGit = '' then
  begin
    FGit := 'git';
  end;
  FCall := TGitCalls.New(AAccess.Runner, FindProgram(FGit), ATimeoutMs, AAccess.Cancelled);
  FFoundRoot := ExcludeTrailingPathDelimiter(AWorkingCopy.Root);
end;

procedure TGitChanges.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
var
  mRange, mNew: TArray<string>;
  mItems: TArray<TChangedFile>;
  mRef, mPath: string;
begin
  mPath := FirstLine(['rev-parse', '--show-toplevel']);
  if mPath = '' then
  begin
    raise EVcsChanges.CreateFor(TVcsFailure.NoWorkingCopy, cTexts[TVcsChangesText.NoGit].Text);
  end;
  FRepoRoot := RootOf(mPath);
  mRef := ARef;
  if AMergeBase then
  begin
    mRef := FirstLine(['merge-base', ARef, 'HEAD']);
    if mRef = '' then
    begin
      raise EVcsChanges.Create(cTexts[TVcsChangesText.NoMergeBase].Fmt([ARef]));
    end;
  end;
  FBase := mRef;
  // Ohne HEAD vergleicht git diff mit dem Arbeitsverzeichnis, Index eingeschlossen.
  if AIncludeUncommitted then
  begin
    mRange := [mRef];
  end
  else
  begin
    mRange := [mRef, 'HEAD'];
  end;
  mItems := TChangedFiles.ParseChanges(Git(TArray<string>.Create('diff', '--name-status', '-M') + mRange));
  SetItems(FullItems(mItems));
  FLines := nil;
  if AWithLines then
  begin
    FLines := LinesIn(mRange, mItems);
  end;
  if AIncludeUncommitted then
  begin
    mNew := nil;
    for mPath in Git(['ls-files', '--others', '--exclude-standard', '--full-name', ':/']) do
    begin
      if Trim(mPath) <> '' then
      begin
        mNew := mNew + [TChangedFiles.UnquotePath(Trim(mPath))];
      end;
    end;
    AddWholeFiles(mNew);
  end;
end;

function TGitChanges.LinesIn(const ARange: TArray<string>; const AItems: TArray<TChangedFile>): TArray<TChangedLines>;
const
  // Zu jeder der beiden Fassungen, damit git die Umbenennung erkennt; unabhängig vom Arbeitsordner.
  cFromRoot = ':(top,literal)';
var
  mArguments, mPaths: TArray<string>;
  mResult: TToolResult;
  mItem: TChangedFile;
begin
  mArguments := TArray<string>.Create('-U0', '-M') + ARange;
  mResult := TGitCalls.Patch(FCall, FWorkingDir, mArguments);
  if not mResult.TooLarge then
  begin
    CheckResult(mResult, 'diff ' + string.Join(' ', mArguments), True);
    Exit(TChangedFiles.ParseHunks(mResult.Lines));
  end;
  Result := nil;
  for mItem in AItems do
  begin
    if mItem.Kind = TChangedFileKind.Removed then
    begin
      Continue;
    end;
    mPaths := TArray<string>.Create('--', cFromRoot + mItem.Path);
    if mItem.OldPath <> '' then
    begin
      mPaths := mPaths + [cFromRoot + mItem.OldPath];
    end;
    mResult := TGitCalls.Patch(FCall, FWorkingDir, mArguments + mPaths);
    if mResult.TooLarge then
    begin
      Result := Result + [TChangedFiles.WholeFile(mItem.Path)];
      Continue;
    end;
    CheckResult(mResult, 'diff ' + string.Join(' ', mArguments + mPaths), True);
    Result := Result + TChangedFiles.ParseHunks(mResult.Lines);
  end;
end;

function TGitChanges.RootOf(const ATopLevel: string): string;
var
  mOutput: TArray<string>;
begin
  Result := ExcludeTrailingPathDelimiter(StringReplace(ATopLevel, '/', PathDelim, [rfReplaceAll]));
  if TPathKeys.Same(Result, FFoundRoot) then
  begin
    Exit;
  end;
  // git löst Verknüpfungen auf, der Aufrufer kennt die Dateien unter dem angegebenen Pfad. Derselbe Ordner ist es,
  // wenn git in der gefundenen Wurzel dieselbe nennt und von dort kein Weg nach oben führt (core.worktree zeigt
  // anderswohin).
  mOutput := Call(['-C', FFoundRoot, 'rev-parse', '--show-toplevel', '--show-cdup']).Lines;
  if (Length(mOutput) > 0) and (Trim(mOutput[0]) = ATopLevel) and
    (Trim(string.Join('', Copy(mOutput, 1, MaxInt))) = '') then
  begin
    Result := FFoundRoot;
  end;
end;

function TGitChanges.Name: string;
begin
  Result := 'Git';
end;

function TGitChanges.HeadRef: string;
begin
  Result := 'HEAD';
end;

function TGitChanges.WorkingRef: string;
begin
  Result := HeadRef;
  if not HasCommit then
  begin
    Result := EmptyTree;
  end;
end;

function TGitChanges.EmptyTree: string;
var
  mLines: TArray<string>;
begin
  Result := cEmptyTree;
  // Ältere git ohne diese Abfrage kennen auch kein SHA-256.
  mLines := Call(['rev-parse', '--show-object-format']).Lines;
  if (Length(mLines) > 0) and SameText(Trim(mLines[0]), 'sha256') then
  begin
    Result := cEmptyTreeSha256;
  end;
end;

class function TGitChanges.IsEmptyTree(const ARef: string): Boolean;
begin
  Result := (ARef = cEmptyTree) or (ARef = cEmptyTreeSha256);
end;

function TGitChanges.HasMergeBase: Boolean;
begin
  Result := True;
end;

function TGitChanges.BaseIsHead: Boolean;
var
  mHead: string;
begin
  mHead := FirstLine(['rev-parse', 'HEAD']);
  Result := (mHead <> '') and SameText(mHead, FBase);
end;

/// <summary>Steht die Ref ARef unter den Zeilen ALines?</summary>
function HasRef(const ALines: TArray<string>; const ARef: string): Boolean;
var
  mLine: string;
begin
  Result := False;
  for mLine in ALines do
  begin
    Result := Result or (Trim(mLine) = ARef);
  end;
end;

/// <summary>AName ohne führendes "origin/", wie der Hauptzweig auch eingetragen sein darf.</summary>
function LocalNameOf(const AName: string): string;
begin
  Result := AName;
  if Result.StartsWith(cOrigin) then
  begin
    Result := Result.Substring(Length(cOrigin));
  end;
end;

function TGitChanges.ExistingBranch(const ANames: TArray<string>): string;
var
  mRefs, mFound: TArray<string>;
  mAsked, mName: string;
begin
  Result := '';
  mRefs := nil;
  for mAsked in ANames do
  begin
    mName := LocalNameOf(mAsked);
    mRefs := mRefs + [cOriginRefs + mName, cLocalRefs + mName];
  end;
  if mRefs = nil then
  begin
    Exit;
  end;
  // Fehlende Refs sind kein Fehler: git nennt nur die vorhandenen, auch solche unter dem Namen.
  mFound := Git(['for-each-ref', '--format=%(refname)'] + mRefs);
  for mAsked in ANames do
  begin
    mName := LocalNameOf(mAsked);
    // origin vor lokal: Ein liegen gebliebener lokaler Hauptzweig läge vor dem Abzweig.
    if HasRef(mFound, cOriginRefs + mName) then
    begin
      Exit(cOrigin + mName);
    end;
    if HasRef(mFound, cLocalRefs + mName) then
    begin
      Exit(mName);
    end;
  end;
end;

function TGitChanges.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  // Der letzte Commit, der vor dem Stichtag liegt; git liest die Zeit als Ortszeit.
  Result := FirstLine(['rev-list', '-1', '--before=' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', ANow - ADays,
    TFormatSettings.Invariant), 'HEAD']);
  if Result = '' then
  begin
    Result := EmptyTree;
  end;
end;

function TGitChanges.HasCommit: Boolean;
begin
  // Andere Fehler als „gibt es nicht“ soll der folgende Aufruf melden.
  Result := Call(['rev-parse', '--verify', '--quiet', 'HEAD']).ExitCode <> 1;
end;

procedure TGitChanges.CheckResult(const AResult: TToolResult; const ACommand: string; ACheck: Boolean);
var
  mReason: TVcsFailure;
begin
  case AResult.Outcome of
    TAtlasVcsOutcome.Ok:
      if ACheck and not AResult.Ok then
      begin
        raise EVcsChanges.Create(cTexts[TVcsChangesText.Failed].Fmt([FGit, ACommand, AResult.ExitCode,
          Trim(AResult.ErrorText)]));
      end;
    TAtlasVcsOutcome.Cancelled:
      raise EProcessCancelled.Create(cTexts[TVcsChangesText.Cancelled].Text);
    TAtlasVcsOutcome.TimedOut:
      raise EVcsChanges.Create(cTexts[TVcsChangesText.TimedOut].Fmt([FGit, ACommand, Integer(FTimeoutMs div 1000)]));
  else
    mReason := TVcsFailure.ToolMissing;
    if AResult.TooLarge then
    begin
      mReason := TVcsFailure.Failed;
    end;
    raise EVcsChanges.CreateFor(mReason, AResult.Reason);
  end;
end;

function TGitChanges.Call(const AArguments: TArray<string>): TToolResult;
begin
  Result := FCall(FWorkingDir, AArguments);
  CheckResult(Result, string.Join(' ', AArguments), False);
end;

function TGitChanges.Git(const AArguments: TArray<string>): TArray<string>;
var
  mResult: TToolResult;
begin
  mResult := FCall(FWorkingDir, AArguments);
  CheckResult(mResult, string.Join(' ', AArguments), True);
  Result := mResult.Lines;
end;

function TGitChanges.FirstLine(const AArguments: TArray<string>): string;
var
  mLines: TArray<string>;
begin
  mLines := Git(AArguments);
  Result := '';
  if mLines <> nil then
  begin
    Result := Trim(mLines[0]);
  end;
end;

{ TSvnChanges }

constructor TSvnChanges.Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
  const AWorkingCopy: TAtlasVcsWorkingCopy; const ASvn: string; ATimeoutMs: Cardinal);
begin
  inherited Create(AAccess, AWorkingDir, AWorkingCopy, ASvn, ATimeoutMs);
  FSvn := ASvn;
  if FSvn = '' then
  begin
    FSvn := 'svn';
  end;
end;

function TSvnChanges.Name: string;
begin
  Result := 'SVN';
end;

function TSvnChanges.HeadRef: string;
begin
  Result := 'BASE';
end;

function TSvnChanges.HasMergeBase: Boolean;
begin
  Result := False;
end;

function TSvnChanges.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  // svn löst Datumsrevisionen selbst auf: {20261108T2130} ist der Stand zu dieser Zeit.
  Result := '{' + FormatDateTime('yyyymmdd"T"hhnn', ANow - ADays) + '}';
end;

function TSvnChanges.Svn(const AArguments: TArray<string>): TArray<string>;
var
  mExitCode: Integer;
begin
  // Der von Detect gefundene Pfad, auch wenn svn nicht in PATH liegt (z. B. TortoiseSVN).
  Result := Run(FSvn, ['--non-interactive'] + AArguments, True, mExitCode);
end;

function TSvnChanges.DeletedFiles(const APaths: TArray<string>): TArray<string>;
var
  mPaths: IAtlasVcsSvnDeletedPaths;
begin
  Result := APaths;
  if (APaths <> nil) and Supports(FVcs, IAtlasVcsSvnDeletedPaths, mPaths) and
    ((mPaths.DeletedPaths(APaths, Result) <> TAtlasVcsOutcome.Ok) or (Result = nil)) then
  begin
    Result := APaths;
  end;
end;

/// <summary>Pfade APaths relativ zu ARoot; andere fehlen.</summary>
function RelativeTo(const ARoot: string; const APaths: TArray<string>): TArray<string>;
var
  mPath, mRelative: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(APaths));
  mCount := 0;
  for mPath in APaths do
  begin
    if TAtlasVcsDetection.RelativePath(ARoot, mPath, mRelative) then
    begin
      Result[mCount] := mRelative;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TSvnChanges.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
var
  mRange: TArray<string>;
  mChanges: TArray<TAtlasVcsChange>;
  mOutcome: TAtlasVcsOutcome;
begin
  FRepoRoot := FVcs.WorkingCopy.Root;
  // Pfade relativ zur Wurzel: svn läuft dort.
  FWorkingDir := FRepoRoot;
  FLines := nil;
  mChanges := nil;
  if ADefaultBase or AIncludeUncommitted then
  begin
    mOutcome := FVcs.Changes(mChanges);
    if mOutcome <> TAtlasVcsOutcome.Ok then
    begin
      raise EVcsChanges.Create(cTexts[TVcsChangesText.SvnStatus].Fmt([AtlasVcsOutcomeName(mOutcome)]));
    end;
  end;
  // SVN kennt keine Merge-Base: --changed ohne eigene Basis vergleicht mit BASE.
  mRange := nil;
  FBase := ARef;
  if ADefaultBase then
  begin
    FBase := 'BASE';
  end;
  if ADefaultBase then
  begin
    SetItems(TVcsFolders.Tracked(mChanges, DeletedFiles(TVcsFolders.Deleted(mChanges))));
  end
  else
  begin
    mRange := TArray<string>.Create('-r', ARef);
    SetItems(FullItems(TChangedFiles.ParseSvnChanges(Svn(TArray<string>.Create('diff', '--summarize') + mRange))));
  end;
  if AWithLines then
  begin
    FLines := TChangedFiles.ParseSvnDiff(Svn(TArray<string>.Create('diff', '--internal-diff') + mRange));
  end;
  if AIncludeUncommitted then
  begin
    AddWholeFiles(RelativeTo(FRepoRoot, TVcsFolders.Untracked(mChanges)));
  end;
end;

initialization
  TAtlasTextTables.Add('Core.VersionControlChanges', cTexts);

end.
