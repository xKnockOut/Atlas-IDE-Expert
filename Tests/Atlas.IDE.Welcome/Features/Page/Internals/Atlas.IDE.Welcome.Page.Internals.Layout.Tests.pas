unit Atlas.IDE.Welcome.Page.Internals.Layout.Tests;

// Anordnung der Willkommensseite ohne VCL: Atlas-Layout und Verteilung auf Spalten (#753), Bearbeiten eines Layouts
// (#767: Ziehen, Strg+Pfeiltasten, Breite, Ausblenden, Spalten, neue und unbekannte Bereiche) und JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeLayoutTests = class
  public
    [Test]
    procedure AtlasLayoutMatchesMockup;
    [Test]
    procedure OneColumnStacksRightUnderLeft;
    [Test]
    procedure UnknownSectionGoesToItsColumn;
    [Test]
    procedure HiddenSectionsLeaveNoGap;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure InvalidJsonGivesAtlas;
    [Test]
    procedure MovedToTopLeadsFirstColumn;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeArrangeTests = class
  public
    [Test]
    procedure DragMovesStateTileTopLeft;
    [Test]
    procedure DragUnknownSectionAddsSlot;
    [Test]
    procedure CtrlArrowsMoveStepByStep;
    [Test]
    procedure CtrlArrowsStopAtTheEdge;
    [Test]
    procedure WidthIsClampedAndSpansColumns;
    [Test]
    procedure HidingKeepsThePlace;
    [Test]
    procedure ColumnsKeepTheSlots;
    [Test]
    procedure NewSectionsGoToRoomiestColumn;
    [Test]
    procedure JsonKeepsWidthAndVisibility;
    /// <summary>Kachel „Versionen“: im Atlas-Layout direkt unter „Sprint“, vor der Hilfe.</summary>
    [Test]
    procedure VersionsStandBelowSprint;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Layouts.TestSupport,
  Atlas.IDE.Welcome.Page.Internals.Layout,
  Atlas.IDE.Welcome.Page.Internals.Layouts;

function Section(const AId: string; AOrder: Integer; AColumn: TAtlasWelcomeColumn): TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(AId, AId, AOrder, AColumn, nil);
end;

function Joined(const AIds: TArray<string>): string;
begin
  Result := string.Join(',', AIds);
end;

function MockupSections: TArray<TAtlasWelcomeSection>;
begin
  Result := [Section(TAtlasWelcomeIds.cState, 10, TAtlasWelcomeColumn.Right),
    Section(TAtlasWelcomeIds.cContinue, 20, TAtlasWelcomeColumn.Left),
    Section(TAtlasWelcomeIds.cProjects, 30, TAtlasWelcomeColumn.Left),
    Section(TAtlasWelcomeIds.cHistory, 40, TAtlasWelcomeColumn.Left),
    Section(TAtlasWelcomeIds.cNews, 50, TAtlasWelcomeColumn.Right),
    Section(TAtlasWelcomeIds.cDiscover, 60, TAtlasWelcomeColumn.Right),
    Section(TAtlasWelcomeIds.cSetup, 70, TAtlasWelcomeColumn.Right)];
end;

{ TAtlasWelcomeLayoutTests }

procedure TAtlasWelcomeLayoutTests.AtlasLayoutMatchesMockup;
var
  mColumns: TArray<TArray<string>>;
begin
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange(MockupSections, 2);
  Assert.AreEqual(2, Integer(Length(mColumns)));
  Assert.AreEqual('atlas.continue,atlas.projects,atlas.history', Joined(mColumns[0]));
  Assert.AreEqual('atlas.state,atlas.news,atlas.discover,atlas.setup', Joined(mColumns[1]));
end;

procedure TAtlasWelcomeLayoutTests.OneColumnStacksRightUnderLeft;
var
  mColumns: TArray<TArray<string>>;
begin
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange(MockupSections, 1);
  Assert.AreEqual(1, Integer(Length(mColumns)));
  Assert.AreEqual('atlas.continue,atlas.projects,atlas.history,atlas.state,atlas.news,atlas.discover,atlas.setup',
    Joined(mColumns[0]));
  // Null Spalten gibt es nicht; mehr als drei auch nicht.
  Assert.AreEqual(1, Integer(Length(TAtlasWelcomeLayout.Atlas.Arrange(MockupSections, 0))));
  Assert.AreEqual(3, Integer(Length(TAtlasWelcomeLayout.Atlas.Arrange(MockupSections, 9))));
end;

procedure TAtlasWelcomeLayoutTests.UnknownSectionGoesToItsColumn;
var
  mColumns: TArray<TArray<string>>;
