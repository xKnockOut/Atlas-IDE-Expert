unit Atlas.VersionControl.Repository.BranchCleanup.Tests;

// Branch-Übersicht mit Aufräumen gemergter Branches (#2586) ohne Prozesse: Git-Branches mit Spitze, Upstream
// „gone“ und aktuellem Branch aus aufgezeichneten Ausgaben von for-each-ref, Worktrees aus worktree list
// --porcelain, „gleichwertig enthalten“ über merge-tree (Squash- und Rebase-Merge), SVN-Ablageort aus
// vcs.branch.svn.location samt {projektwurzel}, mergeinfo leer und nicht leer, Sperren,
// Löschplan (Git lokal und entfernt, SVN mit Server) und die Wiederherstellungsliste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsBranchCleanupTests = class
  public
    /// <summary>for-each-ref: lokale und entfernte Branches mit Spitze, Zeit, aktuellem Branch und „gone“;
    /// origin/HEAD und fremde Refs entfallen.</summary>
    [Test]
    procedure ParsesGitRefs;
    /// <summary>origin/HEAD zeigt auf den Standardbranch des Servers: markiert ihn und den lokalen gleichen Namens,
    /// nicht den eines anderen Remotes. Ohne symref (HEAD ohne Ziel) bleibt alles ohne Markierung.</summary>
    [Test]
    procedure RemoteHeadMarksServerDefault;
    /// <summary>worktree list --porcelain: Ordner und Branch; der Worktree der Arbeitskopie selbst markiert
    /// nichts, losgelöste Worktrees haben keinen Branch.</summary>
    [Test]
    procedure WorktreesMarkBranches;
    /// <summary>merge-tree --write-tree: Baum gleich dem der Basis = gleichwertig enthalten (Squash, Rebase);
    /// anderer Baum oder Konflikt nicht.</summary>
    [Test]
    procedure EquivalenceFromMergeTree;
    /// <summary>Stand aus Vorsprung und Gleichwertigkeit; unbekannter Vorsprung bleibt unbekannt.</summary>
    [Test]
    procedure StateFromDistance;
    /// <summary>Befehle zum Lesen: for-each-ref, worktree list, rev-list, merge-tree, rev-parse; unsichere Namen
    /// ergeben keine Argumente.</summary>
    [Test]
    procedure GitReadArguments;
    /// <summary>Ort der SVN-Branches aus dem Muster ohne {name}: mit {projektwurzel}, fest mit ^/, ohne Layout
    /// bzw. ohne {name} am Ende False.</summary>
    [Test]
    procedure SvnBranchesFolder;
    /// <summary>mergeinfo --show-revs eligible: leer = 0, je Revision eine Zeile, Unlesbares -1; Argumente in
    /// beide Richtungen.</summary>
    [Test]
    procedure SvnMergeinfo;
    /// <summary>Gesperrt: aktueller Branch, Hauptbranch, Worktree, nicht gemergt, unbekannt, gleichwertig ohne
    /// eigene Bestätigung, entfernt ohne „Entfernte auch“.</summary>
    [Test]
    procedure BlocksUnsafeBranches;
    /// <summary>Ein auf dem Server gelöschter Upstream macht einen ungemergten Branch nicht löschbar.</summary>
    [Test]
    procedure GoneUpstreamIsNoReason;
    /// <summary>Git: branch -d lokal, push --delete nur mit „Entfernte auch“, gesperrte ohne Schritt.</summary>
    [Test]
    procedure GitDeleteSteps;
    /// <summary>Git: gleichwertig enthaltene nur mit eigener Bestätigung, dann branch -D.</summary>
    [Test]
    procedure GitEquivalentNeedsConfirmation;
    /// <summary>SVN: delete der Branch-URL mit Nachricht, ändert den Server.</summary>
    [Test]
    procedure SvnDeleteSteps;
    /// <summary>Die gewählte Basis ist gegen sich selbst enthalten und trotzdem nie löschbar.</summary>
    [Test]
    procedure BaseIsNeverDeletable;
    /// <summary>git branch -d vergleicht mit dem aktuellen Branch: Was nur in der Basis steckt, braucht -D und damit
    /// die eigene Bestätigung.</summary>
    [Test]
    procedure OutsideHeadNeedsConfirmation;
    /// <summary>git branch -d vergleicht mit dem verfolgten Branch, wenn es ihn gibt: voraus = nur -D, gleich oder
    /// zurück = -d, auch wenn der aktuelle Branch die Commits nicht hat; „gone“ zählt wie ohne.</summary>
    [Test]
    procedure TrackedBranchDecidesPlainDelete;
    /// <summary>Der entfernte Branch zum aktuellen bzw. zu einem ausgecheckten ist gesperrt wie dieser.</summary>
    [Test]
    procedure CounterpartOfUsedBranchIsHeld;
    /// <summary>SVN: Ein Branch ohne eigene Revision ist nicht gemergt, einzeln gewählt aber löschbar.</summary>
    [Test]
    procedure SvnUnusedBranchIsNotMerged;
    /// <summary>SVN: „%“ im Namen dekodiert svn in der URL, der Name ist deshalb gesperrt; Git kennt das nicht.
    /// </summary>
    [Test]
    procedure SvnPercentIsUnsafe;
    /// <summary>Wiederherstellungsliste: Branch, letzte Spitze und Befehl zum Wiederherstellen.</summary>
    [Test]
    procedure RestoreList;
    /// <summary>Namen mit Zeichen der Shell stehen in Anführungszeichen; was eine Shell auch darin auswertet, bekommt
    /// keinen Befehl.</summary>
    [Test]
    procedure RestoreListQuotesNames;
    /// <summary>Der leere Baum passt zum Format der Hashes: In einem Repository mit SHA-256 kennt git den mit
    /// SHA-1 nicht.</summary>
    [Test]
    procedure MergeTreeUsesEmptyTreeOfHashFormat;
    /// <summary>Dateien, die der Branch gegenüber der gemeinsamen Herkunft ändert (#4304).</summary>
    [Test]
    procedure OwnFilesArguments;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.Tests.Files;

