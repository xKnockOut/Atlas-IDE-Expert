unit Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan.Tests;

// Tests der Entscheidungen zu den Lesezeichengruppen (#2557): Fortschritt, nächstes offenes reihum (gefundene vor
// nicht gefundenen), Suchtext noch in der Zeile, Reihenfolge der Gruppen, Nachfrage bei vielen Stellen und aktive
// Gruppe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkGroupPlanTests = class
  public
    /// <summary>Gezählt werden nur Lesezeichen der Gruppe; abgehakte extra.</summary>
    [Test]
    procedure ProgressCountsGroupOnly;
    /// <summary>Vom gewählten Lesezeichen aus reihum zum nächsten offenen; ohne Start das erste.</summary>
    [Test]
    procedure NextOpenWrapsAround;
    /// <summary>Nicht gefundene Stellen erst, wenn keine gefundene mehr offen ist.</summary>
    [Test]
    procedure NextOpenPrefersFoundPlaces;
    /// <summary>Alles abgehakt oder unbekannte Gruppe: -1.</summary>
    [Test]
    procedure NextOpenWithoutOpenIsMinusOne;
    [Test]
    procedure StillMatchesIgnoresCase;
    [Test]
    procedure GroupIdsInOrderOfFirstBookmark;
    [Test]
    procedure AskFirstAboveLimit;
    /// <summary>Die aktive Gruppe bleibt, solange sie offene hat; sonst die erste mit offenen.</summary>
    [Test]
    procedure ActiveGroupFallsBackToFirstOpen;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan;

function View(const AId, AGroup: string; ADone: Boolean; ALost: Boolean = False): TAtlasBookmarkView;
begin
  Result := Default(TAtlasBookmarkView);
  Result.Id := AId;
  Result.Group := AGroup;
  Result.Done := ADone;
  Result.Lost := ALost;
end;

{ TAtlasBookmarkGroupPlanTests }

procedure TAtlasBookmarkGroupPlanTests.ProgressCountsGroupOnly;
var
  mViews: TArray<TAtlasBookmarkView>;
  mDone: Integer;
begin
  mViews := [View('a', 'g1', True), View('b', 'g1', False), View('c', '', False), View('d', 'g2', True),
    View('e', 'G1', True)];
  Assert.AreEqual(3, TAtlasBookmarkGroupPlan.Progress(mViews, 'g1', mDone));
  Assert.AreEqual(2, mDone);
  Assert.AreEqual(0, TAtlasBookmarkGroupPlan.Progress(mViews, '', mDone), 'ohne Gruppe zählt nichts');
  Assert.AreEqual(0, mDone);
end;

procedure TAtlasBookmarkGroupPlanTests.NextOpenWrapsAround;
var
  mViews: TArray<TAtlasBookmarkView>;
begin
  mViews := [View('a', 'g', False), View('x', '', False), View('b', 'g', True), View('c', 'g', False)];
  Assert.AreEqual(0, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', ''));
  Assert.AreEqual(3, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', 'a'), 'abgehakte übersprungen');
  Assert.AreEqual(0, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', 'c'), 'reihum');
  Assert.AreEqual(0, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', 'x'), 'Start außerhalb der Gruppe');
end;

procedure TAtlasBookmarkGroupPlanTests.NextOpenPrefersFoundPlaces;
var
  mViews: TArray<TAtlasBookmarkView>;
begin
  mViews := [View('a', 'g', False, True), View('b', 'g', False)];
  Assert.AreEqual(1, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', ''));
  mViews[1].Done := True;
  Assert.AreEqual(0, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', ''), 'nur noch die nicht gefundene');
end;

procedure TAtlasBookmarkGroupPlanTests.NextOpenWithoutOpenIsMinusOne;
var
  mViews: TArray<TAtlasBookmarkView>;
begin
  mViews := [View('a', 'g', True), View('b', '', False)];
  Assert.AreEqual(-1, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'g', ''));
  Assert.AreEqual(-1, TAtlasBookmarkGroupPlan.NextOpen(mViews, 'h', ''));
  Assert.AreEqual(-1, TAtlasBookmarkGroupPlan.NextOpen(nil, 'g', ''));
end;

procedure TAtlasBookmarkGroupPlanTests.StillMatchesIgnoresCase;
begin
  Assert.IsTrue(TAtlasBookmarkGroupPlan.StillMatches('  FreeAndNil(mList);', 'freeandnil'));
  Assert.IsFalse(TAtlasBookmarkGroupPlan.StillMatches('  mList.Free;', 'FreeAndNil'));
  Assert.IsTrue(TAtlasBookmarkGroupPlan.StillMatches('beliebig', ''), 'ohne Suchtext nie erledigt');
end;

procedure TAtlasBookmarkGroupPlanTests.GroupIdsInOrderOfFirstBookmark;
var
  mIds: TArray<string>;
begin
  mIds := TAtlasBookmarkGroupPlan.GroupIds([View('a', 'g2', False), View('b', '', False), View('c', 'g1', False),
    View('d', 'G2', False)]);
  Assert.AreEqual(2, Integer(Length(mIds)));
  Assert.AreEqual('g2', mIds[0]);
  Assert.AreEqual('g1', mIds[1]);
end;

procedure TAtlasBookmarkGroupPlanTests.AskFirstAboveLimit;
begin
  Assert.IsFalse(TAtlasBookmarkGroupPlan.AskFirst(TAtlasBookmarkGroupPlan.cAskAbove));
  Assert.IsTrue(TAtlasBookmarkGroupPlan.AskFirst(TAtlasBookmarkGroupPlan.cAskAbove + 1));
end;

procedure TAtlasBookmarkGroupPlanTests.ActiveGroupFallsBackToFirstOpen;
var
  mViews: TArray<TAtlasBookmarkView>;
begin
  mViews := [View('a', 'g1', True), View('b', 'g2', False), View('c', 'g3', False)];
  Assert.AreEqual('g3', TAtlasBookmarkGroupPlan.ActiveGroup(mViews, 'g3'));
  Assert.AreEqual('g2', TAtlasBookmarkGroupPlan.ActiveGroup(mViews, 'g1'), 'g1 ist erledigt');
  Assert.AreEqual('g2', TAtlasBookmarkGroupPlan.ActiveGroup(mViews, ''));
  mViews[1].Done := True;
  mViews[2].Done := True;
  Assert.AreEqual('', TAtlasBookmarkGroupPlan.ActiveGroup(mViews, 'g2'));
end;

end.
