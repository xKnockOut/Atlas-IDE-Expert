/// <summary>Git-Anbieter mit echtem git: Merge, Holen, Vormerken, Konflikt gelöst, Branches löschen und Einstellungen
/// des Benutzers, die Ausgaben ändern. Ohne git prüft die Unit nichts.</summary>
unit Atlas.VersionControl.Repository.Providers.RealGit.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.Merge;

type
  /// <summary>Ein Repository mit main (A.pas, B.pas), dem Branch feature/x und einem zweiten als Server.</summary>
  [TestFixture]
  TAtlasVcsRealGitTests = class
  private
    FGit: string;
    FRunner: IAtlasVcsRunner;
    FFolder: string;
    FRepo: string;
    FVcs: IAtlasVersionControl;
    /// <summary>git AArguments im Repository; Ausgabe ohne Leerraum am Rand.</summary>
    function Git(const AArguments: TArray<string>): string;
    /// <summary>Schreibt AText in die Datei AName des Repositorys.</summary>
    procedure Put(const AName, AText: string);
    /// <summary>Text der Datei AName im Repository.</summary>
    function Get(const AName: string): string;
    /// <summary>Wie Put mit Commit; liefert dessen Hash.</summary>
    function Commit(const AName, AText: string): string;
    /// <summary>Ändert AName auf main, überträgt main und kehrt zu feature/x zurück.</summary>
    procedure ChangeMain(const AName, AText: string);
    /// <summary>Führt den frisch geholten Hauptbranch in feature/x zusammen.</summary>
    function MergeMain: TAtlasVcsMergeOutcome;
    /// <summary>Anzahl der Eltern des aktuellen Commits.</summary>
    function Parents: Integer;
    /// <summary>Branch ALocalName mit Stand gegenüber main; ARemote '' = lokal.</summary>
    function Measured(const ARemote, ALocalName: string): TAtlasVcsBranchStatus;
  public
    /// <summary>Legt beide Repositorys an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt sie wieder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Merge ohne Konflikt: ein Commit mit zwei Eltern, beide Änderungen da.</summary>
    [Test]
    procedure MergesClean;
    /// <summary>Konflikt: abgelehnt, und danach ist alles wie vorher.</summary>
    [Test]
    procedure TakesConflictBack;
    /// <summary>--squash und --no-commit aus branch.feature/x.mergeOptions gelten nicht.</summary>
    [Test]
    procedure IgnoresOwnMergeOptions;
    /// <summary>Eine unversionierte Datei im Weg bleibt, wie sie ist.</summary>
    [Test]
    procedure KeepsUntrackedFileInTheWay;
    /// <summary>Ziel zu einem Branch, den es nur am Server gibt.</summary>
    [Test]
    procedure TargetOfRemoteOnlyBranch;
    /// <summary>Holen spult vor; bei abweichendem Branch und ohne verfolgten Branch geschieht nichts.</summary>
    [Test]
    procedure PullOnlyFastForwards;
    /// <summary>Ein vorgemerkter Block steht im Index, der andere nur in der Datei.</summary>
    [Test]
    procedure StagesOneBlock;
    /// <summary>Die IDE nennt die Datei anders geschrieben als der Index: Block aufnehmen und Konflikt als gelöst
    /// markieren finden sie trotzdem (#4352).</summary>
    [Test]
    procedure IndexSpellingIsUsedForWriting;
    /// <summary>„Konflikt gelöst“ nimmt die Datei auf, auch mit eckigen Klammern im Namen.</summary>
    [Test]
    procedure MarksConflictResolved;
    /// <summary>Löscht einen gemergten Branch lokal und auf dem Server, sonst keinen.</summary>
    [Test]
    procedure DeletesMergedBranchEverywhere;
    /// <summary>merge=ours in .git/info/attributes macht aus nicht übernommener Arbeit keine gleichwertige.</summary>
    [Test]
    procedure MergeDriverHidesNoWork;
    /// <summary>Commit und Revert ändern die Basis beim Zusammenführen nicht, enthalten ist die Arbeit dort trotzdem
    /// nicht (#4304).</summary>
    [Test]
    procedure RevertedWorkIsNotEquivalent;
    /// <summary>log.showSignature, color.diff und column.ui des Benutzers ändern keine Antwort.</summary>
    [Test]
    procedure IgnoresOutputSettings;
    /// <summary>Hält git beide Schreibweisen für dieselbe Datei, liest Atlas sie auch mit der anderen.</summary>
    [Test]
    procedure ReadsFileInOtherSpelling;
    /// <summary>Nur aus dem Index entfernt: ein Eintrag, geändert.</summary>
    [Test]
    procedure FileRemovedFromIndexIsChangedOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.Contract.ChangedFiles,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Providers.Git,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