const
  cShaA = '1111111111111111111111111111111111111111';
  cShaB = '2222222222222222222222222222222222222222';
  cTree = '3333333333333333333333333333333333333333';

function Root: string;
begin
  Result := TTestData.ProjectRoot('Kasse');
end;

function RefLine(const ARef, ASha, AHead, ATrack, AUpstream: string): string;
begin
  Result := ARef + #0 + ASha + #0 + '1700000000' + #0 + ATrack + #0 + AHead + #0 + 'Mara Lang' + #0 +
    AUpstream + #10;
end;

function BranchStatus(const AName: string; AState: TAtlasVcsBranchMergeState): TAtlasVcsBranchStatus;
begin
  Result := Default(TAtlasVcsBranchStatus);
  Result.Name := AName;
  Result.LocalName := AName;
  Result.Tip := cShaA;
  Result.Ahead := -1;
  Result.Behind := -1;
  Result.State := AState;
  Result.PlainDelete := AState = TAtlasVcsBranchMergeState.Contained;
end;

function RemoteStatus(const AName: string; AState: TAtlasVcsBranchMergeState): TAtlasVcsBranchStatus;
begin
  Result := BranchStatus('origin/' + AName, AState);
  Result.LocalName := AName;
  Result.Remote := True;
  Result.RemoteName := 'origin';
end;

function Joined(const ASteps: TArray<TAtlasVcsBranchStep>): string;
var
  mStep: TAtlasVcsBranchStep;
begin
  Result := '';
  for mStep in ASteps do
  begin
    Result := Result + string.Join(' ', mStep.Arguments) + '|';
  end;
end;

