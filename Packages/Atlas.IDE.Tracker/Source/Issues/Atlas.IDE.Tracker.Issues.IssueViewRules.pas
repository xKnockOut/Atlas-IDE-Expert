/// <summary>Entscheidungen der Ansicht „Atlas-Issue“ (IAtlasIssueViewRules) über Vorschau, Markdown, Checklisten und
/// mehr.</summary>
/// <remarks>
/// Entscheidungen der Ansicht „Atlas-Issue“ (#1264, #3093): IAtlasIssueViewRules über die Logik der Vorschau,
/// des Markdowns, der Checklisten, der Verknüpfungen und der Zusammenfassung. Die Steuerung (TAtlasIdeIssuePreview)
/// gibt sie dem Fenster mit SetRules.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueViewRules;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Markdown,
  Atlas.IDE.Tracker.Issues.Contract.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  TAtlasIssueViewRules = class(TInterfacedObject, IAtlasIssueViewRules)
  private
    FComment: IAtlasCommentRules;
  public
    /// <summary>Regeln mit den Regeln des Kommentarfelds.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Badges(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueBadge>;
    /// <inheritdoc/>
    function CollapsedComments(ACount: Integer; AExpanded: Boolean): Integer;
    /// <inheritdoc/>
    function CommentAt(const AComments: TArray<TAtlasTrackerComment>; AAnchor: TDateTime): Integer;
    /// <inheritdoc/>
    function IsNew(const AComment: TAtlasTrackerComment; AAnchor: TDateTime): Boolean;
    /// <inheritdoc/>
    function ImageUrl(const ADetails: TAtlasTrackerDetails; const AUrl: string): string;
    /// <inheritdoc/>
    function Segments(const AText: string; ATasks: TAtlasMarkdownTasks): TArray<TAtlasMarkdownSegment>;
    /// <inheritdoc/>
    function TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function ChecklistProgress(const AText: string): TAtlasChecklistProgress;
    /// <inheritdoc/>
    function LinkGroups(const ALinks: TArray<TAtlasTrackerLink>): TArray<TAtlasTrackerLinkGroup>;
    /// <inheritdoc/>
    function LinkMark(const ALink: TAtlasTrackerLink): TAtlasTrackerLinkMark;
    /// <inheritdoc/>
    function LinkProgressText(ADone, ATotal: Integer): string;
    /// <inheritdoc/>
    function SummaryAsComment(const ASummary: TAtlasIssueSummary; const AHeads: TAtlasIssueSummaryHeads): string;
    /// <inheritdoc/>
    function Comment: IAtlasCommentRules;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Preview,
  Atlas.IDE.Tracker.Issues.Markdown,
  Atlas.IDE.Tracker.Issues.Checklist,
  Atlas.IDE.Tracker.Issues.Links,
  Atlas.IDE.Tracker.Issues.AiSummary,
  Atlas.IDE.Tracker.Issues.CommentEditor;

constructor TAtlasIssueViewRules.Create;
begin
  inherited Create;
  FComment := TAtlasCommentRules.Create;
end;

function TAtlasIssueViewRules.Badges(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueBadge>;
begin
  Result := TAtlasIssuePreview.Badges(ADetails);
end;

function TAtlasIssueViewRules.CollapsedComments(ACount: Integer; AExpanded: Boolean): Integer;
begin
  Result := TAtlasIssuePreview.CollapsedComments(ACount, AExpanded);
end;

function TAtlasIssueViewRules.CommentAt(const AComments: TArray<TAtlasTrackerComment>; AAnchor: TDateTime): Integer;
begin
  Result := TAtlasIssuePreview.CommentAt(AComments, AAnchor);
end;

function TAtlasIssueViewRules.IsNew(const AComment: TAtlasTrackerComment; AAnchor: TDateTime): Boolean;
begin
  Result := AComment.Created >= AAnchor - TAtlasIssuePreview.cAnchorSlackMs / MSecsPerDay;
end;

function TAtlasIssueViewRules.ImageUrl(const ADetails: TAtlasTrackerDetails; const AUrl: string): string;
begin
  Result := TAtlasIssuePreview.ImageUrl(ADetails, AUrl);
end;

function TAtlasIssueViewRules.Segments(const AText: string; ATasks: TAtlasMarkdownTasks):
  TArray<TAtlasMarkdownSegment>;
begin
  Result := TAtlasTrackerMarkdown.Segments(AText, ATasks);
end;

function TAtlasIssueViewRules.TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
begin
  Result := TAtlasTrackerMarkdown.TaskIndexOf(ATarget, AIndex);
end;

function TAtlasIssueViewRules.ChecklistProgress(const AText: string): TAtlasChecklistProgress;
begin
  Result := TAtlasTrackerChecklist.Progress(AText);
end;

function TAtlasIssueViewRules.LinkGroups(const ALinks: TArray<TAtlasTrackerLink>): TArray<TAtlasTrackerLinkGroup>;
begin
  Result := TAtlasTrackerLinks.Groups(ALinks);
end;

function TAtlasIssueViewRules.LinkMark(const ALink: TAtlasTrackerLink): TAtlasTrackerLinkMark;
begin
  Result := TAtlasTrackerLinks.Mark(ALink);
end;

function TAtlasIssueViewRules.LinkProgressText(ADone, ATotal: Integer): string;
begin
  Result := TAtlasTrackerLinks.ProgressText(ADone, ATotal);
end;

function TAtlasIssueViewRules.SummaryAsComment(const ASummary: TAtlasIssueSummary;
  const AHeads: TAtlasIssueSummaryHeads): string;
begin
  Result := TAtlasIssueSummaries.AsComment(ASummary, AHeads);
end;

function TAtlasIssueViewRules.Comment: IAtlasCommentRules;
begin
  Result := FComment;
end;

end.
