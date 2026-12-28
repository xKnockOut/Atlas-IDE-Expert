/// <summary>Tests von Adapters.Mcp.BreakingCommit: Anfrage, Probe und Symbole für den Host (#3932).</summary>
unit Adapters.Mcp.BreakingCommit.Tests;

// Tests des Adapters von find_breaking_commit (#3932): Anfrage an TBreakingCommits, Antwort als Text oder JSON,
// Fehler des Laufs, Host mit Git und eigenem Worktree-Ordner je Lauf.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Suche für das MCP-Werkzeug.</summary>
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
    /// <summary>Die Probe der Anfrage baut Worktree und Repository; Grün, Rot und Unbekannt werden gut, schlecht und
    /// übersprungen.</summary>
    [Test]
    procedure ProbeOfQueryDecides;
    /// <summary>Abbruch und Dauer eines Baus kommen beim Host an.</summary>
    [Test]
    procedure PassesCancelAndDuration;
    /// <summary>Geänderte Symbole nur mit tests.affected; ohne Diff keine.</summary>
    [Test]
    procedure WorkspaceHostHonorsAffectedTests;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Impact,
  Atlas.Tests.FakeGit,
  Atlas.Tests.McpWorkspace,
  Mcp.Contract.BreakingCommit,
  Mcp.Contract.TestStates,
  Mcp.Contract.Workspace,
  Core.GitCall,
  Core.BreakingCommit,
  Adapters.Mcp.BreakingCommit,
  Atlas.Tests.FakeWorktreeGit,
  Atlas.Common.Testing.Settings;

/// <summary>Git mit zwei Commits; ACalls bekommt jeden Aufruf als „Ordner|Argumente“ und sagt, ob er gelingt.</summary>
function Git(const ACalls: TFunc<string, Boolean>): TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      mCall := string.Join(' ', TFakeWorktreeGit.WithoutConfig(AArgs));
      AOutput := '';
      if mCall = 'rev-parse --show-toplevel' then
        AOutput := '/repo'
      else if mCall.StartsWith('rev-parse --verify') then
        AOutput := 'c0'#10
      else if mCall.StartsWith('log --first-parent --reverse') then
        AOutput := 'c1'#9'c0'#9'Eins (#7)'#10'c2'#9'c1'#9'Zwei (#8)'#10
      else if mCall.StartsWith('log --first-parent --format=%H') then
        AOutput := 'c1'#10'c2'#10;
      Result := ACalls(ARoot + '|' + mCall);
    end);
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
  mFirst, mSecond: string;
begin
  mHost := TMcpBreakingCommitAdapter.GitHost(Git(
    function(ACall: string): Boolean
    begin
      Result := ACall = 'x|status';
    end));
  Assert.IsTrue(mHost.Git('x', ['status']).Ok);
  Assert.IsFalse(Assigned(mHost.Probe));
  mFirst := mHost.Worktree();
  mSecond := mHost.Worktree();
  Assert.AreNotEqual(mFirst, mSecond);
  Assert.IsTrue(mFirst.StartsWith(TPath.GetTempPath), mFirst);
  Assert.IsFalse(TDirectory.Exists(mFirst), 'git worktree add legt den Ordner selbst an');
end;

/// <summary>Anfrage im Ordner „Ordner“ nach dem Test U.F.M zwischen v1 und main.</summary>
function SearchQuery: TMcpBreakingCommitQuery;
begin
  Result := Default(TMcpBreakingCommitQuery);
  Result.Root := 'Ordner';
  Result.Tests := ['U.F.M'];
  Result.Good := 'v1';
  Result.Bad := 'main';
end;

/// <summary>Zugang zu Git, bei dem jeder Aufruf gelingt.</summary>
function WorkingGit: TGitCall;
begin
  Result := Git(
    function(ACall: string): Boolean
    begin
      Result := True;
    end);
end;

