unit Adapters.Mcp.BreakingCommit.Tests;

// Tests des Adapters von find_breaking_commit (#3932): Anfrage an TBreakingCommits, Antwort als Text oder JSON,
// Fehler des Laufs, Host mit Git und eigenem Worktree-Ordner je Lauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpBreakingCommitAdapterTests = class
  public
    /// <summary>Ordner, Stände und dryRun kommen beim Host an; JSON auf Wunsch.</summary>
    [Test]
    procedure PassesQueryAndAnswersJson;
    /// <summary>Ohne Git-Repository: Fehler mit Grund im Text.</summary>
    [Test]
    procedure ReportsFailure;
    /// <summary>GitHost: Git durchgereicht, je Lauf ein neuer Ordner im temporären Verzeichnis, keine Probe.
    /// </summary>
    [Test]
    procedure GitHostGivesFreshWorktreeFolders;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Mcp.Contract.BreakingCommit,
  Core.CheckCi,
  Core.BreakingCommit,
  Adapters.Mcp.BreakingCommit;

function Git(const ACalls: TFunc<string, Boolean>): TCheckCiGit;
begin
  Result :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      mCall := string.Join(' ', AArgs);
      AOutput := '';
      if mCall = 'rev-parse --show-toplevel' then
        AOutput := '/repo'
      else if mCall.StartsWith('log --first-parent --reverse') then
        AOutput := 'c1'#9'Eins (#7)'#10
      else if mCall.StartsWith('log --first-parent --format=%H') then
        AOutput := 'c1'#10;
      Result := ACalls(ARoot + '|' + mCall);
    end;
end;

procedure TMcpBreakingCommitAdapterTests.PassesQueryAndAnswersJson;
var
  mCalls: TArray<string>;
  mQuery: TMcpBreakingCommitQuery;
  mFailed: Boolean;
  mJson: TJSONValue;
begin
  mCalls := nil;
  mQuery := Default(TMcpBreakingCommitQuery);
  mQuery.Root := 'Ordner';
  mQuery.Tests := ['U.F.M'];
  mQuery.Good := 'v1';
  mQuery.Bad := 'main';
  mQuery.DryRun := True;
  mQuery.Json := True;
  mJson := TJSONObject.ParseJSONValue(TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(Git(
    function(ACall: string): Boolean
    begin
      mCalls := mCalls + [ACall];
      Result := True;
    end))).Run(mQuery, mFailed));
  try
    Assert.IsFalse(mFailed);
    Assert.IsNotNull(mJson);
    Assert.AreEqual('dryRun', mJson.GetValue<string>('status'));
    Assert.AreEqual('v1', mJson.GetValue<string>('good'));
    Assert.AreEqual('main', mJson.GetValue<string>('bad'));
    Assert.AreEqual('U.F.M', mJson.GetValue<string>('tests[0]'));
    Assert.AreEqual('Ordner|rev-parse --show-toplevel', mCalls[0]);
  finally
    mJson.Free;
  end;
end;

procedure TMcpBreakingCommitAdapterTests.ReportsFailure;
var
  mQuery: TMcpBreakingCommitQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Default(TMcpBreakingCommitQuery);
  mQuery.Root := 'Ordner';
  mQuery.Tests := ['U.F.M'];
  mText := TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(Git(
    function(ACall: string): Boolean
    begin
      Result := False;
    end))).Run(mQuery, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'Ordner');
end;

procedure TMcpBreakingCommitAdapterTests.GitHostGivesFreshWorktreeFolders;
var
  mHost: TBreakingCommitHost;
  mFirst, mSecond, mOutput: string;
begin
  mHost := TMcpBreakingCommitAdapter.GitHost(Git(
    function(ACall: string): Boolean
    begin
      Result := ACall = 'x|status';
    end));
  Assert.IsTrue(mHost.Git('x', ['status'], mOutput));
  Assert.IsFalse(Assigned(mHost.Probe));
  mFirst := mHost.Worktree();
  mSecond := mHost.Worktree();
  Assert.AreNotEqual(mFirst, mSecond);
  Assert.IsTrue(mFirst.StartsWith(TPath.GetTempPath), mFirst);
  Assert.IsFalse(TDirectory.Exists(mFirst), 'git worktree add legt den Ordner selbst an');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBreakingCommitAdapterTests);

end.
