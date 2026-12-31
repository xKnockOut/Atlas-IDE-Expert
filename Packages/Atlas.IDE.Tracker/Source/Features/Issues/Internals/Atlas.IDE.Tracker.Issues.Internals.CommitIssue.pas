/// <summary>Aktives Issue mit Präfix für die Commit-Nachricht (#2587).</summary>
/// <remarks>
/// Aus dem aktiven Issue und issues.commitPattern wird TAtlasCommitIssue aus Atlas.IDE.Base.Foundation.IssueWork:
/// Die Versionsverwaltung schlägt damit die erste Zeile der Commit-Nachricht vor. Ohne VCL und Open Tools API.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommitIssue;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork;

type
  /// <summary>Issue der Commit-Nachricht aus dem aktiven Issue.</summary>
  TAtlasTrackerCommitIssue = class
  public
    /// <summary>AIssue mit dem Präfix nach dem Muster APattern (issues.commitPattern); '' ohne Muster.</summary>
    class function Make(const AIssue: TAtlasIssueWorkIssue; const APattern: string): TAtlasCommitIssue; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues;

{ TAtlasTrackerCommitIssue }

class function TAtlasTrackerCommitIssue.Make(const AIssue: TAtlasIssueWorkIssue;
  const APattern: string): TAtlasCommitIssue;
var
  mActive: TAtlasActiveIssue;
begin
  mActive := TAtlasActiveIssue.Empty;
  mActive.Key := AIssue.Key;
  mActive.Title := AIssue.Title;
  Result.Key := AIssue.Key;
  Result.Title := AIssue.Title;
  Result.Prefix := TAtlasMyIssues.CommitPrefix(mActive, APattern);
end;

end.