const
  cText = 'eins'#10'zwei'#10'drei'#10'vier'#10'fuenf'#10'sechs'#10'sieben'#10'acht'#10;

{ TAtlasVcsRealGitTests }

function TAtlasVcsRealGitTests.Git(const AArguments: TArray<string>): string;
begin
  Result := Exec(FRunner, FGit, AArguments, FRepo);
end;

procedure TAtlasVcsRealGitTests.Put(const AName, AText: string);
begin
  TFile.WriteAllBytes(TPath.Combine(FRepo, AName), TEncoding.UTF8.GetBytes(AText));
end;

function TAtlasVcsRealGitTests.Get(const AName: string): string;
begin
  Result := TEncoding.UTF8.GetString(TFile.ReadAllBytes(TPath.Combine(FRepo, AName)));
end;

function TAtlasVcsRealGitTests.Commit(const AName, AText: string): string;
begin
  Put(AName, AText);
  Git(['add', '--', ':(literal)' + AName]);
  Git(['commit', '-q', '-m', AName]);
  Result := Git(['rev-parse', 'HEAD']);
end;

procedure TAtlasVcsRealGitTests.ChangeMain(const AName, AText: string);
begin
  Git(['checkout', '-q', 'main']);
  Commit(AName, AText);
  Git(['push', '-q', 'origin', 'main']);
  Git(['checkout', '-q', 'feature/x']);
end;

function TAtlasVcsRealGitTests.MergeMain: TAtlasVcsMergeOutcome;
begin
  Result := TAtlasVcsMerge.Run(FVcs, TAtlasVcsMerge.TargetOf(FVcs, '', TArray<string>.Create('main'), True));
end;

function TAtlasVcsRealGitTests.Parents: Integer;
begin
  Result := Length(Git(['rev-list', '--parents', '-n', '1', 'HEAD']).Split([' '])) - 1;
end;

function TAtlasVcsRealGitTests.Measured(const ARemote, ALocalName: string): TAtlasVcsBranchStatus;
var
  mOverview: IAtlasVcsBranchOverview;
begin
  Result := Default(TAtlasVcsBranchStatus);
  Result.Remote := ARemote <> '';
  Result.RemoteName := ARemote;
  Result.LocalName := ALocalName;
  Result.Name := (ARemote + '/' + ALocalName).TrimLeft(['/']);
  Result.Tip := Git(['rev-parse', Result.Name]);
  Result.PlainDelete := True;
  Assert.IsTrue(Supports(FVcs, IAtlasVcsBranchOverview, mOverview));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mOverview.MeasureBranch('refs/heads/main',
    TAtlasVcsSvnBranchOptions.Default, Result));
end;

procedure TAtlasVcsRealGitTests.Setup;
begin
  FGit := TNeededVcsTools.Git('Atlas.VersionControl.Repository.Providers.RealGit.Tests');
  if FGit = '' then
  begin
    Exit;
  end;
  FRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Git-' + TGUID.NewGuid.ToString.Substring(1, 8));
  FRepo := TPath.Combine(FFolder, 'repo');
  ForceDirectories(FRepo);
  Exec(FRunner, FGit, ['init', '-q', '--bare', 'server'], FFolder);
  InitGit(FRunner, FGit, FRepo, 'Atlas Test');
  Git(['checkout', '-q', '-b', 'main']);
  Git(['remote', 'add', 'origin', TPath.Combine(FFolder, 'server')]);
  Commit('A.pas', cText);
  Commit('B.pas', cText);
  Git(['push', '-q', '-u', 'origin', 'main']);
  Git(['checkout', '-q', '-b', 'feature/x']);
  FVcs := TAtlasGitVersionControl.Create(FRepo, FRunner, FGit);
