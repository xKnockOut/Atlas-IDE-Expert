/// <summary>Geänderte Dateien und Zeilen aus der Versionsverwaltung für --changed und --diff.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Dateien und Zeilen aus der Versionsverwaltung für
/// --changed und --diff. Startet git bzw. svn über ICompilerProcess und wertet
/// die Ausgabe mit TChangedFiles aus. TVcsChanges.Detect wählt wie das Plugin
/// über die gemeinsame Schnittstelle der Versionsverwaltung (#571,
/// Atlas.Core.VersionControl.*): die nächstliegende Arbeitskopie (.git oder .svn, bei
/// Gleichstand Git) nach vcs.provider (auto/git/svn/off).
/// vcs.git.path und vcs.svn.path (#1285): derselbe eigene Pfad wie im Plugin
/// (TAtlasVcsTools.Probe); fehlt die Datei dort, bricht --changed mit dieser
/// Ursache ab, statt ein anderes Programm zu nehmen. vcs.timeoutSeconds gilt
/// für die Abfragen über die gemeinsame Umsetzung (SVN-Status), mal vier wie
/// bisher, weil die Kommandozeile warten darf.
///
/// Git (#157):
///   git rev-parse --show-toplevel              Wurzel des Repositorys
///   git merge-base &lt;Basis&gt; HEAD                bei --changed
///   git diff --name-status -M &lt;Ref&gt; [HEAD]     geänderte Dateien; ohne HEAD mit
///                                              Index und Arbeitsverzeichnis
///   git ls-files --others --exclude-standard   neue Dateien bei --include-uncommitted
///   git diff -U0 &lt;Ref&gt; [HEAD]                  geänderte Zeilen
///
/// SVN (#276): Änderungen liegen immer in der Arbeitskopie. Wurzel, geänderte
/// und neue Dateien kommen aus derselben Umsetzung wie im Plugin
/// (TAtlasSvnVersionControl: svn status --xml); nur die Vergleiche mit einer
/// Revision laufen hier:
///   svn diff --summarize -r &lt;Rev&gt;              --diff &lt;Rev&gt; bzw. --changed &lt;Rev&gt;
///   svn diff [-r &lt;Rev&gt;]                        geänderte Zeilen
/// --include-uncommitted nimmt bei SVN die unversionierten Dateien ("?") dazu.
///
/// Files nennt, was zu prüfen ist; Changes alle Änderungen mit ihrer Art, auch
/// gelöschte (#2585). EVcsChanges.Reason sagt, warum es keine Änderungen gibt.</remarks>
unit Core.VersionControlChanges;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Hotspots.Contract,
  Atlas.VersionControl.Repository.Contract;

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

  /// <summary>Öffnet die gemeinsame Umsetzung der Versionsverwaltung (Atlas.Core.VersionControl) für eine
  /// Arbeitskopie.</summary>
  TCoreVcsOpen = reference to function(const AWorkingCopy: TAtlasVcsWorkingCopy; const ARunner: IAtlasVcsRunner;
    const AExecutable: string; ATimeoutMs: Cardinal): IAtlasVersionControl;

  /// <summary>Zugriff auf git und svn, den die Shell zusammensetzt (TShellPlatformAdapters.VcsAccess): Prozess für
  /// die Kommandozeile, Prozessläufer der gemeinsamen Umsetzung (der Hauptthread darf warten, ohne Abbruch) und ihr
  /// Erzeuger. Host-Core erzeugt keine Adapter selbst (Konzept 8.1).</summary>
  TCoreVcsAccess = record
    Process: ICompilerProcess;
    Runner: IAtlasVcsRunner;
    Open: TCoreVcsOpen;
  end;

  TVcsChanges = class
  private
    FProcess: ICompilerProcess;
    FWorkingDir: string;
  protected
    FRepoRoot: string;
    FFiles: TArray<string>;
    FChanges: TArray<THotspotFileChange>;
    FLines: TArray<TChangedLines>;
    /// <summary>Verglichener Stand nach Load: Commit bei Git, Revision (BASE) bei SVN (#2587).</summary>
    FBase: string;
    /// <summary>Startet AExecutable; mit ACheck Ausnahme bei Exit-Code &lt;&gt; 0.</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; ACheck: Boolean;
      out AExitCode: Integer): TArray<string>;
    /// <summary>Wie Run; mit AUtf8 ist die Ausgabe UTF-8 (Zeilen, die nicht dazu passen, ANSI).</summary>
    function RunAs(const AExecutable: string; const AArguments: TArray<string>; ACheck, AUtf8: Boolean;
      out AExitCode: Integer): TArray<string>;
    /// <summary>Dateiinhalt als Ausgabe von AExecutable (git show, svn cat), Zeilen mit #10 verbunden und ohne BOM;
    /// False, wenn der Aufruf scheitert.</summary>
    function Content(const AExecutable: string; const AArguments: TArray<string>; out AText: string): Boolean;
    /// <summary>Nimmt die Änderung an APath (relativ zur Wurzel, bei Renamed mit AOldPath) in Changes auf.</summary>
    procedure AddChange(const APath, AOldPath: string; AKind: THotspotChangeKind);
    /// <summary>Neue Dateien gelten als vollständig geändert; auch in Changes.</summary>
    procedure AddWholeFile(const APath: string);
  public
    /// <summary>Prozessläufer AProcess im Arbeitsordner AWorkingDir.</summary>
    constructor Create(const AProcess: ICompilerProcess; const AWorkingDir: string);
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
    /// <summary>Programm aus PATH, z. B. git.exe; AName, wenn nicht gefunden.</summary>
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
    /// <summary>Gibt es einen Abzweig vom Hauptzweig (Merge-Base)? Git ja, SVN nicht.</summary>
    function HasMergeBase: Boolean; virtual; abstract;
    /// <summary>Ist der verglichene Stand nach Load der letzte übertragene (#2053)? Hier immer False.</summary>
    function BaseIsHead: Boolean; virtual;
    /// <summary>Text der geänderten Datei AFileName (voller Pfad) im verglichenen Stand nach Load (#2587); False,
    /// wenn es sie dort nicht gibt (neue Datei) oder git bzw. svn scheitert; hier immer False.</summary>
    function BaseText(const AFileName: string; out AText: string): Boolean; virtual;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    property RepoRoot: string read FRepoRoot;
    /// <summary>Geänderte Dateien als vollständige Pfade.</summary>
    property Files: TArray<string> read FFiles;
    /// <summary>Alle Änderungen mit ihrer Art (#2585), Pfade vollständig: über Files hinaus gelöschte Dateien, bei
    /// SVN auch solche im Konflikt; umbenannte mit altem Pfad (SVN nennt sie als neu und gelöscht). SVN gegen eine
    /// Revision: dieselben Dateien wie Files, alle als Modified.</summary>
    property Changes: TArray<THotspotFileChange> read FChanges;
    /// <summary>Geänderte Zeilen je Datei.</summary>
    property Lines: TArray<TChangedLines> read FLines;
  end;

  TGitChanges = class(TVcsChanges)
  private
    FGit: string;
    /// <summary>Führt git mit AArguments aus; Ausgabezeilen.</summary>
    function Git(const AArguments: TArray<string>): TArray<string>;
  public const
    /// <summary>Der leere Baum von Git: wer damit vergleicht, sieht jede Zeile als neu.</summary>
    cEmptyTree = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';
  public
    /// <summary>AGit: vollständiger Pfad von git; '' = git aus PATH.</summary>
    constructor Create(const AProcess: ICompilerProcess; const AWorkingDir, AGit: string);
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean); override;
    function Name: string; override;
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    function HeadRef: string; override;
    function HasMergeBase: Boolean; override;
    /// <inheritdoc/>
    function BaseIsHead: Boolean; override;
    function BaseText(const AFileName: string; out AText: string): Boolean; override;
  end;

  TSvnChanges = class(TVcsChanges)
  private
    FVcs: IAtlasVersionControl;
    FSvn: string;
    /// <summary>Führt svn mit AArguments (nicht interaktiv) aus; Ausgabezeilen.</summary>
    function Svn(const AArguments: TArray<string>): TArray<string>;
  public
    /// <summary>AWorkingCopy: gefundene SVN-Arbeitskopie; ASvn: vollständiger Pfad von svn; ATimeoutMs: Zeitlimit
    /// je Aufruf über die gemeinsame Umsetzung.</summary>
    constructor Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
      const AWorkingCopy: TAtlasVcsWorkingCopy; const ASvn: string; ATimeoutMs: Cardinal);
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean); override;
    function Name: string; override;
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    function HeadRef: string; override;
    function HasMergeBase: Boolean; override;
    function BaseText(const AFileName: string; out AText: string): Boolean; override;
  end;

