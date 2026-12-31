/// <summary>Regeln der Ansicht „Meine Issues“ (IAtlasMyIssuesRules): „Prüfen …“, Felder einer Zeile, Branch für
/// „Beginnen“.</summary>
/// <remarks>
/// Regeln der Ansicht „Meine Issues“ (#765, #3093): „Prüfen …“ statt „Beginnen“
/// (#2126), Felder einer Zeile und Branch für „Beginnen“. Die Ansicht in
/// Hosting sieht sie nur über IAtlasMyIssuesRules (Contract.MyIssuesView);
/// gerechnet wird hier mit TAtlasTrackerReview und TAtlasMyIssues.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MyIssuesRules;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

type
  TAtlasMyIssuesRules = class(TInterfacedObject, IAtlasMyIssuesRules)
  public
    /// <inheritdoc/>
    function Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
    /// <inheritdoc/>
    function Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
    /// <inheritdoc/>
    function StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Review;

{ TAtlasMyIssuesRules }

function TAtlasMyIssuesRules.Reviews(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := TAtlasTrackerReview.Reviews(AView, AIssue);
end;

function TAtlasMyIssuesRules.Fields(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<string>;
begin
  Result := TAtlasMyIssues.Fields(AIssue, AView.Options.Tags);
end;

function TAtlasMyIssuesRules.StartBranch(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): string;
var
  mPlan: TAtlasIssueStartPlan;
begin
  Result := '';
  mPlan := TAtlasMyIssues.PlanStart(AView.VcsKind, AView.Options, AIssue);
  if (mPlan.Mode = TAtlasIssueStart.Branch) and mPlan.Valid then
  begin
    Result := mPlan.Branch;
  end;
end;

end.
