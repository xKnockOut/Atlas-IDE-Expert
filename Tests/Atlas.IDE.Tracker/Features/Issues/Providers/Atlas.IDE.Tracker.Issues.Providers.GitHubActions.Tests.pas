unit Atlas.IDE.Tracker.Issues.Providers.GitHubActions.Tests;

// Tests des CI-Anbieters GitHub Actions ohne Server (#1435): Adressen der
// REST-API (github.com und GitHub Enterprise, mit und ohne Workflow, Branch),
// Lesen des letzten Workflow-Laufs aus einer Beispieldatei
// (Tests\Data\GitHubActions) und Abfragen über einen Transport mit festen
// Antworten: Erfolg, Fehlschlag, laufend, nicht gefunden, ungültige Antwort.
// Testbericht aus den Artefakten des Laufs (Auswahl nach Namen, ZIP mit JUnit).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubActionsProviderTests = class
  public
    [Test]
    procedure RunsApiUrlForGitHubAndEnterprise;
    [Test]
    procedure RunsApiUrlNeedsOwnerAndRepository;
    [Test]
    procedure ParsesRunFromFixture;
    [Test]
    procedure MapsConclusions;
    /// <summary>Ein Lauf, der noch nicht fertig ist, hat kein Ergebnis.</summary>
    [Test]
    procedure RunningRunIsUnknown;
    /// <summary>Kein Lauf ist kein fehlender Job: Der neue Branch hat noch keinen.</summary>
    [Test]
    procedure NoRunIsNoBuild;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure FetchReadsStatusWithoutTests;
    [Test]
    procedure FetchReportsErrors;
    [Test]
    procedure BuildPageShowsRunsOfWorkflow;
    /// <summary>Die Seite eines Laufs trägt seine interne Nummer.</summary>
    [Test]
    procedure BuildPageShowsRun;
    /// <summary>Nur Artefakte mit Testberichten im Namen, begrenzt in Zahl und Größe.</summary>
    [Test]
    procedure ChoosesReportArtifacts;
    /// <summary>„latest“ und „attestation“ enthalten „test“, sind aber kein Testbericht.</summary>
    [Test]
    procedure LatestIsNoTestReport;
    /// <summary>Fetch liest die Tests aus den Artefakten des Laufs.</summary>
    [Test]
    procedure FetchReadsTestsFromArtifacts;
    /// <summary>GitHub gibt Artefakte nur angemeldet heraus: Der Build zählt trotzdem.</summary>
    [Test]
    procedure FetchWithoutArtifactKeepsTestsUnknown;
    /// <summary>Die Artefakte eines schon gelesenen Laufs lädt Atlas nicht noch einmal; wird er wiederholt, schon
    /// (#4307).</summary>
    [Test]
    procedure KnownRunLoadsNoArtifactsAgain;
    /// <summary>Pull Request aus dem gleichnamigen Branch eines Forks: Es zählt der letzte eigene Lauf.</summary>
    [Test]
    procedure RunsOfForksDoNotCount;
    /// <summary>Umbenanntes Repository, origin noch mit altem Namen: Die Kennung sagt, dass der Lauf ein eigener ist.
    /// </summary>
    [Test]
    procedure RenamedRepositoryCounts;
    /// <summary>Job ohne Workflow: Der schlechteste Lauf zum neuesten Commit zählt, mit dem Namen seines Workflows.
    /// </summary>
    [Test]
    procedure WorstWorkflowOfCommitCounts;
    /// <summary>Übersprungene und neutrale Läufe sagen nichts aus; gibt es nur solche, zählt der neueste.</summary>
    [Test]
    procedure SkippedWorkflowsDoNotCount;
    /// <summary>Ältere Läufe desselben Workflows und Läufe zu älteren Commits zählen nicht.</summary>
    [Test]
    procedure OlderRunsDoNotCount;
    /// <summary>Ein roter Workflow, der zum neuesten Commit noch läuft, bleibt rot (#4348), aber nur auf demselben
    /// Branch.</summary>
    [Test]
    procedure PendingWorkflowStaysRed;
    /// <summary>Mit Workflow im Job zählt dessen letzter Lauf, auch ein übersprungener.</summary>
    [Test]
    procedure NamedWorkflowKeepsLastRun;
    /// <summary>Wiederholter Lauf: Von Artefakten gleichen Namens zählt nur das neueste.</summary>
    [Test]
    procedure RerunCountsNewestArtifactOnly;
    /// <summary>Lässt sich ein Bericht nicht laden, bleiben die Tests unbekannt statt halb gezählt.</summary>
    [Test]
    procedure IncompleteArtifactsAreNotCounted;
    /// <summary>Das Token geht als Bearer an api.github.com.</summary>
    [Test]
    procedure LoginSendsTokenToApi;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.CiArchive,
  Atlas.IDE.Tracker.Issues.Providers.GitHubActions;