begin
  // Bereiche, die das Layout nicht kennt (fremde Plugins, spätere Versionen), nach ihrer Vorzugsspalte.
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange(MockupSections + [Section('plugin.right', 80,
    TAtlasWelcomeColumn.Right), Section('plugin.left', 5, TAtlasWelcomeColumn.Left)], 2);
  Assert.AreEqual('atlas.continue,atlas.projects,atlas.history,plugin.left', Joined(mColumns[0]));
  Assert.AreEqual('atlas.state,atlas.news,atlas.discover,atlas.setup,plugin.right', Joined(mColumns[1]));
end;

procedure TAtlasWelcomeLayoutTests.HiddenSectionsLeaveNoGap;
var
  mColumns: TArray<TArray<string>>;
begin
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange([Section(TAtlasWelcomeIds.cHistory, 40, TAtlasWelcomeColumn.Left),
    Section(TAtlasWelcomeIds.cSetup, 70, TAtlasWelcomeColumn.Right)], 2);
  Assert.AreEqual('atlas.history', Joined(mColumns[0]));
  Assert.AreEqual('atlas.setup', Joined(mColumns[1]));
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange(nil, 2);
  Assert.AreEqual(2, Integer(Length(mColumns)));
  Assert.AreEqual(0, Integer(Length(mColumns[0])));
end;

procedure TAtlasWelcomeLayoutTests.JsonRoundTrip;
var
  mLayout, mLoaded: TAtlasWelcomeLayout;
begin
  mLayout := TAtlasWelcomeLayout.Atlas;
  mLayout.Name := 'Eigenes';
  mLayout.Columns := 3;
  mLayout.Slots := mLayout.Slots + [TAtlasWelcomeSlot.Create('plugin.extra', 2)];
  Assert.IsTrue(TAtlasWelcomeLayout.FromJson(mLayout.ToJson, mLoaded));
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mLayout, mLoaded));
  Assert.AreEqual('Eigenes', mLoaded.Name);
  Assert.IsFalse(TAtlasWelcomeLayout.Same(TAtlasWelcomeLayout.Atlas, mLoaded));
end;

procedure TAtlasWelcomeLayoutTests.InvalidJsonGivesAtlas;
var
  mLoaded: TAtlasWelcomeLayout;
begin
  Assert.IsFalse(TAtlasWelcomeLayout.FromJson('kein JSON', mLoaded));
  Assert.IsTrue(TAtlasWelcomeLayout.Same(TAtlasWelcomeLayout.Atlas, mLoaded));
  Assert.IsFalse(TAtlasWelcomeLayout.FromJson('{"slots":[{"column":1}]}', mLoaded), 'Platz ohne Kennung');
  Assert.IsTrue(TAtlasWelcomeLayout.Same(TAtlasWelcomeLayout.Atlas, mLoaded));
  // Spalten außerhalb des Bereichs werden begrenzt.
  Assert.IsTrue(TAtlasWelcomeLayout.FromJson('{"columns":7,"slots":[{"id":"atlas.news","column":9}]}', mLoaded));
  Assert.AreEqual(TAtlasWelcomeLayout.cMaxColumns, mLoaded.Columns);
  Assert.AreEqual(TAtlasWelcomeLayout.cMaxColumns - 1, mLoaded.Slots[0].Column);
end;

procedure TAtlasWelcomeLayoutTests.MovedToTopLeadsFirstColumn;
var
  mMoved: TAtlasWelcomeLayout;
  mColumns: TArray<TArray<string>>;
  mSections: TArray<TAtlasWelcomeSection>;
begin
  // #756: Nach einem Update steht „Neu in Atlas“ oben links statt in der rechten Spalte.
  mMoved := TAtlasWelcomeLayout.Atlas.MovedToTop(TAtlasWelcomeIds.cNews);
  Assert.AreEqual(Integer(Length(TAtlasWelcomeLayout.Atlas.Slots)), Integer(Length(mMoved.Slots)));
  mSections := [Section(TAtlasWelcomeIds.cContinue, 10, TAtlasWelcomeColumn.Left),
    Section(TAtlasWelcomeIds.cState, 40, TAtlasWelcomeColumn.Right),
    Section(TAtlasWelcomeIds.cNews, 50, TAtlasWelcomeColumn.Right)];
  mColumns := mMoved.Arrange(mSections, 2);
  Assert.AreEqual('atlas.news,atlas.continue', Joined(mColumns[0]));
  Assert.AreEqual('atlas.state', Joined(mColumns[1]));
  mColumns := TAtlasWelcomeLayout.Atlas.Arrange(mSections, 2);
  Assert.AreEqual('atlas.continue', Joined(mColumns[0]));
  Assert.AreEqual('atlas.state,atlas.news', Joined(mColumns[1]));
  // Eine Spalte: ganz oben.
  mColumns := mMoved.Arrange(mSections, 1);
  Assert.AreEqual('atlas.news,atlas.continue,atlas.state', Joined(mColumns[0]));
  // Unbekannte Kennung kommt dazu, das Original bleibt unverändert.
  Assert.AreEqual(Integer(Length(TAtlasWelcomeLayout.Atlas.Slots)) + 1,
    Integer(Length(TAtlasWelcomeLayout.Atlas.MovedToTop('atlas.neu').Slots)));
