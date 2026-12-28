unit Atlas.VersionControl.Repository.Merge.Tests;

// Tests des Zusammenführens mit dem Hauptbranch ohne Prozess (#3637): Ziel und Stände, Sperren vor dem Merge,
// Rücknahme eines abgelehnten Merge und was davon übrig bleibt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsMergeTests = class
  public
    [Test]
    procedure TargetPrefersServerBranch;
    [Test]
    procedure TargetFallsBackToLocalMain;
    [Test]
    procedure TargetNamesWhatIsMissing;
    [Test]
    procedure TargetOfOtherBranchIsNotCheckedOut;
    [Test]
    procedure FetchFailureKeepsLastState;
    [Test]
    procedure MergeUsesCheckedCommitAndMessage;
    [Test]
    procedure MergeReportsUpToDate;
    [Test]
    procedure ChangesAndOpenMergeBlock;
    [Test]
    procedure MovedBranchIsNotMerged;
    [Test]
    procedure SwitchBeforeMergeStopsIt;
    [Test]
    procedure RejectedMergeIsTakenBack;
    [Test]
    procedure UnfinishedMergeIsReported;
    [Test]
    procedure LeftoversOfRejectedMergeAreReported;
    [Test]
    procedure NewUntrackedFileOfMainIsLeftover;
    [Test]
    procedure MergeOfSomeoneElseIsKept;
    [Test]
    procedure TimeoutAfterCommitIsMerged;
    [Test]
    procedure ForeignCommitIsNotMerged;
    [Test]
    procedure SwitchedBranchIsNotMerged;
    [Test]
    procedure DoneWithoutCommitIsNotUpToDate;
    /// <summary>Ein Branch, den es nur am Server gibt, hat dessen Stand.</summary>
    [Test]
    procedure TargetOfRemoteOnlyBranchReadsServerState;
    /// <summary>Ohne fertiges Ziel und ohne lesbare Änderungen danach wird nie „wie vorher“ gemeldet.</summary>
    [Test]
    procedure UnknownStateIsNeverHarmless;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Merge;

