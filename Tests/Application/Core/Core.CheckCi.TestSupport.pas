/// <summary>Testhilfe: kleines Git-Repository mit den Integrationsbranches, die check_ci kennt.</summary>
/// <remarks>
/// Gemeinsam für die Tests von check_ci und get_generated_files mit echtem git: main-merging, davon Prepare/v2.6.0
/// mit einem Commit der CI an einer erzeugten Datei, davon der ausgecheckte Branch feature mit einer Änderung an der
/// Doku. Die Branches gibt es auch unter origin, ohne zweites Repository.</remarks>
unit Core.CheckCi.TestSupport;

interface

uses
  Core.CheckCi;

type
  /// <summary>Repository im Temp-Ordner, das der Destruktor löscht.</summary>
  TCheckCiRepository = class
  public const
    /// <summary>Prepare-Branch des Repositorys.</summary>
    cPrepare = 'Prepare/v2.6.0';
    /// <summary>Datei, die die CI erzeugt.</summary>
    cGenerated = 'docs/Regeln.md';
  private
    /// <summary>Ordner des Repositorys.</summary>
    FFolder: string;
    /// <summary>Programm git; '' ohne.</summary>
    FGit: string;
    /// <summary>Commit, von dem Prepare abzweigt.</summary>
    FStart: string;
    /// <summary>Commit, von dem feature abzweigt.</summary>
    FFork: string;
  public
    /// <summary>Legt das Repository an; ohne git bleibt der Ordner leer (HasGit).</summary>
    constructor Create;
    /// <summary>Löscht das Repository.</summary>
    destructor Destroy; override;
    /// <summary>Ist git vorhanden?</summary>
    function HasGit: Boolean;
    /// <summary>Führt git mit AArguments aus und liefert die Ausgabe.</summary>
    function Git(const AArguments: TArray<string>): string;
    /// <summary>Schreibt die Datei APath (mit "/") mit dem Text AText.</summary>
    procedure Put(const APath, AText: string);
    /// <summary>Checkt alle Änderungen ein und liefert den Commit.</summary>
    function Commit(const AMessage: string): string;
    /// <summary>Setzt origin/ABranch auf den ausgecheckten Stand, wie nach git push.</summary>
    procedure Publish(const ABranch: string);
    /// <summary>Die CI erzeugt auf Prepare noch einmal: Prepare ist danach weiter als der Abzweig von feature.
    /// </summary>
    procedure AdvancePrepare;
    /// <summary>Zugang mit echtem git; der Prüflauf je Package meldet keine Treffer.</summary>
    function Host: TCheckCiHost;
    /// <summary>Ordner des Repositorys.</summary>
    property Folder: string read FFolder;
    /// <summary>Commit, von dem Prepare abzweigt.</summary>
    property Start: string read FStart;
    /// <summary>Commit, von dem feature abzweigt.</summary>
    property Fork: string read FFork;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Shell.Composition.Platform,
  Core.CheckCi.Plan,
  Core.GitCall,
  Core.VersionControlChanges,
  Core.VersionControl.TestSupport;

{ TCheckCiRepository }

constructor TCheckCiRepository.Create;
begin
  inherited Create;
  FGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCheckCiGit-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
  if not HasGit then
  begin
    Exit;
  end;
  InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), FGit, FFolder, 'Atlas Test');
  Git(['checkout', '-q', '-b', 'main-merging']);
  Put(TCheckCiPlan.cTableFile, '{"scripts":[]}');
  Put(TCheckCiPlan.cGeneratedFile, '{"files":[{"path":"' + cGenerated + '","script":"Tools/Update-RuleCatalog.ps1"}]}');
  Put('Packages/Atlas.IDE.Mini/Atlas.IDE.Mini.dproj', '<Project/>');
  Put(cGenerated, 'Regeln 1');
  FStart := Commit('Start');
  Publish('main-merging');
  Git(['checkout', '-q', '-b', cPrepare]);
  Put(cGenerated, 'Regeln 2');
  FFork := Commit('Erzeugte Dateien aktualisiert (automatisch)');
  Publish(cPrepare);
  Git(['checkout', '-q', '-b', 'feature']);
  Put('docs/MCP.md', 'Werkzeuge');
  Commit('Doku');
end;

destructor TCheckCiRepository.Destroy;
begin
  RemoveFolder(FFolder);
  inherited;
end;

function TCheckCiRepository.HasGit: Boolean;
begin
  Result := FGit <> '';
end;

function TCheckCiRepository.Git(const AArguments: TArray<string>): string;
begin
  Result := Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), FGit, AArguments, FFolder);
end;

procedure TCheckCiRepository.Put(const APath, AText: string);
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, APath.Replace('/', PathDelim));
  TDirectory.CreateDirectory(ExtractFilePath(mFile));
  TFile.WriteAllText(mFile, AText, TEncoding.UTF8);
end;

function TCheckCiRepository.Commit(const AMessage: string): string;
begin
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', AMessage]);
  Result := Git(['rev-parse', 'HEAD']);
end;

procedure TCheckCiRepository.Publish(const ABranch: string);
begin
  Git(['update-ref', 'refs/remotes/origin/' + ABranch, 'HEAD']);
end;

procedure TCheckCiRepository.AdvancePrepare;
begin
  Git(['checkout', '-q', cPrepare]);
  Put(cGenerated, 'Regeln 3');
  Commit('Erzeugte Dateien aktualisiert (automatisch)');
  Publish(cPrepare);
  Git(['checkout', '-q', 'feature']);
end;

function TCheckCiRepository.Host: TCheckCiHost;
var
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  Result := TCheckCi.ProcessHost(TGitCalls.New(mRunner, FGit, TCheckCi.cGitTimeoutMs, nil), mRunner, '', '');
  Result.Check :=
    function(const AProject: string; out AJson, AError: string): Boolean
    begin
      AJson := '{"files":[]}';
      AError := '';
      Result := True;
    end;
end;

end.
