/// <summary>Dateien nach dem Auflösen eines Merge-Konflikts als gelöst markieren (#1892): die Aufrufe von git und svn
/// mit einem Prozessläufer-Ersatz.</summary>
unit Atlas.Core.VersionControl.Conflicts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von IAtlasVcsConflicts.</summary>
  [TestFixture]
  TAtlasVcsConflictsTests = class
  public
    /// <summary>git add nimmt die gelöste Datei in den Index; „--“ davor, damit kein Name als Option gilt.</summary>
    [Test]
    procedure GitAddsTheResolvedFile;
    /// <summary>svn resolve räumt .mine und .rNNN selbst weg; „@“ am Ende, damit @ im Namen keine Revision ist.
    /// </summary>
    [Test]
    procedure SvnResolvesWithTheWorkingVersion;
    /// <summary>Dateien außerhalb der Arbeitskopie markiert es nicht.</summary>
    [Test]
    procedure RefusesFilesOutsideTheWorkingCopy;
    /// <summary>Ein Fehler des Programms kommt als Meldung zurück.</summary>
    [Test]
    procedure ReportsTheFailureOfTheTool;
    /// <summary>Ohne Versionsverwaltung gibt es nichts zu markieren.</summary>
    [Test]
    procedure NullProviderOffersNothing;
    /// <summary>Ein Merge mit Konflikt schreibt nur den Index: ConflictMarker ändert sich, ChangeMarker nicht. Beides
    /// ohne Prozess.</summary>
    [Test]
    procedure GitMarkerFollowsTheIndex;
    /// <summary>SVN hält alles in wc.db: Beide Marken sind dieselbe.</summary>
    [Test]
    procedure SvnMarkerFollowsTheDatabase;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.Null,
  Atlas.Core.VersionControl.TestSupport;

const
  /// <summary>Optionen, die jedem Aufruf von Git vorangehen.</summary>
  cGitPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false ';

type
  /// <summary>Merkt sich die Aufrufe und antwortet mit ExitCode ohne Ausgabe.</summary>
  TConflictRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    /// <summary>Aufrufe der Reihe nach.</summary>
    Calls: TArray<string>;
    /// <summary>Exitcode, den Run meldet.</summary>
    ExitCode: Integer;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

function TConflictRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Calls := Calls + [string.Join(' ', AArguments)];
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, ExitCode, nil);
end;

/// <summary>Schnittstelle zum Markieren von AVcs; Fehlschlag, wenn sie fehlt.</summary>
function ConflictsOf(const AVcs: IAtlasVersionControl): IAtlasVcsConflicts;
begin
  Assert.IsTrue(Supports(AVcs, IAtlasVcsConflicts, Result), 'IAtlasVcsConflicts fehlt');
end;

/// <summary>Neuer, leerer Ordner im temporären Ordner.</summary>
function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'atlas-konflikt-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(Result);
end;

{ TAtlasVcsConflictsTests }

procedure TAtlasVcsConflictsTests.GitAddsTheResolvedFile;
var
  mRunner: TConflictRunner;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TConflictRunner.Create;
  mRunnerRef := mRunner;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunnerRef, 'git.exe', 5000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, ConflictsOf(mVcs).MarkResolved(Under('src/Main.pas')));
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)));
  Assert.AreEqual(cGitPrefix + 'add -- :(literal)src/Main.pas', mRunner.Calls[0]);
end;

procedure TAtlasVcsConflictsTests.SvnResolvesWithTheWorkingVersion;
var
  mRunner: TConflictRunner;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TConflictRunner.Create;
  mRunnerRef := mRunner;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunnerRef, 'svn.exe', 5000, '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, ConflictsOf(mVcs).MarkResolved(Under('src/Main.pas')));
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)));
  Assert.AreEqual('resolve --accept working src/Main.pas@ --non-interactive', mRunner.Calls[0]);
end;

procedure TAtlasVcsConflictsTests.RefusesFilesOutsideTheWorkingCopy;
var
  mRunner: TConflictRunner;
  mRunnerRef: IAtlasVcsRunner;
  mGit, mSvn: IAtlasVersionControl;