end;

{ TAtlasWelcomeArrangeTests }

procedure TAtlasWelcomeArrangeTests.DragMovesStateTileTopLeft;
var
  mMoved: TAtlasWelcomeLayout;
  mColumns: TArray<TArray<string>>;
begin
  // Akzeptanz: Zustandskachel per Ziehen nach links oben.
  mMoved := TAtlasWelcomeLayout.Atlas.MovedTo(TAtlasWelcomeIds.cState, 0, TAtlasWelcomeIds.cContinue);
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual('atlas.state,atlas.continue,atlas.projects,atlas.history,atlas.tests', Joined(mColumns[0]));
  Assert.AreEqual('atlas.unsaved,atlas.news,atlas.discover,atlas.setup,atlas.issues,atlas.sprint,atlas.versions,' +
    'atlas.help', Joined(mColumns[1]));
  Assert.AreEqual(Integer(Length(TAtlasWelcomeLayout.Atlas.Slots)), Integer(Length(mMoved.Slots)));
  // Ans Ende einer Spalte; unbekanntes ABefore heißt ebenso ans Ende.
  mColumns := mMoved.MovedTo(TAtlasWelcomeIds.cState, 1, '').Arrange(AtlasSections, 2);
  Assert.AreEqual('atlas.unsaved,atlas.news,atlas.discover,atlas.setup,atlas.issues,atlas.sprint,atlas.versions,' +
    'atlas.help,atlas.state', Joined(mColumns[1]));
  mColumns := mMoved.MovedTo(TAtlasWelcomeIds.cState, 1, 'gibt.es.nicht').Arrange(AtlasSections, 2);
  Assert.AreEqual('atlas.state', mColumns[1][High(mColumns[1])]);
  // Gleiche Stelle: unverändert.
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mMoved,
    mMoved.MovedTo(TAtlasWelcomeIds.cState, 0, TAtlasWelcomeIds.cContinue)));
end;

procedure TAtlasWelcomeArrangeTests.DragUnknownSectionAddsSlot;
var
  mMoved: TAtlasWelcomeLayout;
  mSlot: TAtlasWelcomeSlot;
begin
  mMoved := TAtlasWelcomeLayout.Atlas.MovedTo('plugin.extra', 1, TAtlasWelcomeIds.cNews);
  Assert.IsTrue(mMoved.SlotOf('plugin.extra', mSlot));
  Assert.AreEqual(1, mSlot.Column);
  Assert.AreEqual(1, mSlot.Width);
  Assert.IsTrue(mSlot.Visible);
  Assert.AreEqual(mMoved.IndexOf(TAtlasWelcomeIds.cNews) - 1, mMoved.IndexOf('plugin.extra'));
end;

procedure TAtlasWelcomeArrangeTests.CtrlArrowsMoveStepByStep;
var
  mLayout, mMoved: TAtlasWelcomeLayout;
  mColumns: TArray<TArray<string>>;
begin
  // Akzeptanz: dasselbe nur mit Tastatur (Strg+Pfeil links bringt die Kachel nach links oben).
  mLayout := TAtlasWelcomeLayout.Atlas;
  Assert.IsTrue(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Left, AtlasSections, mMoved));
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual(TAtlasWelcomeIds.cState, mColumns[0][0]);
  // Strg+Pfeil runter: hinter den nächsten Bereich.
  mLayout := mMoved;
  Assert.IsTrue(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Down, AtlasSections, mMoved));
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual('atlas.continue,atlas.state,atlas.projects', Joined(Copy(mColumns[0], 0, 3)));
  // Strg+Pfeil hoch: wieder davor.
  mLayout := mMoved;
  Assert.IsTrue(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Up, AtlasSections, mMoved));
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual(TAtlasWelcomeIds.cState, mColumns[0][0]);
  // Strg+Pfeil rechts: in derselben Zeile der rechten Spalte.
  mLayout := mMoved;
  Assert.IsTrue(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Right, AtlasSections, mMoved));
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual(TAtlasWelcomeIds.cState, mColumns[1][0]);
  // Runter bis ans Ende der Spalte: die vorletzte Kachel (Versionen) hinter die Hilfe.
  mLayout := TAtlasWelcomeLayout.Atlas;
  Assert.IsTrue(mLayout.MovedBy(TAtlasWelcomeIds.cVersions, TAtlasWelcomeMove.Down, AtlasSections, mMoved));
  mColumns := mMoved.Arrange(AtlasSections, 2);
  Assert.AreEqual(TAtlasWelcomeIds.cVersions, mColumns[1][High(mColumns[1])]);