implementation

uses
  System.IOUtils,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TVcsChangesText = (Failed, NotFound, NoSvn, NoWorkingCopy, NoProviderCopy, NoGit, NoMergeBase, SvnStatus);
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
    (De: 'svn status ist fehlgeschlagen (%s)'; En: 'svn status failed (%s)'));

{ EVcsChanges }

constructor EVcsChanges.CreateFor(AReason: TVcsFailure; const AMessage: string);
begin
  inherited Create(AMessage);
  FReason := AReason;
end;

{ TVcsChanges }

constructor TVcsChanges.Create(const AProcess: ICompilerProcess; const AWorkingDir: string);
begin
  inherited Create;
  FProcess := AProcess;
  FWorkingDir := AWorkingDir;
end;

function TVcsChanges.Run(const AExecutable: string; const AArguments: TArray<string>; ACheck: Boolean;
  out AExitCode: Integer): TArray<string>;
begin
  Result := RunAs(AExecutable, AArguments, ACheck, False, AExitCode);
end;

function TVcsChanges.RunAs(const AExecutable: string; const AArguments: TArray<string>; ACheck, AUtf8: Boolean;
  out AExitCode: Integer): TArray<string>;
var
  mRequest: TCompilerRequest;
  mOutput: TArray<string>;
begin
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := FindProgram(AExecutable);
  mRequest.Arguments := AArguments;
  mRequest.WorkingDir := FWorkingDir;
  mRequest.Utf8Output := AUtf8;
  mOutput := nil;
  try
    AExitCode := FProcess.Run(mRequest,
      procedure(const ALine: string)
      begin
        mOutput := mOutput + [ALine];
      end);
  except
    on E: ECompilerCancelled do
    begin
      raise;
    end;
    // git bzw. svn lässt sich nicht starten: Aufrufer kennen nur EVcsChanges.
    on E: ECompilerError do
    begin
      Exception.RaiseOuterException(EVcsChanges.CreateFor(TVcsFailure.ToolMissing, E.Message));
    end;
  end;
  if ACheck and (AExitCode <> 0) then
  begin
    raise EVcsChanges.Create(cTexts[TVcsChangesText.Failed].Fmt([AExecutable, string.Join(' ', AArguments),
      AExitCode, string.Join(' ', mOutput)]));
  end;
  Result := mOutput;
