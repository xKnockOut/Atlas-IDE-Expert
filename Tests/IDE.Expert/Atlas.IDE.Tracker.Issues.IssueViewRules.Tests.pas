unit Atlas.IDE.Tracker.Issues.IssueViewRules.Tests;

// Entscheidungen der Ansicht „Atlas-Issue“ (#3093): IAtlasIssueViewRules antwortet wie die Logik der Vorschau,
// des Markdowns, der Checklisten und der Verknüpfungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueViewRulesTests = class
  public
    [Test]
    procedure CommentsAndAnchor;
    [Test]
    procedure TasksAndChecklist;
    [Test]
    procedure LinksGroupAndProgress;
    /// <summary>Kopfzeile, Bilder, Abschnitte, KI-Zusammenfassung und Kommentarregeln wie die Vorschau.</summary>
    [Test]
    procedure BadgesImagesSegmentsAndSummary;
    /// <summary>Issue-Kennungen im Text (#2645): der Verlinker bekommt die Stücke, ohne ihn bleibt es Text.
    /// </summary>
    [Test]
    procedure LinksIssueKeys;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Markdown,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.IssueViewRules;

procedure TAtlasIssueViewRulesTests.CommentsAndAnchor;
var
  mRules: IAtlasIssueViewRules;
  mComments: TArray<TAtlasTrackerComment>;
  mAnchor: TDateTime;
begin
  mRules := TAtlasIssueViewRules.Create;
  mAnchor := EncodeDate(2026, 12, 2) + EncodeTime(10, 0, 0, 0);
  SetLength(mComments, 2);
  mComments[0] := Default(TAtlasTrackerComment);
  mComments[0].Created := mAnchor - 1;
  mComments[1] := Default(TAtlasTrackerComment);
  // Eine Sekunde vor dem Anker zählt noch als neu (Spielraum zwischen Aktivität und Kommentar).
  mComments[1].Created := mAnchor - EncodeTime(0, 0, 1, 0);
  Assert.AreEqual(1, mRules.CommentAt(mComments, mAnchor));
  Assert.IsTrue(mRules.IsNew(mComments[1], mAnchor));
  Assert.IsFalse(mRules.IsNew(mComments[0], mAnchor));
  Assert.AreEqual(0, mRules.CollapsedComments(20, True));
  mComments := nil;
end;

procedure TAtlasIssueViewRulesTests.TasksAndChecklist;
var
  mRules: IAtlasIssueViewRules;
  mIndex: Integer;
  mProgress: TAtlasChecklistProgress;
begin
  mRules := TAtlasIssueViewRules.Create;
  Assert.IsFalse(mRules.TaskIndexOf('https://example.org', mIndex));
  Assert.AreEqual(-1, mIndex);
  Assert.IsTrue(mRules.TaskIndexOf('atlas-task:3', mIndex));
  Assert.AreEqual(3, mIndex);
  mProgress := mRules.ChecklistProgress('- [x] eins' + sLineBreak + '- [ ] zwei');
  Assert.AreEqual(1, mProgress.Done);
  Assert.AreEqual(2, mProgress.Total);
end;

procedure TAtlasIssueViewRulesTests.LinksGroupAndProgress;
var
  mRules: IAtlasIssueViewRules;
  mLinks: TArray<TAtlasTrackerLink>;
  mGroups: TArray<TAtlasTrackerLinkGroup>;
begin
  mRules := TAtlasIssueViewRules.Create;
  SetLength(mLinks, 1);
  mLinks[0] := Default(TAtlasTrackerLink);
  mLinks[0].Kind := TAtlasTrackerLinkKind.Subtask;
  mLinks[0].Key := 'ATL-2';
  mLinks[0].StateKnown := True;
  mLinks[0].Resolved := True;
  mGroups := mRules.LinkGroups(mLinks);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.IsTrue(mRules.LinkMark(mLinks[0]) = TAtlasTrackerLinkMark.Done);
  Assert.AreEqual('2/3', mRules.LinkProgressText(2, 3));
  mLinks := nil;
  mGroups := nil;
