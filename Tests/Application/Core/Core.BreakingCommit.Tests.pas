unit Core.BreakingCommit.Tests;

// Tests von find_breaking_commit (#3932) über einen gefälschten Git- und Bau-Adapter: Probelauf mit Zählung und
// Schätzung, Suche im eigenen Worktree (angelegt und wieder entfernt), rot schon auf dem guten Stand, kein Commit
// mit Quelltext, fehlender Bau je Stand, nicht auscheckbarer Stand, Git-Fehler, Bericht als Text und JSON.

interface

uses
  DUnitX.TestFramework,
  Core.CheckCi,
  Core.BreakingCommit,
  Core.BreakingCommit.Search;

type
  [TestFixture]
  TBreakingCommitTests = class
  private
    FCalls: TArray<string>;
    FProbed: TArray<string>;
    FTouching: string;
    FFailCheckout: string;
    FGoodRed: Boolean;
    function Git: TCheckCiGit;
    function Probe: TBreakingCommitProbe;
    function Host(AWithProbe: Boolean): TBreakingCommitHost;
    function Request(ADryRun: Boolean): TBreakingCommitRequest;
    function Called(const APrefix: string): Integer;
  public
    [Setup]
    procedure Setup;
    /// <summary>dryRun: alle Commits, die mit Quelltext und die Schätzung; guter Stand aus dem letzten Tag; kein
    /// Worktree.</summary>
    [Test]
    procedure DryRunCountsCommitsAndEstimates;
    /// <summary>Suche im eigenen Worktree: Verursacher mit Titel und PR, Schritte, Worktree am Ende entfernt.
    /// </summary>
    [Test]
    procedure FindsCulpritInOwnWorktree;
    /// <summary>Test schon auf good rot: nicht nachstellbar, ohne Halbierung, Worktree entfernt.</summary>
    [Test]
    procedure RedOnGoodIsNotReproducible;
    /// <summary>Kein Commit ändert Quelltext: nichts zu suchen.</summary>
    [Test]
    procedure WithoutSourceCommitsNothingToSearch;
    /// <summary>Ohne Bau je Stand (kein Probe-Adapter): nicht verfügbar, ohne Worktree.</summary>
    [Test]
    procedure WithoutProbeIsUnavailable;
    /// <summary>Ein Stand lässt sich nicht auschecken: übersprungen; bleibt nur er offen, ist das Ergebnis ein
    /// Bereich.</summary>
    [Test]
    procedure FailedCheckoutCountsAsSkipped;
    /// <summary>Kein Repository: Fehler mit Ordner.</summary>
    [Test]
    procedure GitErrorFails;
    /// <summary>Bericht: Text mit Verursacher, PR und Schritten; JSON mit denselben Angaben.</summary>
    [Test]
    procedure ReportsTextAndJson;
    /// <summary>PR-Nummer: die letzte (#n) im Titel, sonst 0.</summary>
    [Test]
    procedure PrNumberFromTitle;
  end;

implementation

uses
  System.SysUtils,
  System.JSON;

const
  cWorktree = '/tmp/atlas-wt';
  cRange = 'v1.0..HEAD';
  cAll = 'c1'#9'Eins (#11)'#10'c2'#9'Zwei (#12)'#10'c3'#9'Doku'#10'c4'#9'Vier (#13)'#10'c5'#9'Fuenf'#10 +
    'c6'#9'Sechs (#16)'#10;

procedure TBreakingCommitTests.Setup;
begin
  FCalls := nil;
  FProbed := nil;
  FTouching := 'c6'#10'c5'#10'c4'#10'c2'#10'c1'#10;
  FFailCheckout := '';
  FGoodRed := False;
end;