end;

function TVcsChanges.Content(const AExecutable: string; const AArguments: TArray<string>; out AText: string): Boolean;
const
  cBom = #$FEFF;
var
  mExitCode: Integer;
  mOutput: TArray<string>;
begin
  mOutput := RunAs(AExecutable, AArguments, False, True, mExitCode);
  Result := mExitCode = 0;
  AText := '';
  if Result then
  begin
    AText := string.Join(#10, mOutput);
  end;
  if (AText <> '') and (AText[1] = cBom) then
  begin
    Delete(AText, 1, 1);
  end;
end;

procedure TVcsChanges.AddChange(const APath, AOldPath: string; AKind: THotspotChangeKind);
var
  mOldPath: string;
begin
  mOldPath := '';
  if AOldPath <> '' then
  begin
    mOldPath := TChangedFiles.FullPath(FRepoRoot, AOldPath);
  end;
  FChanges := FChanges + [THotspotFileChange.Make(TChangedFiles.FullPath(FRepoRoot, APath), mOldPath, AKind, -1,
    -1)];
end;

procedure TVcsChanges.AddWholeFile(const APath: string);
begin
  FFiles := FFiles + [TChangedFiles.FullPath(FRepoRoot, APath)];
  FLines := FLines + [TChangedFiles.WholeFile(APath)];
  AddChange(APath, '', THotspotChangeKind.Added);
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
      Result := TGitChanges.Create(AAccess.Process, AWorkingDir, ToolFor(TAtlasVcsKind.Git, AGitPath));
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

function TVcsChanges.BaseText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

{ TGitChanges }

constructor TGitChanges.Create(const AProcess: ICompilerProcess; const AWorkingDir, AGit: string);
begin
  inherited Create(AProcess, AWorkingDir);
  FGit := AGit;
end;

procedure TGitChanges.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
var
  mOutput, mRange: TArray<string>;
  mRef, mPath: string;
  mChange: THotspotFileChange;
begin
  mOutput := Git(['rev-parse', '--show-toplevel']);
  if Length(mOutput) = 0 then
  begin
    raise EVcsChanges.CreateFor(TVcsFailure.NoWorkingCopy, cTexts[TVcsChangesText.NoGit].Text);
  end;
  FRepoRoot := ExcludeTrailingPathDelimiter(StringReplace(Trim(mOutput[0]), '/', PathDelim, [rfReplaceAll]));
  mRef := ARef;
  if AMergeBase then
  begin
    mOutput := Git(['merge-base', ARef, 'HEAD']);
    if Length(mOutput) = 0 then
    begin
      raise EVcsChanges.Create(cTexts[TVcsChangesText.NoMergeBase].Fmt([ARef]));
    end;
    mRef := Trim(mOutput[0]);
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
  FFiles := nil;
  FChanges := nil;
  for mChange in TChangedFiles.ParseChanges(Git(['diff', '--name-status', '-M', '--no-color'] + mRange)) do
  begin
    AddChange(mChange.Path, mChange.OldPath, mChange.Kind);
    if mChange.Kind <> THotspotChangeKind.Deleted then
    begin
      FFiles := FFiles + [TChangedFiles.FullPath(FRepoRoot, mChange.Path)];
    end;
  end;
  FLines := nil;
  if AWithLines then
  begin
    FLines := TChangedFiles.ParseHunks(Git(['diff', '-U0', '-M', '--no-color', '--no-ext-diff'] + mRange));
  end;
  if AIncludeUncommitted then
  begin
    for mPath in Git(['ls-files', '--others', '--exclude-standard', '--full-name', ':/']) do
    begin
      if Trim(mPath) <> '' then
      begin
        AddWholeFile(TChangedFiles.UnquotePath(Trim(mPath)));
      end;
    end;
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

function TGitChanges.HasMergeBase: Boolean;
begin
  Result := True;
end;

function TGitChanges.BaseIsHead: Boolean;
var
  mOutput: TArray<string>;
begin
  mOutput := Git(['rev-parse', 'HEAD']);
  Result := (Length(mOutput) > 0) and SameText(Trim(mOutput[0]), FBase);
end;

function TGitChanges.RefBefore(ADays: Integer; ANow: TDateTime): string;
var
  mOutput: TArray<string>;
begin
  // Der letzte Commit, der vor dem Stichtag liegt; git liest die Zeit als Ortszeit.
  mOutput := Git(['rev-list', '-1', '--before=' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', ANow - ADays, TFormatSettings.Invariant), 'HEAD']);
  Result := cEmptyTree;
  if (Length(mOutput) > 0) and (Trim(mOutput[0]) <> '') then
  begin
    Result := Trim(mOutput[0]);
  end;
end;

function TGitChanges.BaseText(const AFileName: string; out AText: string): Boolean;
var
  mPath, mGit: string;
begin
  // git show braucht den Pfad relativ zur Wurzel mit "/".
  mPath := StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(FRepoRoot), AFileName), '\', '/',
    [rfReplaceAll]);
  mGit := FGit;
  if mGit = '' then
  begin
    mGit := 'git';
  end;
  Result := Content(mGit, ['show', FBase + ':' + mPath], AText);
end;

function TGitChanges.Git(const AArguments: TArray<string>): TArray<string>;
var
  mExitCode: Integer;
begin
  // Pfade mit Sonderzeichen kommen als Oktalfolgen (core.quotepath) und damit
  // unabhängig von der Codepage, in der der Prozessläufer liest.
  if FGit <> '' then
  begin
    Result := Run(FGit, ['-c', 'core.quotepath=on'] + AArguments, True, mExitCode);
  end
  else
  begin
    Result := Run('git', ['-c', 'core.quotepath=on'] + AArguments, True, mExitCode);
  end;
end;

{ TSvnChanges }

constructor TSvnChanges.Create(const AAccess: TCoreVcsAccess; const AWorkingDir: string;
  const AWorkingCopy: TAtlasVcsWorkingCopy; const ASvn: string; ATimeoutMs: Cardinal);
begin
  inherited Create(AAccess.Process, AWorkingDir);
  FSvn := ASvn;
  if FSvn = '' then
  begin
    FSvn := 'svn';
  end;
  FVcs := AAccess.Open(AWorkingCopy, AAccess.Runner, ASvn, ATimeoutMs);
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

function TSvnChanges.BaseText(const AFileName: string; out AText: string): Boolean;
begin
  Result := Content(FSvn, ['--non-interactive', 'cat', '-r', FBase, AFileName], AText);
end;

// Geänderte Dateien zum Prüfen: A, M und R; gelöschte und fehlende Dateien gibt es nicht zu prüfen.
function CheckedPaths(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mChange: TAtlasVcsChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if mChange.Kind in [TAtlasVcsChangeKind.Modified, TAtlasVcsChangeKind.Added, TAtlasVcsChangeKind.Replaced] then
    begin
      Result := Result + [mChange.Path];
    end;
  end;
end;

// Versionierte Änderungen aus svn status mit ihrer Art; fehlende Dateien sind gelöscht, umbenannte nennt svn als neu
// und gelöscht.
function StatusChanges(const AChanges: TArray<TAtlasVcsChange>): TArray<THotspotFileChange>;
var
  mChange: TAtlasVcsChange;
  mKind: THotspotChangeKind;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    mKind := THotspotChangeKind.Modified;
    case mChange.Kind of
      TAtlasVcsChangeKind.Untracked:
        Continue;
      TAtlasVcsChangeKind.Added:
        mKind := THotspotChangeKind.Added;
      TAtlasVcsChangeKind.Deleted, TAtlasVcsChangeKind.Missing:
        mKind := THotspotChangeKind.Deleted;
    end;
    Result := Result + [THotspotFileChange.Make(mChange.Path, '', mKind, -1, -1)];
  end;
end;

// Unversionierte Dateien relativ zu ARoot.
function UntrackedPaths(const ARoot: string; const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mChange: TAtlasVcsChange;
  mRelative: string;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if (mChange.Kind = TAtlasVcsChangeKind.Untracked) and
      TAtlasVcsDetection.RelativePath(ARoot, mChange.Path, mRelative) then
    begin
      Result := Result + [mRelative];
    end;
  end;
end;

procedure TSvnChanges.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
var
  mRange: TArray<string>;
  mChanges: TArray<TAtlasVcsChange>;
  mPath: string;
  mOutcome: TAtlasVcsOutcome;
begin
  FRepoRoot := FVcs.WorkingCopy.Root;
  // Pfade relativ zur Wurzel: svn läuft dort.
  FWorkingDir := FRepoRoot;
  FFiles := nil;
  FChanges := nil;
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
    FFiles := CheckedPaths(mChanges);
    FChanges := StatusChanges(mChanges);
  end
  else
  begin
    mRange := TArray<string>.Create('-r', ARef);
    for mPath in TChangedFiles.ParseSvnSummarize(Svn(TArray<string>.Create('diff', '--summarize') + mRange)) do
    begin
      FFiles := FFiles + [TChangedFiles.FullPath(FRepoRoot, mPath)];
      AddChange(mPath, '', THotspotChangeKind.Modified);
    end;
  end;
  if AWithLines then
  begin
    FLines := TChangedFiles.ParseSvnDiff(Svn(TArray<string>.Create('diff', '--internal-diff') + mRange));
  end;
  if AIncludeUncommitted then
  begin
    for mPath in UntrackedPaths(FRepoRoot, mChanges) do
    begin
      AddWholeFile(mPath);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.VersionControlChanges', cTexts);

end.
