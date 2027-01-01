unit Atlas.IDE.Tracker.Issues.Internals.IssueViewRules.Tests;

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
    /// <summary>Links „issue:312“ im Text (#1123): Adresse aus dem Zugang, ohne ihn keine.</summary>
    [Test]
    procedure IssueUrlAsksTheTracker;
    /// <summary>Tests der Checkliste (#2644): Marken in den Stücken, ihre Ziele und nur ihre.</summary>
    [Test]
    procedure MarksTestsOfTasks;
    /// <summary>Zeichen und Personen einer Reaktion (#2457).</summary>
    [Test]
    procedure NamesReactions;
    /// <summary>Textfelder (#3640): leere und ausgeblendete fehlen, die Namen aus issues.acceptanceFields sind
    /// Akzeptanzkriterien, der Schalter nimmt alle weg.</summary>
    [Test]
    procedure SectionsOfTextFields;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules;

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

/// <summary>Gezeigte Textfelder mit ASettings: Namen, Akzeptanzkriterien mit „*“, mit „|“ getrennt.</summary>
function SectionNames(const ASettings: TAtlasPluginSettings; const ADetails: TAtlasTrackerDetails): string;
var
  mSource: TAtlasSettingsSource;
  mRules: IAtlasIssueViewRules;
  mSection: TAtlasIssueTextSection;
begin
  Result := '';
  mSource := TAtlasSettings.Source;
  try
    TAtlasSettings.Use(TTestSettings.Fixed(ASettings));
    mRules := TAtlasIssueViewRules.Create;
    for mSection in mRules.TextFields(ADetails) do
    begin
      Result := Result + mSection.Name;
      if mSection.Acceptance then
      begin
        Result := Result + '*';
      end;
      Result := Result + '|';
    end;
  finally
    TAtlasSettings.Use(mSource);
  end;
end;

procedure TAtlasIssueViewRulesTests.SectionsOfTextFields;
var
  mSettings: TAtlasPluginSettings;
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.TextFields := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create('Notiz', 'Text'),
    TAtlasTrackerTextField.Create('Leer', ''),
    TAtlasTrackerTextField.Create('akzeptanzkriterien', '- [ ] a'));
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('Notiz|akzeptanzkriterien*|', SectionNames(mSettings, mDetails));
  PutSetting(mSettings, 'IssuesAcceptanceFields', 'Notiz');
  Assert.AreEqual('Notiz*|akzeptanzkriterien|', SectionNames(mSettings, mDetails));
  PutSetting(mSettings, 'IssuesPreviewHiddenTextFields', 'notiz');
  Assert.AreEqual('akzeptanzkriterien|', SectionNames(mSettings, mDetails), 'ausgeblendet');
  PutSetting(mSettings, 'IssuesPreviewTextFields', False);
  Assert.AreEqual('', SectionNames(mSettings, mDetails), 'abgeschaltet');
end;

procedure TAtlasIssueViewRulesTests.NamesReactions;
var
  mRules: IAtlasIssueViewRules;
  mReaction: TAtlasTrackerReaction;
begin
  mRules := TAtlasIssueViewRules.Create;
  mReaction := Default(TAtlasTrackerReaction);
  mReaction.Name := 'thumbs-up';
  mReaction.Count := 1;
  mReaction.People := TArray<string>.Create('Anna Berger');
  Assert.AreEqual(#$D83D#$DC4D, mRules.ReactionSymbol(mReaction.Name));
  Assert.AreEqual('hurra', mRules.ReactionSymbol('hurra'));
  Assert.AreEqual('Anna Berger', mRules.ReactionHint(mReaction));
  mReaction.People := nil;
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
  mRules := TAtlasIssueViewRules.Create(mLinker, nil);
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

procedure TAtlasIssueViewRulesTests.IssueUrlAsksTheTracker;
var
  mRules: IAtlasIssueViewRules;
begin
  mRules := TAtlasIssueViewRules.Create(nil,
    function(const AKey: string): string
    begin
      Result := 'https://tracker.example.com/' + AKey;
    end);
  Assert.AreEqual('https://tracker.example.com/312', mRules.IssueUrl('312'));
  mRules := TAtlasIssueViewRules.Create;
  Assert.AreEqual('', mRules.IssueUrl('312'));
end;

procedure TAtlasIssueViewRulesTests.MarksTestsOfTasks;
var
  mRules: IAtlasIssueViewRules;
  mReport: TAtlasChecklistTestsReport;
  mRuns: TAtlasDocRuns;
  mMark: TAtlasChecklistTestMark;
begin
  mRules := TAtlasIssueViewRules.Create;
  mReport := Default(TAtlasChecklistTestsReport);
  SetLength(mReport.Items, 1);
  mReport.Items[0].Item.Text := 'eins';
  SetLength(mReport.Items[0].Tests, 1);
  mReport.Items[0].Tests[0].Name := 'Lauf.Tests.TLauf.Grenze';
  mReport.Items[0].Tests[0].State := TAtlasLinkedTestState.Passed;
  mRuns := mRules.TaskTests(mRules.Segments('- [ ] eins', TAtlasMarkdownTasks.Clickable), mReport,
    'kein Test')[0].Doc.Sections[0].Runs;
  Assert.AreEqual('TLauf.Grenze ✓', mRuns[High(mRuns)].Text);
  Assert.IsTrue(mRules.TestMarkOf(mRuns[High(mRuns)].Target, mMark));
  Assert.AreEqual('Lauf.Tests.TLauf.Grenze', mMark.Test);
  Assert.IsFalse(mRules.TestMarkOf('atlas-task:3', mMark));
  mReport := Default(TAtlasChecklistTestsReport);
  mRuns := nil;
end;

end.
