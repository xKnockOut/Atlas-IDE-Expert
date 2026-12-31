unit Atlas.IDE.Tracker.Issues.Internals.Texts.Tests;

// Texte des GitHub-Anbieters im Tracker (#2135): jede Id in beiden Sprachen, gleiche Platzhalter; Meldungen zu
// Status im Projekt (#2134), verknüpftem Branch (#2138) und Pull Request beim Beenden (#2136). Dazu die Texte, die
// der Root selbst bildet (#3093): Build-Ergebnis im Hinweis „rot geworden“, Titel und Kurztext von „Meine Issues“.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Zeilen zum Status im Projekt (#2134).</summary>
    [Test]
    procedure ProjectLines;
    /// <summary>Zeile zum verknüpften Branch (#2138).</summary>
    [Test]
    procedure LinkLine;
    /// <summary>Meldung und Hinderungsgrund zum Pull Request beim Beenden (#2136).</summary>
    [Test]
    procedure PullLinesAndProblem;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerMessagesTests = class
  public
    /// <summary>Build-Ergebnis für den Hinweis „rot geworden“ (#763).</summary>
    [Test]
    procedure BuildTextFollowsOutcome;
    /// <summary>Titel und Kurztext von „Meine Issues“ für Kachel und Statusfeld (#765, #1271).</summary>
    [Test]
    procedure IssuesTitleAndTile;
    /// <summary>#4594: Die Kachel nennt die gezählten Treffer, sonst „10+“.</summary>
    [Test]
    procedure TileCountsAllHits;
    /// <summary>#4594: Bei „Alle“ zählen die Gruppen ganz; eine volle Quelle macht die Summe zur Mindestzahl.</summary>
    [Test]
    procedure TileCountsGroupsAndSources;
    /// <summary>Leiste „Offene Issues nennen diese Unit“ (#2139): Einzahl, Mehrzahl, beide Sprachen.</summary>
    [Test]
    procedure MentionBarText;
  end;

  /// <summary>Meldungen zum Schreiben in den Tracker (#1266, #2134, #2135), auf Englisch geprüft.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasWorkflowMessagesTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Fehler beim Schreiben je Ursache, mit HTTP-Status; 403 heißt „kein Schreibrecht“.</summary>
    [Test]
    procedure WriteErrorNamesCauseAndStatus;
    /// <summary>Fehlende Option im Statusfeld geht jedem Fehler vor; der Text des Trackers wird angehängt.</summary>
    [Test]
    procedure WriteErrorNamesMissingOptionAndReason;
    /// <summary>Steht der Kommentar schon, sagt das der Anfang der Meldung, danach folgt der Grund (#2436).</summary>
    [Test]
    procedure WriteErrorNamesWrittenComment;
    /// <summary>Zusammenfassung: Übergang (mit neuem Zustand), Zustand, Zuständigkeit, Kommentar, Sprint.</summary>
    [Test]
    procedure SummaryTextListsParts;
    /// <summary>Schließen ohne Zustand, als nicht geplant, als Duplikat; mit Zustand nennt ihn nur der
    /// Zustand.</summary>
    [Test]
    procedure SummaryTextNamesCloseKind;
    /// <summary>Beim Beenden nur die erledigten Schritte, in fester Reihenfolge.</summary>
    [Test]
    procedure EndSummaryListsDoneSteps;
    /// <summary>Den Zustand, den das Projekt führte, nennt nur die Zeile zum Projekt (#2134).</summary>
    [Test]
    procedure StartLinesLeaveProjectStateToProjectLine;
    /// <summary>Grund für einen nicht verknüpfbaren Branch je Fehler (#2138).</summary>
    [Test]
    procedure LinkErrorPerFailure;
    /// <summary>Fehler beim Abruf eines Issues je Ursache.</summary>
    [Test]
    procedure FetchErrorPerFailure;
    /// <summary>Lesefehler bei Versionen ohne Zahl der Sekunden; „nicht gefunden“ heißt dort ohne Zugang.</summary>
    [Test]
    procedure VersionReadErrorPerFailure;
    /// <summary>Restliche Fälle der Zeilen zu Projekt, Branch und Pull Request.</summary>
    [Test]
    procedure ProjectLinkAndPullLinesRemainingCases;
    /// <summary>Texte mit Platzhaltern von Board, Zeit und Anhängen; Sprache der Oberfläche.</summary>
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

