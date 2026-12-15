unit Atlas.IDE.Tracker.Issues.Providers.GitHubActions.Tests;

// Tests des CI-Anbieters GitHub Actions ohne Server (#1435): Adressen der
// REST-API (github.com und GitHub Enterprise, mit und ohne Workflow, Branch),
// Lesen des letzten Workflow-Laufs aus einer Beispieldatei
// (Tests\Data\GitHubActions) und Abfragen über einen Transport mit festen
// Antworten: Erfolg, Fehlschlag, laufend, nicht gefunden, ungültige Antwort.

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
    [Test]
    procedure NoRunIsNotFound;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure FetchReadsStatusWithoutTests;
    [Test]
    procedure FetchReportsErrors;
    [Test]
    procedure BuildPageShowsRunsOfWorkflow;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Core.Tracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitHubActions;

const
  cRunsPrefix = 'https://api.github.com/repos/beispiel/atlas/actions/workflows/ci.yml/runs';

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('github', 'https://github.com', 'beispiel/atlas/ci.yml', True, 'feature/1435 ci');
end;

function Run(const AStatus, AConclusion: string): string;
begin
  Result := '{"total_count": 1, "workflow_runs": [{"run_number": 7, "status": "' + AStatus +
    '", "conclusion": ' + AConclusion + '}]}';
end;

function OutcomeOfRun(const AConclusion: string): TAtlasCiOutcome;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Run('completed', '"' + AConclusion + '"'), mBuild, mError));
  Result := mBuild.Outcome;
end;

{ TAtlasGitHubActionsProviderTests }

procedure TAtlasGitHubActionsProviderTests.RunsApiUrlForGitHubAndEnterprise;
begin
  Assert.AreEqual(cRunsPrefix + '?status=completed&per_page=1&branch=feature%2F1435%20ci',
    TAtlasGitHubActionsProvider.RunsApiUrl(Job));
  Assert.AreEqual('https://api.github.com/repos/beispiel/atlas/actions/runs?status=completed&per_page=1',
    TAtlasGitHubActionsProvider.RunsApiUrl(TAtlasCiJob.Create('github', 'https://github.com/', 'beispiel/atlas',
    False, 'main')));
  Assert.AreEqual('https://ghe.firma.de/api/v3/repos/team/kasse/actions/runs?status=completed&per_page=1',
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
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Fixture('GitHubActions', 'runs.json'), mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(482, mBuild.Number);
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
  Assert.IsTrue(TAtlasGitHubActionsProvider.ParseRuns(Run('in_progress', 'null'), mBuild, mError));
  Assert.AreEqual(7, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, mBuild.Outcome);
end;

procedure TAtlasGitHubActionsProviderTests.NoRunIsNotFound;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"total_count": 0, "workflow_runs": []}', mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
end;

procedure TAtlasGitHubActionsProviderTests.RejectsInvalidAnswers;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('<html>Login</html>', mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"message": "x"}', mBuild, mError), 'ohne Läufe');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasGitHubActionsProvider.ParseRuns('{"workflow_runs": [{"status": "completed"}]}', mBuild,
    mError), 'ohne Nummer');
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
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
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
    mProvider.BuildPage(Job, 482));
  Assert.AreEqual('https://ghe.firma.de/team/kasse/actions', mProvider.BuildPage(TAtlasCiJob.Create('github',
    'https://ghe.firma.de', 'team/kasse', False, ''), 3));
  Assert.AreEqual('', mProvider.BuildPage(Job, 0));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubActionsProviderTests);

end.
