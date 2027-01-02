unit Atlas.Tests.ChangesCheckBench;

// Testhilfe für die Prüfung der Änderungen (#2585): kleines echtes git-Repository, die Dienste des Laufs ohne Index und
// die Befunde als Text, damit sie sich mit denen von --check vergleichen lassen. Fehlt git, liefert CommitAll False.

interface

uses
  Atlas.Common.Checks.Contract.Changes,
  Core.ChangesCheck.Run;

type
  /// <summary>Arbeitskopie eines Tests mit den Diensten für ihre Prüfung.</summary>
  TChangesCheckBench = class
  private
    FFolder: string;
    FOpen: TArray<TChangesCheckText>;
    FPending: Boolean;
    /// <summary>Führt git im Repository aus.</summary>
    procedure Git(const AArguments: TArray<string>);
    /// <summary>Ausgabedatei der Kommandozeile, außerhalb des Repositorys.</summary>
    function OutputFile: string;
  public
    /// <summary>Leerer Ordner für ein Repository.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Voller Pfad zu AName (mit "/").</summary>
    function Path(const AName: string): string;
    /// <summary>Legt AName mit AText an (UTF-8 ohne BOM).</summary>
    procedure WriteFile(const AName, AText: string);
    /// <summary>Macht den Ordner zu einem Repository ohne Commit; False ohne git.</summary>
    function StartRepository: Boolean;
    /// <summary>Übernimmt alle Dateien in den ersten Commit; False ohne git.</summary>
    function CommitAll: Boolean;
    /// <summary>git mv im Repository.</summary>
    procedure Move(const AOldName, ANewName: string);
    /// <summary>git add im Repository.</summary>
    procedure Stage(const AName: string);
    /// <summary>Dienste mit den Regeln von --check, ohne Index und mit dem Zugriff auf git aus der Shell.</summary>
    function Services: TChangesCheckServices;
    /// <summary>Anfrage für die ganze Arbeitskopie in einer Scheibe.</summary>
    function Request(AChangedLines: Boolean = False): TChangesCheckRequest;
    /// <summary>Text AText zu AName, wie ihn der Editor hat.</summary>
    function TextOf(const AName, AText: string): TChangesCheckText;
    /// <summary>Befunde von --check --diff HEAD --include-uncommitted --no-index mit AArguments, je Zeile Pfad, Regel,
    /// Schweregrad, Bereich und Meldung, sortiert.</summary>
    function CommandLine(const AArguments: TArray<string> = nil): string;
    /// <summary>Schreibt die Baseline mit den jetzigen Befunden (--update-baseline).</summary>
    procedure UpdateBaseline;
    /// <summary>Befunde aus AFiles in derselben Form.</summary>
    function Findings(const AFiles: TArray<TChangesCheckFile>): string;
    /// <summary>"Art Pfad" je Datei aus AFiles, geprüfte mit "*".</summary>
    function Listing(const AFiles: TArray<TChangesCheckFile>): string;
    /// <summary>Wurzel des Repositorys.</summary>
    property Folder: string read FFolder;
    /// <summary>Offene Dokumente des Servers.</summary>
    property Open: TArray<TChangesCheckText> read FOpen write FOpen;
    /// <summary>Antwort von IndexPending.</summary>
    property Pending: Boolean read FPending write FPending;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Tests.VcsTools,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Hotspots.Contract,
  Atlas.Text.Json,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.LinterRules,
  Shell.Composition.Platform,
  Shell.Linter,
  Atlas.Common.Documents.FileEncoding;

/// <summary>Ein Befund als Zeile.</summary>
function LineOf(const APath, ARule, ASeverity, AMessage: string; AStartLine, AStartCharacter, AEndLine,
  AEndCharacter: Integer): string;
begin
  Result := Format('%s %s %s %d:%d-%d:%d %s', [APath, ARule, ASeverity, AStartLine, AStartCharacter, AEndLine,
    AEndCharacter, AMessage]);
end;

/// <summary>Sortierte Zeilen aus ALines.</summary>
function Sorted(ALines: TList<string>): string;
begin
  ALines.Sort;
  Result := string.Join(#10, ALines.ToArray);
end;

{ TChangesCheckBench }

constructor TChangesCheckBench.Create;
begin
  inherited Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ChangesCheck-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

destructor TChangesCheckBench.Destroy;
begin
  RemoveLinterRun(FFolder, OutputFile);
  inherited Destroy;
end;

function TChangesCheckBench.OutputFile: string;
begin
  Result := FFolder + '-ergebnis.json';
end;

function TChangesCheckBench.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TChangesCheckBench.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

procedure TChangesCheckBench.Git(const AArguments: TArray<string>);
begin
  Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), TVcsChanges.ToolFor(TAtlasVcsKind.Git, ''), AArguments,
    FFolder);
end;

function TChangesCheckBench.StartRepository: Boolean;
var
  mGit: string;
begin
  mGit := TNeededVcsTools.Git('Atlas.Tests.ChangesCheckBench');
  Result := mGit <> '';
  if Result then
  begin
    InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), mGit, FFolder, 'Atlas Test');
  end;
end;

