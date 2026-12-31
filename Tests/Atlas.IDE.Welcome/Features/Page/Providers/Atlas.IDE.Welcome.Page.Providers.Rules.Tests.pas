unit Atlas.IDE.Welcome.Page.Providers.Rules.Tests;

// Regeln der Willkommensseite (#3093): Der Satz der Shell ist vollständig, reicht an die Logik des Features weiter
// und lässt sich für die Ansichten setzen und wieder zurücknehmen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeRuleProvidersTests = class
  public
    [Test]
    procedure AllFillsEveryRule;
    [Test]
    procedure RulesForwardToTheFeature;
    [Test]
    procedure ReleaseClearsTheViews;
    [Test]
    procedure BoardRulesForwardLayoutCalls;
    [Test]
    procedure WorkRulesForwardAgeAndFilter;
    [Test]
    procedure HeaderRulesForwardHelpAndTipImage;
    [Test]
    procedure ProjectRulesForwardPillsAndPath;
    [Test]
    procedure QuickActionRulesForwardMovesAndKeys;
    [Test]
    procedure SearchRulesForwardFlatteningAndRows;
    [Test]
    procedure SetupRulesForwardCardCalls;
    [Test]
    procedure StatusRulesForwardTrendsAndNews;
    [Test]
    procedure ScrollRulesForwardSteps;
    [Test]
    procedure OwnTileRulesForwardInput;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PortablePaths,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Internals.Continue,
  Atlas.IDE.Welcome.Page.Internals.Saved,
  Atlas.IDE.Welcome.Page.Internals.Greeting,
  Atlas.IDE.Welcome.Page.Internals.Help,
  Atlas.IDE.Welcome.Page.Internals.Projects,
  Atlas.IDE.Welcome.Page.Internals.QuickActions,
  Atlas.IDE.Welcome.Page.Internals.Search,
  Atlas.IDE.Welcome.Page.Internals.State,
  Atlas.IDE.Welcome.Page.Internals.Unsaved,
  Atlas.IDE.Welcome.Page.Internals.WhatsNew,
  Atlas.IDE.Welcome.Page.Internals.Trends,
  Atlas.IDE.Welcome.Page.Internals.Setup,
  Atlas.IDE.Welcome.Page.Internals.Layout,
  Atlas.Plugin.Commands.Tips;

{ TAtlasWelcomeRuleProvidersTests }

procedure TAtlasWelcomeRuleProvidersTests.AllFillsEveryRule;
var
  mSet: TAtlasWelcomeRuleSet;
begin
  mSet := TAtlasWelcomeRuleProviders.All;
  Assert.IsNotNull(mSet.Board, 'Board');
  Assert.IsNotNull(mSet.Work, 'Work');
  Assert.IsNotNull(mSet.Header, 'Header');
  Assert.IsNotNull(mSet.Projects, 'Projects');
  Assert.IsNotNull(mSet.QuickActions, 'QuickActions');
  Assert.IsNotNull(mSet.Search, 'Search');
  Assert.IsNotNull(mSet.Setup, 'Setup');
  Assert.IsNotNull(mSet.Status, 'Status');
  Assert.IsNotNull(mSet.Scroll, 'Scroll');
  Assert.IsNotNull(mSet.OwnTiles, 'OwnTiles');
end;

procedure TAtlasWelcomeRuleProvidersTests.RulesForwardToTheFeature;
var
  mSet: TAtlasWelcomeRuleSet;
  mHour: Integer;
begin
  mSet := TAtlasWelcomeRuleProviders.All;
  for mHour := 0 to 23 do
  begin
    Assert.IsTrue(mSet.Header.DayTimeOf(mHour) = TAtlasWelcomeGreeting.DayTimeOf(mHour), IntToStr(mHour));
  end;
  Assert.AreEqual(TAtlasWelcomeTrends.ShortCommit('0123456789abcdef'),
    mSet.Status.ShortCommit('0123456789abcdef'));
  Assert.IsTrue(mSet.Board.Same(mSet.Board.Atlas, mSet.Board.Atlas), 'Standardanordnung gleich sich selbst');
end;

procedure TAtlasWelcomeRuleProvidersTests.ReleaseClearsTheViews;
begin
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  try
    Assert.IsNotNull(TAtlasWelcomeRules.Status, 'gesetzt');
    TAtlasWelcomeRules.Release;
    Assert.IsNull(TAtlasWelcomeRules.Status, 'zurückgenommen');
  finally
    // Die übrigen Tests der Ansichten erwarten die Regeln wie nach dem Anmelden.
    TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  end;
end;

procedure TAtlasWelcomeRuleProvidersTests.BoardRulesForwardLayoutCalls;
var
  mBoard: IAtlasWelcomeBoardRules;
  mAtlas, mMoved, mOther: TAtlasWelcomeLayout;
  mId: string;
