unit Atlas.IDE.Bookmarks.Marks.Hosting.GroupView.Tests;

// Gruppen im Fenster „Lesezeichen“ (#2557): Reihenfolge der Abschnitte und Haken. Braucht die VCL, deshalb getrennt von
// den Tests der Gruppen selbst (Atlas.IDE.Bookmarks.Marks.Internals.Groups.Tests).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkGroupViewTests = class
  public
    /// <summary>Lesezeichen ohne Gruppe zuerst, dann die Gruppen in der Reihenfolge; ohne Gruppe keine Abschnitte.
    /// </summary>
    [Test]
    procedure SectionsPutUngroupedFirst;
    [Test]
    procedure DoneAndCheckText;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.GroupView;

{ TAtlasBookmarkGroupViewTests }

function View(const AId, AGroup: string; ADone: Boolean): TAtlasBookmarkView;
begin
  Result := Default(TAtlasBookmarkView);
  Result.Id := AId;
  Result.Group := AGroup;
  Result.Done := ADone;
end;

procedure TAtlasBookmarkGroupViewTests.SectionsPutUngroupedFirst;
var
  mSections: TArray<string>;
begin
  mSections := TAtlasBookmarkGroupView.Sections([View('a', 'g2', False), View('b', '', False),
    View('c', 'g1', False), View('d', 'G2', False)]);
  Assert.AreEqual(3, Integer(Length(mSections)));
  Assert.AreEqual('', mSections[0]);
  Assert.AreEqual('g2', mSections[1]);
  Assert.AreEqual('g1', mSections[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasBookmarkGroupView.Sections([View('a', '', False)]))),
    'ohne Gruppe keine Gruppenansicht');
  mSections := TAtlasBookmarkGroupView.Sections([View('a', 'g', False)]);
  Assert.AreEqual(1, Integer(Length(mSections)), 'nur Gruppen: kein leerer Abschnitt');
end;

procedure TAtlasBookmarkGroupViewTests.DoneAndCheckText;
var
  mShown: TArray<TAtlasBookmarkView>;
begin
  mShown := [View('a', 'g', True), View('b', 'g', False)];
  Assert.IsTrue(TAtlasBookmarkGroupView.DoneOf(mShown, 'A'));
  Assert.IsFalse(TAtlasBookmarkGroupView.DoneOf(mShown, 'b'));
  Assert.IsFalse(TAtlasBookmarkGroupView.DoneOf(mShown, 'x'));
  Assert.AreEqual(TAtlasBookmarkGroupView.cDone, TAtlasBookmarkGroupView.CheckText(True));
  Assert.AreEqual(TAtlasBookmarkGroupView.cOpen, TAtlasBookmarkGroupView.CheckText(False));
end;

end.