{ TAtlasGitHubStringsTests }

procedure TAtlasGitHubStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasGitHubTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasGitHubTextId) to High(TAtlasGitHubTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGitHubStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasGitHubStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasGitHubStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasGitHubTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasGitHubTextId) to High(TAtlasGitHubTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasGitHubStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasGitHubStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasGitHubStringsTests.ProjectLines;
var
  mStatus: TAtlasTrackerProjectStatus;
  mSaved: TAtlasLanguage;
  mLines: TArray<string>;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mStatus := Default(TAtlasTrackerProjectStatus);
    Assert.AreEqual(0, Integer(Length(TAtlasGitHubMessages.ProjectLines('#7', mStatus))), 'kein Projekt berührt');
    mStatus.Project := 'Atlas 2.1';
    mStatus.After := 'In Progress';
    mStatus.Added := True;
    mStatus.Several := True;
    mLines := TAtlasGitHubMessages.ProjectLines('#7', mStatus);
    Assert.AreEqual(3, Integer(Length(mLines)));
    Assert.AreEqual('#7: in das Projekt „Atlas 2.1“ aufgenommen', mLines[0]);
    Assert.IsTrue(Pos('issues.github.project', mLines[1]) > 0, mLines[1]);
    Assert.AreEqual('#7: Status im Projekt „Atlas 2.1“ auf In Progress gesetzt', mLines[2]);
    mStatus := Default(TAtlasTrackerProjectStatus);
    mStatus.Project := 'Atlas 2.1';
    mStatus.Before := 'todo';
    mStatus.After := 'Todo';
    mLines := TAtlasGitHubMessages.ProjectLines('#7', mStatus);
    Assert.AreEqual('#7: Status im Projekt „Atlas 2.1“ ist schon Todo', mLines[0]);
    mStatus := Default(TAtlasTrackerProjectStatus);
    mStatus.Denied := True;
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLines := TAtlasGitHubMessages.ProjectLines('#7', mStatus);
    Assert.AreEqual('#7: projects not readable (token without "project" scope), state set as a label', mLines[0]);
    // Fehlende Option: der Fehler sagt es, keine Zeile.
    mStatus := Default(TAtlasTrackerProjectStatus);
    mStatus.Project := 'Atlas 2.1';
    mStatus.MissingOption := 'In Arbeit';
    Assert.AreEqual(0, Integer(Length(TAtlasGitHubMessages.ProjectLines('#7', mStatus))));
  finally
    TAtlasStrings.Language := mSaved;
  end;
  mLines := nil;
end;

procedure TAtlasGitHubStringsTests.LinkLine;
var
  mLink: TAtlasTrackerBranchLink;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mLink := TAtlasTrackerBranchLink.Make(TAtlasTrackerBranchLinkOutcome.None, 'f/7-x');
    Assert.AreEqual('', TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
    mLink.Outcome := TAtlasTrackerBranchLinkOutcome.Created;
    Assert.AreEqual('#7: Branch f/7-x auf GitHub angelegt und mit dem Issue verknüpft',
      TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
    Assert.AreEqual('#7: Branch f/7-x liegt auf GitHub, Abruf oder Auschecken scheiterte (Failed); ' +
      'Branch nur lokal angelegt', TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', 'Failed', mLink, False));
    mLink.Outcome := TAtlasTrackerBranchLinkOutcome.Foreign;
    Assert.AreEqual('#7: origin ist nicht das Repository beispiel/atlas; Branch nur lokal angelegt',
      TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
    TAtlasStrings.Language := TAtlasLanguage.English;
    mLink.Outcome := TAtlasTrackerBranchLinkOutcome.Exists;
    Assert.AreEqual('#7: branch f/7-x already exists; not linked to the issue',
      TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
    mLink.Outcome := TAtlasTrackerBranchLinkOutcome.Failed;
    Assert.AreEqual('#7: branch not created on GitHub (offline); branch created locally only',
      TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', 'offline', mLink, True));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasGitHubStringsTests.PullLinesAndProblem;
var
  mPull: TAtlasTrackerPullResult;
  mLines: TArray<string>;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mPull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Dirty);
    Assert.AreEqual(0, Integer(Length(TAtlasGitHubMessages.PullLines('#7', mPull))));
    Assert.AreNotEqual('', TAtlasGitHubMessages.PullProblem(mPull, 'f/7-x', 'beispiel/atlas'));
    mPull.Outcome := TAtlasTrackerPullOutcome.Foreign;
    Assert.IsTrue(Pos('beispiel/atlas', TAtlasGitHubMessages.PullProblem(mPull, 'f/7-x', 'beispiel/atlas')) > 0);
    mPull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Created);
    mPull.Number := 42;
    mPull.Base := 'main';
    mPull.Url := 'https://github.com/beispiel/atlas/pull/42';
    mPull.ReviewersFailed := True;
    mLines := TAtlasGitHubMessages.PullLines('#7', mPull);
    Assert.AreEqual(2, Integer(Length(mLines)));
    Assert.IsTrue(Pos('#42', mLines[0]) > 0, mLines[0]);
    Assert.IsTrue(Pos('main', mLines[0]) > 0, mLines[0]);
    Assert.IsTrue(Pos(mPull.Url, mLines[0]) > 0, mLines[0]);
    Assert.AreEqual('', TAtlasGitHubMessages.PullProblem(mPull, 'f/7-x', 'beispiel/atlas'));
    TAtlasStrings.Language := TAtlasLanguage.English;
    mPull.Outcome := TAtlasTrackerPullOutcome.Existing;
    mPull.ReviewersFailed := False;
    mLines := TAtlasGitHubMessages.PullLines('#7', mPull);
    Assert.AreEqual(1, Integer(Length(mLines)));
    Assert.IsTrue(Pos('#42', mLines[0]) > 0, mLines[0]);
  finally
    TAtlasStrings.Language := mSaved;
  end;
  mLines := nil;
end;

{ TAtlasTrackerMessagesTests }

function Build(AOutcome: TAtlasCiOutcome; APassed, AFailed: Integer): TAtlasCiBuild;
begin
  Result := TAtlasCiBuild.Empty;
  Result.Number := 7;
  Result.Outcome := AOutcome;
  Result.TestsKnown := (APassed > 0) or (AFailed > 0);
  Result.Passed := APassed;
  Result.Failed := AFailed;
end;

procedure TAtlasTrackerMessagesTests.BuildTextFollowsOutcome;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('2 fehlgeschlagen', TAtlasTestResultsMessages.BuildText(Build(TAtlasCiOutcome.Unstable, 5, 2)));
    Assert.AreEqual('alle 400 ok', TAtlasTestResultsMessages.BuildText(Build(TAtlasCiOutcome.Success, 400, 0)));
    Assert.AreEqual('instabil', TAtlasTestResultsMessages.BuildText(Build(TAtlasCiOutcome.Unstable, 0, 0)));
    Assert.AreEqual('Build fehlgeschlagen', TAtlasTestResultsMessages.BuildText(Build(TAtlasCiOutcome.Failure, 0, 0)));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('all 400 passed', TAtlasTestResultsMessages.BuildText(Build(TAtlasCiOutcome.Success, 400, 0)));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerMessagesTests.IssuesTitleAndTile;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Meine Issues · Atlas', TAtlasMyIssuesMessages.TitleText('Atlas', False));
    Assert.AreEqual('● Meine Issues', TAtlasMyIssuesMessages.TitleText('', True));
    mView := Default(TAtlasIssuesView);
    mView.Tracker := 'GitHub';
    SetLength(mView.Items, 2);
    mView.Items[0] := TAtlasTrackerIssue.Empty;
    mView.Items[1] := TAtlasTrackerIssue.Empty;
    Assert.AreEqual('GitHub · 2 offen', TAtlasMyIssuesMessages.TileText(mView));
    mView.Active.Key := 'ATL-123';
    Assert.AreEqual('ATL-123 · 2 offen', TAtlasMyIssuesMessages.TileText(mView));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('My issues', TAtlasMyIssuesMessages.TitleText('', False));
  finally
    TAtlasStrings.Language := mSaved;
    mView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerMessagesTests.MentionBarText;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('1 offenes Issue nennt diese Unit: #7', TAtlasMentionBarStrings.BarText(1, '#7'));
    Assert.AreEqual('2 offene Issues nennen diese Unit: #7, #9', TAtlasMentionBarStrings.BarText(2, '#7, #9'));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('1 open issue mentions this unit: #7', TAtlasMentionBarStrings.BarText(1, '#7'));
    Assert.AreEqual('2 open issues mention this unit: #7, #9', TAtlasMentionBarStrings.BarText(2, '#7, #9'));
    Assert.AreEqual('Hide for this unit', TAtlasMentionBarStrings.Text(TAtlasMentionBarTextId.HideButton));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

{ TAtlasWorkflowMessagesTests }

procedure TAtlasWorkflowMessagesTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasWorkflowMessagesTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

function WriteFailure(AError: TAtlasCiFetchError; AStatus: Integer): string;
begin
  Result := TAtlasWorkflowMessages.WriteError('ATL-7', TAtlasTrackerWriteResult.Failed(AError, AStatus, ''));
end;

procedure TAtlasWorkflowMessagesTests.WriteErrorNamesCauseAndStatus;
begin
  Assert.AreEqual('', TAtlasWorkflowMessages.WriteError('ATL-7', TAtlasTrackerWriteResult.Ok));
  Assert.AreEqual('No write permission for ATL-7 (403).', WriteFailure(TAtlasCiFetchError.Unauthorized,
    TAtlasHttpStatus.cForbidden));
  Assert.AreEqual('Access for ATL-7 denied (401): check the token.', WriteFailure(TAtlasCiFetchError.Unauthorized,
    401));
  Assert.AreEqual('ATL-7 not found (404).', WriteFailure(TAtlasCiFetchError.NotFound, 404));
  Assert.AreEqual('The tracker rejects the change to ATL-7 (422).', WriteFailure(TAtlasCiFetchError.Invalid, 422));
  Assert.AreEqual('Tracker error for ATL-7 (502).', WriteFailure(TAtlasCiFetchError.Server, 502));
  Assert.AreEqual('The tracker does not answer (timeout).', WriteFailure(TAtlasCiFetchError.Timeout, 0));
  Assert.AreEqual('No tracker or no token for this project.', WriteFailure(TAtlasCiFetchError.NotConfigured, 0));
  Assert.AreEqual('Atlas cannot write to this tracker.', WriteFailure(TAtlasCiFetchError.UnknownProvider, 0));
  Assert.AreEqual('Tracker not reachable.', WriteFailure(TAtlasCiFetchError.Network, 0));
end;

procedure TAtlasWorkflowMessagesTests.WriteErrorNamesMissingOptionAndReason;
var
  mResult: TAtlasTrackerWriteResult;
begin
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 422, 'Validation Failed');
  Assert.AreEqual('The tracker rejects the change to #7 (422). Tracker answer: Validation Failed',
    TAtlasWorkflowMessages.WriteError('#7', mResult));
  mResult.Project.Project := 'Atlas 2.6';
  mResult.Project.MissingOption := 'Review';
  Assert.AreEqual('#7: The status field in project "Atlas 2.6" has no option "Review"; nothing changed.',
    TAtlasWorkflowMessages.WriteError('#7', mResult));
end;

procedure TAtlasWorkflowMessagesTests.WriteErrorNamesWrittenComment;
var
  mResult: TAtlasTrackerWriteResult;
begin
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Unknown user');
  mResult.CommentWritten := True;
  Assert.AreEqual('The comment is saved, the rest is not. The tracker rejects the change to ATL-7 (400). ' +
    'Tracker answer: Unknown user', TAtlasWorkflowMessages.WriteError('ATL-7', mResult));
end;

procedure TAtlasWorkflowMessagesTests.SummaryTextListsParts;
var
  mChange: TAtlasTrackerWrite;
begin
  Assert.AreEqual('', TAtlasWorkflowMessages.SummaryText(TAtlasTrackerWrite.Empty));
  mChange := TAtlasTrackerWrite.Empty;
  mChange.State := 'Done';
  mChange.Assign := TAtlasTrackerAssign.User;
  mChange.Assignee := 'anna';
  mChange.Comment := 'Fertig';
  mChange.Sprint := TAtlasTrackerSprintRef.Create('Board', 'Sprint 12', 0);
  Assert.AreEqual('state “Done”, handed over to anna, comment, added to sprint "Sprint 12"',
    TAtlasWorkflowMessages.SummaryText(mChange));
  mChange := TAtlasTrackerWrite.Empty;
  mChange.State := 'Done';
  mChange.Transition := TAtlasTrackerTransition.Create('21', 'Resolve');
  mChange.Assign := TAtlasTrackerAssign.Me;
  Assert.AreEqual('transition “Resolve”, assigned to me', TAtlasWorkflowMessages.SummaryText(mChange),
    'der Übergang geht dem Zustand vor');
  Assert.AreEqual('transition “Resolve” → Fixed, assigned to me',
    TAtlasWorkflowMessages.SummaryText(mChange, '  Fixed  '));
  Assert.AreEqual('transition “Resolve”, assigned to me', TAtlasWorkflowMessages.SummaryText(mChange, '  '),
    'leerer neuer Zustand');
end;

procedure TAtlasWorkflowMessagesTests.SummaryTextNamesCloseKind;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.Close := TAtlasTrackerClose.Completed;
  Assert.AreEqual('closed', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange.State := 'Done';
  Assert.AreEqual('state “Done”', TAtlasWorkflowMessages.SummaryText(mChange), 'der Zustand sagt es');
  mChange.State := '';
  mChange.Close := TAtlasTrackerClose.NotPlanned;
  Assert.AreEqual('closed as not planned', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange.Close := TAtlasTrackerClose.Duplicate;
  mChange.DuplicateOf := '#3';
  Assert.AreEqual('closed as duplicate of #3', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange.Close := TAtlasTrackerClose.KeepOpen;
  Assert.AreEqual('', TAtlasWorkflowMessages.SummaryText(mChange));
end;

procedure TAtlasWorkflowMessagesTests.EndSummaryListsDoneSteps;
var
  mChange: TAtlasTrackerWrite;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.State := 'Review';
  mChange.Transition := TAtlasTrackerTransition.Create('31', 'Review');
  mChange.Assign := TAtlasTrackerAssign.Me;
  mChange.Comment := 'Fertig';
  mPlan := TAtlasTrackerEndPlan.Create(mChange);
  mPlan.Time.Minutes := 85;
  mPlan.AddField('Ursache', 'Code');
  mPlan.AddField('Version', '2.6');
  mProgress := TAtlasTrackerEndProgress.Empty;
  Assert.AreEqual('', TAtlasWorkflowMessages.EndSummary(mPlan, mProgress), 'nichts erledigt');
  mProgress.TimeBooked := True;
  mProgress.FieldsDone := [TAtlasTrackerFieldValue.Create('Ursache', 'Code').Key];
  mProgress.Pull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Existing);
  mProgress.Pull.Number := 12;
  mProgress.TransitionDone := True;
  mProgress.CommentDone := True;
  mProgress.Fallback := True;
  Assert.AreEqual('1 h 25 min booked, fields Ursache, pull request #12, transition “Review”, assigned to me, ' +
    'comment, GitHub did not accept the duplicate link: closed as not planned, link added as a comment',
    TAtlasWorkflowMessages.EndSummary(mPlan, mProgress));
  mPlan.Time.Minutes := 0;
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.TimeBooked := True;
  mProgress.CommentDone := True;
  Assert.AreEqual('assigned to me, comment', TAtlasWorkflowMessages.EndSummary(mPlan, mProgress),
    'ohne Minuten keine Zeit');
  mProgress.CommentWritten := True;
  Assert.AreEqual('assigned to me, comment', TAtlasWorkflowMessages.EndSummary(mPlan, mProgress), 'nur einmal');
  mProgress.CommentDone := False;
  Assert.AreEqual('comment', TAtlasWorkflowMessages.EndSummary(mPlan, mProgress), 'die Übergabe scheiterte (#2436)');
end;

procedure TAtlasWorkflowMessagesTests.StartLinesLeaveProjectStateToProjectLine;
var
  mChange: TAtlasTrackerWrite;
  mResult: TAtlasTrackerWriteResult;
  mLines: TArray<string>;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.State := 'In Progress';
  mResult := TAtlasTrackerWriteResult.Ok;
  mResult.Project.Project := 'Atlas';
  mResult.Project.Before := 'Todo';
  mResult.Project.After := 'In Progress';
  mLines := TAtlasWorkflowMessages.StartLines('#7', mChange, mResult);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('#7: status in project "Atlas" Todo → In Progress', mLines[0]);
  Assert.AreEqual('In Progress', TAtlasWorkflowMessages.WithoutProjectState(mChange,
    Default(TAtlasTrackerProjectStatus)).State, 'ohne Projekt bleibt der Zustand');
  mChange.Assign := TAtlasTrackerAssign.Me;
  mLines := TAtlasWorkflowMessages.StartLines('#7', mChange, mResult);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('Atlas: #7 updated in the tracker (assigned to me).', mLines[0]);
  mLines := TAtlasWorkflowMessages.StartLines('#7', mChange, TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Atlas: #7 updated in the tracker (state “In Progress”, assigned to me).', mLines[0]);
end;

procedure TAtlasWorkflowMessagesTests.LinkErrorPerFailure;
begin
  Assert.AreEqual('not queried yet', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.None));
  Assert.AreEqual('Project not found at the tracker', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.NotFound));
  Assert.AreEqual('Query refused or answer not readable',
    TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Invalid));
  Assert.AreEqual('no answer within 5 s', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Timeout));
  Assert.AreEqual('answer not readable', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Server));
  Assert.AreEqual('unknown provider', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.UnknownProvider));
  Assert.AreEqual('unknown provider', TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.NotConfigured));
  Assert.AreEqual(TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.LinkErrorUnauthorized),
    TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Unauthorized));
  Assert.AreEqual(TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.LinkErrorNoToken),
    TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.NoCredentials));
  Assert.AreEqual(TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.LinkErrorUnreachable),
    TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Network));
  Assert.AreNotEqual(TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.Unauthorized),
    TAtlasGitHubMessages.LinkError(TAtlasCiFetchError.NoCredentials));
