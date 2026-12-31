/// <summary>Tests der Lage von Knöpfen, Zahlen und Zeilen in eigenen Kacheln.</summary>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout.Tests;

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileLayoutTests = class
  private
    /// <summary>Fläche von 8 bis ARight, Oberkante 10, Höhe 24, Abstand 6.</summary>
    function Area(ARight: Integer): TAtlasOwnTileArea;
    /// <summary>„Links,Oben,Breite“ je Rechteck.</summary>
    function Text(const ARects: TArray<TRect>): string;
  public
    [Test]
    procedure ButtonsStandInOneRow;
    [Test]
    procedure ButtonsWrap;
    [Test]
    procedure TooWideButtonShrinksToTheArea;
    [Test]
    procedure WithoutWidthEverythingIsUnderEachOther;
    [Test]
    procedure RowsFillTheWidth;
    [Test]
    procedure FindsWhatIsUnderTheMouse;
    [Test]
    procedure KeyColumnLeavesRoomForTheTitle;
    [Test]
    procedure TitleNoteGivesWayToTheTitle;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasOwnTileLayoutTests }

function TAtlasOwnTileLayoutTests.Area(ARight: Integer): TAtlasOwnTileArea;
begin
  Result.Left := 8;
  Result.Top := 10;
  Result.Right := ARight;
  Result.ItemHeight := 24;
  Result.GapX := 6;
  Result.GapY := 6;
end;

function TAtlasOwnTileLayoutTests.Text(const ARects: TArray<TRect>): string;
var
  mRect: TRect;
begin
  Result := '';
  for mRect in ARects do
  begin
    Result := Result + Format('%d,%d,%d ', [mRect.Left, mRect.Top, mRect.Width]);
    Assert.AreEqual(24, mRect.Height);
  end;
  Result := Result.Trim;
end;

procedure TAtlasOwnTileLayoutTests.ButtonsStandInOneRow;
begin
  Assert.AreEqual('8,10,80 94,10,75', Text(TAtlasOwnTileLayout.Flow([80, 75], Area(169))));
  Assert.AreEqual(34, TAtlasOwnTileLayout.BottomOf(TAtlasOwnTileLayout.Flow([80, 75], Area(169)), 10));
  Assert.AreEqual(10, TAtlasOwnTileLayout.BottomOf(nil, 10));
end;

procedure TAtlasOwnTileLayoutTests.ButtonsWrap;
begin
  Assert.AreEqual('8,10,80 8,40,75 89,40,75', Text(TAtlasOwnTileLayout.Flow([80, 75, 75], Area(168))));
end;

procedure TAtlasOwnTileLayoutTests.TooWideButtonShrinksToTheArea;
begin
  Assert.AreEqual('8,10,75 8,40,92 8,70,75', Text(TAtlasOwnTileLayout.Flow([75, 300, 75], Area(100))));
end;

procedure TAtlasOwnTileLayoutTests.WithoutWidthEverythingIsUnderEachOther;
begin
  // Vor dem ersten Einpassen ist die Kachel 0 breit: nichts Negatives, keine Endlosschleife.
  Assert.AreEqual('8,10,0 8,40,0', Text(TAtlasOwnTileLayout.Flow([75, 75], Area(0))));
end;

procedure TAtlasOwnTileLayoutTests.RowsFillTheWidth;
begin
  Assert.AreEqual('8,10,92 8,40,92 8,70,92', Text(TAtlasOwnTileLayout.Rows(3, Area(100))));
  Assert.AreEqual('', Text(TAtlasOwnTileLayout.Rows(0, Area(100))));
end;

procedure TAtlasOwnTileLayoutTests.FindsWhatIsUnderTheMouse;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasOwnTileLayout.Flow([80, 75], Area(200));
  Assert.AreEqual(0, TAtlasOwnTileLayout.IndexAt(mRects, 8, 10));
  Assert.AreEqual(1, TAtlasOwnTileLayout.IndexAt(mRects, 100, 20));
  Assert.AreEqual(-1, TAtlasOwnTileLayout.IndexAt(mRects, 90, 20));
  Assert.AreEqual(-1, TAtlasOwnTileLayout.IndexAt(mRects, 20, 34));
  Assert.AreEqual(-1, TAtlasOwnTileLayout.IndexAt(nil, 0, 0));
end;

procedure TAtlasOwnTileLayoutTests.KeyColumnLeavesRoomForTheTitle;
begin
  Assert.AreEqual(60, TAtlasOwnTileLayout.KeyWidth(60, 300));
  Assert.AreEqual(120, TAtlasOwnTileLayout.KeyWidth(250, 300), 'höchstens zwei Fünftel');
  Assert.AreEqual(0, TAtlasOwnTileLayout.KeyWidth(250, -5));
end;

procedure TAtlasOwnTileLayoutTests.TitleNoteGivesWayToTheTitle;
begin
  Assert.AreEqual(80, TAtlasOwnTileLayout.NoteWidth(80, 300, 100, 8));
  Assert.AreEqual(92, TAtlasOwnTileLayout.NoteWidth(150, 200, 100, 8), 'gekürzt');
  Assert.AreEqual(0, TAtlasOwnTileLayout.NoteWidth(150, 130, 100, 8), 'zu wenig für ein Wort: gar nicht');
  Assert.AreEqual(20, TAtlasOwnTileLayout.NoteWidth(20, 130, 100, 8), 'kurzer Zusatz passt noch');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileLayoutTests);

end.