const
  cRunsPrefix = 'https://api.github.com/repos/beispiel/atlas/actions/workflows/ci.yml/runs';
  cArtifacts = 'https://api.github.com/repos/beispiel/atlas/actions/runs/900/artifacts?per_page=100';
  cRepository = 'beispiel/atlas';
  cDownload = 'https://api.github.com/repos/beispiel/atlas/actions/artifacts/%d/zip';

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('github', 'https://github.com', 'beispiel/atlas/ci.yml', True, 'feature/1435 ci');
end;

function Run(const AStatus, AConclusion: string): string;
begin
  Result := '{"total_count": 1, "workflow_runs": [{"id": 900, "run_number": 7, "status": "' + AStatus +
    '", "run_started_at": "2027-01-02T08:00:00Z", "conclusion": ' + AConclusion + ', "head_repository": {"full_name": "Beispiel/Atlas"}}]}';
end;

/// <summary>Ein Artefakt in der Antwort von GitHub.</summary>
function Artifact(AId: Integer; const AName: string; ASize: Integer = 1000; AExpired: Boolean = False): string;
const
  cFlags: array[Boolean] of string = ('false', 'true');
begin
  Result := Format('{"id": %d, "name": "%s", "size_in_bytes": %d, "expired": %s}', [AId, AName, ASize,
    cFlags[AExpired]]);
end;

/// <summary>Antwort von GitHub mit den Artefakten AItems.</summary>
function Artifacts(const AItems: array of string): string;
begin
  Result := Format('{"total_count": %d, "artifacts": [%s]}', [Length(AItems), string.Join(',', AItems)]);
end;

/// <summary>Kennungen der gewählten Artefakte, je mit Semikolon abgeschlossen.</summary>
function Chosen(const AItems: array of string): string;
var
  mId: Int64;
begin
  Result := '';
  for mId in TAtlasGitHubActionsProvider.ReportArtifacts(Artifacts(AItems)) do
  begin
    Result := Result + IntToStr(mId) + ';';
  end;
end;

function OutcomeOfRun(const AConclusion: string): TAtlasCiOutcome;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Run('completed', '"' + AConclusion + '"'), cRepository, mBuild,
    mError));
  Result := mBuild.Outcome;
end;

{ TAtlasGitHubActionsProviderTests }

procedure TAtlasGitHubActionsProviderTests.RunsApiUrlForGitHubAndEnterprise;
begin
  Assert.AreEqual(cRunsPrefix + '?status=completed&per_page=20&branch=feature%2F1435%20ci',
    TAtlasGitHubActionsProvider.RunsApiUrl(Job));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/actions/runs?status=completed&per_page=20',
    TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', 'https://github.com/', 'beispiel/atlas',
    False, 'main')));
  Assert.AreEqual('https://ghe.firma.de/api/v3/repos/team/kasse/actions/runs?status=completed&per_page=20',
    TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', 'https://ghe.firma.de', 'team/kasse',
    False, '')));