type
  /// <summary>Ersatz für ein Git-Repository: Refs als Liste „Ref=Commit“, merge und merge --abort ändern den Stand.
  /// </summary>
  TFakeGit = class(TInterfacedObject, IAtlasVersionControl, IAtlasVcsBranching, IAtlasVcsIncoming)
  public
    FBranch: string;
    FHead: string;
    FRefs: TArray<string>;
    FChanges: TArray<TAtlasVcsChange>;
    /// <summary>Commit nach merge; '' = Git lehnt ab.</summary>
    FMerged: string;
    /// <summary>Der abgelehnte Merge bleibt offen (MERGE_HEAD), bis merge --abort ihn zurücknimmt.</summary>
    FLeavesOpen: Boolean;
    FOpen: Boolean;
    /// <summary>Commit in MERGE_HEAD, solange FOpen gilt.</summary>
    FMergeHead: string;
    FAbortFails: Boolean;
    /// <summary>Änderungen, die der Versuch zu merge in der Arbeitskopie zurücklässt.</summary>
    FLeaves: TArray<TAtlasVcsChange>;
    /// <summary>merge meldet einen Fehler, obwohl FMerged gilt (Zeitlimit nach dem Commit).</summary>
    FReportsFailure: Boolean;
    /// <summary>Branch, den jemand während merge auscheckt; '' = keiner.</summary>
    FSwitchesTo: string;
    /// <summary>Enthält der neue Stand den Hauptbranch (merge-base --is-ancestor)?</summary>
    FContainsMain: Boolean;
    /// <summary>Dateien, die es im Hauptbranch (Commit bbbb) gibt.</summary>
    FInMain: TArray<string>;
    /// <summary>Branch, den jemand auscheckt, während Changes läuft; '' = keiner.</summary>
    FSwitchesOnChanges: string;
    /// <summary>Changes scheitert, sobald merge gelaufen ist.</summary>
    FUnreadableAfterMerge: Boolean;
    FFetchOutcome: TAtlasVcsOutcome;
    FSteps: TArray<string>;
    constructor Create;
    function RefOf(const AName: string): string;
    /// <summary>Schritt merge nach den Feldern oben.</summary>
    function RunMerge: TAtlasVcsOutcome;
    function Kind: TAtlasVcsKind;
    function WorkingCopy: TAtlasVcsWorkingCopy;
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    function ChangeMarker: string;
    function BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome; overload;
    function BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AExists: Boolean): TAtlasVcsOutcome; overload;
    function RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
    function ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
    function HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
    function RepositoryPath(out APath: string): TAtlasVcsOutcome;
    function RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
    function SwitchBranch(const AName: string): TAtlasVcsOutcome; overload;
    function SwitchBranch(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
      overload;
    function HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
    function Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
    function Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
      out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
    function Fetch(const ARemote: string): TAtlasVcsOutcome;
  end;

{ TFakeGit }

constructor TFakeGit.Create;
begin
  inherited Create;
  FBranch := 'feature/x';
  FHead := 'aaaa';
  FMerged := 'cccc';
  FMergeHead := 'bbbb';
  FContainsMain := True;
  FFetchOutcome := TAtlasVcsOutcome.Ok;
  FRefs := TArray<string>.Create('refs/heads/feature/x=aaaa', 'refs/heads/main=b000', 'refs/remotes/origin/main=bbbb');
end;

function TFakeGit.RefOf(const AName: string): string;
var
  mRef: string;
begin
  Result := '';
  for mRef in FRefs do
  begin
    if StartsStr(AName + '=', mRef) then
    begin
      Result := Copy(mRef, Length(AName) + 2, MaxInt);
    end;
  end;
end;

function TFakeGit.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TFakeGit.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := 'C:\Repo';
end;

function TFakeGit.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  AHead.Branch := FBranch;
  AHead.Detached := FBranch = '';
  AHead.Revision := FHead;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := FChanges;
  if FSwitchesOnChanges <> '' then
  begin
    FBranch := FSwitchesOnChanges;
  end;
  Result := TAtlasVcsOutcome.Ok;
  if FUnreadableAfterMerge and (FSteps <> nil) then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TFakeGit.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  Result := TAtlasVcsOutcome.Failed;
  if (ARevision = 'bbbb') and MatchStr(AFileName, FInMain) then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TFakeGit.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeGit.ChangeMarker: string;
begin
  Result := FHead;
end;

function TFakeGit.BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := RefOf('refs/heads/' + AName) <> '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
  out AExists: Boolean): TAtlasVcsOutcome;
begin
  Result := BranchExists(AName, AExists);
end;

function TFakeGit.RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
begin
  AExists := RefOf('refs/remotes/origin/' + AName) <> '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
begin
  ARevision := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
begin
  AHas := False;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.RepositoryPath(out APath: string): TAtlasVcsOutcome;
begin
  APath := '';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFakeGit.RunMerge: TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Failed;
  FChanges := FChanges + FLeaves;
  if FSwitchesTo <> '' then
  begin
    FBranch := FSwitchesTo;
  end;
  if FMerged = '' then
  begin
    FOpen := FLeavesOpen;
    Exit;
  end;
  FHead := FMerged;
  if not FReportsFailure then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TFakeGit.RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
var
  mStep: string;
begin
  mStep := string.Join(' ', AStep.Arguments);
  FSteps := FSteps + [mStep];
  Result := TAtlasVcsOutcome.Failed;
  if StartsStr('merge-base --is-ancestor bbbb ', mStep) then
  begin
    if FContainsMain then
    begin
      Result := TAtlasVcsOutcome.Ok;
    end;
  end
  else if mStep <> 'merge --abort' then
  begin
    Result := RunMerge;
  end
  else if FOpen and not FAbortFails then
  begin
    FOpen := False;
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

