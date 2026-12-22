unit Atlas.VersionControl.Repository.BranchCleanup.Tests;

// Branch-Übersicht mit Aufräumen gemergter Branches (#2586) ohne Prozesse: Git-Branches mit Spitze, Upstream
// „gone“ und aktuellem Branch aus aufgezeichneten Ausgaben von for-each-ref, Worktrees aus worktree list
// --porcelain, „gleichwertig enthalten“ über merge-tree (Squash- und Rebase-Merge), SVN-Ablageort aus
// vcs.branch.svn.location samt {projektwurzel}, mergeinfo leer und nicht leer, Sperren und Vorauswahl,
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
    /// <summary>Vorausgewählt nur ganz enthaltene Branches, nie gleichwertige oder ungemergte.</summary>
    [Test]
    procedure PreselectsOnlyContained;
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
    /// <summary>SVN: Externals auf einem Branch zählen wie Worktrees, die eigene Wurzel nicht.</summary>
    [Test]
    procedure WorkingCopiesMarkSvnBranches;
    /// <summary>Wiederherstellungsliste: Branch, letzte Spitze und Befehl zum Wiederherstellen.</summary>
    [Test]
    procedure RestoreList;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.WorkingCopies,
  Atlas.Tests.Files;

const
  cShaA = '1111111111111111111111111111111111111111';
  cShaB = '2222222222222222222222222222222222222222';
  cTree = '3333333333333333333333333333333333333333';

function Root: string;
begin
  Result := TTestData.ProjectRoot('Kasse');
end;

function RefLine(const ARef, ASha, AHead, ATrack: string): string;
begin
  Result := ARef + #0 + ASha + #0 + '1700000000' + #0 + ATrack + #0 + AHead + #0 + 'Mara Lang' + #10;
end;

function Status(const AName: string; AState: TAtlasVcsBranchMergeState): TAtlasVcsBranchStatus;
begin
  Result := Default(TAtlasVcsBranchStatus);
  Result.Name := AName;
  Result.LocalName := AName;
  Result.Tip := cShaA;
  Result.Ahead := -1;
  Result.Behind := -1;
  Result.State := AState;
  Result.InHead := AState = TAtlasVcsBranchMergeState.Contained;
end;