end;

procedure TAtlasGitHubActionsProviderTests.RunsApiUrlNeedsOwnerAndRepository;
begin
  Assert.AreEqual('', TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', 'https://github.com',
    'atlas', False, '')));
  Assert.AreEqual('', TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', 'https://github.com',
    'a/b/c/d', False, '')));
  Assert.AreEqual('', TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', '', 'a/b', False, '')));
end;

procedure TAtlasGitHubActionsProviderTests.ParsesRunFromFixture;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Fixture('GitHubActions', 'runs.json'), cRepository, mBuild,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(482, mBuild.Number);
  Assert.AreEqual(Int64(12345678901), mBuild.RunId);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, mBuild.Outcome);
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 9, 15, 0, 0), mBuild.StartedUtc, 1 / SecsPerDay);
  Assert.AreEqual(Int64(400000), mBuild.DurationMs);
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasGitHubActionsProviderTests.MapsConclusions;
begin
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, OutcomeOfRun('success'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, OutcomeOfRun('neutral'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, OutcomeOfRun('failure'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, OutcomeOfRun('timed_out'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, OutcomeOfRun('startup_failure'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Aborted, OutcomeOfRun('cancelled'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.NotBuilt, OutcomeOfRun('skipped'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.NotBuilt, OutcomeOfRun('action_required'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, OutcomeOfRun('stale'));
end;

procedure TAtlasGitHubActionsProviderTests.RunningRunIsUnknown;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Run('in_progress', 'null'), cRepository, mBuild, mError));
  Assert.AreEqual(7, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, mBuild.Outcome);
end;

procedure TAtlasGitHubActionsProviderTests.NoRunIsNoBuild;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"total_count": 0, "workflow_runs": []}', cRepository, mBuild,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
end;

procedure TAtlasGitHubActionsProviderTests.RejectsInvalidAnswers;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('<html>Login</html>', cRepository, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"message": "x"}', cRepository, mBuild, mError), 'ohne Läufe');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns(
    '{"workflow_runs": [{"status": "completed", "head_repository": {"full_name": "beispiel/atlas"}}]}', cRepository,
    mBuild, mError), 'ohne Nummer');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
end;

procedure TAtlasGitHubActionsProviderTests.FetchReadsStatusWithoutTests;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 200, Run('completed', '"success"'));
  mProvider := TAtlasGitHubActionsProvider.Create;
  Assert.AreEqual('github', mProvider.Name);
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(7, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, mBuild.Outcome);
  Assert.IsFalse(mBuild.TestsKnown);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)), 'ohne Artefakt-Zugriff keine weitere Anfrage');
end;

procedure TAtlasGitHubActionsProviderTests.FetchReportsErrors;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubActionsProvider.Create;
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 404, '{"message": "Not Found"}');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 403, '{"message": "API rate limit exceeded for 203.0.113.7."}');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.RateLimited, mError, 'Limit statt Anmeldung');
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 200, '<html/>');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mTransport.FailWith(TAtlasCiFetchError.Network);
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, mError);
  Assert.IsFalse(mProvider.Fetch(TAtlasCiJob.Create('github', 'https://github.com', 'atlas', False, ''), mKeep, 5000,
    mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)), 'ohne Repository kein Aufruf');
end;

procedure TAtlasGitHubActionsProviderTests.BuildPageShowsRunsOfWorkflow;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasGitHubActionsProvider.Create;
  Assert.AreEqual('https://github.com/beispiel/atlas/actions/workflows/ci.yml?query=branch%3Afeature%2F1435%20ci',
    mProvider.BuildPage(Job, BuildOf(482)));
  Assert.AreEqual('https://ghe.firma.de/team/kasse/actions', mProvider.BuildPage(TAtlasCiJob.Create('github',
    'https://ghe.firma.de', 'team/kasse', False, ''), BuildOf(3)));
  Assert.AreEqual('', mProvider.BuildPage(Job, BuildOf(0)));
