unit Atlas.IDE.Tests.Testing.Hosting.LensLayout.Tests;

// Tests der Lage der Knöpfe einer Marke im Editor (#69, #1778, #1783) ohne IDE: Knopf unter der Maus, rechte
// Kante, Schrift und Rechteck eines Knopfs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestLensLayoutTests = class
  public
    [Test]
    procedure HitFindsButtonUnderPoint;
    [Test]
    procedure RightOfTakesRightmostButton;
    [Test]
    procedure PillSizeAndRect;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Hosting.LensLayout;

procedure TAtlasTestLensLayoutTests.HitFindsButtonUnderPoint;
var
  mRects: TAtlasTestLensRects;
  mButton: TAtlasTestLensButton;
begin
  mRects := Default(TAtlasTestLensRects);
  mRects[TAtlasTestLensButton.Run] := TRect.Create(0, 0, 10, 10);
  mRects[TAtlasTestLensButton.Compare] := TRect.Create(20, 0, 30, 10);
  Assert.IsTrue(TAtlasTestLensLayout.Hit(mRects, TPoint.Create(5, 5), mButton));
  Assert.AreEqual<TAtlasTestLensButton>(TAtlasTestLensButton.Run, mButton);
  Assert.IsTrue(TAtlasTestLensLayout.Hit(mRects, TPoint.Create(25, 5), mButton));
  Assert.AreEqual<TAtlasTestLensButton>(TAtlasTestLensButton.Compare, mButton);
  Assert.IsFalse(TAtlasTestLensLayout.Hit(mRects, TPoint.Create(15, 5), mButton), 'zwischen den Knöpfen');
  Assert.IsFalse(TAtlasTestLensLayout.Hit(Default(TAtlasTestLensRects), TPoint.Create(0, 0), mButton),
    'leere Rechtecke zählen nicht');
end;

procedure TAtlasTestLensLayoutTests.RightOfTakesRightmostButton;
var
  mRects: TAtlasTestLensRects;
begin
  mRects := Default(TAtlasTestLensRects);
  Assert.AreEqual(40, TAtlasTestLensLayout.RightOf(mRects, 40), 'ohne Marke der linke Rand');
  mRects[TAtlasTestLensButton.Run] := TRect.Create(40, 0, 90, 10);
  Assert.AreEqual(90, TAtlasTestLensLayout.RightOf(mRects, 40));
  // Knöpfe rechts daneben zählen mit, auch wenn einer dazwischen fehlt.
  mRects[TAtlasTestLensButton.Compare] := TRect.Create(130, 0, 170, 10);
  Assert.AreEqual(170, TAtlasTestLensLayout.RightOf(mRects, 40));
end;

procedure TAtlasTestLensLayoutTests.PillSizeAndRect;
var
  mRect: TRect;
begin
  Assert.AreEqual(9, TAtlasTestLensLayout.PillFontSize(10));
  Assert.AreEqual(TAtlasTestLensLayout.cMinFontSize,
    TAtlasTestLensLayout.PillFontSize(TAtlasTestLensLayout.cMinFontSize));
  // Zeile 20 hoch, Text 10 hoch: 4 Punkte oben frei.
  mRect := TAtlasTestLensLayout.PillRect(TRect.Create(0, 100, 500, 120), 40, 30, 10);
  Assert.AreEqual(40, mRect.Left);
  Assert.AreEqual(104, mRect.Top);
  Assert.AreEqual(80, mRect.Right);
  Assert.AreEqual(116, mRect.Bottom);
  // Zu niedrige Zeile: oben bündig.
  Assert.AreEqual(100, TAtlasTestLensLayout.PillRect(TRect.Create(0, 100, 500, 105), 0, 1, 10).Top);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestLensLayoutTests);

end.