begin
  mBoard := TAtlasWelcomeRuleProviders.All.Board;
  mAtlas := TAtlasWelcomeLayout.Atlas;
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mAtlas, mBoard.Atlas), 'Standardanordnung');
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mAtlas.WithColumns(3), mBoard.WithColumns(mAtlas, 3)), 'Spalten');
  Assert.IsFalse(mBoard.Same(mAtlas.WithColumns(1), mAtlas.WithColumns(3)), 'verschiedene Spaltenzahl');
  mId := mAtlas.Slots[0].Id;
  mOther := mAtlas.WithWidth(mId, 2);
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mOther, mBoard.WithWidth(mAtlas, mId, 2)), 'Breite setzen');
  Assert.AreEqual(mOther.WidthOf(mId), mBoard.WidthOf(mOther, mId), 'Breite lesen');
  mMoved := mAtlas.MovedTo(mId, 1, '');
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mMoved, mBoard.MovedTo(mAtlas, mId, 1, '')), 'verschieben');
  Assert.AreEqual(Integer(Length(mAtlas.Cells(nil, 2))), Integer(Length(mBoard.Cells(mAtlas, nil, 2))), 'Zellen');
  Assert.AreEqual(mAtlas.MovedBy(mId, TAtlasWelcomeMove.Down, nil, mOther),
    mBoard.MovedBy(mAtlas, mId, TAtlasWelcomeMove.Down, nil, mMoved), 'verschieben um einen Schritt');
end;

procedure TAtlasWelcomeRuleProvidersTests.WorkRulesForwardAgeAndFilter;
var
  mWork: IAtlasWelcomeContinueRules;
  mNow: TDateTime;
  mValue, mExpected: Integer;
  mItem: TAtlasSavedItem;
begin
  mWork := TAtlasWelcomeRuleProviders.All.Work;
  mNow := EncodeDate(2026, 12, 10) + EncodeTime(12, 0, 0, 0);
  Assert.IsTrue(TAtlasWelcomeContinue.Age(mNow - 5 / 24, mNow, mExpected) = mWork.Age(mNow - 5 / 24, mNow, mValue),
    'Alter in Stunden');
  Assert.AreEqual(mExpected, mValue, 'Wert');
  Assert.IsTrue(TAtlasWelcomeContinue.Age(mNow - 3, mNow, mExpected) = mWork.Age(mNow - 3, mNow, mValue),
    'Alter in Tagen');
  mItem := Default(TAtlasSavedItem);
  Assert.AreEqual(mItem.Place, mWork.Place(mItem), 'Ort');
  Assert.AreEqual(Integer(Length(TAtlasWelcomeSaved.Filter(nil, 'x'))), Integer(Length(mWork.Filter(nil, 'x'))),
    'Filter ohne Einträge');
end;

procedure TAtlasWelcomeRuleProvidersTests.HeaderRulesForwardHelpAndTipImage;
var
  mHeader: IAtlasWelcomeHeaderRules;
  mButton: TAtlasHelpButton;
begin
  mHeader := TAtlasWelcomeRuleProviders.All.Header;
  for mButton := Low(TAtlasHelpButton) to High(TAtlasHelpButton) do
  begin
    Assert.AreEqual(TAtlasHelp.Enabled(mButton, True), mHeader.HelpEnabled(mButton, True), 'mit Tasten');
    Assert.AreEqual(TAtlasHelp.Enabled(mButton, False), mHeader.HelpEnabled(mButton, False), 'ohne Tasten');
  end;
  Assert.AreEqual(TAtlasTipCatalog.ImageFor('tip.png', 321), mHeader.TipImage('tip.png', 321));
  Assert.AreEqual(Integer(TAtlasTipCatalog.cImageWidth), mHeader.TipImageWidth);
  Assert.AreEqual(Integer(TAtlasTipCatalog.cImageHeight), mHeader.TipImageHeight);
end;

procedure TAtlasWelcomeRuleProvidersTests.ProjectRulesForwardPillsAndPath;
var
  mProjects: IAtlasWelcomeProjectRules;
  mEntry: TAtlasProjectEntry;
  mPills: TArray<TAtlasProjectPill>;
const
  cPath = 'C:\Projekte\Kunden\Verwaltung\Quellen\Kunde.dproj';
begin
  mProjects := TAtlasWelcomeRuleProviders.All.Projects;
  mEntry := Default(TAtlasProjectEntry);
  mPills := TAtlasWelcomeProjects.Pills(mEntry);
  Assert.AreEqual(Integer(Length(mPills)), Integer(Length(mProjects.Pills(mEntry))), 'Marken');
  Assert.IsTrue(TAtlasWelcomeProjects.Level(mPills) = mProjects.Level(mPills), 'Stufe');
  Assert.AreEqual(TPortablePaths.Shorten(cPath, 24), mProjects.ShortPath(cPath, 24), 'Pfad gekürzt');
  Assert.AreEqual(cPath, mProjects.ShortPath(cPath, 200), 'Pfad kurz genug');
