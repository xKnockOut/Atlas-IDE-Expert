unit Atlas.IDE.Tracker.Issues.Internals.CommitPullPlan.Tests;

// Regeln zu den Pull Requests eines Commits (#2588): welches GitHub-Repository gefragt wird und welche Kennungen der
// Hover zeigt.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Regeln ohne Netz.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommitPullPlanTests = class
  public
    /// <summary>Tracker des Projekts ist das Repository von origin.</summary>
    [Test]
    procedure ProjectTrackerIsRepository;
    /// <summary>Issues in einem eigenen Repository: gefragt wird das von origin.</summary>
    [Test]
    procedure CodeRepositoryWinsOverIssueRepository;
    /// <summary>YouTrack: erst eine Verbindung zu GitHub nennt den Server.</summary>
    [Test]
    procedure YouTrackNeedsGitHubConnection;
    /// <summary>GitHub Enterprise über ssh.</summary>
    [Test]
    procedure EnterpriseServerOverSsh;
    /// <summary>Anderer Server oder kein origin: nichts.</summary>
    [Test]
    procedure OtherServerIsNothing;
    /// <summary>GitHub: nur was der Pull Request schließt, seine eigene Nummer nicht.</summary>
    [Test]
    procedure GitHubKeysFromClosingWords;
    /// <summary>Verweis auf ein fremdes Repository behält es.</summary>
    [Test]
    procedure ClosedIssueInOtherRepository;
    /// <summary>„#N“ im Pull Request meint dessen Repository, nicht das der Issues.</summary>
    [Test]
    procedure BareNumberBelongsToPullRepository;
    /// <summary>YouTrack: jede Kennung des Projekts, keine doppelt.</summary>
    [Test]
    procedure YouTrackKeysFromTitleAndBody;
    /// <summary>Von Hand verknüpfte Issues zählen auch ohne „Closes“ im Text, keins doppelt.</summary>
    [Test]
    procedure LinkedIssuesCountWithoutText;
    /// <summary>Höchstens cMaxKeys.</summary>
    [Test]
    procedure KeysAreLimited;
    /// <summary>Ohne Pull Request bleiben die Kennungen der Nachricht.</summary>
    [Test]
    procedure WithoutPullMessageKeysStay;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks,
  Atlas.IDE.Tracker.Issues.Internals.CommitPullPlan,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

const
  cOrigin = 'https://github.com/beispiel/atlas.git';

function GitHub(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', AProject, '');
end;

function YouTrack: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL', '');
end;

/// <summary>Eine Verbindung zum GitHub unter AUrl.</summary>
function Connection(const AUrl: string): TArray<TAtlasTrackerConnection>;
begin
  SetLength(Result, 1);
  Result[0] := TAtlasTrackerConnection.Create('Code', 'github', AUrl);
end;

/// <summary>Kennungen im Hover, mit Komma: Nachricht AMessage, ein Pull Request #418 mit ATitle und ABody.</summary>
function KeyText(const ATracker: TAtlasTrackerTarget; const AMessage, ATitle, ABody: string): string;
var
  mPattern: TAtlasIssueKeyPattern;
  mPulls: TArray<TAtlasCommitPull>;
  mMatch: TAtlasIssueKeyMatch;
begin
  mPattern := TAtlasCodeLinks.PatternFor(ATracker);
  SetLength(mPulls, 1);
  mPulls[0] := Default(TAtlasCommitPull);
  mPulls[0].Number := 418;
  mPulls[0].Title := ATitle;
  mPulls[0].Body := ABody;
  Result := '';
  for mMatch in TAtlasCommitPullPlan.Keys(mPattern, TAtlasCodeLinks.FindKeys(mPattern, AMessage),
    GitHub('beispiel/atlas'), mPulls) do
  begin
    Result := Result + mMatch.Key + ',';
  end;
end;

/// <summary>Kennungen im Hover, mit Komma: Nachricht AMessage, ein Pull Request #418 ohne Text mit zwei verknüpften
/// Issues; #412 steht doppelt da.</summary>
function LinkedText(const ATracker: TAtlasTrackerTarget; const AMessage: string): string;
var
  mPattern: TAtlasIssueKeyPattern;
  mPulls: TArray<TAtlasCommitPull>;
  mMatch: TAtlasIssueKeyMatch;
begin
  mPattern := TAtlasCodeLinks.PatternFor(ATracker);
  SetLength(mPulls, 1);
  mPulls[0] := Default(TAtlasCommitPull);
  mPulls[0].Number := 418;
  mPulls[0].Title := 'Belege, closes #412';
  mPulls[0].Linked := TArray<string>.Create('beispiel/atlas#412', 'beispiel/belege#3');
  Result := '';
  for mMatch in TAtlasCommitPullPlan.Keys(mPattern, TAtlasCodeLinks.FindKeys(mPattern, AMessage),
    GitHub('beispiel/atlas'), mPulls) do
  begin
    Result := Result + mMatch.Key + ',';
  end;
end;

{ TAtlasCommitPullPlanTests }

procedure TAtlasCommitPullPlanTests.LinkedIssuesCountWithoutText;
begin
  Assert.AreEqual('#7,#412,beispiel/belege#3,', LinkedText(GitHub('beispiel/atlas'), '#7'));
  Assert.AreEqual('#7,beispiel/atlas#412,beispiel/belege#3,', LinkedText(GitHub('beispiel/issues'), '#7'),
    'Issues in einem anderen Repository');
  Assert.AreEqual('ATL-7,', LinkedText(YouTrack, 'ATL-7'), 'YouTrack kennt keine Nummern von GitHub');
end;

procedure TAtlasCommitPullPlanTests.ProjectTrackerIsRepository;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasCommitPullPlan.TargetFor(GitHub('beispiel/atlas'), nil, cOrigin, mTarget));
  Assert.AreEqual('github', mTarget.Provider);
  Assert.AreEqual('beispiel/atlas', mTarget.Project);
  Assert.AreEqual('https://github.com', mTarget.Url);
