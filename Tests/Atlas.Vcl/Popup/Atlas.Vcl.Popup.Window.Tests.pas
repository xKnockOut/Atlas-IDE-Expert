unit Atlas.Vcl.Popup.Window.Tests;

// Tests für die Lage eines schwebenden Fensters unter einer Stelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPopupPlaceTests = class
  public
    [Test]
    procedure StandsBelowPointWithGap;
    [Test]
    procedure MovesAbovePointAtLowerEdge;
    [Test]
    procedure StaysInsideWorkArea;
  end;

implementation

uses
  System.Types,
  Atlas.Vcl.Popup.Window;

{ TAtlasPopupPlaceTests }

procedure TAtlasPopupPlaceTests.StandsBelowPointWithGap;
begin
  Assert.IsTrue(TAtlasAreaMonitor.PlaceBelow(TPoint.Create(100, 50), 200, 80, 4, TRect.Create(0, 0, 800, 600)) =
    TRect.Create(100, 54, 300, 134));
end;

procedure TAtlasPopupPlaceTests.MovesAbovePointAtLowerEdge;
begin
  // Genau bis zum Rand passt es noch darunter.
  Assert.AreEqual(520, TAtlasAreaMonitor.PlaceBelow(TPoint.Create(100, 516), 200, 80, 4,
    TRect.Create(0, 0, 800, 600)).Top);
  Assert.AreEqual(433, TAtlasAreaMonitor.PlaceBelow(TPoint.Create(100, 517), 200, 80, 4,
    TRect.Create(0, 0, 800, 600)).Top);
end;

procedure TAtlasPopupPlaceTests.StaysInsideWorkArea;
begin
  // Rechts zu wenig Platz: nach links; breiter und höher als der Bereich: links oben beginnen.
  Assert.AreEqual(600, TAtlasAreaMonitor.PlaceBelow(TPoint.Create(790, 50), 200, 80, 4,
    TRect.Create(0, 0, 800, 600)).Left);
  Assert.IsTrue(TAtlasAreaMonitor.PlaceBelow(TPoint.Create(150, 90), 400, 300, 4,
    TRect.Create(100, 20, 300, 220)).TopLeft = TPoint.Create(100, 20));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPopupPlaceTests);

end.
