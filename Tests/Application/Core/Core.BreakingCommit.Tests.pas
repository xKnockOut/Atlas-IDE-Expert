/// <summary>Tests von Core.BreakingCommit: Suche nach dem Commit, der einen Test rot gemacht hat (#3932).</summary>
/// <remarks>
/// Über einen gefälschten Git- und Bau-Adapter: Probelauf mit Zählung und Schätzung, Suche im eigenen Worktree
/// (angelegt und wieder entfernt), rot schon auf dem guten Stand, grün oder flackernd auf dem schlechten, guter Stand
/// neben der Linie, kein Commit mit Quelltext, Verursacher unter den übersprungenen Commits, fehlender Bau je Stand,
/// nicht auscheckbarer Stand, Git-Fehler, Bericht als Text und JSON.</remarks>
unit Core.BreakingCommit.Tests;

interface

uses
  DUnitX.TestFramework,
  Core.GitCall,
  Core.BreakingCommit,
  Core.BreakingCommit.Search;

type
  /// <summary>Tests der Klasse TBreakingCommits.</summary>
  [TestFixture]
  TBreakingCommitTests = class
  private
    /// <summary>Aufrufe von git als „Ordner|Argumente“.</summary>
    FCalls: TArray<string>;
    /// <summary>Gebaute Stände in ihrer Reihenfolge.</summary>
    FProbed: TArray<string>;
    /// <summary>Commits mit Quelltext, einer je Zeile.</summary>
    FTouching: string;
    /// <summary>Stand, der sich nicht auschecken lässt; '' = keiner.</summary>
    FFailCheckout: string;
    /// <summary>Commit, auf den v1.0 zeigt.</summary>
    FGoodCommit: string;
    /// <summary>Der gute Stand ist rot.</summary>
    FGoodRed: Boolean;
    /// <summary>Erster roter Stand; '' = alle grün.</summary>
    FFirstRed: string;
    /// <summary>Ab diesem Lauf (ab 1) ist der Test grün.</summary>
    FGreenFrom: Integer;
    /// <summary>Beim wievielten Lauf abgebrochen wird.</summary>
    FCancelAfter: Integer;
    /// <summary>Fragen nach geänderten Symbolen.</summary>
    FSymbolCalls: TArray<string>;
    /// <summary>Nachgestelltes git.</summary>
    function Git: TGitCall;
    /// <summary>Nachgestellter Bau mit Testlauf: rot ab FFirstRed.</summary>
    function Probe: TBreakingCommitProbe;
    /// <summary>Geänderte Symbole: für jeden Commit TAnker.Aufloesen.</summary>
    function Symbols: TBreakingCommitSymbols;
    /// <summary>Alles, was die Suche von außen braucht.</summary>
    function Host(AWithProbe: Boolean): TBreakingCommitHost;
    /// <summary>Suche nach einem Test im Ordner Tests.</summary>
    function Request(ADryRun: Boolean): TBreakingCommitRequest;
    /// <summary>Stelle des ersten Aufrufs von git, der mit APrefix beginnt; -1 ohne.</summary>
    function Called(const APrefix: string): Integer;
    /// <summary>Der Worktree ist entfernt.</summary>
    procedure CheckRemoved;
  public
    /// <summary>v1.0 grün, rot ab c4.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Leert Texte und Listen, sonst meldet der Leckmonitor sie.</summary>
    [TearDown]
    procedure TearDown;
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
    /// <summary>Test auf bad grün: kein Commit ist schuld, auch nicht der einzige.</summary>
    [Test]
    procedure GreenOnBadBlamesNobody;
    /// <summary>Zwei Läufe auf bad gehen verschieden aus: Der Test flackert, ohne Halbierung.</summary>
    [Test]
    procedure FlakyOnBadStops;
    /// <summary>bad lässt sich nicht auschecken: Grund statt Verursacher.</summary>
    [Test]
    procedure UnbuildableBadStops;
    /// <summary>Den Test macht ein Commit ohne Quelltext rot (Testdaten): Er ist der Verursacher, nicht der nächste
    /// mit Quelltext.</summary>
    [Test]
    procedure FindsCulpritAmongSkippedCommits;
    /// <summary>Nach dem letzten Commit mit Quelltext kommt noch einer: Auch er kann schuld sein.</summary>
    [Test]
    procedure FindsCulpritAfterLastSourceCommit;
    /// <summary>maxSteps gilt auch für die Prüfung der übersprungenen Commits: dann ein Bereich.</summary>
    [Test]
    procedure StepLimitCoversSkippedCommits;
    /// <summary>good liegt auf einem anderen Branch: Der Abzweig dient als guter Stand, der Bericht sagt es.
    /// </summary>
    [Test]
    procedure GoodBesideTheLineUsesFork;
    /// <summary>Volle Kennungen stehen gekürzt im Text, Namen von Tags ganz.</summary>
    [Test]
    procedure ShortensHashesButNotNames;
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
    /// <summary>Abbruch während eines Schritts: Bereich statt Verursacher, der abgebrochene Stand steht nicht in den
    /// Schritten, der Worktree ist entfernt.</summary>
    [Test]
    procedure CancelDuringStepKeepsRange;
    /// <summary>Abbruch schon auf dem guten Stand: abgebrochen, nicht „lässt sich nicht bauen“.</summary>
    [Test]
    procedure CancelOnGoodIsCancelled;
    /// <summary>Dauer eines Schritts bekannt: Die Schätzung nennt die Dauer der Suche; sonst nicht.</summary>
    [Test]
    procedure DryRunEstimatesDuration;
    /// <summary>Jeder begonnene Schritt mit seiner Nummer und der geschätzten Zahl, die nie kleiner ist.</summary>
    [Test]
    procedure ReportsProgressPerStep;
    /// <summary>Verursacher gefunden: seine Symbole im Aufrufpfad des Tests in Text und JSON; bei anderem Ausgang
    /// wird nicht gefragt.</summary>
    [Test]
    procedure NamesChangedSymbolsOfCulprit;
    /// <summary>Scheitert die Suche nach den Symbolen, bleibt der Verursacher stehen und der Bericht nennt den
    /// Grund.</summary>
    [Test]
    procedure FailingSymbolsKeepCulprit;
    /// <summary>Ein Stand, der mit „-“ beginnt, wäre für git eine Option: abgelehnt, bevor git ihn sieht.</summary>
    [Test]
    [TestCase('Good', '--output=x,')]
    [TestCase('Bad', ',--output=x')]
    procedure RejectsOptionsAsRefs(const AGood, ABad: string);
    /// <summary>Die Dauer eines Schrittes steht im JSON.</summary>
    [Test]
    procedure JsonShowsStepDuration;
    /// <summary>PR-Nummer: die letzte (#n) im Titel, sonst 0.</summary>
    [Test]
    procedure PrNumberFromTitle;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Tests.FakeGit,
  Atlas.Tests.FakeWorktreeGit;

