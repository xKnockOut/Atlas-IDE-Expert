unit Atlas.IDE.Base.ActivityBar.Hosting.Slots.Tests;

// Aktivitätsleisten (#3055), Lage der Felder: Einträge oben, feste Felder unten; reicht die Höhe nicht, nimmt das
// letzte Feld oben „Weitere …“ auf, und nichts überlappt; beim Ziehen fällt ein Eintrag vor das Feld, über
// dessen Mitte er liegt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasActivitySlotsTests = class
  public
    [Test]
    procedure EverythingFits;
    [Test]
    procedure OverflowTakesLastTopSlot;
    [Test]
    procedure TinyBarKeepsFooterFirst;
    [Test]
    procedure NothingOverlaps;
    [Test]
    procedure SlotRectSpansWidth;
    [Test]
    procedure DropIndexByMiddle;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.ActivityBar.Hosting.Slots;

const
  cSlot = 40;
  cRim = 4;

{ TAtlasActivitySlotsTests }

procedure TAtlasActivitySlotsTests.EverythingFits;
var
  mPlan: TAtlasActivitySlotPlan;
begin
  // 400 hoch: (400 - 8) div 40 = 9 Felder, 4 Einträge und 2 feste passen.
  mPlan := TAtlasActivitySlots.Plan(4, 2, 400, cSlot, cRim);
  Assert.AreEqual(4, Integer(Length(mPlan.Tops)));
  Assert.AreEqual(-1, mPlan.OverflowTop, 'ohne „Weitere …“');
  Assert.AreEqual(4, mPlan.FirstHidden);
  Assert.AreEqual(4, mPlan.Tops[0]);
  Assert.AreEqual(124, mPlan.Tops[3]);
  Assert.AreEqual(2, Integer(Length(mPlan.BottomTops)));
  Assert.AreEqual(316, mPlan.BottomTops[0], 'Server');
  Assert.AreEqual(356, mPlan.BottomTops[1], 'Zahnrad unten am Rand');
end;

procedure TAtlasActivitySlotsTests.OverflowTakesLastTopSlot;
var
  mPlan: TAtlasActivitySlotPlan;
begin
  // 208 hoch: 5 Felder, 2 unten, 3 oben für 6 Einträge: 2 gezeigt, das dritte ist „Weitere …“.
  mPlan := TAtlasActivitySlots.Plan(6, 2, 208, cSlot, cRim);
  Assert.AreEqual(2, Integer(Length(mPlan.Tops)));
  Assert.AreEqual(2, mPlan.FirstHidden, 'ab dem dritten Eintrag im Menü');
  Assert.AreEqual(84, mPlan.OverflowTop);
  Assert.AreEqual(2, Integer(Length(mPlan.BottomTops)));
  // Genau passend: kein „Weitere …“.
  mPlan := TAtlasActivitySlots.Plan(3, 2, 208, cSlot, cRim);
  Assert.AreEqual(3, Integer(Length(mPlan.Tops)));
  Assert.AreEqual(-1, mPlan.OverflowTop);
end;

procedure TAtlasActivitySlotsTests.TinyBarKeepsFooterFirst;
var
  mPlan: TAtlasActivitySlotPlan;
begin
  // Ein Feld: Es geht an die festen Felder unten; oben bleibt nichts, auch kein „Weitere …“.
  mPlan := TAtlasActivitySlots.Plan(3, 2, 50, cSlot, cRim);
  Assert.AreEqual(0, Integer(Length(mPlan.Tops)));
  Assert.AreEqual(-1, mPlan.OverflowTop);
  Assert.AreEqual(1, Integer(Length(mPlan.BottomTops)));
  // Ohne Höhe und ohne Feldgröße nichts.
  mPlan := TAtlasActivitySlots.Plan(3, 2, 0, cSlot, cRim);
  Assert.AreEqual(0, Integer(Length(mPlan.Tops) + Length(mPlan.BottomTops)));
  mPlan := TAtlasActivitySlots.Plan(3, 2, 400, 0, cRim);
  Assert.AreEqual(0, Integer(Length(mPlan.Tops) + Length(mPlan.BottomTops)));
  Assert.AreEqual(-1, mPlan.OverflowTop);
end;

procedure TAtlasActivitySlotsTests.NothingOverlaps;
var
  mHeight, mIndex, mLast: Integer;
  mPlan: TAtlasActivitySlotPlan;
begin
  for mHeight := 0 to 500 do
  begin
    mPlan := TAtlasActivitySlots.Plan(7, 2, mHeight, cSlot, cRim);
    mLast := cRim;
    for mIndex := 0 to High(mPlan.Tops) do
    begin
      Assert.IsTrue(mPlan.Tops[mIndex] >= mLast, 'Reihenfolge bei ' + mHeight.ToString);
      mLast := mPlan.Tops[mIndex] + cSlot;
    end;
    if mPlan.OverflowTop >= 0 then
    begin
      Assert.AreEqual(mLast, mPlan.OverflowTop, 'direkt hinter den Einträgen bei ' + mHeight.ToString);
      mLast := mPlan.OverflowTop + cSlot;
    end;
    for mIndex := 0 to High(mPlan.BottomTops) do
    begin
      Assert.IsTrue(mPlan.BottomTops[mIndex] >= mLast, 'unten frei bei ' + mHeight.ToString);
      mLast := mPlan.BottomTops[mIndex] + cSlot;
    end;
    Assert.IsTrue((mLast = cRim) or (mLast <= mHeight - cRim), 'in der Leiste bei ' + mHeight.ToString);
  end;
end;

procedure TAtlasActivitySlotsTests.SlotRectSpansWidth;
var
  mRect: TRect;
begin
  mRect := TAtlasActivitySlots.SlotRect(84, 44, cSlot);
  Assert.AreEqual(0, mRect.Left);
  Assert.AreEqual(84, mRect.Top);
  Assert.AreEqual(44, mRect.Right);
  Assert.AreEqual(124, mRect.Bottom);
end;

procedure TAtlasActivitySlotsTests.DropIndexByMiddle;
var
  mTops: TArray<Integer>;
begin
  // Felder bei 4, 44, 84; Mitten bei 24, 64, 104.
  mTops := TArray<Integer>.Create(4, 44, 84);
  Assert.AreEqual(0, TAtlasActivitySlots.DropIndex(mTops, cSlot, 0), 'ganz oben');
  Assert.AreEqual(0, TAtlasActivitySlots.DropIndex(mTops, cSlot, 23), 'obere Hälfte des ersten');
  Assert.AreEqual(1, TAtlasActivitySlots.DropIndex(mTops, cSlot, 24), 'Mitte des ersten');
  Assert.AreEqual(2, TAtlasActivitySlots.DropIndex(mTops, cSlot, 70));
  Assert.AreEqual(3, TAtlasActivitySlots.DropIndex(mTops, cSlot, 500), 'unter allen');
  Assert.AreEqual(0, TAtlasActivitySlots.DropIndex(nil, cSlot, 50), 'leere Leiste');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivitySlotsTests);

end.