function Request(AKind: TAtlasVcsKind; const ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsCleanupRequest;
begin
  Result := Default(TAtlasVcsCleanupRequest);
  Result.Kind := AKind;
  Result.Main := 'main';
  Result.Branches := ABranches;
end;

{ TAtlasVcsBranchCleanupTests }

procedure TAtlasVcsBranchCleanupTests.ParsesGitRefs;
var
  mList: TArray<TAtlasVcsBranchStatus>;
begin
  mList := TAtlasVcsBranchCleanup.ParseGitRefs(
    RefLine('refs/heads/main', cShaA, ' ', '', '') +
    RefLine('refs/heads/feature/x', cShaB, '*', 'ahead 2', 'refs/remotes/origin/feature/x') +
    RefLine('refs/heads/fix/alt', cShaA, ' ', 'gone', 'refs/remotes/origin/fix/alt') +
    RefLine('refs/remotes/origin/HEAD', cShaA, ' ', '', '') +
    RefLine('refs/remotes/origin/feature/x', cShaB, ' ', '', '') +
    RefLine('refs/tags/v1', cShaA, ' ', '', ''));
  Assert.AreEqual(4, Integer(Length(mList)));
  Assert.AreEqual('feature/x', mList[1].Name);
  Assert.AreEqual(cShaB, mList[1].Tip);
  Assert.IsTrue(mList[1].Current, 'HEAD');
  Assert.IsFalse(mList[1].Gone);
  Assert.IsTrue(mList[2].Gone, 'Upstream gelöscht');
  Assert.AreEqual('origin/feature/x', mList[3].Name);
  Assert.AreEqual('feature/x', mList[3].LocalName);
  Assert.AreEqual('origin', mList[3].RemoteName);
  Assert.IsTrue(mList[3].Remote);
  Assert.IsTrue(mList[3].TipDate > 0, 'Zeit');
  Assert.AreEqual('Mara Lang', mList[3].Author);
  Assert.AreEqual(-1, mList[0].Ahead, 'Abstand erst nach rev-list');
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unknown, mList[0].State);
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.ParseGitRefs('kaputt'#10))), 'unlesbare Zeile');
end;

procedure TAtlasVcsBranchCleanupTests.RemoteHeadMarksServerDefault;
var
  mBranches, mHead: string;
  mList: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := RefLine('refs/heads/haupt', cShaA, '*', '', '') + RefLine('refs/heads/x', cShaA, ' ', '', '') +
    RefLine('refs/remotes/origin/haupt', cShaA, ' ', '', '') + RefLine('refs/remotes/fork/haupt', cShaA, ' ', '', '');
  mHead := RefLine('refs/remotes/origin/HEAD', cShaA, ' ', '', '');
  mList := TAtlasVcsBranchCleanup.ParseGitRefs(mHead.Replace(#10, #0'refs/remotes/origin/haupt'#10) + mBranches);
  Assert.AreEqual(4, Integer(Length(mList)), 'origin/HEAD ist kein Branch');
  Assert.IsTrue(mList[0].ServerDefault, 'lokaler gleichen Namens');
  Assert.IsFalse(mList[1].ServerDefault);
  Assert.IsTrue(mList[2].ServerDefault);
  Assert.IsFalse(mList[3].ServerDefault, 'anderes Remote');
  mList := TAtlasVcsBranchCleanup.ParseGitRefs(mHead + mBranches);
  Assert.IsFalse(mList[0].ServerDefault, 'ohne Ziel');
end;

procedure TAtlasVcsBranchCleanupTests.WorktreesMarkBranches;
var
  mOther: string;
  mWorktrees: TArray<TAtlasVcsWorktree>;
  mList: TArray<TAtlasVcsBranchStatus>;
begin
  mOther := TPath.Combine(TPath.GetDirectoryName(Root), 'kasse-38');
  mWorktrees := TAtlasVcsBranchCleanup.ParseWorktrees(
    'worktree ' + Root + #10'HEAD ' + cShaA + #10'branch refs/heads/main'#10#10 +
    'worktree ' + mOther + #10'HEAD ' + cShaB + #10'branch refs/heads/kasse-38'#10#10 +
    'worktree ' + Root + '-los'#10'HEAD ' + cShaB + #10'detached'#10);
  Assert.AreEqual(3, Integer(Length(mWorktrees)));
  Assert.AreEqual('kasse-38', mWorktrees[1].Branch);
  Assert.AreEqual('', mWorktrees[2].Branch, 'losgelöst');
  mList := [BranchStatus('main', TAtlasVcsBranchMergeState.Contained), BranchStatus('kasse-38',
    TAtlasVcsBranchMergeState.Contained), RemoteStatus('kasse-38', TAtlasVcsBranchMergeState.Contained)];
  TAtlasVcsBranchCleanup.ApplyWorktrees(mList, mWorktrees, Root);
  Assert.AreEqual('', mList[0].Worktree, 'eigene Arbeitskopie');
  Assert.AreEqual(mOther, mList[1].Worktree);
  Assert.AreEqual('', mList[2].Worktree, 'entfernter Branch hat keinen Worktree');
end;

procedure TAtlasVcsBranchCleanupTests.EquivalenceFromMergeTree;
begin
  // Squash- bzw. Rebase-Merge: Zusammenführen ändert die Basis nicht.
  Assert.IsTrue(TAtlasVcsBranchCleanup.EquivalentTree(cTree + #10, cTree + #10));
  Assert.IsFalse(TAtlasVcsBranchCleanup.EquivalentTree(cShaB + #10, cTree), 'anderer Baum');
  Assert.IsFalse(TAtlasVcsBranchCleanup.EquivalentTree(cTree + #10'100644 ' + cShaA + ' 1'#9'a.pas'#10, cTree),
    'Konflikt');
  Assert.IsFalse(TAtlasVcsBranchCleanup.EquivalentTree('', ''), 'leer');
end;

procedure TAtlasVcsBranchCleanupTests.StateFromDistance;
begin
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Contained,
    TAtlasVcsBranchCleanup.StateOf(0, False));
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Contained,
    TAtlasVcsBranchCleanup.StateOf(0, True), 'ganz enthalten geht vor');
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Equivalent,
    TAtlasVcsBranchCleanup.StateOf(3, True));
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unmerged,
    TAtlasVcsBranchCleanup.StateOf(3, False));
  Assert.AreEqual<TAtlasVcsBranchMergeState>(TAtlasVcsBranchMergeState.Unknown,
    TAtlasVcsBranchCleanup.StateOf(-1, True));
end;

procedure TAtlasVcsBranchCleanupTests.GitReadArguments;
begin
  Assert.AreEqual('for-each-ref --format=' + TAtlasVcsBranchCleanup.cGitRefFormat + ' refs/heads refs/remotes',
    string.Join(' ', TAtlasVcsBranchCleanup.GitRefsArguments));
  Assert.AreEqual('worktree list --porcelain', string.Join(' ', TAtlasVcsBranchCleanup.GitWorktreeArguments));
  Assert.AreEqual('rev-list --left-right --count origin/main...refs/remotes/origin/x --',
    string.Join(' ', TAtlasVcsBranchCleanup.GitDistanceArguments('origin/main', RemoteStatus('x',
    TAtlasVcsBranchMergeState.Unknown))));
  Assert.AreEqual('-c core.attributesFile= --attr-source=4b825dc642cb6eb9a060e54bf8d69288fbee4904 merge-tree ' +
    '--write-tree --no-messages main refs/heads/x',
    string.Join(' ', TAtlasVcsBranchCleanup.GitMergeTreeArguments('main', BranchStatus('x',
    TAtlasVcsBranchMergeState.Unknown), cTree + #10)));
  Assert.AreEqual('rev-parse --verify --quiet main^{tree}',
    string.Join(' ', TAtlasVcsBranchCleanup.GitBaseTreeArguments('main')));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitDistanceArguments('--all',
    BranchStatus('x', TAtlasVcsBranchMergeState.Unknown)))), 'Basis als Option');
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitMergeTreeArguments('main',
    BranchStatus('-x', TAtlasVcsBranchMergeState.Unknown), cTree))), 'Branch als Option');
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitBaseTreeArguments('a b'))));
end;