end;

procedure TAtlasWorkflowMessagesTests.VersionReadErrorPerFailure;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('', TAtlasVersionMessages.ReadError(TAtlasCiFetchError.None));
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).',
    TAtlasVersionMessages.ReadError(TAtlasCiFetchError.Timeout));
  Assert.AreEqual(TAtlasVersionMessages.ReadError(TAtlasCiFetchError.Unauthorized),
    TAtlasVersionMessages.ReadError(TAtlasCiFetchError.NotFound), 'verborgen heißt ohne Zugang');
  Assert.AreEqual(TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Network, ''),
    TAtlasVersionMessages.ReadError(TAtlasCiFetchError.Network));
end;

procedure TAtlasWorkflowMessagesTests.FetchErrorPerFailure;
begin
  Assert.AreEqual('No access to the tracker or token rejected.',
    TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Unauthorized, 'ATL-7'));
  Assert.AreEqual('Issue ATL-7 not found.', TAtlasIssueMessages.FetchError(TAtlasCiFetchError.NotFound, 'ATL-7'));
  Assert.AreEqual('No answer within 10 s.', TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Timeout, 'ATL-7'));
  Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueFetchConfig),
    TAtlasIssueMessages.FetchError(TAtlasCiFetchError.NotConfigured, 'ATL-7'));
  Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueFetchConfig),
    TAtlasIssueMessages.FetchError(TAtlasCiFetchError.UnknownProvider, 'ATL-7'));
  Assert.AreEqual('Unexpected answer from the tracker.',
    TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Invalid, 'ATL-7'));
  Assert.AreEqual('Unexpected answer from the tracker.',
    TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Server, 'ATL-7'));
  Assert.AreEqual('Tracker unreachable.', TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Network, 'ATL-7'));
  Assert.AreNotEqual('', TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueFetchConfig));
