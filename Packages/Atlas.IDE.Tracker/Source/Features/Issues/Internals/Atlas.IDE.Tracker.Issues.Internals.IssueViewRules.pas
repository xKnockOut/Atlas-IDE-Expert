/// <summary>Entscheidungen der Ansicht „Atlas-Issue“ (IAtlasIssueViewRules) über Vorschau, Markdown, Checklisten und
/// mehr.</summary>
/// <remarks>
/// Entscheidungen der Ansicht „Atlas-Issue“ (#1264, #3093): IAtlasIssueViewRules über die Logik der Vorschau,
/// des Markdowns, der Checklisten und ihrer Tests (#2644), der Verknüpfungen und der Zusammenfassung. Die
/// Steuerung (TAtlasIdeIssuePreview) gibt sie dem Fenster mit SetRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueViewRules;

interface

uses
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Verlinkt Issue-Kennungen in ASegments (#2645).</summary>
  TAtlasIssueTextLinker = reference to function(const ASegments: TArray<TAtlasMarkdownSegment>):
    TArray<TAtlasMarkdownSegment>;

  TAtlasIssueViewRules = class(TInterfacedObject, IAtlasIssueViewRules)
  private
    FComment: IAtlasCommentRules;
    FLinker: TAtlasIssueTextLinker;
    FIssueUrl: TAtlasDocIssueUrl;
  public
    /// <summary>Regeln mit den Regeln des Kommentarfelds; Issue-Kennungen und Issue-Links im Text bleiben Text.
    /// </summary>
    constructor Create; overload;
    /// <summary>Wie oben; ALinker verlinkt Issue-Kennungen im Text (#2645), AIssueUrl nennt die Adressen der Links
    /// „issue:312“ (#1123; nil: sie bleiben Text).</summary>
    constructor Create(const ALinker: TAtlasIssueTextLinker; const AIssueUrl: TAtlasDocIssueUrl); overload;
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
    function TaskTests(const ASegments: TArray<TAtlasMarkdownSegment>; const AReport: TAtlasChecklistTestsReport;
      const ANoTest: string): TArray<TAtlasMarkdownSegment>;
    /// <inheritdoc/>
    function TestMarkOf(const ATarget: string; out AMark: TAtlasChecklistTestMark): Boolean;
    /// <inheritdoc/>
    function IsIssueLink(const ATarget: string): Boolean;
    /// <inheritdoc/>
    function IssueUrl(const AKey: string): string;
    /// <inheritdoc/>
    function ChecklistProgress(const AText: string): TAtlasChecklistProgress;
    /// <inheritdoc/>
    function TextFields(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueTextSection>;
    /// <summary>Fortschritt der gezeigten Akzeptanzkriterien (#3640) von ADetails nach den Einstellungen.</summary>
    class function Acceptance(const ADetails: TAtlasTrackerDetails): TAtlasChecklistProgress; static;
    /// <inheritdoc/>
    function LinkGroups(const ALinks: TArray<TAtlasTrackerLink>): TArray<TAtlasTrackerLinkGroup>;
    /// <inheritdoc/>
    function LinkMark(const ALink: TAtlasTrackerLink): TAtlasTrackerLinkMark;
    /// <inheritdoc/>
    function LinkProgressText(ADone, ATotal: Integer): string;
    /// <inheritdoc/>
    function SummaryAsComment(const ASummary: TAtlasIssueSummary; const AHeads: TAtlasIssueSummaryHeads): string;
    /// <inheritdoc/>
    function ReactionSymbol(const AName: string): string;
    /// <inheritdoc/>
    function ReactionHint(const AReaction: TAtlasTrackerReaction): string;
    /// <inheritdoc/>
    function Comment: IAtlasCommentRules;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TextFields,
  Atlas.Plugin.Markdown.Doc,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestChips,
  Atlas.IDE.Tracker.Issues.Internals.Links,
  Atlas.IDE.Tracker.Issues.Internals.Reactions,
  Atlas.IDE.Tracker.Issues.Internals.AiSummary,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.IDE.Tracker.Issues.Internals.CommentRules,
  Atlas.Text.Lists;

constructor TAtlasIssueViewRules.Create;
begin
  inherited Create;
  FComment := TAtlasCommentRules.Create;
end;

constructor TAtlasIssueViewRules.Create(const ALinker: TAtlasIssueTextLinker;
  const AIssueUrl: TAtlasDocIssueUrl);
begin
  Create;
  FLinker := ALinker;
  FIssueUrl := AIssueUrl;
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
  Result := TAtlasMarkdown.Segments(AText, ATasks);
  if Assigned(FLinker) then
  begin
    Result := FLinker(Result);
  end;
end;

class function TAtlasIssueViewRules.Acceptance(const ADetails: TAtlasTrackerDetails): TAtlasChecklistProgress;
var
  mSettings: TAtlasTrackerIssuesValues;
begin
  Result := TAtlasChecklistProgress.Create(0, 0);
  mSettings := TAtlasTrackerIssuesSettings.Current;
  if mSettings.IssuesPreviewTextFields then
  begin
    Result := TAtlasIssueTextFields.Progress(TAtlasIssueTextFields.Acceptance(
      TAtlasIssueTextFields.Visible(ADetails.TextFields,
      TTextLists.Parse(mSettings.IssuesPreviewHiddenTextFields)),
      TTextLists.Parse(mSettings.IssuesAcceptanceFields)));
  end;
end;

function TAtlasIssueViewRules.TextFields(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueTextSection>;
var
  mField: TAtlasTrackerTextField;
  mSection: TAtlasIssueTextSection;
  mAcceptance: TArray<string>;
begin
  Result := nil;
  if not TAtlasTrackerIssuesSettings.Current.IssuesPreviewTextFields then
  begin
    Exit;
  end;
  mAcceptance := TTextLists.Parse(TAtlasTrackerIssuesSettings.Current.IssuesAcceptanceFields);
  for mField in TAtlasIssueTextFields.Visible(ADetails.TextFields,
    TTextLists.Parse(TAtlasTrackerIssuesSettings.Current.IssuesPreviewHiddenTextFields)) do
  begin
    mSection.Name := mField.Name;
    mSection.Text := mField.Text;
    mSection.Acceptance := TAtlasIssueTextFields.IsNamed(mField.Name, mAcceptance);
    Result := Result + [mSection];
  end;
end;

function TAtlasIssueViewRules.TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
begin
  Result := TAtlasMarkdown.TaskIndexOf(ATarget, AIndex);
end;

function TAtlasIssueViewRules.TaskTests(const ASegments: TArray<TAtlasMarkdownSegment>;
  const AReport: TAtlasChecklistTestsReport; const ANoTest: string): TArray<TAtlasMarkdownSegment>;
begin
  Result := TAtlasChecklistTestChips.WithMarks(ASegments, AReport, ANoTest);
end;

function TAtlasIssueViewRules.TestMarkOf(const ATarget: string; out AMark: TAtlasChecklistTestMark): Boolean;
begin
  Result := TAtlasChecklistTestChips.MarkOf(ATarget, AMark);
end;

function TAtlasIssueViewRules.IsIssueLink(const ATarget: string): Boolean;
begin
  Result := TAtlasIssueTextLinks.IsIssue(ATarget);
end;

function TAtlasIssueViewRules.IssueUrl(const AKey: string): string;
begin
  Result := '';
  if Assigned(FIssueUrl) then
  begin
    Result := FIssueUrl(AKey);
  end;
end;

function TAtlasIssueViewRules.ChecklistProgress(const AText: string): TAtlasChecklistProgress;
begin
  Result := TAtlasChecklist.Progress(AText);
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

function TAtlasIssueViewRules.ReactionSymbol(const AName: string): string;
begin
  Result := TAtlasReactions.Symbol(AName);
end;

function TAtlasIssueViewRules.ReactionHint(const AReaction: TAtlasTrackerReaction): string;
begin
  Result := TAtlasReactions.Hint(AReaction);
end;

function TAtlasIssueViewRules.Comment: IAtlasCommentRules;
begin
  Result := FComment;
end;

end.