procedure TAtlasVcsBranchCleanupTests.SvnBranchesFolder;
var
  mFolder: string;
begin
  Assert.IsTrue(TAtlasVcsBranchCleanup.SvnBranchesFolder('{projektwurzel}/branches/{name}', '^/Kasse/trunk',
    mFolder));
  Assert.AreEqual('Kasse/branches', mFolder);
  Assert.IsTrue(TAtlasVcsBranchCleanup.SvnBranchesFolder('{projektwurzel}/branches/{kennung}', '^/trunk', mFolder));
  Assert.AreEqual('branches', mFolder, 'Projektwurzel = Wurzel');
  Assert.IsTrue(TAtlasVcsBranchCleanup.SvnBranchesFolder('^/Arbeit/{name}', '', mFolder), 'fester Ort');
  Assert.AreEqual('Arbeit', mFolder);
  Assert.IsFalse(TAtlasVcsBranchCleanup.SvnBranchesFolder('{projektwurzel}/branches/{name}', '^/Kasse/lose',
    mFolder), 'ohne Layout');
  Assert.AreEqual('', mFolder);
  Assert.IsFalse(TAtlasVcsBranchCleanup.SvnBranchesFolder('^/branches/{name}-x', '^/trunk', mFolder),
    '{name} nicht am Ende');
  Assert.IsFalse(TAtlasVcsBranchCleanup.SvnBranchesFolder('branches/{name}', '^/trunk', mFolder), 'ungültig');
end;

procedure TAtlasVcsBranchCleanupTests.SvnMergeinfo;
begin
  Assert.AreEqual(0, TAtlasVcsBranchCleanup.ParseEligible(''));
  Assert.AreEqual(0, TAtlasVcsBranchCleanup.ParseEligible(#13#10));
  Assert.AreEqual(2, TAtlasVcsBranchCleanup.ParseEligible('r48231'#13#10'r48240'#13#10));
  Assert.AreEqual(-1, TAtlasVcsBranchCleanup.ParseEligible('svn: E170013: Unable to connect'#10));
  Assert.AreEqual('mergeinfo --show-revs eligible ^/Kasse/branches/KASSE-41@ ^/Kasse/trunk@',
    string.Join(' ', TAtlasVcsBranchCleanup.SvnEligibleArguments('Kasse/branches/KASSE-41', 'Kasse/trunk')));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.SvnEligibleArguments('-x', 'Kasse/trunk'))));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.SvnEligibleArguments('a', ''))));
end;

