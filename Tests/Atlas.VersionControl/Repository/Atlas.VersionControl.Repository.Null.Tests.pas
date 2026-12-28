unit Atlas.VersionControl.Repository.Null.Tests;

// Tests der leeren Umsetzung (#571, #3990): Jeder Aufruf aller angebotenen Schnittstellen kehrt ohne Prozess mit dem
// Grund aus dem Konstruktor zurück und leert die Ausgaben (Abstand -1).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsNullTests = class
  public
    /// <summary>IAtlasVersionControl: keine Arbeitskopie, kein Stand, keine Marke.</summary>
    [Test]
    procedure BaseAnswersTheReason;
    /// <summary>IAtlasVcsLocalWork, IAtlasVcsIncoming und IAtlasVcsUpdate.</summary>
    [Test]
    procedure LocalWorkAndIncomingAnswerTheReason;
    /// <summary>IAtlasVcsBranching, auch mit SVN-Optionen.</summary>
    [Test]
    procedure BranchingAnswersTheReason;
    /// <summary>IAtlasVcsLineHistory und IAtlasVcsHistory.</summary>
    [Test]
    procedure HistoryAnswersTheReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Null;

{ TAtlasVcsNullTests }

procedure TAtlasVcsNullTests.BaseAnswersTheReason;
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
  mChanges: TArray<TAtlasVcsChange>;
  mContent: TBytes;
  mLines: TArray<TAtlasVcsBlameLine>;
  mMarker: string;
begin
  mVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Failed);
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.None, mVcs.Kind);
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.None, mVcs.WorkingCopy.Kind);
  Assert.AreEqual('', mVcs.WorkingCopy.Root);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mVcs.Head(mHead));
  Assert.AreEqual('', mHead.Branch + mHead.Revision);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mVcs.Changes(mChanges));
  Assert.AreEqual(0, Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mVcs.FileAt('A.pas', '', mContent));
  Assert.AreEqual(0, Integer(Length(mContent)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mVcs.Blame('A.pas', mLines));
  Assert.AreEqual(0, Integer(Length(mLines)));
  mMarker := 'alt';
  mMarker := mVcs.ChangeMarker;
  Assert.AreEqual('', mMarker);
end;

procedure TAtlasVcsNullTests.LocalWorkAndIncomingAnswerTheReason;
var
  mLocal: IAtlasVcsLocalWork;
  mIncoming: IAtlasVcsIncoming;
  mUpdate: IAtlasVcsUpdate;
  mBranches: TArray<TAtlasVcsBranch>;
  mStashes: TArray<TAtlasVcsStash>;
  mNames: TArray<string>;
  mCommits: TArray<TAtlasVcsCommit>;
  mChanges: TArray<TAtlasVcsChange>;
  mIncomingCommits: TArray<TAtlasVcsIncomingCommit>;
  mRevision: string;
begin
  mLocal := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.ToolMissing);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.Branches(mBranches));
  Assert.AreEqual(0, Integer(Length(mBranches)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.Stashes(mStashes));
  Assert.AreEqual(0, Integer(Length(mStashes)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.Remotes(mNames));
  Assert.AreEqual(0, Integer(Length(mNames)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.Outgoing('main', 'origin/main', 5, mCommits));
  Assert.AreEqual(0, Integer(Length(mCommits)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.ChangesIn('abc1234', mChanges));
  Assert.AreEqual(0, Integer(Length(mChanges)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mLocal.Push('main', 'origin', 'main', True));
  Assert.IsTrue(Supports(mLocal, IAtlasVcsIncoming, mIncoming));
  mRevision := 'alt';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mIncoming.Resolve('main', mRevision));
  Assert.AreEqual('', mRevision);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing,
    mIncoming.Incoming('origin/main', ['x'], 5, mIncomingCommits));
  Assert.AreEqual(0, Integer(Length(mIncomingCommits)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mIncoming.Fetch('origin'));
  Assert.IsTrue(Supports(mLocal, IAtlasVcsUpdate, mUpdate));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mUpdate.Pull);
end;

procedure TAtlasVcsNullTests.BranchingAnswersTheReason;
var
  mBranching: IAtlasVcsBranching;
  mExists, mHas: Boolean;
  mText, mGitDir: string;
begin
  mBranching := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
  mExists := True;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.BranchExists('feature/x', mExists));
  Assert.IsFalse(mExists);
  mExists := True;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled,
    mBranching.BranchExists('feature/x', TAtlasVcsSvnBranchOptions.Default, mExists));
  Assert.IsFalse(mExists);
  mExists := True;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.RemoteBranchExists('feature/x', mExists));
  Assert.IsFalse(mExists);
  mText := 'alt';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.ServerRevision('^/trunk', mText));
  Assert.AreEqual('', mText);
  mHas := True;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.HasExternals(mHas));
  Assert.IsFalse(mHas);
  mText := 'alt';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.RepositoryPath(mText));
  Assert.AreEqual('', mText);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled,
    mBranching.RunStep(TAtlasVcsBranchStep.Make(['branch', 'x'], False, False)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.SwitchBranch('feature/x'));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled,
    mBranching.SwitchBranch('feature/x', TAtlasVcsSvnBranchOptions.Default));
  mText := 'alt';
  mGitDir := 'alt';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mBranching.HookFolders(mText, mGitDir));
  Assert.AreEqual('', mText + mGitDir);
end;

procedure TAtlasVcsNullTests.HistoryAnswersTheReason;
var
  mLineHistory: IAtlasVcsLineHistory;
  mHistory: IAtlasVcsHistory;
  mMessages: TArray<TAtlasVcsRevisionMessage>;
  mLineCommits: TArray<TAtlasVcsLineCommit>;
  mEntries: TArray<TAtlasVcsLogEntry>;
  mRefs: TArray<TAtlasVcsRef>;
  mContent: TBytes;
  mAhead, mBehind: Integer;
begin
  mLineHistory := TAtlasNullVersionControl.Create;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy,
    mLineHistory.Messages('A.pas', ['abc1234'], mMessages));
  Assert.AreEqual(0, Integer(Length(mMessages)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy,
    mLineHistory.LineHistory('A.pas', 1, 2, 5, mLineCommits));
  Assert.AreEqual(0, Integer(Length(mLineCommits)));
  Assert.IsTrue(Supports(mLineHistory, IAtlasVcsHistory, mHistory));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy, mHistory.SearchLog('ATL-1', 10, mEntries));
  Assert.AreEqual(0, Integer(Length(mEntries)));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy,
    mHistory.AllBranches(TAtlasVcsSvnBranchOptions.Default, mRefs));
  Assert.AreEqual(0, Integer(Length(mRefs)));
  mAhead := 3;
  mBehind := 4;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy,
    mHistory.Distance('feature/x', 'main', TAtlasVcsSvnBranchOptions.Default, mAhead, mBehind));
  Assert.AreEqual(-1, mAhead);
  Assert.AreEqual(-1, mBehind);
  mContent := TBytes.Create(1);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy,
    mHistory.ContentOf('abc1234', Default(TAtlasVcsLogFile), True, mContent));
  Assert.AreEqual(0, Integer(Length(mContent)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsNullTests);

end.