function TFakeGit.SwitchBranch(const AName: string): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeGit.SwitchBranch(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeGit.HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
begin
  AHooks := '';
  AGitDir := '';
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeGit.Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
begin
  ARevision := RefOf(ARef);
  if (ARef = 'MERGE_HEAD') and FOpen then
  begin
    ARevision := FMergeHead;
  end;
  Result := TAtlasVcsOutcome.Ok;
  if ARevision = '' then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TFakeGit.Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
  out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
begin
  ACommits := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TFakeGit.Fetch(const ARemote: string): TAtlasVcsOutcome;
begin
  FSteps := FSteps + ['fetch ' + ARemote];
  Result := FFetchOutcome;
end;

/// <summary>Ziel mit den üblichen Kandidaten für den ausgecheckten Branch, ohne Abruf.</summary>
function TargetOf(const AVcs: IAtlasVersionControl): TAtlasVcsMergeTarget;
begin
  Result := TAtlasVcsMerge.TargetOf(AVcs, '', TArray<string>.Create('main', 'master'), False);
end;

function Change(AKind: TAtlasVcsChangeKind): TArray<TAtlasVcsChange>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TAtlasVcsChange);
  Result[0].Path := 'C:\Repo\a.pas';
  Result[0].Kind := AKind;
end;

{ TAtlasVcsMergeTests }

procedure TAtlasVcsMergeTests.TargetPrefersServerBranch;
var
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mGit := TFakeGit.Create;
  mTarget := TargetOf(mGit);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.AreEqual('origin/main', mTarget.Name);
  Assert.AreEqual('refs/remotes/origin/main', mTarget.Ref);
  Assert.AreEqual('bbbb', mTarget.Revision);
  Assert.AreEqual('feature/x', mTarget.Branch);
  Assert.AreEqual('aaaa', mTarget.Head);
  Assert.AreEqual('C:\Repo', mTarget.Root);
  Assert.IsTrue(mTarget.CheckedOut);
  Assert.IsFalse(mTarget.Stale);
end;

procedure TAtlasVcsMergeTests.TargetFallsBackToLocalMain;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FRefs := TArray<string>.Create('refs/heads/master=b000');
  mTarget := TargetOf(mGit);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.AreEqual('master', mTarget.Name);
  Assert.AreEqual('refs/heads/master', mTarget.Ref);
  Assert.AreEqual('b000', mTarget.Revision);
end;

procedure TAtlasVcsMergeTests.TargetNamesWhatIsMissing;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.NoWorkingCopy, TargetOf(nil).State);
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FBranch := '';
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Detached, TargetOf(mGit).State);
  mFake.FBranch := 'main';
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.OnMainBranch, TargetOf(mGit).State);
  mFake.FBranch := 'feature/x';
  mFake.FRefs := TArray<string>.Create('refs/heads/feature/x=aaaa');
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.NoMainBranch, TargetOf(mGit).State);
end;

procedure TAtlasVcsMergeTests.TargetOfOtherBranchIsNotCheckedOut;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FRefs := mFake.FRefs + ['refs/heads/feature/y=dddd'];
  mTarget := TAtlasVcsMerge.TargetOf(mGit, 'feature/y', TArray<string>.Create('main'), False);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.AreEqual('feature/y', mTarget.Branch);
  Assert.AreEqual('dddd', mTarget.Head);
  Assert.IsFalse(mTarget.CheckedOut);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, mTarget),
    'nicht ausgecheckt: nie zusammenführen');
  Assert.AreEqual(0, Integer(Length(mFake.FSteps)));
  mTarget := TAtlasVcsMerge.TargetOf(mGit, 'feature/fehlt', TArray<string>.Create('main'), False);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Failed, mTarget.State);
end;