procedure TAtlasVcsBranchCleanupTests.BlocksUnsafeBranches;
var
  mBranch: TAtlasVcsBranchStatus;
  mRequest: TAtlasVcsCleanupRequest;
begin
  mRequest := Request(TAtlasVcsKind.Git, nil);
  mBranch := BranchStatus('feature/x', TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  mBranch.Current := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Current,
    TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  mBranch.Current := False;
  mBranch.Worktree := Root;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Worktree,
    TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('main', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Unmerged, TAtlasVcsBranchCleanup.Block(
    BranchStatus('x', TAtlasVcsBranchMergeState.Unmerged), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Unknown, TAtlasVcsBranchCleanup.Block(
    BranchStatus('x', TAtlasVcsBranchMergeState.Unknown), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Equivalent, TAtlasVcsBranchCleanup.Block(
    BranchStatus('x', TAtlasVcsBranchMergeState.Equivalent), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.RemoteNotIncluded, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('x', TAtlasVcsBranchMergeState.Contained), mRequest));
  mRequest.IncludeRemote := True;
  mRequest.ConfirmEquivalent := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('x', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    BranchStatus('x', TAtlasVcsBranchMergeState.Equivalent), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.UnsafeName, TAtlasVcsBranchCleanup.Block(
    BranchStatus('-x', TAtlasVcsBranchMergeState.Contained), mRequest));
end;

procedure TAtlasVcsBranchCleanupTests.GoneUpstreamIsNoReason;
var
  mRequest: TAtlasVcsCleanupRequest;
  mGone: TAtlasVcsBranchStatus;
begin
  mRequest := Request(TAtlasVcsKind.Git, nil);
  mRequest.IncludeRemote := True;
  mRequest.ConfirmEquivalent := True;
  mGone := BranchStatus('x', TAtlasVcsBranchMergeState.Unmerged);
  mGone.Gone := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Unmerged, TAtlasVcsBranchCleanup.Block(mGone,
    mRequest));
end;

procedure TAtlasVcsBranchCleanupTests.GitDeleteSteps;
var
  mRequest: TAtlasVcsCleanupRequest;
  mSteps: TArray<TAtlasVcsBranchStep>;
begin
  mRequest := Request(TAtlasVcsKind.Git, [BranchStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('feature/y', TAtlasVcsBranchMergeState.Unmerged)]);
  mSteps := TAtlasVcsBranchCleanup.DeleteSteps(mRequest);
  Assert.AreEqual('branch -d feature/x|', Joined(mSteps), 'ohne „Entfernte auch“ nur lokal');
  Assert.IsFalse(mSteps[0].Remote);
  Assert.IsFalse(mSteps[0].ChangesServer);
  mRequest.IncludeRemote := True;
  mSteps := TAtlasVcsBranchCleanup.DeleteSteps(mRequest);
  Assert.AreEqual('branch -d feature/x|push --force-with-lease=refs/heads/feature/x:' + cShaA +
    ' origin --delete refs/heads/feature/x|', Joined(mSteps), 'nur, solange der Server den gelesenen Stand hat');
  Assert.IsTrue(mSteps[1].Remote);
  Assert.IsTrue(mSteps[1].ChangesServer);
end;

procedure TAtlasVcsBranchCleanupTests.GitEquivalentNeedsConfirmation;
var
  mRequest: TAtlasVcsCleanupRequest;
begin
  mRequest := Request(TAtlasVcsKind.Git, [BranchStatus('squash', TAtlasVcsBranchMergeState.Equivalent)]);
  Assert.AreEqual('', Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)));
  mRequest.ConfirmEquivalent := True;
  Assert.AreEqual('branch -D squash|', Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)));
end;