procedure TMcpBreakingCommitAdapterTests.ProbeOfQueryDecides;
var
  mStates: TArray<string>;
  mQuery: TMcpBreakingCommitQuery;
  mOutcomes: TArray<TMcpTestOutcome>;
  mFailed: Boolean;
  mText: string;
begin
  mStates := nil;
  // v1 grün, main zweimal rot, c1 rot.
  mOutcomes := [TMcpTestOutcome.Green, TMcpTestOutcome.Red, TMcpTestOutcome.Red, TMcpTestOutcome.Red];
  mQuery := SearchQuery;
  mQuery.Json := True;
  mQuery.Probe :=
    function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome
    begin
      Result := mOutcomes[Length(mStates)];
      mStates := mStates + [AState.Origin + '|' + string.Join(',', AState.Tests)];
      Assert.Contains(AState.Folder, 'atlas-breaking-commit-');
      ADetail := 'Grund';
    end;
  mText := TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(WorkingGit())).Run(mQuery, mFailed);
  Assert.IsFalse(mFailed);
  Assert.Contains(mText, '"status":"found"');
  Assert.Contains(mText, '"culprit":{"commit":"c1"');
  Assert.Contains(mText, '"outcome":"bad"');
  Assert.AreEqual(4, Integer(Length(mStates)));
  Assert.AreEqual('/repo|U.F.M', mStates[0]);
  mStates := nil;
  mOutcomes := [TMcpTestOutcome.Unknown];
  mText := TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(WorkingGit())).Run(mQuery, mFailed);
  Assert.Contains(mText, '"outcome":"skipped"');
  Assert.Contains(mText, '"detail":"Grund"');
end;

procedure TMcpBreakingCommitAdapterTests.PassesCancelAndDuration;
var
  mQuery: TMcpBreakingCommitQuery;
  mFailed: Boolean;
begin
  mQuery := SearchQuery;
  mQuery.Json := True;
  mQuery.DryRun := True;
  mQuery.StepSeconds := 30;
  Assert.Contains(TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(WorkingGit())).Run(mQuery,
    mFailed), '"estimatedSeconds":');
  mQuery.DryRun := False;
  mQuery.Probe :=
    function(const AState: TMcpTestState; out ADetail: string): TMcpTestOutcome
    begin
      Result := TMcpTestOutcome.Unknown;
    end;
  mQuery.Cancelled :=
    function: Boolean
    begin
      Result := True;
    end;
  Assert.Contains(TMcpBreakingCommitAdapter.New(TMcpBreakingCommitAdapter.GitHost(WorkingGit())).Run(mQuery,
    mFailed), '"status":"cancelled"');
end;

procedure TMcpBreakingCommitAdapterTests.WorkspaceHostHonorsAffectedTests;
var
  mSettings: TServerSettings;
  mOptions: TImpactOptionsProvider;
  mWorkspace: IMcpWorkspace;
  mCalls: Integer;
  mGit: TGitCall;
  mTests: TTestsSettings;
begin
  mCalls := 0;
  mGit := Git(
    function(ACall: string): Boolean
    begin
      Inc(mCalls);
      Result := False;
    end);
  mOptions :=
    function(const AUri: string): TImpactOptions
    begin
      Result := TImpactOptions.Default;
    end;
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := False;
  mTests.StoreIn(mSettings);
  mWorkspace := TFakeMcpWorkspace.Create(mSettings);
  TMcpBreakingCommitAdapter.WorkspaceHost(mGit, mWorkspace, mOptions).Symbols('/repo', 'c1', ['U.F.M']);
  Assert.AreEqual(0, mCalls);
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := True;
  mTests.StoreIn(mSettings);
  mWorkspace := TFakeMcpWorkspace.Create(mSettings);
  Assert.AreEqual(0, Integer(Length(TMcpBreakingCommitAdapter.WorkspaceHost(mGit, mWorkspace, mOptions).Symbols(
    '/repo', 'c1', ['U.F.M']))));
  Assert.AreEqual(1, mCalls, 'nur der Diff');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBreakingCommitAdapterTests);

end.
