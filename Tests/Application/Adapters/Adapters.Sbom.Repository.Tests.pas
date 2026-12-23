unit Adapters.Sbom.Repository.Tests;

// Tests der Version einer Bibliothek aus Git (#3614): Adapters.Sbom.Repository fragt Wurzel, Commit und Tag der
// Arbeitskopie über den Prozessläufer der Versionsverwaltung. Der Läufer ist gespielt; nichts davon startet git.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Antwortet je Aufruf nach den Argumenten ("rev-parse --show-toplevel"), bei git ohne die festen Optionen;
  /// merkt sich die Aufrufe.</summary>
  TScriptedRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    Answers: TDictionary<string, TAtlasVcsRunResult>;
    Calls: TList<string>;
    LastTimeout: Cardinal;
    LastDirectory: string;
    constructor Create;
    destructor Destroy; override;
    procedure Say(const AArguments, AText: string; AExitCode: Integer = 0);
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  [TestFixture]
  TSbomGitRepositoryTests = class
  private
    FRunner: TScriptedRunner;
    FHold: IAtlasVcsRunner;
    function Repository(const AGit: string): ISbomRepository;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wurzel, Commit und Tag kommen aus drei Aufrufen von git im Ordner der Bibliothek.</summary>
    [Test]
    procedure ReadsCommitAndTag;
    /// <summary>Ohne Tag am Stand bleibt der Commit.</summary>
    [Test]
    procedure WithoutTagTheCommitRemains;
    /// <summary>Liegt die Bibliothek nur als Ordner in einem anderen Repository, ist dessen Stand nicht ihrer.</summary>
    [Test]
    procedure FolderInsideAnotherRepositoryHasNoState;
    [Test]
    procedure RootIsComparedWithoutRegardToSlashesAndCase;
    [Test]
    procedure NoWorkingCopyHasNoState;
    [Test]
    procedure MissingGitHasNoStateAndStartsNothing;
    [Test]
    procedure TimeoutIsPassedInMilliseconds;
  end;

implementation

uses
  System.SysUtils,
  Core.GitCall,
  Adapters.Sbom.Repository;

const
  cFolder = 'C:\Komponenten\Zeos';
  cCommit = '0123456789abcdef0123456789abcdef01234567';

constructor TScriptedRunner.Create;
begin
  inherited Create;
  Answers := TDictionary<string, TAtlasVcsRunResult>.Create;
  Calls := TList<string>.Create;
end;

destructor TScriptedRunner.Destroy;
begin
  Calls.Free;
  Answers.Free;
  inherited;
end;

procedure TScriptedRunner.Say(const AArguments, AText: string; AExitCode: Integer);
begin
  Answers.AddOrSetValue(AArguments, TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, AExitCode,
    TEncoding.UTF8.GetBytes(AText)));
end;

function TScriptedRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mKey: string;
begin
  mKey := string.Join(' ', AArguments).Replace(string.Join(' ', TGitCalls.FixedOptions) + ' ', '');
  Calls.Add(AExecutable + ': ' + mKey);
  LastTimeout := ATimeoutMs;
  LastDirectory := AWorkingDir;
  if not Answers.TryGetValue(mKey, Result) then
  begin
    Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 128, nil);
  end;
end;

{ TSbomGitRepositoryTests }

procedure TSbomGitRepositoryTests.Setup;
begin
  FRunner := TScriptedRunner.Create;
  FHold := FRunner;
end;

procedure TSbomGitRepositoryTests.TearDown;
begin
  FRunner := nil;
  FHold := nil;
end;

function TSbomGitRepositoryTests.Repository(const AGit: string): ISbomRepository;
begin
  Result := TSbomGitRepository.Create(FHold, AGit, 7) as ISbomRepository;
end;

procedure TSbomGitRepositoryTests.ReadsCommitAndTag;
var
  mRepository: ISbomRepository;
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'C:/Komponenten/Zeos' + #10);
  FRunner.Say('rev-parse HEAD', cCommit + #10);
  FRunner.Say('describe --tags --exact-match', 'v7.3.4' + #13#10);
  mRepository := Repository('C:\Tools\git.exe');
  Assert.IsTrue(mRepository.StateOf(cFolder, mState));
  Assert.AreEqual('v7.3.4', mState.Tag);
  Assert.AreEqual(cCommit, mState.Commit);
  Assert.AreEqual(cFolder, FRunner.LastDirectory, 'git läuft im Ordner der Bibliothek');
  Assert.AreEqual('C:\Tools\git.exe: rev-parse --show-toplevel', FRunner.Calls[0]);
end;

procedure TSbomGitRepositoryTests.WithoutTagTheCommitRemains;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'C:/Komponenten/Zeos');
  FRunner.Say('rev-parse HEAD', cCommit);
  FRunner.Say('describe --tags --exact-match', 'fatal: no tag exactly matches', 128);
  Assert.IsTrue(Repository('git').StateOf(cFolder, mState));
  Assert.AreEqual('', mState.Tag);
  Assert.AreEqual(cCommit, mState.Commit);
end;

procedure TSbomGitRepositoryTests.FolderInsideAnotherRepositoryHasNoState;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'C:/Work/Kasse');
  FRunner.Say('rev-parse HEAD', cCommit);
  Assert.IsFalse(Repository('git').StateOf('C:\Work\Kasse\ThirdParty\Zeos', mState));
  Assert.AreEqual('', mState.Commit, 'der Stand des Projekts ist nicht der der Bibliothek');
  Assert.AreEqual(1, Integer(FRunner.Calls.Count), 'nach der Wurzel fragt es nichts mehr');
end;

procedure TSbomGitRepositoryTests.RootIsComparedWithoutRegardToSlashesAndCase;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'c:/komponenten/ZEOS/');
  FRunner.Say('rev-parse HEAD', cCommit);
  Assert.IsTrue(Repository('git').StateOf('C:\Komponenten\Zeos\', mState));
end;

procedure TSbomGitRepositoryTests.NoWorkingCopyHasNoState;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'fatal: not a git repository', 128);
  Assert.IsFalse(Repository('git').StateOf(cFolder, mState));
end;

procedure TSbomGitRepositoryTests.MissingGitHasNoStateAndStartsNothing;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'C:/Komponenten/Zeos');
  Assert.IsFalse(Repository('').StateOf(cFolder, mState));
  Assert.AreEqual(0, Integer(FRunner.Calls.Count));
end;

procedure TSbomGitRepositoryTests.TimeoutIsPassedInMilliseconds;
var
  mState: TSbomRepositoryState;
begin
  FRunner.Say('rev-parse --show-toplevel', 'C:/Komponenten/Zeos');
  Repository('git').StateOf(cFolder, mState);
  Assert.AreEqual(Cardinal(7000), FRunner.LastTimeout);
end;

end.