end;

procedure TAtlasGitHubActionsProviderTests.BuildPageShowsRun;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasGitHubActionsProvider.Create;
  Assert.AreEqual('https://github.com/beispiel/atlas/actions/runs/12345678901',
    mProvider.BuildPage(Job, BuildOf(482, 12345678901)));
  Assert.AreEqual('https://ghe.firma.de/team/kasse/actions/runs/5', mProvider.BuildPage(TAtlasCiJob.Create('github',
    'https://ghe.firma.de', 'team/kasse', False, ''), BuildOf(3, 5)));
end;

procedure TAtlasGitHubActionsProviderTests.ChoosesReportArtifacts;
var
  mMany: TArray<string>;
  mIndex: Integer;
begin
  Assert.AreEqual('2;4;', Chosen([Artifact(1, 'test-binaries'), Artifact(2, 'JUnit-Win32'), Artifact(3, 'setup'),
    Artifact(4, 'junit-win64')]), 'junit vor test');
  Assert.AreEqual('1;', Chosen([Artifact(1, 'Test results'), Artifact(3, 'setup')]), 'sonst test');
  Assert.AreEqual('', Chosen([Artifact(3, 'setup')]));
  Assert.AreEqual('2;', Chosen([Artifact(1, 'test-binaries', 50 * 1024 * 1024), Artifact(2, 'Test_Results')]),
    'Ergebnisse vor anderem mit test');
  Assert.AreEqual('', Chosen(['{"name": "junit"}']), 'ohne Kennung');
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubActionsProvider.ReportArtifacts('<html/>'))), 'ungültig');
  // Eine Teilsumme wäre falsch: lieber keine Zahlen.
  mMany := nil;
  for mIndex := 0 to TAtlasGitHubActionsProvider.cMaxReportArtifacts do
  begin
    mMany := mMany + [Artifact(mIndex + 1, 'junit' + IntToStr(mIndex))];
  end;
  Assert.AreEqual('', Chosen(mMany), 'zu viele');
end;

procedure TAtlasGitHubActionsProviderTests.LatestIsNoTestReport;
begin
  Assert.AreEqual('2;', Chosen([Artifact(1, 'latest-setup', 50 * 1024 * 1024), Artifact(2, 'tests-win64')]), 'zu groß');
  Assert.AreEqual('2;', Chosen([Artifact(1, 'Latest-Report'), Artifact(2, 'tests-win64')]), 'wie testreport');
  Assert.AreEqual('', Chosen([Artifact(1, 'attestation'), Artifact(2, 'LATEST')]));
  Assert.AreEqual('1;', Chosen([Artifact(1, 'latest-test-results'), Artifact(2, 'setup')]));
  Assert.AreEqual('1;2;', Chosen([Artifact(1, 'UnitTests'), Artifact(2, 'FormatTests')]), 'Wortteile');
end;

procedure TAtlasGitHubActionsProviderTests.FetchReadsTestsFromArtifacts;
var
  mTransport: TFakeArtifactTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeArtifactTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 200, Run('completed', '"failure"'));
  mTransport.Answer(cArtifacts, 200, Artifacts([Artifact(55, 'junit-win32'), Artifact(56, 'junit-win64')]));
  mTransport.AnswerArtifact(Format(cDownload, [55]), 200, TTestCiArchive.Zip(['a.xml'], [TTestCiArchive.cJUnit]));
  mTransport.AnswerArtifact(Format(cDownload, [56]), 200, TTestCiArchive.Zip(['b.xml'], [TTestCiArchive.cJUnit]));
  mProvider := TAtlasGitHubActionsProvider.Create;
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, mBuild.Outcome);
  Assert.AreEqual(Int64(900), mBuild.RunId);
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(2, mBuild.Passed);
  Assert.AreEqual(4, mBuild.Failed);
  Assert.AreEqual(2, mBuild.Skipped);
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.AreEqual(2, Integer(Length(mTransport.Downloads)));
end;