begin
  mRunner := TConflictRunner.Create;
  mRunnerRef := mRunner;
  mGit := TAtlasGitVersionControl.Create(Root, mRunnerRef, 'git.exe', 5000);
  mSvn := TAtlasSvnVersionControl.Create(Root, mRunnerRef, 'svn.exe', 5000, '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, ConflictsOf(mGit).MarkResolved(Root + 'Fremd.pas'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, ConflictsOf(mSvn).MarkResolved(Root + 'Fremd.pas'));
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)), 'kein Prozess');
end;

procedure TAtlasVcsConflictsTests.ReportsTheFailureOfTheTool;
var
  mRunner: TConflictRunner;
  mRunnerRef: IAtlasVcsRunner;
  mGit, mSvn: IAtlasVersionControl;
begin
  mRunner := TConflictRunner.Create;
  mRunner.ExitCode := 1;
  mRunnerRef := mRunner;
  mGit := TAtlasGitVersionControl.Create(Root, mRunnerRef, 'git.exe', 5000);
  mSvn := TAtlasSvnVersionControl.Create(Root, mRunnerRef, 'svn.exe', 5000, '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, ConflictsOf(mGit).MarkResolved(Under('A.pas')));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, ConflictsOf(mSvn).MarkResolved(Under('A.pas')));
end;

procedure TAtlasVcsConflictsTests.NullProviderOffersNothing;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
  Assert.IsFalse(Supports(mVcs, IAtlasVcsConflicts));
end;

procedure TAtlasVcsConflictsTests.GitMarkerFollowsTheIndex;
var
  mFolder, mIndex, mChange, mConflict: string;
  mRunner: TConflictRunner;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
begin
  mFolder := NewFolder;
  try
    TDirectory.CreateDirectory(TPath.Combine(mFolder, '.git'));
    TFile.WriteAllText(TPath.Combine(mFolder, '.git', 'HEAD'), 'ref: refs/heads/main'#10);
    mIndex := TPath.Combine(mFolder, '.git', 'index');
    TFile.WriteAllText(mIndex, 'a');
    TFile.SetLastWriteTime(mIndex, EncodeDate(2026, 1, 1));
    mRunner := TConflictRunner.Create;
    mRunnerRef := mRunner;
    mVcs := TAtlasGitVersionControl.Create(mFolder, mRunnerRef, 'git.exe', 5000);
    mChange := mVcs.ChangeMarker;
    mConflict := ConflictsOf(mVcs).ConflictMarker;
    Assert.AreEqual(mConflict, ConflictsOf(mVcs).ConflictMarker, 'unverändert');
    TFile.SetLastWriteTime(mIndex, EncodeDate(2026, 1, 2));
    Assert.AreEqual(mChange, mVcs.ChangeMarker);
    Assert.AreNotEqual(mConflict, ConflictsOf(mVcs).ConflictMarker);
    Assert.AreEqual(0, Integer(Length(mRunner.Calls)), 'kein Prozess');
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TAtlasVcsConflictsTests.SvnMarkerFollowsTheDatabase;
var
  mFolder, mDatabase, mMarker: string;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
begin
  mFolder := NewFolder;
  try
    TDirectory.CreateDirectory(TPath.Combine(mFolder, '.svn'));
    mDatabase := TPath.Combine(mFolder, '.svn', 'wc.db');
    TFile.WriteAllText(mDatabase, 'a');
    mRunnerRef := TConflictRunner.Create;
    mVcs := TAtlasSvnVersionControl.Create(mFolder, mRunnerRef, 'svn.exe', 5000, '');
    mMarker := ConflictsOf(mVcs).ConflictMarker;
    Assert.AreEqual(mVcs.ChangeMarker, mMarker);
    TFile.WriteAllText(mDatabase, 'ab');
    Assert.AreNotEqual(mMarker, ConflictsOf(mVcs).ConflictMarker);
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsConflictsTests);

end.