procedure TAtlasVcsBranchCleanupTests.OutsideHeadNeedsConfirmation;
var
  mRequest: TAtlasVcsCleanupRequest;
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  Assert.AreEqual('for-each-ref --merged=HEAD --format=%(refname) refs/heads',
    string.Join(' ', TAtlasVcsBranchCleanup.GitInHeadArguments));
  mBranches := [BranchStatus('alt', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('neu', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('alt', TAtlasVcsBranchMergeState.Contained)];
  mBranches[0].PlainDelete := False;
  mBranches[1].PlainDelete := False;
  mBranches[2].PlainDelete := False;
  TAtlasVcsBranchCleanup.ApplyInHead(mBranches, 'refs/heads/alt'#10'refs/heads/feature'#10);
  Assert.IsTrue(mBranches[0].PlainDelete);
  Assert.IsFalse(mBranches[1].PlainDelete);
  Assert.IsFalse(mBranches[2].PlainDelete, 'nur lokale');
  mRequest := Request(TAtlasVcsKind.Git, mBranches);
  mRequest.IncludeRemote := True;
  Assert.AreEqual('branch -d alt|push --force-with-lease=refs/heads/alt:' + cShaA + ' origin --delete refs/heads/alt|',
    Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Equivalent,
    TAtlasVcsBranchCleanup.Block(mBranches[1], mRequest));
  mRequest.ConfirmEquivalent := True;
  Assert.AreEqual('branch -d alt|branch -D neu|push --force-with-lease=refs/heads/alt:' + cShaA +
    ' origin --delete refs/heads/alt|',
    Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)));
end;

procedure TAtlasVcsBranchCleanupTests.SvnDeleteSteps;
var
  mRequest: TAtlasVcsCleanupRequest;
  mSteps: TArray<TAtlasVcsBranchStep>;
  mBranch: TAtlasVcsBranchStatus;
begin
  mBranch := BranchStatus('KASSE-41', TAtlasVcsBranchMergeState.Contained);
  mBranch.Remote := True;
  mBranch.Tip := '48231';
  mRequest := Request(TAtlasVcsKind.Svn, [mBranch, BranchStatus('KASSE-44', TAtlasVcsBranchMergeState.Unmerged)]);
  mRequest.Main := 'trunk';
  mRequest.SvnFolder := 'Kasse/branches';
  mRequest.Message := 'Branch {name} gemergt, gelöscht'; // german-ok: Nachricht wie in der Einstellung
  mSteps := TAtlasVcsBranchCleanup.DeleteSteps(mRequest);
  Assert.AreEqual(1, Integer(Length(mSteps)), 'SVN-Branches liegen immer auf dem Server');
  Assert.AreEqual('delete ^/Kasse/branches/KASSE-41@ -m Branch KASSE-41 gemergt, gelöscht|', Joined(mSteps));
  Assert.IsTrue(mSteps[0].Remote);
  Assert.IsTrue(mSteps[0].ChangesServer);
  mRequest.Message := '';
  Assert.AreEqual('delete ^/Kasse/branches/KASSE-41@ -m Branch KASSE-41|',
    Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)), 'Vorgabe');
  mRequest.SvnFolder := '';
  Assert.AreEqual('', Joined(TAtlasVcsBranchCleanup.DeleteSteps(mRequest)), 'ohne Ort nichts');
end;

procedure TAtlasVcsBranchCleanupTests.BaseIsNeverDeletable;
var
  mRequest: TAtlasVcsCleanupRequest;
begin
  mRequest := Request(TAtlasVcsKind.Git, nil);
  mRequest.IncludeRemote := True;
  mRequest.Base := 'release/1.8';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    BranchStatus('release/1.8', TAtlasVcsBranchMergeState.Contained), mRequest));
  mRequest.Base := 'origin/dev';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('dev', TAtlasVcsBranchMergeState.Contained), mRequest));
  // Der lokale liegt immer in origin/dev und wäre sonst löschbar, umgekehrt ebenso.
  mRequest.BaseLocal := 'dev';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    BranchStatus('dev', TAtlasVcsBranchMergeState.Contained), mRequest), 'lokaler gleichen Namens');
  mRequest.Base := 'dev';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('dev', TAtlasVcsBranchMergeState.Contained), mRequest), 'entfernter gleichen Namens');
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    BranchStatus('dev2', TAtlasVcsBranchMergeState.Contained), mRequest), 'anderer Name');
  mRequest := Request(TAtlasVcsKind.Svn, nil);
  mRequest.Main := 'trunk';
  mRequest.SvnFolder := 'Kasse/branches';
  mRequest.Base := '^/Kasse/branches/release-2';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    BranchStatus('release-2', TAtlasVcsBranchMergeState.Contained), mRequest), 'SVN: Pfad der Basis');
end;