const
  cWorktree = '/tmp/atlas-wt';
  /// <summary>Bereich der Commits in den Tests.</summary>
  cRange = 'v1.0..HEAD';
  /// <summary>Antwort von git log: Commit, Eltern und Titel, ältester zuerst.</summary>
  cAll = 'c1'#9'c0 h9'#9'Eins (#11)'#10'c2'#9'c1'#9'Zwei (#12)'#10'c3'#9'c2'#9'Doku'#10'c4'#9'c3'#9'Vier (#13)'#10 +
    'c5'#9'c4'#9'Fuenf'#10'c6'#9'c5'#9'Sechs (#16)'#10;

procedure TBreakingCommitTests.Setup;
begin
  FCalls := nil;
  FProbed := nil;
  FTouching := 'c6'#10'c5'#10'c4'#10'c2'#10'c1'#10;
  FFailCheckout := '';
  FGoodCommit := 'c0';
  FGoodRed := False;
  FFirstRed := 'c4';
  FGreenFrom := MaxInt;
  FCancelAfter := MaxInt;
  FSymbolCalls := nil;
end;

procedure TBreakingCommitTests.TearDown;
begin
  FCalls := nil;
  FProbed := nil;
  FSymbolCalls := nil;
  FTouching := '';
  FFailCheckout := '';
  FGoodCommit := '';
  FFirstRed := '';