function TBreakingCommitTests.Git: TCheckCiGit;
begin
  Result :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      mCall := string.Join(' ', AArgs);
      FCalls := FCalls + [ARoot + '|' + mCall];
      AOutput := '';
      Result := True;
      if mCall = 'rev-parse --show-toplevel' then
        AOutput := '/repo'#10
      else if mCall = 'describe --tags --abbrev=0 HEAD' then
        AOutput := 'v1.0'#10
      else if mCall.StartsWith('log --first-parent --reverse') then
        AOutput := cAll
      else if mCall.StartsWith('log --first-parent --format=%H ' + cRange + ' --') then
        AOutput := FTouching
      else if mCall = 'checkout --detach --force ' + FFailCheckout then
        Result := False;
    end;
end;

function TBreakingCommitTests.Probe: TBreakingCommitProbe;
begin
  Result :=
    function(const AState: TBreakingCommitState; out ADetail: string): TBreakingCommitOutcome
    begin
      FProbed := FProbed + [AState.Commit];
      ADetail := '';
      if (AState.Commit = 'v1.0') and not FGoodRed then
        Result := TBreakingCommitOutcome.Good
      else if (AState.Commit = 'v1.0') or (AState.Commit >= 'c4') then
        Result := TBreakingCommitOutcome.Bad
      else
        Result := TBreakingCommitOutcome.Good;
    end;
end;

function TBreakingCommitTests.Host(AWithProbe: Boolean): TBreakingCommitHost;
begin
  Result := Default(TBreakingCommitHost);
  Result.Git := Git;
  if AWithProbe then
  begin
    Result.Probe := Probe;
  end;
  Result.Worktree :=
    function: string
    begin
      Result := cWorktree;
    end;
end;

function TBreakingCommitTests.Request(ADryRun: Boolean): TBreakingCommitRequest;
begin
  Result := Default(TBreakingCommitRequest);
  Result.Folder := '/repo/Tests';
  Result.Tests := ['Unit.Fixture.Methode'];
  Result.DryRun := ADryRun;
end;

function TBreakingCommitTests.Called(const APrefix: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FCalls) do
  begin
    if FCalls[mIndex].StartsWith(APrefix) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TBreakingCommitTests.DryRunCountsCommitsAndEstimates;
var
  mResult: TBreakingCommitResult;
begin
  mResult := TBreakingCommits.Run(Request(True), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.DryRun, mResult.Status, mResult.Error);
  Assert.AreEqual('v1.0', mResult.Good);
  Assert.AreEqual('HEAD', mResult.Bad);
  Assert.AreEqual(6, mResult.Total);
  Assert.AreEqual(5, Integer(Length(mResult.Candidates)));
  Assert.AreEqual(4, mResult.EstimatedSteps, 'drei Halbierungen und der gute Stand');
  Assert.AreEqual(-1, Called('/repo|worktree'));
  Assert.AreEqual(0, Integer(Length(FProbed)));
  Assert.IsTrue(Called('/repo|log --first-parent --format=%H v1.0..HEAD -- *.pas') >= 0, 'nur Quelltext zählt');
end;

procedure TBreakingCommitTests.FindsCulpritInOwnWorktree;
var
  mResult: TBreakingCommitResult;
begin
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status, mResult.Error);
  Assert.AreEqual('c4', mResult.FirstBad.Id);
  Assert.AreEqual('Vier (#13)', mResult.FirstBad.Title);
  Assert.AreEqual(13, mResult.FirstBad.Pr);
  Assert.AreEqual('v1.0', FProbed[0], 'erst der gute Stand');
  Assert.AreEqual(Length(FProbed), Length(mResult.Steps));
  Assert.AreEqual('/repo|worktree add --detach ' + cWorktree + ' v1.0', FCalls[Called('/repo|worktree add')]);
  Assert.IsTrue(Called(cWorktree + '|checkout --detach --force c') >= 0, 'Stände nur im Worktree auschecken');
  Assert.AreEqual('/repo|worktree remove --force ' + cWorktree, FCalls[High(FCalls)]);
end;

procedure TBreakingCommitTests.RedOnGoodIsNotReproducible;
var
  mResult: TBreakingCommitResult;