end;

procedure TAtlasWorkflowMessagesTests.ProjectLinkAndPullLinesRemainingCases;
var
  mStatus: TAtlasTrackerProjectStatus;
  mLink: TAtlasTrackerBranchLink;
  mPull: TAtlasTrackerPullResult;
  mLines: TArray<string>;
begin
  mStatus := Default(TAtlasTrackerProjectStatus);
  mStatus.Project := 'Atlas';
  mStatus.Before := 'Todo';
  mStatus.After := 'Done';
  Assert.AreEqual('#7: status in project "Atlas" Todo → Done', TAtlasGitHubMessages.ProjectLines('#7', mStatus)[0]);
  mLink := TAtlasTrackerBranchLink.Make(TAtlasTrackerBranchLinkOutcome.Found, 'f/7-x');
  Assert.AreEqual('#7: checked out branch f/7-x linked to the issue from GitHub',
    TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
  mLink.Outcome := TAtlasTrackerBranchLinkOutcome.Denied;
  Assert.AreEqual('#7: the token may not create branches ("Contents: write" permission); branch created locally only',
    TAtlasGitHubMessages.LinkLine('#7', 'beispiel/atlas', '', mLink, True));
  mPull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Existing);
  mPull.Number := 42;
  mPull.DecorateFailed := True;
  mLines := TAtlasGitHubMessages.PullLines('#7', mPull);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('#7: labels and milestone not copied to the pull request', mLines[1]);
  mPull := TAtlasTrackerPullResult.Failure(TAtlasCiFetchError.Network, 0, 'rejected');
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubMessages.PullLines('#7', mPull))));
  Assert.AreEqual('', TAtlasGitHubMessages.PullProblem(mPull, 'f/7-x', 'beispiel/atlas'));
  mPull.Outcome := TAtlasTrackerPullOutcome.PushFailed;
  Assert.AreEqual('Push of f/7-x failed (rejected); nothing created.',
    TAtlasGitHubMessages.PullProblem(mPull, 'f/7-x', 'beispiel/atlas'));
  Assert.AreEqual('The working copy has uncommitted changes: commit first, then send again.',
    TAtlasGitHubMessages.PullProblem(TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Dirty), 'f/7-x', ''));