end;

function TBreakingCommitTests.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      mCall := string.Join(' ', TFakeWorktreeGit.WithoutConfig(AArgs));
      FCalls := FCalls + [ARoot + '|' + mCall];
      AOutput := '';
      Result := True;
      if mCall = 'rev-parse --show-toplevel' then
        AOutput := '/repo'#10
      else if mCall = 'describe --tags --abbrev=0 HEAD' then
        AOutput := 'v1.0'#10
      else if mCall.StartsWith('rev-parse --verify') then
        AOutput := FGoodCommit + #10
      else if mCall.StartsWith('log --first-parent --reverse') then
        AOutput := cAll
      else if mCall.StartsWith('log --first-parent --format=%H ' + cRange + ' --') then
        AOutput := FTouching
      else if mCall = 'checkout --detach --force ' + FFailCheckout then
        Result := False;
    end);
end;

function TBreakingCommitTests.Probe: TBreakingCommitProbe;
begin
  Result :=
    function(const AState: TBreakingCommitState; out ADetail: string): TBreakingCommitOutcome
    begin
      FProbed := FProbed + [AState.Commit];
      Assert.AreEqual('/repo', AState.Root);
      Assert.AreEqual(cWorktree, AState.Worktree);
      ADetail := '';
      Result := TBreakingCommitOutcome.Good;
      if Length(FProbed) >= FCancelAfter then
        Result := TBreakingCommitOutcome.Skipped
      else if AState.Commit = 'v1.0' then
      begin
        if FGoodRed then
          Result := TBreakingCommitOutcome.Bad;
      end
      else if (FFirstRed <> '') and (AState.Commit >= FFirstRed) and (Length(FProbed) < FGreenFrom) then
        Result := TBreakingCommitOutcome.Bad;
    end;
end;

function TBreakingCommitTests.Symbols: TBreakingCommitSymbols;
begin
  Result :=
    function(const ARoot, ACommit: string; const ATests: TArray<string>): TArray<TBreakingCommitSymbol>
    begin
      FSymbolCalls := FSymbolCalls + [ARoot + '|' + ACommit + '|' + string.Join(',', ATests)];
      SetLength(Result, 1);
      Result[0].Name := 'TAnker.Aufloesen';
      Result[0].FileName := 'Source/Core.Anker.pas';
      Result[0].Line := 88;
    end;
end;

function TBreakingCommitTests.Host(AWithProbe: Boolean): TBreakingCommitHost;
begin
  Result := Default(TBreakingCommitHost);
  Result.Git := Git();
  Result.Symbols := Symbols();
  Result.Cancelled :=
    function: Boolean
    begin
      Result := Length(FProbed) >= FCancelAfter;
    end;
  if AWithProbe then
  begin
    Result.Probe := Probe();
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

procedure TBreakingCommitTests.CheckRemoved;
begin
  Assert.IsTrue(Called('/repo|worktree remove --force --force ' + cWorktree) > Called('/repo|worktree add'));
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
  Assert.AreEqual(5, mResult.EstimatedSteps, 'drei Halbierungen, guter und schlechter Stand');
  Assert.AreEqual(-1, Called('/repo|worktree'));
  Assert.AreEqual(0, Integer(Length(FProbed)));
  Assert.IsTrue(Called('/repo|log --first-parent --format=%H v1.0..HEAD -- :(icase)*.pas') >= 0, 'nur Quelltext zählt');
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
  Assert.AreEqual('c6', FProbed[1], 'dann der schlechte');
  Assert.AreEqual(Length(FProbed), Length(mResult.Steps) + 1, 'bad läuft zweimal, steht aber einmal da');
  Assert.AreEqual('/repo|worktree add --detach ' + cWorktree + ' v1.0', FCalls[Called('/repo|worktree add')]);
  Assert.IsTrue(Called(cWorktree + '|checkout --detach --force c') >= 0, 'Stände nur im Worktree auschecken');
  CheckRemoved;