begin
  FGoodRed := True;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.NotReproducible, mResult.Status);
  Assert.AreEqual(1, Integer(Length(FProbed)));
  Assert.AreEqual('/repo|worktree remove --force ' + cWorktree, FCalls[High(FCalls)]);
  Assert.Contains(TBreakingCommits.Text(mResult), 'v1.0');
end;

procedure TBreakingCommitTests.WithoutSourceCommitsNothingToSearch;
var
  mResult: TBreakingCommitResult;
begin
  FTouching := '';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.NoCommits, mResult.Status);
  Assert.AreEqual(6, mResult.Total);
  Assert.AreEqual(-1, Called('/repo|worktree'));
end;

procedure TBreakingCommitTests.WithoutProbeIsUnavailable;
var
  mResult: TBreakingCommitResult;
begin
  mResult := TBreakingCommits.Run(Request(False), Host(False));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Unavailable, mResult.Status);
  Assert.AreEqual(-1, Called('/repo|worktree'));
  Assert.Contains(TBreakingCommits.Text(mResult), 'dryRun');
end;

procedure TBreakingCommitTests.FailedCheckoutCountsAsSkipped;
var
  mResult: TBreakingCommitResult;
begin
  // Kandidaten c1 c2 c4 c5 c6; die Mitte c2 lässt sich nicht auschecken, c1 ist grün, c4 rot: einer von c2 und c4.
  FFailCheckout := 'c2';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Ambiguous, mResult.Status, mResult.Error);
  Assert.AreEqual('c2', mResult.Steps[1].Commit.Id);
  Assert.AreEqual<TBreakingCommitOutcome>(TBreakingCommitOutcome.Skipped, mResult.Steps[1].Outcome);
  Assert.AreEqual('c1', mResult.LastGood.Id);
  Assert.AreEqual('c4', mResult.FirstBad.Id);
  Assert.Contains(TBreakingCommits.Text(mResult), 'c4');
end;

procedure TBreakingCommitTests.GitErrorFails;
var
  mHost: TBreakingCommitHost;
  mResult: TBreakingCommitResult;
begin
  mHost := Host(True);
  mHost.Git :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := 'fatal';
      Result := False;
    end;
  mResult := TBreakingCommits.Run(Request(False), mHost);
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Failed, mResult.Status);
  Assert.Contains(mResult.Error, '/repo/Tests');
  Assert.Contains(TBreakingCommits.Text(mResult), '/repo/Tests');
end;

procedure TBreakingCommitTests.ReportsTextAndJson;
var
  mResult: TBreakingCommitResult;
  mText: string;
  mJson: TJSONValue;
begin
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  mText := TBreakingCommits.Text(mResult);
  Assert.Contains(mText, 'c4');
  Assert.Contains(mText, 'Vier (#13)');
  Assert.Contains(mText, 'PR #13');
  Assert.Contains(mText, 'c2');
  mJson := TJSONObject.ParseJSONValue(TBreakingCommits.Json(mResult));
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual('found', mJson.GetValue<string>('status'));
    Assert.AreEqual('c4', mJson.GetValue<string>('culprit.commit'));
    Assert.AreEqual(13, mJson.GetValue<Integer>('culprit.pr'));
    Assert.AreEqual(6, mJson.GetValue<Integer>('commits'));
    Assert.AreEqual(5, mJson.GetValue<Integer>('candidates'));
    Assert.AreEqual('good', mJson.GetValue<string>('steps[0].outcome'));
    Assert.AreEqual('Unit.Fixture.Methode', mJson.GetValue<string>('tests[0]'));
  finally
    mJson.Free;
  end;
end;

procedure TBreakingCommitTests.PrNumberFromTitle;
begin
  Assert.AreEqual(345, TBreakingCommits.PrOf('Fix (#12) und mehr (#345)'));
  Assert.AreEqual(0, TBreakingCommits.PrOf('Ohne Nummer'));
  Assert.AreEqual(0, TBreakingCommits.PrOf('Kaputt (#)'));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingCommitTests);

end.