end;

procedure TAtlasWorkflowMessagesTests.FormattedTextsFollowLanguage;
begin
  Assert.IsTrue(TAtlasWorkflowMessages.English);
  Assert.AreEqual('ATL-7 → Done', TAtlasBoardMessages.Fmt(TAtlasBoardMessageId.BoardMoved, ['ATL-7', 'Done']));
  Assert.AreEqual('1 h (paused)', TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeStatusPaused, ['1 h']));
  Assert.AreEqual('Attached to #7: 2 files.', TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachDone, ['#7', 2]));
  Assert.AreEqual('Attaching is still running.', TAtlasAttachMessages.Text(TAtlasAttachMessageId.AttachBusy));
  Assert.AreEqual('Issue ATL-7 not found.', TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueFetchNotFound,
    ['ATL-7']));
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.IsFalse(TAtlasWorkflowMessages.English);
  Assert.AreEqual('An #7 angehängt: 2 Dateien.', TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachDone,
    ['#7', 2]));
  Assert.AreEqual('1 h (Pause)', TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeStatusPaused, ['1 h']));
end;

procedure TAtlasTrackerMessagesTests.TileCountsAllHits;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := Default(TAtlasIssuesView);
    mView.Tracker := 'GitHub';
    SetLength(mView.Items, cAtlasIssuesMaxItems);
    Assert.AreEqual('GitHub · 10+ offen', TAtlasMyIssuesMessages.TileText(mView), 'nicht gezählt');
    mView.QueryCounts := TArray<Integer>.Create(3, 37);
    mView.QueryIndex := 1;
    Assert.AreEqual('GitHub · 10+ offen', TAtlasMyIssuesMessages.TileText(mView), 'Zahl aus einer Liste');
    mView.QueryCountsExact := True;
    Assert.AreEqual('GitHub · 37 offen', TAtlasMyIssuesMessages.TileText(mView));
    mView.Extra := 'Kasse';
    Assert.AreEqual('GitHub · 10+ offen', TAtlasMyIssuesMessages.TileText(mView), 'gezählt ist ohne Zusatzfilter');
    mView.Filter := 'Sprint 12';
    Assert.AreEqual('GitHub · 10 offen', TAtlasMyIssuesMessages.TileText(mView), 'der Sprint steht ganz da');
  finally
    TAtlasStrings.Language := mSaved;
    mView := Default(TAtlasIssuesView);
  end;