end;

procedure TBreakingCommitTests.RedOnGoodIsNotReproducible;
var
  mResult: TBreakingCommitResult;
begin
  FGoodRed := True;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.NotReproducible, mResult.Status);
  Assert.AreEqual(1, Integer(Length(FProbed)));
  CheckRemoved;
  Assert.Contains(TBreakingCommits.Text(mResult), 'v1.0');
end;

procedure TBreakingCommitTests.GreenOnBadBlamesNobody;
var
  mResult: TBreakingCommitResult;
begin
  FFirstRed := '';
  FTouching := 'c6'#10;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.BadNotRed, mResult.Status, mResult.Error);
  Assert.AreEqual('v1.0,c6', string.Join(',', FProbed));
  Assert.Contains(TBreakingCommits.Text(mResult), 'find_breaking_change');
  Assert.Contains(TBreakingCommits.Json(mResult), '"status":"badNotRed"');
  CheckRemoved;
end;

procedure TBreakingCommitTests.FlakyOnBadStops;
var
  mResult: TBreakingCommitResult;
begin
  FGreenFrom := 3;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Flaky, mResult.Status, mResult.Error);
  Assert.AreEqual('v1.0,c6,c6', string.Join(',', FProbed));
end;

procedure TBreakingCommitTests.UnbuildableBadStops;
var
  mResult: TBreakingCommitResult;
begin
  FFailCheckout := 'c6';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.BadUnbuildable, mResult.Status, mResult.Error);
  Assert.Contains(TBreakingCommits.Text(mResult), 'HEAD');
end;

procedure TBreakingCommitTests.FindsCulpritAmongSkippedCommits;
var
  mResult: TBreakingCommitResult;
begin
  // c3 und c4 ändern nur Testdaten, c3 macht den Test rot; der nächste Commit mit Quelltext ist c5.
  FTouching := 'c6'#10'c5'#10'c2'#10'c1'#10;
  FFirstRed := 'c3';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status, mResult.Error);
  Assert.AreEqual('c3', mResult.FirstBad.Id);
  Assert.AreEqual('c2', mResult.LastGood.Id);
  // Gegenprobe: c5 selbst ist schuld, die Commits davor sind grün.
  FProbed := nil;
  FFirstRed := 'c5';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual('c5', mResult.FirstBad.Id);
  Assert.AreEqual('c4', mResult.LastGood.Id, 'der letzte übersprungene ist geprüft');
end;

procedure TBreakingCommitTests.FindsCulpritAfterLastSourceCommit;
var
  mResult: TBreakingCommitResult;
begin
  FTouching := 'c2'#10'c1'#10;
  FFirstRed := 'c5';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status, mResult.Error);
  Assert.AreEqual('c5', mResult.FirstBad.Id);
end;

procedure TBreakingCommitTests.StepLimitCoversSkippedCommits;
var
  mRequest: TBreakingCommitRequest;
  mResult: TBreakingCommitResult;