end;

procedure TAtlasWelcomeRuleProvidersTests.QuickActionRulesForwardMovesAndKeys;
var
  mRules: IAtlasWelcomeQuickActionRules;
  mButtons: TAtlasQuickActionButtons;
  mAction, mExpected: TAtlasQuickAction;
begin
  mRules := TAtlasWelcomeRuleProviders.All.QuickActions;
  SetLength(mButtons, 3);
  mButtons[0] := Default(TAtlasQuickActionButton);
  mButtons[0].Action := TAtlasQuickAction.Build;
  mButtons[0].Enabled := True;
  mButtons[1] := Default(TAtlasQuickActionButton);
  mButtons[1].Action := TAtlasQuickAction.Run;
  mButtons[1].Enabled := False;
  mButtons[2] := Default(TAtlasQuickActionButton);
  mButtons[2].Action := TAtlasQuickAction.Folder;
  mButtons[2].Enabled := True;
  Assert.AreEqual(TAtlasWelcomeQuickActions.IndexOf(mButtons, TAtlasQuickAction.Folder),
    mRules.IndexOf(mButtons, TAtlasQuickAction.Folder), 'Index');
  Assert.AreEqual(TAtlasWelcomeQuickActions.MoveButton(mButtons, 0, 1), mRules.MoveButton(mButtons, 0, 1),
    'Knopf nach rechts');
  Assert.AreEqual(TAtlasWelcomeQuickActions.MoveButton(mButtons, 2, -1), mRules.MoveButton(mButtons, 2, -1),
    'Knopf nach links');
  Assert.AreEqual(TAtlasWelcomeQuickActions.MoveRow(1, 1, 3), mRules.MoveRow(1, 1, 3), 'Zeile');
  Assert.AreEqual(TAtlasWelcomeQuickActions.MoveRow(0, -1, 3), mRules.MoveRow(0, -1, 3), 'Zeile am Rand');
  Assert.AreEqual(TAtlasWelcomeQuickActions.NormalizedConsole('  cmd.exe '), mRules.NormalizedConsole('  cmd.exe '),
    'Konsole');
  Assert.AreEqual(TAtlasWelcomeQuickActions.ActionForKey(0, 0, 0, [], mExpected),
    mRules.ActionForKey(0, 0, 0, [], mAction), 'ohne Taste');
end;

procedure TAtlasWelcomeRuleProvidersTests.SearchRulesForwardFlatteningAndRows;
var
  mSearch: IAtlasWelcomeSearchRules;
begin
  mSearch := TAtlasWelcomeRuleProviders.All.Search;
  Assert.AreEqual(Integer(Length(TAtlasWelcomeSearch.Flatten(nil))), Integer(Length(mSearch.Flatten(nil))), 'flach');
  Assert.AreEqual(Integer(Length(TAtlasWelcomeSearch.Rows(nil))), Integer(Length(mSearch.Rows(nil))), 'Zeilen');
end;

procedure TAtlasWelcomeRuleProvidersTests.SetupRulesForwardCardCalls;
var
  mSetup: IAtlasWelcomeSetupRules;
  mProject: TAtlasProjectSetup;
  mCard: TAtlasSetupCard;
  mMore, mExpectedMore: Integer;
  mStep: TAtlasSetupStep;
begin
  mSetup := TAtlasWelcomeRuleProviders.All.Setup;
  Assert.AreEqual(TAtlasSetupCards.Elapsed(1000, 5000), mSetup.Elapsed(1000, 5000), 'verstrichene Zeit');
  Assert.AreEqual(TAtlasSetupCards.MacroList(TArray<string>.Create('$(A)', '$(B)')),
    mSetup.MacroList(TArray<string>.Create('$(A)', '$(B)')), 'Makros');
  mProject := Default(TAtlasProjectSetup);
  Assert.AreEqual(Integer(Length(TAtlasSetupCards.Lines(mProject, 3, mExpectedMore))),
    Integer(Length(mSetup.Lines(mProject, 3, mMore))), 'Zeilen');
  Assert.AreEqual(mExpectedMore, mMore, 'weitere');
  mCard := TAtlasSetupCard.Empty;
  for mStep := Low(TAtlasSetupStep) to High(TAtlasSetupStep) do
  begin
    Assert.AreEqual(mCard.StepDone(mStep), mSetup.StepDone(mCard, mStep), 'Schritt ' + IntToStr(Ord(mStep)));
  end;