function RemoteStatus(const AName: string; AState: TAtlasVcsBranchMergeState): TAtlasVcsBranchStatus;
begin
  Result := Status('origin/' + AName, AState);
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
    RefLine('refs/heads/main', cShaA, ' ', '') +
    RefLine('refs/heads/feature/x', cShaB, '*', 'ahead 2') +
    RefLine('refs/heads/fix/alt', cShaA, ' ', 'gone') +
    RefLine('refs/remotes/origin/HEAD', cShaA, ' ', '') +
    RefLine('refs/remotes/origin/feature/x', cShaB, ' ', '') +
    RefLine('refs/tags/v1', cShaA, ' ', ''));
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
  mList := [Status('main', TAtlasVcsBranchMergeState.Contained), Status('kasse-38',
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
  Assert.AreEqual('merge-tree --write-tree --no-messages main refs/heads/x',
    string.Join(' ', TAtlasVcsBranchCleanup.GitMergeTreeArguments('main', Status('x',
    TAtlasVcsBranchMergeState.Unknown))));
  Assert.AreEqual('rev-parse --verify --quiet main^{tree}',
    string.Join(' ', TAtlasVcsBranchCleanup.GitBaseTreeArguments('main')));
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitDistanceArguments('--all',
    Status('x', TAtlasVcsBranchMergeState.Unknown)))), 'Basis als Option');
  Assert.AreEqual(0, Integer(Length(TAtlasVcsBranchCleanup.GitMergeTreeArguments('main',
    Status('-x', TAtlasVcsBranchMergeState.Unknown)))), 'Branch als Option');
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
  mBranch := Status('feature/x', TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  mBranch.Current := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Current, TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  mBranch.Current := False;
  mBranch.Worktree := Root;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Worktree,
    TAtlasVcsBranchCleanup.Block(mBranch, mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('main', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Unmerged, TAtlasVcsBranchCleanup.Block(
    Status('x', TAtlasVcsBranchMergeState.Unmerged), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Unknown, TAtlasVcsBranchCleanup.Block(
    Status('x', TAtlasVcsBranchMergeState.Unknown), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Equivalent, TAtlasVcsBranchCleanup.Block(
    Status('x', TAtlasVcsBranchMergeState.Equivalent), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.RemoteNotIncluded, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('x', TAtlasVcsBranchMergeState.Contained), mRequest));
  mRequest.IncludeRemote := True;
  mRequest.ConfirmEquivalent := True;
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('x', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    Status('x', TAtlasVcsBranchMergeState.Equivalent), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.UnsafeName, TAtlasVcsBranchCleanup.Block(
    Status('-x', TAtlasVcsBranchMergeState.Contained), mRequest));
end;

procedure TAtlasVcsBranchCleanupTests.PreselectsOnlyContained;
var
  mRequest: TAtlasVcsCleanupRequest;
  mGone: TAtlasVcsBranchStatus;
begin
  mRequest := Request(TAtlasVcsKind.Git, nil);
  mRequest.IncludeRemote := True;
  mRequest.ConfirmEquivalent := True;
  Assert.IsTrue(TAtlasVcsBranchCleanup.Preselected(Status('x', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.IsFalse(TAtlasVcsBranchCleanup.Preselected(Status('x', TAtlasVcsBranchMergeState.Equivalent), mRequest),
    'gleichwertig: nie vorausgewählt');
  mGone := Status('x', TAtlasVcsBranchMergeState.Unmerged);
  mGone.Gone := True;
  Assert.IsFalse(TAtlasVcsBranchCleanup.Preselected(mGone, mRequest), 'Upstream gone allein reicht nicht');
  Assert.IsFalse(TAtlasVcsBranchCleanup.Preselected(Status('main', TAtlasVcsBranchMergeState.Contained), mRequest));
end;

procedure TAtlasVcsBranchCleanupTests.GitDeleteSteps;
var
  mRequest: TAtlasVcsCleanupRequest;
  mSteps: TArray<TAtlasVcsBranchStep>;
begin
  mRequest := Request(TAtlasVcsKind.Git, [Status('feature/x', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    Status('feature/y', TAtlasVcsBranchMergeState.Unmerged)]);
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
  mRequest := Request(TAtlasVcsKind.Git, [Status('squash', TAtlasVcsBranchMergeState.Equivalent)]);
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
  mBranches := [Status('alt', TAtlasVcsBranchMergeState.Contained), Status('neu', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('alt', TAtlasVcsBranchMergeState.Contained)];
  mBranches[0].InHead := False;
  mBranches[1].InHead := False;
  mBranches[2].InHead := False;
  TAtlasVcsBranchCleanup.ApplyInHead(mBranches, 'refs/heads/alt'#10'refs/heads/feature'#10);
  Assert.IsTrue(mBranches[0].InHead);
  Assert.IsFalse(mBranches[1].InHead);
  Assert.IsFalse(mBranches[2].InHead, 'nur lokale');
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
  mBranch := Status('KASSE-41', TAtlasVcsBranchMergeState.Contained);
  mBranch.Remote := True;
  mBranch.Tip := '48231';
  mRequest := Request(TAtlasVcsKind.Svn, [mBranch, Status('KASSE-44', TAtlasVcsBranchMergeState.Unmerged)]);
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
    Status('release/1.8', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.IsFalse(TAtlasVcsBranchCleanup.Preselected(Status('release/1.8', TAtlasVcsBranchMergeState.Contained),
    mRequest));
  mRequest.Base := 'origin/dev';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    RemoteStatus('dev', TAtlasVcsBranchMergeState.Contained), mRequest));
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.None, TAtlasVcsBranchCleanup.Block(
    Status('dev', TAtlasVcsBranchMergeState.Contained), mRequest), 'lokal in origin/dev enthalten');
  mRequest := Request(TAtlasVcsKind.Svn, nil);
  mRequest.Main := 'trunk';
  mRequest.SvnFolder := 'Kasse/branches';
  mRequest.Base := '^/Kasse/branches/release-2';
  Assert.AreEqual<TAtlasVcsCleanupBlock>(TAtlasVcsCleanupBlock.Main, TAtlasVcsBranchCleanup.Block(
    Status('release-2', TAtlasVcsBranchMergeState.Contained), mRequest), 'SVN: Pfad der Basis');
end;

procedure TAtlasVcsBranchCleanupTests.WorkingCopiesMarkSvnBranches;
var
  mBranches: TArray<TAtlasVcsBranchStatus>;
  mRows: TArray<TAtlasVcsWorkingCopyRow>;
begin
  mBranches := [Status('KASSE-41', TAtlasVcsBranchMergeState.Contained),
    Status('KASSE-44', TAtlasVcsBranchMergeState.Contained), Status('KASSE-4', TAtlasVcsBranchMergeState.Contained)];
  SetLength(mRows, 3);
  mRows[0] := TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.Main, Root, '');
  mRows[0].RepositoryPath := 'Kasse/branches/KASSE-44';
  mRows[1] := TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.External, Root, 'Libs/Druck');
  mRows[1].RepositoryPath := 'Kasse/branches/KASSE-41/Druck';
  mRows[2] := TAtlasVcsWorkingCopyRow.Make(TAtlasVcsWorkingCopyKind.External, Root, 'Libs/Basis');
  mRows[2].RepositoryPath := 'Basis/branches/KASSE-4';
  TAtlasVcsBranchCleanup.ApplyWorkingCopies(mBranches, 'Kasse/branches', mRows);
  Assert.AreEqual(mRows[1].Folder, mBranches[0].Worktree);
  Assert.AreEqual('', mBranches[1].Worktree, 'eigene Wurzel');
  Assert.AreEqual('', mBranches[2].Worktree, 'anderer Ort');
end;

procedure TAtlasVcsBranchCleanupTests.RestoreList;
var
  mRequest: TAtlasVcsCleanupRequest;
  mLines: TArray<string>;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRequest := Request(TAtlasVcsKind.Git, [Status('feature/x', TAtlasVcsBranchMergeState.Contained),
    RemoteStatus('feature/x', TAtlasVcsBranchMergeState.Contained),
    Status('feature/y', TAtlasVcsBranchMergeState.Unmerged)]);
  mRequest.IncludeRemote := True;
  mLines := TAtlasVcsBranchCleanup.RestoreLines(mRequest);
  Assert.AreEqual(2, Integer(Length(mLines)), 'nur was gelöscht wird');
  Assert.AreEqual('feature/x'#9 + cShaA + #9'git branch feature/x ' + cShaA, mLines[0]);
  Assert.AreEqual('origin/feature/x'#9 + cShaA + #9'git push origin ' + cShaA + ':refs/heads/feature/x',
    mLines[1]);
  mBranch := Status('KASSE-41', TAtlasVcsBranchMergeState.Contained);
  mBranch.Remote := True;
  mBranch.Tip := '48231';
  mRequest := Request(TAtlasVcsKind.Svn, [mBranch]);
  mRequest.SvnFolder := 'Kasse/branches';
  mLines := TAtlasVcsBranchCleanup.RestoreLines(mRequest);
  Assert.AreEqual('KASSE-41'#9'48231'#9'svn copy ^/Kasse/branches/KASSE-41@48231 ^/Kasse/branches/KASSE-41@ ' +
    '-m "Restore KASSE-41"', mLines[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchCleanupTests);

end.