end;

procedure TAtlasCommitPullPlanTests.CodeRepositoryWinsOverIssueRepository;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasCommitPullPlan.TargetFor(GitHub('beispiel/issues'), nil, 'git@github.com:Beispiel/Atlas.git',
    mTarget));
  Assert.AreEqual('Beispiel/Atlas', mTarget.Project);
end;

procedure TAtlasCommitPullPlanTests.YouTrackNeedsGitHubConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsFalse(TAtlasCommitPullPlan.TargetFor(YouTrack, nil, cOrigin, mTarget));
  Assert.IsTrue(TAtlasCommitPullPlan.TargetFor(YouTrack, Connection('https://github.com'), cOrigin, mTarget));
  Assert.AreEqual('github', mTarget.Provider);
  Assert.AreEqual('beispiel/atlas', mTarget.Project);
end;

procedure TAtlasCommitPullPlanTests.EnterpriseServerOverSsh;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasCommitPullPlan.TargetFor(YouTrack, Connection('https://git.firma.local'),
    'ssh://git@git.firma.local/team/kasse/', mTarget));
  Assert.AreEqual('team/kasse', mTarget.Project);
  Assert.AreEqual('https://git.firma.local', mTarget.Url);
end;

procedure TAtlasCommitPullPlanTests.OtherServerIsNothing;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsFalse(TAtlasCommitPullPlan.TargetFor(GitHub('beispiel/atlas'), Connection('https://github.com'),
    'https://gitlab.com/beispiel/atlas.git', mTarget));
  Assert.IsFalse(TAtlasCommitPullPlan.TargetFor(GitHub('beispiel/atlas'), nil, '', mTarget));
  Assert.IsFalse(TAtlasCommitPullPlan.TargetFor(GitHub('beispiel/atlas'), nil, 'https://github.com/nur-ein-teil',
    mTarget));
end;

procedure TAtlasCommitPullPlanTests.GitHubKeysFromClosingWords;
begin
  Assert.AreEqual('#7,#413,#412,', KeyText(GitHub('beispiel/atlas'), 'Beleg je Drucker (#418), siehe #7',
    'Fixes #413', 'Closes: #412'#10'Teil von #99, siehe #100, Ersatz für #418'));
end;

procedure TAtlasCommitPullPlanTests.ClosedIssueInOtherRepository;
begin
  Assert.AreEqual('beispiel/doku#5,', KeyText(GitHub('beispiel/atlas'), '', '', 'closes beispiel/doku#5'));
end;

procedure TAtlasCommitPullPlanTests.BareNumberBelongsToPullRepository;
begin
  Assert.AreEqual('#418,beispiel/atlas#12,', KeyText(GitHub('beispiel/issues'), 'Titel #418', '', 'closes #12'));
end;

procedure TAtlasCommitPullPlanTests.YouTrackKeysFromTitleAndBody;
begin
  Assert.AreEqual('ATL-1,ATL-2,ATL-3,', KeyText(YouTrack, 'ATL-1: Beleg', 'atl-2 Belege', 'Zu ATL-1 und ATL-3, #12'));
end;

procedure TAtlasCommitPullPlanTests.KeysAreLimited;
var
  mBody: string;
  mIndex: Integer;
begin
  mBody := '';
  for mIndex := 1 to 20 do
  begin
    mBody := mBody + 'ATL-' + IntToStr(mIndex) + ' ';
  end;
  Assert.AreEqual(TAtlasCommitPullPlan.cMaxKeys, Integer(Length(KeyText(YouTrack, '', '', mBody).Split([','],
    TStringSplitOptions.ExcludeEmpty))));
end;

procedure TAtlasCommitPullPlanTests.WithoutPullMessageKeysStay;
var
  mPattern: TAtlasIssueKeyPattern;
begin
  mPattern := TAtlasCodeLinks.PatternFor(GitHub('beispiel/atlas'));
  Assert.AreEqual(1, Integer(Length(TAtlasCommitPullPlan.Keys(mPattern, TAtlasCodeLinks.FindKeys(mPattern,
    'Beleg (#418)'), Default(TAtlasTrackerTarget), nil))));
end;

end.