end;

procedure TAtlasIssueViewRulesTests.BadgesImagesSegmentsAndSummary;
var
  mRules: IAtlasIssueViewRules;
  mDetails: TAtlasTrackerDetails;
  mBadges: TArray<TAtlasIssueBadge>;
  mSegments: TArray<TAtlasMarkdownSegment>;
  mSummary: TAtlasIssueSummary;
  mHeads: TAtlasIssueSummaryHeads;
begin
  mRules := TAtlasIssueViewRules.Create;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-1';
  mDetails.State := 'Offen';
  mBadges := mRules.Badges(mDetails);
  Assert.AreEqual(1, Integer(Length(mBadges)));
  Assert.AreEqual<TAtlasIssueBadgeKind>(TAtlasIssueBadgeKind.State, mBadges[0].Kind);
  Assert.AreEqual('https://h.de/a.png', mRules.ImageUrl(mDetails, ' https://h.de/a.png '));
  Assert.AreEqual('', mRules.ImageUrl(mDetails, 'fehlt.png'));
  mSegments := mRules.Segments('Vorher' + #10#10 + '![s](bilder/skizze.png)' + #10#10 + 'Nachher',
    TAtlasMarkdownTasks.Clickable);
  Assert.AreEqual(3, Integer(Length(mSegments)));
  Assert.AreEqual<TAtlasMarkdownSegmentKind>(TAtlasMarkdownSegmentKind.Image, mSegments[1].Kind);
  Assert.AreEqual('bilder/skizze.png', mSegments[1].Image.Url);
  mSummary := Default(TAtlasIssueSummary);
  mSummary.NextStep := 'PR prüfen';
  mHeads := Default(TAtlasIssueSummaryHeads);
  mHeads.Title := 'Zusammenfassung';
  mHeads.NextStep := 'Nächster Schritt:';
  Assert.IsTrue(mRules.SummaryAsComment(mSummary, mHeads).StartsWith('**Zusammenfassung**'));
  Assert.IsTrue(mRules.SummaryAsComment(mSummary, mHeads).Contains('**Nächster Schritt:** PR prüfen'));
  Assert.IsNotNull(mRules.Comment);
  Assert.IsTrue(mRules.Comment = mRules.Comment, 'dieselben Kommentarregeln');
  mBadges := nil;
  mSegments := nil;
end;

procedure TAtlasIssueViewRulesTests.LinksIssueKeys;
var
  mRules: IAtlasIssueViewRules;
  mSegments: TArray<TAtlasMarkdownSegment>;
  mLinker: TAtlasIssueTextLinker;
  mSeen: Integer;
begin
  mSeen := 0;
  mLinker :=
    function(const ASegments: TArray<TAtlasMarkdownSegment>): TArray<TAtlasMarkdownSegment>
    begin
      mSeen := Length(ASegments);
      Result := Copy(ASegments, 0, 1);
    end;
  mRules := TAtlasIssueViewRules.Create(mLinker);
  mSegments := mRules.Segments('Vorher' + #10#10 + '![s](bilder/skizze.png)' + #10#10 + 'Nachher',
    TAtlasMarkdownTasks.Boxes);
  Assert.AreEqual(3, mSeen);
  Assert.AreEqual(1, Integer(Length(mSegments)), 'Ergebnis des Verlinkers');
  Assert.IsNotNull(mRules.Comment, 'Regeln des Kommentarfelds auch hier');
  Assert.IsTrue(mRules.IsIssueLink('atlas-issue:#42'));
  Assert.IsFalse(mRules.IsIssueLink('https://example.org/#42'));
  Assert.IsFalse(mRules.IsIssueLink('atlas-task:3'));
  mSegments := nil;
end;

end.