procedure TAtlasGitHubActionsProviderTests.KnownRunLoadsNoArtifactsAgain;
var
  mTransport: TFakeArtifactTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiRefresh;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeArtifactTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 200, Run('completed', '"failure"'));
  mTransport.Answer(cArtifacts, 200, Artifacts([Artifact(55, 'junit')]));
  mTransport.AnswerArtifact(Format(cDownload, [55]), 200, TTestCiArchive.Zip(['a.xml'], [TTestCiArchive.cJUnit]));
  mProvider := TAtlasGitHubActionsProvider.Create;
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(mProvider.Refresh(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual(1, Integer(Length(mTransport.Downloads)), 'noch nicht bekannt');
  Assert.IsTrue(mProvider.Refresh(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual(1, Integer(Length(mTransport.Downloads)), 'derselbe Lauf');
  Assert.AreEqual(3, Integer(Length(mTransport.Calls)), 'auch die Liste nicht');
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(1, mBuild.Passed);
  Assert.AreEqual(2, mBuild.Failed);
  Assert.AreEqual(1, mBuild.Skipped);
  Assert.AreEqual(2, Integer(Length(mBuild.Failures)));
  // Der bekannte Stand stammt vom ersten Versuch desselben Laufs.
  mBuild.StartedUtc := mBuild.StartedUtc - OneHour;
  Assert.IsTrue(mProvider.Refresh(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual(2, Integer(Length(mTransport.Downloads)), 'wiederholter Lauf');
  mBuild.TestsKnown := False;
  Assert.IsTrue(mProvider.Refresh(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual(3, Integer(Length(mTransport.Downloads)), 'Tests waren unbekannt');
end;

procedure TAtlasGitHubActionsProviderTests.FetchWithoutArtifactKeepsTestsUnknown;
var
  mTransport: TFakeArtifactTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitHubActionsProvider.Create;
  mTransport := TFakeArtifactTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cRunsPrefix, 200, Run('completed', '"success"'));
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError), 'keine Artefakte');
  Assert.AreEqual(0, Integer(Length(mTransport.Downloads)));
  mTransport.Answer(cArtifacts, 200, Artifacts([Artifact(55, 'junit-1'), Artifact(56, 'junit-2')]));
  mTransport.AnswerArtifact(Format(cDownload, [55]), 200, TTestCiArchive.Zip(['a.xml'], [TTestCiArchive.cJUnit]));
  mTransport.AnswerArtifact(Format(cDownload, [56]), 401, nil);
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError), 'ohne Anmeldung');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, mBuild.Outcome);
  Assert.IsFalse(mBuild.TestsKnown);
  Assert.AreEqual(2, Integer(Length(mTransport.Downloads)));
  mTransport.Anonymous := True;
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError), 'ohne Token');
  Assert.AreEqual(2, Integer(Length(mTransport.Downloads)), 'ohne Token nicht erst fragen');
end;

procedure TAtlasGitHubActionsProviderTests.RunsOfForksDoNotCount;
const
  cRun = '{"id": %d, "run_number": %d, "status": "completed", "conclusion": "%s", "head_repository": %s}';
  cFork = '{"full_name": "fremd/atlas"}';
var
  mFork, mDeleted, mOwn: string;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mFork := Format(cRun, [903, 9, 'failure', cFork]);
  mDeleted := Format(cRun, [902, 8, 'failure', 'null']);
  mOwn := Format(cRun, [901, 7, 'success', '{"full_name": "Beispiel/Atlas"}']);
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns('{"workflow_runs": [' + mFork + ',' + mDeleted + ',' + mOwn +
    ']}', cRepository, mBuild, mError));
  Assert.AreEqual(Int64(901), mBuild.RunId);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, mBuild.Outcome);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"workflow_runs": [' + mFork + ']}', cRepository, mBuild,
    mError), 'nur Forks');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