procedure TAtlasVcsMergeTests.FetchFailureKeepsLastState;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FFetchOutcome := TAtlasVcsOutcome.LoginNeeded;
  mTarget := TAtlasVcsMerge.TargetOf(mGit, '', TArray<string>.Create('main'), True);
  Assert.AreEqual('fetch origin', mFake.FSteps[0]);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.IsTrue(mTarget.Stale);
  mFake.FFetchOutcome := TAtlasVcsOutcome.Ok;
  Assert.IsFalse(TAtlasVcsMerge.TargetOf(mGit, '', TArray<string>.Create('main'), True).Stale);
end;

procedure TAtlasVcsMergeTests.MergeUsesCheckedCommitAndMessage;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  // Unversionierte Dateien stören nicht.
  mFake.FChanges := Change(TAtlasVcsChangeKind.Untracked);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Merged, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  // Der geprüfte Commit, nicht der Ref: Ein Abruf dazwischen brächte sonst Ungeprüftes mit. --commit und
  // --no-squash gelten auch gegen branch.<Name>.mergeOptions.
  Assert.AreEqual('merge --ff --commit --no-squash --no-edit --quiet -m Merge remote-tracking branch ' +
    '''origin/main'' into feature/x bbbb', mFake.FSteps[0]);
end;

procedure TAtlasVcsMergeTests.MergeReportsUpToDate;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FMerged := 'aaaa';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.UpToDate, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

procedure TAtlasVcsMergeTests.ChangesAndOpenMergeBlock;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FChanges := Change(TAtlasVcsChangeKind.Modified);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.LocalChanges,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  // Ein fremder, schon aufgelöster Merge hat keine Änderungen mehr: nie abbrechen.
  mFake.FChanges := nil;
  mFake.FOpen := True;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.LocalChanges,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.AreEqual(0, Integer(Length(mFake.FSteps)));
  Assert.IsTrue(mFake.FOpen);
end;

procedure TAtlasVcsMergeTests.MovedBranchIsNotMerged;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mTarget := TargetOf(mGit);
  mFake.FHead := 'eeee';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, mTarget));
  mFake.FHead := 'aaaa';
  mFake.FRefs := TArray<string>.Create('refs/remotes/origin/main=ffff');
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, mTarget));
  Assert.AreEqual(0, Integer(Length(mFake.FSteps)));
end;

procedure TAtlasVcsMergeTests.SwitchBeforeMergeStopsIt;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FSwitchesOnChanges := 'main';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.AreEqual(0, Integer(Length(mFake.FSteps)), 'Branch und Commits zuletzt prüfen, direkt vor merge');
end;

procedure TAtlasVcsMergeTests.RejectedMergeIsTakenBack;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FMerged := '';
  mFake.FLeavesOpen := True;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.AreEqual('merge --abort', mFake.FSteps[1]);
  Assert.IsFalse(mFake.FOpen);
  // Gar nicht erst begonnen (unversionierte Datei im Weg): nichts zurückzunehmen.
  mFake.FSteps := nil;
  mFake.FLeavesOpen := False;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.AreEqual(1, Integer(Length(mFake.FSteps)));
end;

procedure TAtlasVcsMergeTests.UnfinishedMergeIsReported;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FMerged := '';
  mFake.FLeavesOpen := True;
  mFake.FAbortFails := True;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Unfinished,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

procedure TAtlasVcsMergeTests.LeftoversOfRejectedMergeAreReported;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FMerged := '';
  // Vorspulen mittendrin gescheitert (gesperrte Datei, Filter): kein MERGE_HEAD, aber schon geänderte Dateien.
  mFake.FLeaves := Change(TAtlasVcsChangeKind.Modified);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Unfinished,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)), 'nie „wie vorher“ mit halben Änderungen');
  Assert.AreEqual(1, Integer(Length(mFake.FSteps)), 'ohne offenen Merge gibt es nichts abzubrechen');
end;

procedure TAtlasVcsMergeTests.NewUntrackedFileOfMainIsLeftover;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FMerged := '';
  mFake.FChanges := Change(TAtlasVcsChangeKind.Untracked);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)),
    'die unversionierte Datei gab es schon');
  mFake.FLeaves := Change(TAtlasVcsChangeKind.Untracked);
  mFake.FLeaves[0].Path := 'C:\Repo\hook.log';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Rejected, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)),
    'die neue Datei stammt nicht aus dem Hauptbranch, z. B. aus einem Hook');
  // Eine Datei des Hauptbranches, die der Versuch schon geschrieben hat, ist noch unversioniert.
  mFake.FLeaves[0].Path := 'C:\Repo\b.pas';
  mFake.FInMain := TArray<string>.Create('C:\Repo\b.pas');
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Unfinished,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

procedure TAtlasVcsMergeTests.MergeOfSomeoneElseIsKept;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  // Zwischen Prüfung und Aufruf hat jemand auf der Konsole einen anderen Merge begonnen.
  mFake.FMerged := '';
  mFake.FLeavesOpen := True;
  mFake.FMergeHead := 'ffff';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.LocalChanges,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.IsTrue(mFake.FOpen, 'fremden Merge nie abbrechen');
  Assert.AreEqual(1, Integer(Length(mFake.FSteps)));
end;

procedure TAtlasVcsMergeTests.TimeoutAfterCommitIsMerged;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FReportsFailure := True;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Merged, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

procedure TAtlasVcsMergeTests.ForeignCommitIsNotMerged;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  // Git lehnt ab, weil gerade jemand anders eincheckt: ein neuer Commit, aber ohne den Hauptbranch.
  mFake.FReportsFailure := True;
  mFake.FContainsMain := False;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
  Assert.AreEqual('merge-base --is-ancestor bbbb HEAD', mFake.FSteps[1]);
end;

procedure TAtlasVcsMergeTests.SwitchedBranchIsNotMerged;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FSwitchesTo := 'main';
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMerge.Run(mGit, TargetOf(mGit)),
    'nie einen Merge melden, der in einem anderen Branch steht');
end;

procedure TAtlasVcsMergeTests.DoneWithoutCommitIsNotUpToDate;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  // Git meldet Erfolg, hat aber nur die Arbeitskopie geändert (wie mit --squash).
  mFake.FMerged := 'aaaa';
  mFake.FLeaves := Change(TAtlasVcsChangeKind.Added);
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Unfinished,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

procedure TAtlasVcsMergeTests.TargetOfRemoteOnlyBranchReadsServerState;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mFake.FRefs := mFake.FRefs + ['refs/remotes/origin/feature/z=dddd'];
  mTarget := TAtlasVcsMerge.TargetOf(mGit, 'origin/feature/z', TArray<string>.Create('main'), False);
  Assert.AreEqual<TAtlasVcsMergeState>(TAtlasVcsMergeState.Ready, mTarget.State);
  Assert.AreEqual('dddd', mTarget.Head);
  Assert.IsFalse(mTarget.CheckedOut);
end;

procedure TAtlasVcsMergeTests.UnknownStateIsNeverHarmless;
var
  mFake: TFakeGit;
  mGit: IAtlasVersionControl;
  mTarget: TAtlasVcsMergeTarget;
begin
  mFake := TFakeGit.Create;
  mGit := mFake;
  mTarget := TargetOf(mGit);
  mTarget.State := TAtlasVcsMergeState.NoMainBranch;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Failed, TAtlasVcsMerge.Run(mGit, mTarget));
  Assert.AreEqual(0, Integer(Length(mFake.FSteps)), 'nichts gestartet');
  mFake.FMerged := '';
  mFake.FUnreadableAfterMerge := True;
  Assert.AreEqual<TAtlasVcsMergeOutcome>(TAtlasVcsMergeOutcome.Unfinished,
    TAtlasVcsMerge.Run(mGit, TargetOf(mGit)));
end;

end.