end;

procedure TAtlasWelcomeArrangeTests.CtrlArrowsStopAtTheEdge;
var
  mLayout, mMoved: TAtlasWelcomeLayout;
begin
  mLayout := TAtlasWelcomeLayout.Atlas;
  Assert.IsFalse(mLayout.MovedBy(TAtlasWelcomeIds.cContinue, TAtlasWelcomeMove.Up, AtlasSections, mMoved));
  Assert.IsFalse(mLayout.MovedBy(TAtlasWelcomeIds.cContinue, TAtlasWelcomeMove.Left, AtlasSections, mMoved));
  Assert.IsFalse(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Right, AtlasSections, mMoved));
  Assert.IsFalse(mLayout.MovedBy(TAtlasWelcomeIds.cHelp, TAtlasWelcomeMove.Down, AtlasSections, mMoved));
  // Ein Bereich, der nicht zu sehen ist, bewegt sich nicht.
  Assert.IsFalse(mLayout.MovedBy(TAtlasWelcomeIds.cState, TAtlasWelcomeMove.Down,
    [Section(TAtlasWelcomeIds.cContinue, 10, TAtlasWelcomeColumn.Left)], mMoved));
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mLayout, mMoved));
end;

procedure TAtlasWelcomeArrangeTests.WidthIsClampedAndSpansColumns;
var
  mWide: TAtlasWelcomeLayout;
  mCells: TAtlasWelcomeCells;
  mItem: TAtlasWelcomeCell;
  mSpan: Integer;
begin
  mWide := TAtlasWelcomeLayout.Atlas.WithWidth(TAtlasWelcomeIds.cProjects, 5);
  Assert.AreEqual(2, mWide.WidthOf(TAtlasWelcomeIds.cProjects));
  Assert.AreEqual(1, mWide.WithWidth(TAtlasWelcomeIds.cProjects, 0).WidthOf(TAtlasWelcomeIds.cProjects));
  Assert.AreEqual(1, mWide.WidthOf('gibt.es.nicht'));
  mSpan := 0;
  mCells := mWide.Cells(AtlasSections, 2);
  for mItem in mCells[0] do
  begin
    if mItem.Id = TAtlasWelcomeIds.cProjects then
    begin
      mSpan := mItem.Span;
    end;
  end;
  Assert.AreEqual(2, mSpan);
  // Eine Spalte: höchstens so breit wie die Fläche.
  mCells := mWide.Cells(AtlasSections, 1);
  for mItem in mCells[0] do
  begin
    if mItem.Id = TAtlasWelcomeIds.cProjects then
    begin
      mSpan := mItem.Span;
    end;
  end;
  Assert.AreEqual(1, mSpan);
end;

procedure TAtlasWelcomeArrangeTests.HidingKeepsThePlace;
var
  mHidden: TAtlasWelcomeLayout;
  mSlot: TAtlasWelcomeSlot;
begin
  mHidden := TAtlasWelcomeLayout.Atlas.WithVisible(TAtlasWelcomeIds.cTests, False);
  Assert.IsTrue(mHidden.SlotOf(TAtlasWelcomeIds.cTests, mSlot));
  Assert.IsFalse(mSlot.Visible);
  Assert.AreEqual(0, mSlot.Column);
  Assert.AreEqual(TAtlasWelcomeLayout.Atlas.IndexOf(TAtlasWelcomeIds.cTests), mHidden.IndexOf(TAtlasWelcomeIds.cTests));
  Assert.IsTrue(mHidden.WithVisible(TAtlasWelcomeIds.cTests, True).SlotOf(TAtlasWelcomeIds.cTests, mSlot));
  Assert.IsTrue(mSlot.Visible);
end;

procedure TAtlasWelcomeArrangeTests.ColumnsKeepTheSlots;
var
  mLayout: TAtlasWelcomeLayout;
  mColumns: TArray<TArray<string>>;