function TChangesCheckBench.CommitAll: Boolean;
begin
  Result := StartRepository;
  if Result then
  begin
    Git(['add', '-A']);
    Git(['commit', '-q', '-m', 'Start']);
  end;
end;

procedure TChangesCheckBench.Move(const AOldName, ANewName: string);
begin
  Git(['mv', AOldName, ANewName]);
end;

procedure TChangesCheckBench.Stage(const AName: string);
begin
  Git(['add', AName]);
end;

function TChangesCheckBench.Services: TChangesCheckServices;
begin
  Result := Default(TChangesCheckServices);
  Result.Encodings := TFileEncodingDefaults.Create;
  Result.Vcs :=
    function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess
    begin
      Result := TShellPlatformAdapters.CancellableVcsAccess(nil, ACancelled);
    end;
  Result.Rules := TShellLinterRules.Create.CheckAll;
  Result.InstalledVersions :=
    function: TArray<string>
    begin
      Result := nil;
    end;
  Result.OpenTexts :=
    function: TArray<TChangesCheckText>
    begin
      Result := FOpen;
    end;
  Result.IndexPending :=
    function: Boolean
    begin
      Result := FPending;
    end;
end;

function TChangesCheckBench.Request(AChangedLines: Boolean): TChangesCheckRequest;
begin
  Result := Default(TChangesCheckRequest);
  Result.Folder := FFolder;
  Result.ChangedLines := AChangedLines;
  Result.BudgetMs := MaxInt;
end;

function TChangesCheckBench.TextOf(const AName, AText: string): TChangesCheckText;
begin
  Result := Default(TChangesCheckText);
  Result.FileName := Path(AName);
  Result.Text := AText;
end;

/// <summary>Befunde der Datei AFile aus --format json als Zeilen in ALines.</summary>
procedure AddJsonFindings(AFile: TJSONObject; ALines: TList<string>);
var
  mFinding, mRange, mStart, mEnd: TJSONObject;
begin
  for mFinding in TJsonRead.Objects(AFile, 'findings') do
  begin
    mRange := TJsonRead.Obj(mFinding, 'range');
    mStart := TJsonRead.Obj(mRange, 'start');
    mEnd := TJsonRead.Obj(mRange, 'end');
    ALines.Add(LineOf(TJsonRead.Text(AFile, 'path'), TJsonRead.Text(mFinding, 'rule'),
      TJsonRead.Text(mFinding, 'severity'), TJsonRead.Text(mFinding, 'message'), TJsonRead.Int(mStart, 'line'),
      TJsonRead.Int(mStart, 'character'), TJsonRead.Int(mEnd, 'line'), TJsonRead.Int(mEnd, 'character')));
  end;
end;

function TChangesCheckBench.CommandLine(const AArguments: TArray<string>): string;
var
  mAnswer, mFile: TJSONObject;
  mLines: TList<string>;
begin
  TLinterShell.Run(TCommandLineOptions.Parse(['--check', FFolder, '--diff', 'HEAD', '--include-uncommitted',
    '--no-index', '--format', 'json', '--output', OutputFile] + AArguments));
  mLines := TList<string>.Create;
  mAnswer := TJsonRead.ParseObject(TFile.ReadAllText(OutputFile, TEncoding.UTF8));
  try
    for mFile in TJsonRead.Objects(mAnswer, 'files') do
    begin
      AddJsonFindings(mFile, mLines);
    end;
    Result := Sorted(mLines);
  finally
    mAnswer.Free;
    mLines.Free;
  end;
end;

procedure TChangesCheckBench.UpdateBaseline;
begin
  TLinterShell.Run(TCommandLineOptions.Parse(['--check', FFolder, '--no-index', '--update-baseline']));
end;

function TChangesCheckBench.Findings(const AFiles: TArray<TChangesCheckFile>): string;
var
  mFile: TChangesCheckFile;
  mFinding: TRuleFinding;
  mLines: TList<string>;
begin
  mLines := TList<string>.Create;
  try
    for mFile in AFiles do
    begin
      for mFinding in mFile.Findings do
      begin
        mLines.Add(LineOf(StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(FFolder), mFile.FileName),
          PathDelim, '/', [rfReplaceAll]), mFinding.RuleId, TFindingsOutput.SeverityName(mFinding.Severity),
          mFinding.Message, mFinding.Range.StartPos.Line, mFinding.Range.StartPos.Character,
          mFinding.Range.EndPos.Line, mFinding.Range.EndPos.Character));
      end;
    end;
    Result := Sorted(mLines);
  finally
    mLines.Free;
  end;
end;

function TChangesCheckBench.Listing(const AFiles: TArray<TChangesCheckFile>): string;
const
  cKinds: array[THotspotChangeKind] of string = ('geändert', 'neu', 'gelöscht', 'umbenannt');
var
  mFile: TChangesCheckFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    Result := Result + Format('%s %s%s'#10, [cKinds[mFile.Kind],
      StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(FFolder), mFile.FileName), PathDelim, '/',
        [rfReplaceAll]), StringOfChar('*', Ord(mFile.Checked))]);
  end;
end;

end.
