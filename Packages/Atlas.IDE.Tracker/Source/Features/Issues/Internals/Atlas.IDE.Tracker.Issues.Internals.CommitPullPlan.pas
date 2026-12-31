/// <summary>Regeln zu den Pull Requests eines Commits: Repository wählen, Kennungen zusammenführen.</summary>
/// <remarks>
/// Regeln zu den Pull Requests eines Commits (#2588), ohne Zustand und Netz:
/// - TargetFor: Das Repository steht in origin der Arbeitskopie. Gefragt wird
///   nur, wenn der Tracker des Projekts oder eine eingetragene Verbindung ein
///   GitHub auf demselben Server ist; mit YouTrack also erst mit einer zweiten
///   Verbindung zu GitHub.
/// - Keys: Kennungen der Commit-Nachricht, dazu die der Pull Requests. Bei
///   GitHub zählt im Pull Request nur, was er schließt („Closes #412“ im Text
///   oder von Hand verknüpft), bei YouTrack jede Kennung des Projekts. Die
///   Nummern der Pull Requests selbst („Titel (#418)“ nach einem Squash) sind
///   keine Issues.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommitPullPlan;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

type
  /// <summary>Repository und Kennungen zu den Pull Requests eines Commits.</summary>
  TAtlasCommitPullPlan = class
  public const
    /// <summary>Höchstens so viele Kennungen im Hover.</summary>
    cMaxKeys = 8;
  public
    /// <summary>GitHub-Repository zu AOrigin (URL von origin), wenn AProject oder eine der AConnections auf dessen
    /// Server zeigt; sonst False.</summary>
    class function TargetFor(const AProject: TAtlasTrackerTarget; const AConnections: TArray<TAtlasTrackerConnection>;
      const AOrigin: string; out ATarget: TAtlasTrackerTarget): Boolean; static;
    /// <summary>AKeys (aus der Commit-Nachricht) und die Kennungen aus APulls im Repository ATarget ohne Doppelte,
    /// höchstens cMaxKeys.</summary>
    class function Keys(const APattern: TAtlasIssueKeyPattern; const AKeys: TArray<TAtlasIssueKeyMatch>;
      const ATarget: TAtlasTrackerTarget; const APulls: TArray<TAtlasCommitPull>): TArray<TAtlasIssueKeyMatch>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubLinkedBranches;

/// <summary>AServer ist GitHub und origin (AOrigin) liegt dort: ATarget mit dem Repository von origin.</summary>
function AtOrigin(const AServer: TAtlasTrackerTarget; const AOrigin: string; out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := AServer;
  ATarget.Project := '';
  if SameText(AServer.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    ATarget.Project := TAtlasGitHubLinkedBranches.RepositoryOf(AServer, AOrigin);
  end;
  Result := ATarget.Project <> '';
end;

/// <summary>Kennungen in AText, die der Pull Request im Repository ARepository nennt: bei GitHub nur geschlossene,
/// „#N“ meint dabei ARepository.</summary>
function PullKeys(const APattern: TAtlasIssueKeyPattern; const ARepository, AText: string):
  TArray<TAtlasIssueKeyMatch>;
var
  mMatch: TAtlasIssueKeyMatch;
  mGitHub: Boolean;
begin
  Result := nil;
  mGitHub := SameText(APattern.Provider, TAtlasTrackerTarget.cGitHub);
  for mMatch in TAtlasCodeLinks.FindKeys(APattern, AText) do
  begin
    if mGitHub and not TAtlasGitHubParse.ClosedAt(AText, mMatch.Character + 1) then
    begin
      Continue;
    end;
    Result := Result + [mMatch];
    if mGitHub and (mMatch.Repository = '') and not SameText(APattern.Repository, ARepository) then
    begin
      Result[High(Result)].Repository := ARepository;
      Result[High(Result)].Key := ARepository + mMatch.IssueKey;
    end;
  end;
end;

/// <summary>Kennungen der Issues, die APull laut GitHub schließt; leer mit einem anderen Tracker.</summary>
function LinkedKeys(const APattern: TAtlasIssueKeyPattern; const APull: TAtlasCommitPull): TArray<TAtlasIssueKeyMatch>;
begin
  Result := nil;
  if SameText(APattern.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := TAtlasCodeLinks.FindKeys(APattern, string.Join(' ', APull.Linked));
  end;
end;

/// <summary>Ist AMatch die Nummer eines der APulls im Repository ARepository?</summary>
function IsPull(const APattern: TAtlasIssueKeyPattern; const AMatch: TAtlasIssueKeyMatch; const ARepository: string;
  const APulls: TArray<TAtlasCommitPull>): Boolean;
var
  mPull: TAtlasCommitPull;
  mRepository: string;
begin
  mRepository := AMatch.Repository;
  if mRepository = '' then
  begin
    mRepository := APattern.Repository;
  end;
  if not SameText(APattern.Provider, TAtlasTrackerTarget.cGitHub) or not SameText(mRepository, ARepository) then
  begin
    Exit(False);
  end;
  for mPull in APulls do
  begin
    if mPull.Number = AMatch.Number then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasCommitPullPlan }

class function TAtlasCommitPullPlan.TargetFor(const AProject: TAtlasTrackerTarget;
  const AConnections: TArray<TAtlasTrackerConnection>; const AOrigin: string;
  out ATarget: TAtlasTrackerTarget): Boolean;
var
  mConnection: TAtlasTrackerConnection;
begin
  Result := AtOrigin(AProject, AOrigin, ATarget);
  if Result then
  begin
    Exit;
  end;
  for mConnection in AConnections do
  begin
    if AtOrigin(mConnection.Target, AOrigin, ATarget) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasCommitPullPlan.Keys(const APattern: TAtlasIssueKeyPattern;
  const AKeys: TArray<TAtlasIssueKeyMatch>; const ATarget: TAtlasTrackerTarget;
  const APulls: TArray<TAtlasCommitPull>): TArray<TAtlasIssueKeyMatch>;
var
  mAll: TArray<TAtlasIssueKeyMatch>;
  mPull: TAtlasCommitPull;
  mMatch: TAtlasIssueKeyMatch;
begin
  mAll := Copy(AKeys);
  for mPull in APulls do
  begin
    mAll := mAll + PullKeys(APattern, ATarget.Project, mPull.Title) +
      PullKeys(APattern, ATarget.Project, mPull.Body) + LinkedKeys(APattern, mPull);
  end;
  Result := nil;
  for mMatch in TAtlasCodeLinks.DistinctKeys(mAll) do
  begin
    if (Length(Result) < cMaxKeys) and not IsPull(APattern, mMatch, ATarget.Project, APulls) then
    begin
      Result := Result + [mMatch];
    end;
  end;
end;

end.