end;

procedure TAtlasVcsRealGitTests.TearDown;
begin
  FVcs := nil;
  FRunner := nil;
  if FFolder <> '' then
  begin
    RemoveFolder(FFolder);
  end;
  FFolder := '';
  FRepo := '';
  FGit := '';
end;

procedure TAtlasVcsRealGitTests.MergesClean;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Commit('A.pas', cText.Replace('eins', 'EINS'));
  ChangeMain('B.pas', cText.Replace('acht', 'ACHT'));
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Merged, MergeMain);
  Assert.AreEqual(2, Parents);
  Assert.AreEqual('Merge remote-tracking branch ''origin/main'' into feature/x', Git(['log', '-1', '--format=%s']));
  Assert.AreEqual(cText.Replace('eins', 'EINS'), Get('A.pas'));
  Assert.AreEqual(cText.Replace('acht', 'ACHT'), Get('B.pas'));
  Assert.AreEqual('', Git(['status', '--porcelain']));
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.UpToDate, MergeMain);
end;

procedure TAtlasVcsRealGitTests.TakesConflictBack;
var
  mHead: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  mHead := Commit('A.pas', cText.Replace('eins', 'EINS'));
  ChangeMain('A.pas', cText.Replace('eins', 'uno'));
  Put('Notiz.txt', 'meins');
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, MergeMain);
  Assert.AreEqual(mHead, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual(cText.Replace('eins', 'EINS'), Get('A.pas'));
  Assert.AreEqual('?? Notiz.txt', Git(['status', '--porcelain']));
  Assert.IsFalse(TFile.Exists(TPath.Combine(TPath.Combine(FRepo, '.git'), 'MERGE_HEAD')));
end;

procedure TAtlasVcsRealGitTests.IgnoresOwnMergeOptions;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['config', 'branch.feature/x.mergeOptions', '--squash --no-commit']);
  Git(['config', 'merge.ff', 'only']);
  Commit('A.pas', cText.Replace('eins', 'EINS'));
  ChangeMain('B.pas', cText.Replace('acht', 'ACHT'));
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Merged, MergeMain);
  Assert.AreEqual(2, Parents);
end;