end;

procedure TAtlasGitHubActionsProviderTests.RenamedRepositoryCounts;
const
  cRun = '{"workflow_runs": [{"id": 901, "run_number": 7, "status": "completed", "conclusion": "success", ' +
    '"repository": {"id": 4711, "full_name": "neu/atlas"}, "head_repository": {"id": %d, "full_name": "%s"}}]}';
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Format(cRun, [4711, 'neu/atlas']), cRepository, mBuild, mError),
    'umbenannt');
  Assert.AreEqual(Int64(901), mBuild.RunId);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns(Format(cRun, [815, 'fremd/atlas']), cRepository, mBuild,
    mError), 'Fork');
end;

/// <summary>Eigener Lauf AId des Workflows AWorkflow zum Commit ASha.</summary>
function WorkflowRun(AId, AWorkflow: Integer; const ASha, AConclusion: string): string;
begin
  Result := Format('{"id": %d, "run_number": %d, "name": "Ablauf %d", "workflow_id": %d, "head_sha": "%s", ' +
    '"status": "completed", "conclusion": "%s", "head_repository": {"full_name": "beispiel/atlas"}}',
    [AId, AId - 900, AWorkflow, AWorkflow, ASha, AConclusion]);
end;

/// <summary>Kennung, Ergebnis und Workflow des Laufs, den der Job AJob bei den Läufen ARuns (neueste zuerst) zeigt.
/// </summary>
function ShownRun(const AJob: string; const ARuns: array of string): string;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mJob: TAtlasCiJob;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mJob := TAtlasCiJob.Create('github', 'https://github.com', AJob, False, '');
  mTransport.Answer(TAtlasGitHubActionsProvider.RunsApiUrl(mJob), 200, '{"workflow_runs": [' +
    string.Join(',', ARuns) + ']}');
  mProvider := TAtlasGitHubActionsProvider.Create;
  if mProvider.Fetch(mJob, mKeep, 5000, mBuild, mError) then
  begin
    Result := IntToStr(mBuild.RunId) + ' ' + TAtlasCiBuild.OutcomeKey(mBuild.Outcome) + ' ' + mBuild.Workflow;
  end
  else
  begin
    Result := TAtlasCiBuild.ErrorKey(mError);
  end;
end;

procedure TAtlasGitHubActionsProviderTests.WorstWorkflowOfCommitCounts;
begin
  Assert.AreEqual('901 failure Ablauf 1', ShownRun(cRepository, [WorkflowRun(903, 3, 'b', 'success'),
    WorkflowRun(902, 2, 'b', 'cancelled'), WorkflowRun(901, 1, 'b', 'failure')]));
  Assert.AreEqual('902 aborted Ablauf 2', ShownRun(cRepository, [WorkflowRun(903, 3, 'b', 'success'),
    WorkflowRun(902, 2, 'b', 'cancelled')]), 'abgebrochen vor erfolgreich');
  Assert.AreEqual('902 failure Ablauf 2', ShownRun(cRepository, [WorkflowRun(902, 2, 'b', 'failure'),
    WorkflowRun(901, 1, 'b', 'failure')]), 'gleich schlecht: der neueste');
end;

procedure TAtlasGitHubActionsProviderTests.SkippedWorkflowsDoNotCount;
begin
  Assert.AreEqual('901 success Ablauf 1', ShownRun(cRepository, [WorkflowRun(903, 3, 'c', 'skipped'),
    WorkflowRun(902, 2, 'b', 'neutral'), WorkflowRun(901, 1, 'b', 'success')]));
  Assert.AreEqual('903 notBuilt Ablauf 3', ShownRun(cRepository, [WorkflowRun(903, 3, 'b', 'skipped'),
    WorkflowRun(902, 2, 'b', 'neutral')]));