begin
  FTouching := 'c6'#10'c5'#10'c1'#10;
  FFirstRed := 'c3';
  mRequest := Request(False);
  // Zwei Schritte: c1 grün, c5 rot; für c2 bis c4 bleibt keiner.
  mRequest.MaxSteps := 2;
  mResult := TBreakingCommits.Run(mRequest, Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.StepLimit, mResult.Status, mResult.Error);
  Assert.AreEqual('c1', mResult.LastGood.Id);
  Assert.AreEqual('c5', mResult.FirstBad.Id);
  // Ein Schritt mehr: c4 ist rot, der Bereich wird enger.
  FProbed := nil;
  mRequest.MaxSteps := 3;
  mResult := TBreakingCommits.Run(mRequest, Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.StepLimit, mResult.Status, mResult.Error);
  Assert.AreEqual('c4', mResult.FirstBad.Id);
end;

procedure TBreakingCommitTests.GoodBesideTheLineUsesFork;
var
  mResult: TBreakingCommitResult;
begin
  FGoodCommit := 'h7';
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status, mResult.Error);
  Assert.AreEqual('c0', FProbed[0], 'der Abzweig, nicht das Tag');
  Assert.IsTrue(Called('/repo|worktree add --detach ' + cWorktree + ' c0') >= 0);
  Assert.AreEqual('c0', mResult.Fork);
  Assert.Contains(TBreakingCommits.Text(mResult), 'v1.0 liegt nicht auf der Linie von HEAD');
  Assert.Contains(TBreakingCommits.Json(mResult), '"fork":"c0"');
end;

procedure TBreakingCommitTests.ShortensHashesButNotNames;
var
  mResult: TBreakingCommitResult;
begin
  mResult := Default(TBreakingCommitResult);
  mResult.Status := TBreakingCommitStatus.Ambiguous;
  mResult.LastGood.Id := 'release-2.5';
  mResult.FirstBad.Id := '0123456789abcdef0123456789abcdef01234567';
  Assert.Contains(TBreakingCommits.Text(mResult), 'nach release-2.5 bis');
  Assert.Contains(TBreakingCommits.Text(mResult), ' 0123456;');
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
  Assert.AreEqual('c2', mResult.Steps[2].Commit.Id);
  Assert.AreEqual<TBreakingCommitOutcome>(TBreakingCommitOutcome.Skipped, mResult.Steps[2].Outcome);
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
  mHost.Git := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := 'fatal';
      Result := False;
    end);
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

procedure TBreakingCommitTests.CancelDuringStepKeepsRange;
var
  mResult: TBreakingCommitResult;
begin
  // Guter Stand, zweimal c6 (rot), c3 (grün) und der Abbruch beim nächsten Stand.
  FTouching := 'c6'#10'c5'#10'c4'#10'c3'#10'c2'#10'c1'#10;
  FCancelAfter := 5;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Cancelled, mResult.Status, mResult.Error);
  Assert.AreEqual(3, Integer(Length(mResult.Steps)), 'ohne den abgebrochenen Stand');
  CheckRemoved;
end;

procedure TBreakingCommitTests.CancelOnGoodIsCancelled;
var
  mResult: TBreakingCommitResult;
begin
  FCancelAfter := 1;
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Cancelled, mResult.Status);
  Assert.AreEqual(1, Integer(Length(FProbed)));
  Assert.AreEqual(0, Integer(Length(mResult.Steps)));
  Assert.AreEqual('v1.0', mResult.LastGood.Id);
  Assert.AreEqual('c6', mResult.FirstBad.Id);
  Assert.Contains(TBreakingCommits.Text(mResult), 'c6');
end;

procedure TBreakingCommitTests.DryRunEstimatesDuration;
var
  mRequest: TBreakingCommitRequest;
  mResult: TBreakingCommitResult;
begin
  mRequest := Request(True);
  mResult := TBreakingCommits.Run(mRequest, Host(True));
  Assert.AreEqual(0, mResult.EstimatedSeconds);
  Assert.DoesNotContain(TBreakingCommits.Text(mResult), ' min');
  mRequest.StepSeconds := 90;
  mResult := TBreakingCommits.Run(mRequest, Host(True));
  Assert.AreEqual(450, mResult.EstimatedSeconds, 'fünf Bauten');
  Assert.Contains(TBreakingCommits.Text(mResult), ' min');
  Assert.Contains(TBreakingCommits.Json(mResult), '"estimatedSeconds":450');