procedure TAtlasVcsBranchCleanupTests.TrackedBranchDecidesPlainDelete;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := TAtlasVcsBranchCleanup.ParseGitRefs(
    RefLine('refs/heads/gleich', cShaA, ' ', '', 'refs/remotes/origin/gleich') +
    RefLine('refs/heads/voraus', cShaA, ' ', 'ahead 2, behind 1', 'refs/remotes/origin/voraus') +
    RefLine('refs/heads/zurueck', cShaA, ' ', 'behind 3', 'refs/remotes/origin/zurueck') +
    RefLine('refs/heads/weg', cShaA, ' ', 'gone', 'refs/remotes/origin/weg') +
    RefLine('refs/heads/ohne', cShaA, ' ', '', ''));
  TAtlasVcsBranchCleanup.ApplyInHead(mBranches,
    'refs/heads/voraus'#10'refs/heads/weg'#10'refs/heads/ohne'#10);
  Assert.IsTrue(mBranches[0].Tracked);
  Assert.IsTrue(mBranches[0].PlainDelete, 'alles gepusht, nicht in HEAD');
  Assert.IsFalse(mBranches[1].PlainDelete, 'in HEAD, aber nicht gepusht: git lehnt -d ab');
  Assert.IsTrue(mBranches[2].PlainDelete, 'nur zurück');
  Assert.IsFalse(mBranches[3].Tracked, 'verfolgten gibt es nicht mehr');
  Assert.IsTrue(mBranches[3].PlainDelete, 'dann zählt HEAD');
  Assert.IsTrue(mBranches[4].PlainDelete, 'ohne verfolgten zählt HEAD');
end;

procedure TAtlasVcsBranchCleanupTests.CounterpartOfUsedBranchIsHeld;
var
  mRequest: TAtlasVcsCleanupRequest;
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mBranches := [BranchStatus('aktuell', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('w2', TAtlasVcsBranchMergeState.Contained), BranchStatus('frei', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('aktuell', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('w2', TAtlasVcsBranchMergeState.Contained), RemoteStatus('frei', TAtlasVcsBranchMergeState.Contained)];
  mBranches[0].Current := True;
  mBranches[1].Worktree := Root;
  TAtlasVcsBranchCleanup.ApplyHeld(mBranches);
  mRequest := Request(TAtlasVcsKind.Git, mBranches);
  mRequest.IncludeRemote := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Current,
    TAtlasVcsBranchCleanup.Block(mBranches[3], mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Worktree,
    TAtlasVcsBranchCleanup.Block(mBranches[4], mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None,
    TAtlasVcsBranchCleanup.Block(mBranches[5], mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None,
    TAtlasVcsBranchCleanup.Block(mBranches[2], mRequest));
end;

procedure TAtlasVcsBranchCleanupTests.SvnUnusedBranchIsNotMerged;
var
  mRequest: TAtlasVcsCleanupRequest;
  mBranch: TAtlasVcsBranchStatus;
begin
  Assert.AreEqual('log -q --stop-on-copy -l 2 ^/Kasse/branches/neu@',
    string.Join(' ', TAtlasVcsBranchCleanup.SvnOwnArguments('Kasse/branches/neu')));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.SvnOwnArguments('-x'))));
  Assert.IsFalse(TAtlasVcsBranchCleanup.HasOwnRevisions('-----'#13#10'r57 | marco | 2026-12-01'#13#10'-----'#13#10),
    'nur das Anlegen');
  Assert.IsTrue(TAtlasVcsBranchCleanup.HasOwnRevisions('-----'#10'r61 | mara | 2026-12-02'#10'-----'#10 +
    'r57 | marco | 2026-12-01'#10'-----'#10));
  Assert.IsFalse(TAtlasVcsBranchCleanup.HasOwnRevisions(''));
  mRequest := Request(TAtlasVcsKind.Svn, nil);
  mRequest.Main := 'trunk';
  mRequest.SvnFolder := 'Kasse/branches';
  mBranch := BranchStatus('neu', TAtlasVcsBranchMergeState.Unused);
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(mBranch, mRequest),
    'einzeln gewählt löschbar');
end;

procedure TAtlasVcsBranchCleanupTests.SvnPercentIsUnsafe;
begin
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.UnsafeName, TAtlasVcsBranchCleanup.Block(
    BranchStatus('50%25', TAtlasVcsBranchMergeState.Contained), Request(TAtlasVcsKind.Svn, nil)));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    BranchStatus('50%25', TAtlasVcsBranchMergeState.Contained), Request(TAtlasVcsKind.Git, nil)));
end;

procedure TAtlasVcsBranchCleanupTests.RestoreList;
var
  mRequest: TAtlasVcsCleanupRequest;
  mLines: TArray<string>;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRequest := Request(TAtlasVcsKind.Git, [BranchStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('feature/y', TAtlasVcsBranchMergeState.Unmerged)]);
  mRequest.IncludeRemote := True;
  mLines := TAtlasVcsBranchCleanup.RestoreLines(mRequest);
  Assert.AreEqual(2, Integer(Length(mLines)), 'nur was gelöscht wird');
  Assert.AreEqual('feature/x'#9 + cShaA + #9'git branch feature/x ' + cShaA, mLines[0]);
  Assert.AreEqual('origin/feature/x'#9 + cShaA + #9'git push origin ' + cShaA + ':refs/heads/feature/x',
    mLines[1]);
  mBranch := BranchStatus('KASSE-41', TAtlasVcsBranchMergeState.Contained);
  mBranch.Remote := True;
  mBranch.Tip := '48231';
  mRequest := Request(TAtlasVcsKind.Svn, [mBranch]);
  mRequest.SvnFolder := 'Kasse/branches';
  mLines := TAtlasVcsBranchCleanup.RestoreLines(mRequest);
  Assert.AreEqual('KASSE-41'#9'48231'#9'svn copy "^/Kasse/branches/KASSE-41@48231" "^/Kasse/branches/KASSE-41@" ' +
    '-m "Restore KASSE-41"', mLines[0]);
  mRequest.Branches[0].Peg := '48300';
  Assert.AreEqual('KASSE-41'#9'48231'#9'svn copy "^/Kasse/branches/KASSE-41@48300" "^/Kasse/branches/KASSE-41@" ' +
    '-m "Restore KASSE-41"', TAtlasVcsBranchCleanup.RestoreLines(mRequest)[0], 'Pfad kann jünger sein als r48231');
  // Mit %XX kodierte svn den Ort ein zweites Mal, und cmd hielte %…% für eine Variable.
  mRequest.SvnFolder := 'B%C3%BCro%20neu/branches';
  Assert.AreEqual('KASSE-41'#9'48231'#9'svn copy "^/Büro neu/branches/KASSE-41@48300" ' +
    '"^/Büro neu/branches/KASSE-41@" -m "Restore KASSE-41"', TAtlasVcsBranchCleanup.RestoreLines(mRequest)[0]);
end;

procedure TAtlasVcsBranchCleanupTests.RestoreListQuotesNames;
var
  mRequest: TAtlasVcsCleanupRequest;
  mLines: TArray<string>;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRequest := Request(TAtlasVcsKind.Git, [BranchStatus('x;calc', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('a&b', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('$(calc)', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('%PATH%', TAtlasVcsBranchMergeState.Contained),
    BranchStatus('x'#$201D';calc;#', TAtlasVcsBranchMergeState.Contained)]);
  mRequest.IncludeRemote := True;
  mLines := TAtlasVcsBranchCleanup.RestoreLines(mRequest);
  Assert.AreEqual('x;calc'#9 + cShaA + #9'git branch "x;calc" ' + cShaA, mLines[0]);
  Assert.AreEqual('origin/a&b'#9 + cShaA + #9'git push origin "' + cShaA + ':refs/heads/a&b"', mLines[1]);
  Assert.AreEqual('$(calc)'#9 + cShaA + #9, mLines[2], 'PowerShell und Bash führen es auch in "" aus');
  Assert.AreEqual('%PATH%'#9 + cShaA + #9, mLines[3], 'cmd setzt es auch in "" ein');
  Assert.AreEqual('x'#$201D';calc;#'#9 + cShaA + #9, mLines[4], 'PowerShell beendet den Text auch mit typografischen');
  mBranch := BranchStatus('KASSE-41', TAtlasVcsBranchMergeState.Contained);
  mBranch.Tip := '57';
  mRequest := Request(TAtlasVcsKind.Svn, [mBranch]);
  mRequest.Main := 'trunk';
  mRequest.SvnFolder := 'Kasse/branches';
  Assert.AreEqual('KASSE-41'#9'57'#9'svn copy "^/Kasse/branches/KASSE-41@57" "^/Kasse/branches/KASSE-41@" ' +
    '-m "Restore KASSE-41"', TAtlasVcsBranchCleanup.RestoreLines(mRequest)[0], 'cmd schluckt ^ ohne Zeichen darum');
end;

procedure TAtlasVcsBranchCleanupTests.OwnFilesArguments;
begin
  Assert.AreEqual('diff --name-only main...refs/heads/x --', string.Join(' ',
    TAtlasVcsBranchCleanup.GitOwnFilesArguments('main', BranchStatus('x', TAtlasVcsBranchMergeState.Unknown))));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitOwnFilesArguments('-x', BranchStatus('x',
    TAtlasVcsBranchMergeState.Unknown)))), 'unsichere Basis');
end;

procedure TAtlasVcsBranchCleanupTests.MergeTreeUsesEmptyTreeOfHashFormat;
var
  mArguments: TArray<string>;
begin
  mArguments := TAtlasVcsBranchCleanup.GitMergeTreeArguments('main', BranchStatus('x',
    TAtlasVcsBranchMergeState.Unknown), StringOfChar(Char('a'), 64) + #10);
  Assert.AreEqual('--attr-source=6ef19b41225c5369f1c104d45d8d85efa9b057b53b14b4b9b939dd74decc5321', mArguments[2]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchCleanupTests);

end.