end;

procedure TAtlasGitHubActionsProviderTests.OlderRunsDoNotCount;
begin
  Assert.AreEqual('904 success Ablauf 1', ShownRun(cRepository, [WorkflowRun(904, 1, 'b', 'success'),
    WorkflowRun(903, 2, 'b', 'success'), WorkflowRun(902, 1, 'b', 'failure'), WorkflowRun(901, 2, 'a', 'failure')]));
end;

procedure TAtlasGitHubActionsProviderTests.PendingWorkflowStaysRed;
const
  cBranch = '{"head_branch": "%s", ';
var
  mFast, mTests: string;
begin
  mFast := WorkflowRun(904, 2, 'b', 'success');
  mTests := WorkflowRun(902, 1, 'a', 'failure');
  Assert.AreEqual('902 failure Ablauf 1', ShownRun(cRepository, [mFast, mTests, WorkflowRun(901, 1, 'o', 'success')]),
    'Tests laufen noch');
  Assert.AreEqual('904 success Ablauf 2', ShownRun(cRepository, [mFast, WorkflowRun(903, 1, 'a', 'success'), mTests]),
    'zuletzt grün');
  Assert.AreEqual('904 success Ablauf 2', ShownRun(cRepository, [mFast, WorkflowRun(903, 1, 'a', 'cancelled')]),
    'nur rote zählen');
  Assert.AreEqual('904 success Ablauf 2', ShownRun(cRepository, [Format(cBranch, ['main']) + Copy(mFast, 2, MaxInt),
    Format(cBranch, ['versuch']) + Copy(mTests, 2, MaxInt)]), 'anderer Branch');
end;

procedure TAtlasGitHubActionsProviderTests.NamedWorkflowKeepsLastRun;
begin
  Assert.AreEqual('902 notBuilt ', ShownRun(cRepository + '/ci.yml', [WorkflowRun(902, 1, 'b', 'skipped'),
    WorkflowRun(901, 1, 'b', 'failure')]));
end;

procedure TAtlasGitHubActionsProviderTests.RerunCountsNewestArtifactOnly;
begin
  Assert.AreEqual('9;5;', Chosen([Artifact(4, 'junit-win32'), Artifact(5, 'junit-win64'),
    Artifact(9, 'junit-win32'), Artifact(3, 'junit-win64')]));
  Assert.AreEqual('9;', Chosen([Artifact(9, 'junit'), Artifact(4, 'junit', 1000, True)]), 'alter Versuch abgelaufen');
end;

procedure TAtlasGitHubActionsProviderTests.IncompleteArtifactsAreNotCounted;
begin
  Assert.AreEqual('', Chosen([Artifact(1, 'junit-win32', 50 * 1024 * 1024), Artifact(2, 'junit-win64')]), 'zu groß');
  Assert.AreEqual('', Chosen([Artifact(1, 'junit-win32', 1000, True), Artifact(2, 'junit-win64')]), 'abgelaufen');
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubActionsProvider.ReportArtifacts('{"total_count": 101, "artifacts": [' +
    Artifact(1, 'junit') + ']}'))), 'nicht alle Artefakte gelistet');
end;

procedure TAtlasGitHubActionsProviderTests.LoginSendsTokenToApi;
var
  mProvider: IAtlasCiProvider;
  mLogin: TAtlasCiLogin;
begin
  mProvider := TAtlasGitHubActionsProvider.Create;
  mLogin := mProvider.Login(Job);
  Assert.AreEqual<TAtlasCiLoginKind>(TAtlasCiLoginKind.Token, mLogin.Kind);
  Assert.AreEqual('https://api.github.com', mLogin.Server);
  Assert.AreEqual('https://ghe.firma.de', mProvider.Login(TAtlasCiJob.Create('github', 'https://ghe.firma.de/',
    'team/kasse', False, '')).Server);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubActionsProviderTests);

end.