procedure TAtlasVcsRealGitTests.KeepsUntrackedFileInTheWay;
var
  mHead: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeMain('Neu.pas', 'von main'#10);
  Put('Neu.pas', 'meins'#10);
  mHead := Git(['rev-parse', 'HEAD']);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, MergeMain);
  Assert.AreEqual(mHead, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual('meins'#10, Get('Neu.pas'));
end;

procedure TAtlasVcsRealGitTests.TargetOfRemoteOnlyBranch;
var
  mTarget: TAtlasVcsMergeTarget;
  mTip: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  mTip := Commit('A.pas', cText.Replace('eins', 'EINS'));
  Git(['push', '-q', 'origin', 'feature/x:feature/y']);
  mTarget := TAtlasVcsMerge.TargetOf(FVcs, 'origin/feature/y', TArray<string>.Create('main'), True);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.AreEqual(mTip, mTarget.Head);
  Assert.AreEqual(Git(['rev-parse', 'origin/main']), mTarget.Revision);
  Assert.IsFalse(mTarget.CheckedOut);
end;

procedure TAtlasVcsRealGitTests.PullOnlyFastForwards;
var
  mUpdate: IAtlasVcsUpdate;
  mOld, mNew: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Assert.IsTrue(Supports(FVcs, IAtlasVcsUpdate, mUpdate));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mUpdate.Pull, 'feature/x verfolgt keinen Branch');
  Git(['checkout', '-q', 'main']);
  mOld := Git(['rev-parse', 'HEAD']);
  mNew := Commit('A.pas', cText.Replace('eins', 'EINS'));
  Git(['push', '-q', 'origin', 'main']);
  Git(['reset', '-q', '--hard', mOld]);
  Git(['update-ref', 'refs/remotes/origin/main', mOld]);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mUpdate.Pull);
  Assert.AreEqual(mNew, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual(cText.Replace('eins', 'EINS'), Get('A.pas'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mUpdate.Pull, 'nichts Neues');
  Git(['reset', '-q', '--hard', mOld]);
  mOld := Commit('B.pas', cText.Replace('acht', 'ACHT'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mUpdate.Pull, 'main weicht ab');
  Assert.AreEqual(mOld, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
end;

procedure TAtlasVcsRealGitTests.StagesOneBlock;
const
  cPatch = '--- a/A.pas'#10'+++ b/A.pas'#10'@@ -1,2 +1,2 @@'#10'-eins'#10'+EINS'#10' zwei'#10;
var
  mStaging: IAtlasVcsStaging;
  mFile: string;
  mContent: TBytes;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Assert.IsTrue(Supports(FVcs, IAtlasVcsStaging, mStaging));
  mFile := TPath.Combine(FRepo, 'A.pas');
  Put('A.pas', cText.Replace('eins', 'EINS').Replace('acht', 'ACHT'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagePatch(TEncoding.UTF8.GetBytes(cPatch)));
  Assert.AreEqual(cText.Replace('eins', 'EINS').Trim, Git(['show', ':A.pas']), 'nur der erste Block');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagedContent(mFile, mContent));
  Assert.AreEqual(cText.Replace('eins', 'EINS'), TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual(cText.Replace('eins', 'EINS').Replace('acht', 'ACHT'), Get('A.pas'), 'Datei unberührt');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mStaging.StagePatch(TEncoding.UTF8.GetBytes(cPatch)),
    'passt nicht mehr');
  Assert.AreEqual(cText.Replace('eins', 'EINS').Trim, Git(['show', ':A.pas']));
end;

procedure TAtlasVcsRealGitTests.IndexSpellingIsUsedForWriting;
var
  mStaging: IAtlasVcsStaging;
  mConflicts: IAtlasVcsConflicts;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['config', 'core.ignorecase', 'true']);
  Assert.IsTrue(Supports(FVcs, IAtlasVcsStaging, mStaging));
  Assert.AreEqual('A.pas', mStaging.StagedPath(TPath.Combine(FRepo, 'A.pas')));
  Assert.AreEqual('A.pas', mStaging.StagedPath(TPath.Combine(FRepo, 'a.PAS')));
  Assert.AreEqual('neu.pas', mStaging.StagedPath(TPath.Combine(FRepo, 'neu.pas')));
  Assert.AreEqual('', mStaging.StagedPath(TPath.Combine(TPath.GetTempPath, 'a.pas')));
  Commit('A.pas', 'x'#10);
  Git(['checkout', '-q', 'main']);
  Commit('A.pas', 'y'#10);
  Git(['checkout', '-q', 'feature/x']);
  Assert.WillRaise(
    procedure
    begin
      Git(['merge', '-q', 'main']);
    end, Exception);
  Put('A.pas', 'z'#10);
  Assert.AreEqual('A.pas', mStaging.StagedPath(TPath.Combine(FRepo, 'a.pas')), 'im Konflikt dreimal im Index');
  Assert.IsTrue(Supports(FVcs, IAtlasVcsConflicts, mConflicts));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mConflicts.MarkResolved(TPath.Combine(FRepo, 'a.pas')));
  Assert.AreEqual('', Git(['ls-files', '-u']));
  Assert.AreEqual('z', Git(['show', ':A.pas']));
end;

procedure TAtlasVcsRealGitTests.MarksConflictResolved;
const
  cName = 'A[1].pas';
var
  mConflicts: IAtlasVcsConflicts;
  mChanges: TArray<TAtlasVcsChange>;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Commit(cName, 'x'#10);
  Git(['checkout', '-q', 'main']);
  Commit(cName, 'y'#10);
  Git(['checkout', '-q', 'feature/x']);
  Assert.WillRaise(
    procedure
    begin
      Git(['merge', '-q', 'main']);
    end, Exception);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FVcs.Changes(mChanges));
  Assert.AreEqual<TAtlasVcsChangeKind>(TAtlasVcsChangeKind.Conflicted, mChanges[0].Kind);
  Put(cName, 'z'#10);
  Put('A1.pas', 'daneben');
  Assert.IsTrue(Supports(FVcs, IAtlasVcsConflicts, mConflicts));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mConflicts.MarkResolved(TPath.Combine(FRepo, cName)));
  Assert.AreEqual('', Git(['ls-files', '-u']));
  Assert.AreEqual('z', Git(['show', ':' + cName]));
  Assert.AreEqual('', Git(['ls-files', '--', 'A1.pas']), 'nur diese Datei');
end;

procedure TAtlasVcsRealGitTests.DeletesMergedBranchEverywhere;
var
  mRequest: TAtlasVcsCleanupRequest;
  mBranching: IAtlasVcsBranching;
  mStep: TAtlasVcsBranchStep;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Commit('A.pas', cText.Replace('eins', 'EINS'));
  Git(['branch', 'offen']);
  Git(['push', '-q', 'origin', 'feature/x', 'offen']);
  Git(['checkout', '-q', 'main']);
  Git(['merge', '-q', '--no-ff', '-m', 'Merge', 'feature/x']);
  Git(['checkout', '-q', 'offen']);
  Commit('A.pas', cText.Replace('eins', 'uno'));
  Git(['checkout', '-q', 'main']);
  mRequest := Default(TAtlasVcsCleanupRequest);
  mRequest.Kind := TAtlasVcsKind.Git;
  mRequest.Main := 'main';
  mRequest.Base := 'main';
  mRequest.IncludeRemote := True;
  mRequest.Branches := [Measured('', 'feature/x'), Measured('origin', 'feature/x'), Measured('', 'offen')];
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Contained, mRequest.Branches[0].State);
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged, mRequest.Branches[2].State);
  Assert.IsTrue(Supports(FVcs, IAtlasVcsBranching, mBranching));
  for mStep in TAtlasVcsBranchCleanup.DeleteSteps(mRequest) do
  begin
    Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mBranching.RunStep(mStep),
      string.Join(' ', mStep.Arguments));
  end;
  Assert.AreEqual('refs/heads/main'#10'refs/heads/offen', Git(['for-each-ref', '--format=%(refname)', 'refs/heads']));
  Assert.IsFalse(Git(['ls-remote', 'origin']).Contains('feature/x'), 'auch auf dem Server weg');
  Assert.IsTrue(Git(['ls-remote', 'origin']).Contains('refs/heads/offen'));
end;

procedure TAtlasVcsRealGitTests.MergeDriverHidesNoWork;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Commit('A.pas', cText.Replace('eins', 'EINS'));
  ChangeMain('A.pas', cText.Replace('eins', 'uno'));
  Git(['config', 'merge.ours.driver', 'true']);
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged, Measured('', 'feature/x').State);
  ForceDirectories(TPath.Combine(FRepo, '.git/info'));
  Put('.git/info/attributes', '*.pas merge=ours'#10);
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged, Measured('', 'feature/x').State,
    '.git/info/attributes');
  Put('.git/info/attributes', '# merge=ours'#10);
  Put('.git/eigene', '*.pas merge=ours'#10);
  Git(['config', 'core.attributesFile', TPath.Combine(FRepo, '.git/eigene')]);
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged, Measured('', 'feature/x').State,
    'core.attributesFile');
end;

procedure TAtlasVcsRealGitTests.RevertedWorkIsNotEquivalent;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Commit('A.pas', cText.Replace('eins', 'Eins'));
  Git(['revert', '--no-edit', 'HEAD']);
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged, Measured('', 'feature/x').State,
    'zurückgenommen');
  Commit('A.pas', cText.Replace('eins', 'EINS'));
  ChangeMain('A.pas', cText.Replace('eins', 'EINS'));
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Equivalent, Measured('', 'feature/x').State,
    'per Squash gemergt');
end;

procedure TAtlasVcsRealGitTests.IgnoresOutputSettings;
const
  // Ohne gpg meldet git „No signature“ auf stdout, mit gpg dessen Text.
  cSignature = #10'gpgsig -----BEGIN PGP SIGNATURE-----'#10' '#10' iQ'#10' -----END PGP SIGNATURE-----'#10#10;
var
  mFirst, mMerge, mFile: string;
  mOrigin: TAtlasVcsLineOrigin;
  mCommits: TArray<TAtlasVcsLineCommit>;
  mTags: TArray<string>;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  mFirst := Commit('A.pas', cText.Replace('eins', 'EINS'));
  Git(['checkout', '-q', 'main']);
  Git(['merge', '-q', '--no-ff', '-m', 'Merge', 'feature/x']);
  Put('.git/signiert', (Git(['cat-file', 'commit', 'HEAD']) + #10).Replace(#10#10, cSignature));
  mMerge := Git(['hash-object', '-t', 'commit', '-w', TPath.Combine(FRepo, '.git/signiert')]);
  Git(['reset', '-q', '--hard', mMerge]);
  Git(['config', 'log.showSignature', 'true']);
  Git(['config', 'gpg.program', 'atlas-kein-gpg']);
  Git(['config', 'color.diff', 'always']);
  Git(['config', 'column.ui', 'always']);
  Git(['tag', 'v1.0']);
  Git(['tag', 'v2.0']);
  Git(['tag', 'v10.0']);
  mFile := TPath.Combine(FRepo, 'A.pas');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (FVcs as IAtlasVcsLineOrigin).LineOrigin(mFile, 1, mFirst, mOrigin));
  Assert.AreEqual(mMerge, mOrigin.Merge, 'log.showSignature');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (FVcs as IAtlasVcsLineHistory).LineHistory(mFile, 1, 1, 9, mCommits));
  Assert.AreEqual(mFirst, mCommits[0].Revision);
  Assert.IsFalse(string.Join('', mCommits[0].Patch).Contains(#27), 'color.diff');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, (FVcs as IAtlasVcsTags).TagsAtHead(mTags));
  Assert.AreEqual('v10.0|v2.0|v1.0', string.Join('|', mTags), 'column.ui');
end;

procedure TAtlasVcsRealGitTests.ReadsFileInOtherSpelling;
var
  mFile: string;
  mContent: TBytes;
  mLines: TArray<TAtlasVcsBlameLine>;
  mCommits: TArray<TAtlasVcsLineCommit>;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  mFile := TPath.Combine(FRepo, 'a.PAS');
  Git(['config', 'core.ignorecase', 'true']);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FVcs.FileAt(mFile, '', mContent));
  Assert.AreEqual(cText, TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FVcs.Blame(mFile, mLines));
  Assert.AreEqual(8, Integer(Length(mLines)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    (FVcs as IAtlasVcsLineHistory).LineHistory(mFile, 1, 1, 9, mCommits));
  Assert.AreEqual(1, Integer(Length(mCommits)));
  if PathDelim = '/' then
  begin
    Git(['config', 'core.ignorecase', 'false']);
    Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, FVcs.FileAt(mFile, '', mContent), 'andere Datei');
  end;
end;

procedure TAtlasVcsRealGitTests.FileRemovedFromIndexIsChangedOnce;
var
  mFiles: IAtlasVcsChangedFiles;
  mChanges: TArray<TAtlasVcsChange>;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['rm', '-q', '--cached', 'A.pas']);
  Assert.IsTrue(Supports(FVcs, IAtlasVcsChangedFiles, mFiles));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mFiles.ChangesSince('', mChanges));
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasVcsChangeKind>(TAtlasVcsChangeKind.Modified, mChanges[0].Kind);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsRealGitTests);

end.