end;

procedure TAtlasWelcomeRuleProvidersTests.ScrollRulesForwardSteps;
var
  mScroll: IAtlasWelcomeScrollRules;
  mRest: Integer;
begin
  mScroll := TAtlasWelcomeRuleProviders.All.Scroll;
  mRest := 0;
  Assert.AreEqual(400, mScroll.MaxPosition(1000, 600));
  Assert.AreEqual(400, mScroll.Clamp(450, 400));
  Assert.IsTrue(mScroll.CanScroll(0, 400, -120));
  Assert.AreEqual(60, mScroll.WheelPixels(mRest, -120, 3, 20, 500));
  Assert.AreEqual(0, mScroll.WheelLines(mRest, -30, 3));
  Assert.AreEqual(-30, mRest, 'Rest kommt zurück');
  Assert.AreEqual(380, mScroll.KeyPosition(TAtlasWelcomeScrollKey.PageDown, 100, 1000, 300, 20));
  Assert.AreEqual(-24, mScroll.EdgeScroll(0, 300, 32, 24));
end;

procedure TAtlasWelcomeRuleProvidersTests.OwnTileRulesForwardInput;
var
  mRules: IAtlasOwnTileInputRules;
  mTile: TAtlasOwnTile;
  mLinks: IAtlasOwnTileLinkList;
begin
  mRules := TAtlasWelcomeRuleProviders.All.OwnTiles;
  mTile := Default(TAtlasOwnTile);
  mTile.Kind := TAtlasOwnTileKind.Note;
  mTile.Title := ' Notiz ';
  Assert.IsTrue(mRules.Missing(mTile) = TAtlasOwnTileMissing.Text);
  Assert.IsTrue(mRules.ForDialog(mTile).Rows > 0, 'Vorgaben');
  Assert.AreEqual('Notiz', mRules.Clean(mTile).Title);
  Assert.AreEqual(7, mRules.RefreshMinutes(7)[1], 'eigener Wert einsortiert');
  mLinks := mRules.NewLinkList(nil, nil);
  Assert.AreEqual(-1, mLinks.Selected);
  Assert.IsTrue(mLinks.AddUrl('Atlas', 'https://example.org'));
  Assert.AreEqual(1, Integer(Length(mLinks.Links)));
end;

procedure TAtlasWelcomeRuleProvidersTests.StatusRulesForwardTrendsAndNews;
var
  mStatus: IAtlasWelcomeStatusRules;
  mSeries: TAtlasTrendSeries;
  mValue, mExpected: Integer;
  mUnit, mExpectedUnit: TAtlasUnsavedAgeUnit;
  mNow: TDateTime;
  mItem: TAtlasWhatsNewItem;
begin
  mStatus := TAtlasWelcomeRuleProviders.All.Status;
  Assert.AreEqual(Integer(Length(TAtlasWelcomeState.Buttons(nil))), Integer(Length(mStatus.StateButtons(nil))),
    'Knöpfe');
  Assert.AreEqual(TAtlasWelcomeTrends.NearestPoint(55, 7, 10, 200), mStatus.NearestPoint(55, 7, 10, 200), 'nächster');
  Assert.AreEqual(TAtlasWelcomeTrends.PointX(3, 7, 10, 200), mStatus.PointX(3, 7, 10, 200), 'X');
  Assert.AreEqual(TAtlasWelcomeTrends.PointY(40, 10, 90, 5, 100), mStatus.PointY(40, 10, 90, 5, 100), 'Y');
  mSeries := Low(TAtlasTrendSeries);
  Assert.AreEqual(TAtlasWelcomeTrends.ValueText(mSeries, 1234, ','), mStatus.ValueText(mSeries, 1234, ','), 'Wert');
  mNow := EncodeDate(2026, 12, 10) + EncodeTime(12, 0, 0, 0);
  TAtlasWelcomeUnsaved.Age(mNow - 3 / 24, mNow, mExpected, mExpectedUnit);
  mStatus.UnsavedAge(mNow - 3 / 24, mNow, mValue, mUnit);
  Assert.AreEqual(mExpected, mValue, 'Alter');
  Assert.IsTrue(mExpectedUnit = mUnit, 'Einheit');
  mItem := Default(TAtlasWhatsNewItem);
  Assert.AreEqual(Integer(Length(TAtlasWhatsNew.Ordered(nil))), Integer(Length(mStatus.NewsOrdered(nil))),
    'Neuigkeiten');
  Assert.AreEqual(mItem.TitleFor(True), mStatus.NewsTitle(mItem, True), 'Titel englisch');
  Assert.AreEqual(mItem.TextFor(False), mStatus.NewsText(mItem, False), 'Text deutsch');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeRuleProvidersTests);

end.
