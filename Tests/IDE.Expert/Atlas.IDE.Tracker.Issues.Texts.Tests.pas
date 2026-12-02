unit Atlas.IDE.Tracker.Issues.Texts.Tests;

// Texte des GitHub-Anbieters im Tracker (#2135): jede Id in beiden Sprachen, gleiche Platzhalter; Meldungen zu
// Status im Projekt (#2134), verknüpftem Branch (#2138) und Pull Request beim Beenden (#2136). Dazu die Texte, die
// der Root selbst bildet (#3093): Build-Ergebnis im Hinweis „rot geworden“, Titel und Kurztext von „Meine Issues“.

interface

uses
  DUnitX.TestFramework;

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
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Texts;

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubStringsTests);
  TDUnitX.RegisterTestFixture(TAtlasTrackerMessagesTests);

end.