begin
  mLayout := TAtlasWelcomeLayout.Atlas.MovedTo(TAtlasWelcomeIds.cHelp, 2, '').WithColumns(3);
  Assert.AreEqual(3, mLayout.Columns);
  mColumns := mLayout.Arrange(AtlasSections, mLayout.Columns);
  Assert.AreEqual('atlas.help', Joined(mColumns[2]));
  // Weniger Spalten: Hilfe steht am Ende der letzten, die Plätze bleiben.
  mLayout := mLayout.WithColumns(2);
  mColumns := mLayout.Arrange(AtlasSections, mLayout.Columns);
  Assert.AreEqual('atlas.help', mColumns[1][High(mColumns[1])]);
  Assert.AreEqual('atlas.help', Joined(mLayout.WithColumns(3).Arrange(AtlasSections, 3)[2]), 'zurück an ihrem Platz');
  Assert.AreEqual(TAtlasWelcomeLayout.cMaxColumns, mLayout.WithColumns(9).Columns);
  Assert.AreEqual(TAtlasWelcomeLayout.cMinColumns, mLayout.WithColumns(0).Columns);
end;

procedure TAtlasWelcomeArrangeTests.NewSectionsGoToRoomiestColumn;
var
  mLayout: TAtlasWelcomeLayout;
  mAdded: TArray<string>;
  mSlot: TAtlasWelcomeSlot;
begin
  // Links stehen weniger Plätze als rechts: jeder Platz zählt 1.
  mLayout := TAtlasWelcomeLayout.Atlas.Adopted([TAtlasWelcomeIds.cState, 'plugin.neu'], nil, mAdded);
  Assert.AreEqual('plugin.neu', Joined(mAdded));
  Assert.IsTrue(mLayout.SlotOf('plugin.neu', mSlot));
  Assert.AreEqual(0, mSlot.Column);
  Assert.AreEqual(Integer(High(mLayout.Slots)), mLayout.IndexOf('plugin.neu'));
  // Mit Gewicht (Höhe): links ist die Spalte voller.
  mLayout := TAtlasWelcomeLayout.Atlas.Adopted(['plugin.neu'],
    function(const AId: string): Integer
    begin
      Result := 10;
      if AId = TAtlasWelcomeIds.cHistory then
      begin
        Result := 500;
      end;
    end, mAdded);
  Assert.IsTrue(mLayout.SlotOf('plugin.neu', mSlot));
  Assert.AreEqual(1, mSlot.Column);
  // Bekannte Bereiche kommen nicht doppelt.
  TAtlasWelcomeLayout.Atlas.Adopted([TAtlasWelcomeIds.cState], nil, mAdded);
  Assert.AreEqual(0, Integer(Length(mAdded)));
end;

procedure TAtlasWelcomeArrangeTests.JsonKeepsWidthAndVisibility;
var
  mLayout, mLoaded: TAtlasWelcomeLayout;
  mSlot: TAtlasWelcomeSlot;
begin
  mLayout := TAtlasWelcomeLayout.Atlas.WithWidth(TAtlasWelcomeIds.cHistory, 2)
    .WithVisible(TAtlasWelcomeIds.cDiscover, False).MovedTo(TAtlasWelcomeIds.cState, 0, '');
  mLayout.Name := 'Präsentation';
  Assert.IsTrue(TAtlasWelcomeLayout.FromJson(mLayout.ToJson, mLoaded));
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mLayout, mLoaded));
  Assert.IsTrue(mLoaded.SlotOf(TAtlasWelcomeIds.cHistory, mSlot));
  Assert.AreEqual(2, mSlot.Width);
  Assert.IsTrue(mLoaded.SlotOf(TAtlasWelcomeIds.cDiscover, mSlot));
  Assert.IsFalse(mSlot.Visible);
end;

procedure TAtlasWelcomeArrangeTests.VersionsStandBelowSprint;
var
  mLayout: TAtlasWelcomeLayout;
  mSlot: TAtlasWelcomeSlot;
begin
  mLayout := TAtlasWelcomeLayout.Atlas;
  Assert.IsTrue(mLayout.SlotOf(TAtlasWelcomeIds.cVersions, mSlot));
  Assert.AreEqual(1, mSlot.Column);
  Assert.AreEqual(mLayout.IndexOf(TAtlasWelcomeIds.cSprint) + 1, mLayout.IndexOf(TAtlasWelcomeIds.cVersions));
  Assert.AreEqual(mLayout.IndexOf(TAtlasWelcomeIds.cHelp) - 1, mLayout.IndexOf(TAtlasWelcomeIds.cVersions));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeLayoutTests);
  TDUnitX.RegisterTestFixture(TAtlasWelcomeArrangeTests);

end.