end;

procedure TAtlasTrackerMessagesTests.TileCountsGroupsAndSources;
var
  mSaved: TAtlasLanguage;
  mView: TAtlasIssuesView;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    mView := Default(TAtlasIssuesView);
    mView.Tracker := 'Alle';
    SetLength(mView.Items, 5);
    SetLength(mView.Groups, 2);
    mView.Groups[0].Total := 7;
    mView.Groups[1].Total := 2;
    Assert.AreEqual('Alle · 9 offen', TAtlasMyIssuesMessages.TileText(mView));
    mView.Groups[0].Total := cAtlasIssuesMaxItems;
    Assert.AreEqual('Alle · 12+ offen', TAtlasMyIssuesMessages.TileText(mView));
    // „Alle zusammen“: Gruppen sind nur Hinweise, die Zeilen nennen ihre Quelle.
    mView.Together.Active := True;
    mView.Groups[0].Total := -1;
    SetLength(mView.Items, 12);
    mView.Together.Rows := TArray<Integer>.Create(0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1);
    Assert.AreEqual('Alle · 12 offen', TAtlasMyIssuesMessages.TileText(mView));
    mView.Together.Rows[9] := 0;
    Assert.AreEqual('Alle · 12+ offen', TAtlasMyIssuesMessages.TileText(mView));
  finally
    TAtlasStrings.Language := mSaved;
    mView := Default(TAtlasIssuesView);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubStringsTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerMessagesTests);
  TDUnitX.RegisterTestFixture(TAtlasWorkflowMessagesTests);

end.