end;

procedure TBreakingCommitTests.ReportsProgressPerStep;
var
  mHost: TBreakingCommitHost;
  mResult: TBreakingCommitResult;
  mReported: TArray<string>;
begin
  mReported := nil;
  mHost := Host(True);
  mHost.Progress :=
    procedure(AStep, APlanned: Integer)
    begin
      Assert.IsTrue(APlanned >= AStep, 'Schätzung');
      mReported := mReported + [Format('%d/%d', [AStep, APlanned])];
    end;
  mResult := TBreakingCommits.Run(Request(False), mHost);
  Assert.AreEqual(Integer(Length(mResult.Steps)), Integer(Length(mReported)));
  Assert.AreEqual('1/5', mReported[0]);
  Assert.AreEqual('2/5', mReported[1]);
end;

procedure TBreakingCommitTests.NamesChangedSymbolsOfCulprit;
var
  mResult: TBreakingCommitResult;
  mJson: TJSONValue;
begin
  mResult := TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual('/repo|c4|Unit.Fixture.Methode', string.Join(';', FSymbolCalls));
  Assert.Contains(TBreakingCommits.Text(mResult), 'TAnker.Aufloesen (Core.Anker.pas:88)');
  mJson := TJSONObject.ParseJSONValue(TBreakingCommits.Json(mResult));
  try
    Assert.AreEqual('TAnker.Aufloesen', mJson.GetValue<string>('symbols[0].name'));
    Assert.AreEqual('Source/Core.Anker.pas', mJson.GetValue<string>('symbols[0].file'));
    Assert.AreEqual(88, mJson.GetValue<Integer>('symbols[0].line'));
  finally
    mJson.Free;
  end;
  FSymbolCalls := nil;
  FGoodRed := True;
  FProbed := nil;
  TBreakingCommits.Run(Request(False), Host(True));
  Assert.AreEqual(0, Integer(Length(FSymbolCalls)));
end;

procedure TBreakingCommitTests.FailingSymbolsKeepCulprit;
var
  mHost: TBreakingCommitHost;
  mResult: TBreakingCommitResult;
begin
  mHost := Host(True);
  mHost.Symbols :=
    function(const ARoot, ACommit: string; const ATests: TArray<string>): TArray<TBreakingCommitSymbol>
    begin
      raise EConvertError.Create('kaputte Quelle');
    end;
  mResult := TBreakingCommits.Run(Request(False), mHost);
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status);
  Assert.AreEqual('c4', mResult.FirstBad.Id);
  Assert.Contains(TBreakingCommits.Text(mResult), 'kaputte Quelle');
end;

procedure TBreakingCommitTests.RejectsOptionsAsRefs(const AGood, ABad: string);
var
  mRequest: TBreakingCommitRequest;
  mResult: TBreakingCommitResult;
begin
  mRequest := Request(False);
  mRequest.Good := AGood;
  mRequest.Bad := ABad;
  mResult := TBreakingCommits.Run(mRequest, Host(True));
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Failed, mResult.Status);
  Assert.Contains(TBreakingCommits.Text(mResult), '--output=x');
  Assert.IsFalse(string.Join(' ', FCalls).Contains('--output'), 'git sieht den Stand nicht');
end;

procedure TBreakingCommitTests.JsonShowsStepDuration;
const
  /// <summary>Dauer eines Baus für die Schätzung.</summary>
  cStepSeconds = 90;
var
  mResult: TBreakingCommitResult;
begin
  mResult := Default(TBreakingCommitResult);
  SetLength(mResult.Steps, 1);
  mResult.Steps[0].Commit.Id := 'c4';
  mResult.Steps[0].Seconds := cStepSeconds;
  Assert.Contains(TBreakingCommits.Json(mResult), '"seconds":90');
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
