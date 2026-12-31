unit Atlas.IDE.Designer.Forms.Internals.Magnifier.Tests;

// Tests der Lupe für den Designer (#743): Umrechnung Bildschirm → DFM-Pixel
// bei 100/125/150/200 %, Stufen, Ausschnitt und Farbnamen.

interface

uses
  DUnitX.TestFramework,
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.Magnifier,
  Atlas.IDE.Designer.Forms.Contract.Magnifier;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasMagnifierTests = class
  public
    [Test]
    procedure DesignAt100;
    [Test]
    procedure DesignAt125;
    [Test]
    procedure DesignAt150;
    [Test]
    procedure DesignAt200;
    [Test]
    procedure DesignRoundsHalfAway;
    [Test]
    procedure ZoomSteps;
    [Test]
    procedure SourceRectAroundCenter;
    [Test]
    procedure ViewMapping;
    [Test]
    procedure HexAndStandardNames;
    [Test]
    procedure SystemNamesFirstInListOrder;
    [Test]
    procedure RefreshOnlyWhenDue;
    [Test]
    procedure EdgesCrossingSource;
    [Test]
    procedure MenuZoomsAndRgb;
    [Test]
    procedure MapsAndZoomsForHosting;
    [Test]
    procedure NamesColorsForHosting;
  end;

implementation

/// <summary>Prüfling als IAtlasMagnifier.</summary>
function MagnifierLogic: IAtlasMagnifier;
begin
  Result := TAtlasMagnifier.Create;
end;

const
  cDesignPpi = 96;

{ TAtlasMagnifierTests }

procedure TAtlasMagnifierTests.DesignAt100;
begin
  Assert.AreEqual(120, MagnifierLogic.ToDesign(120, 96, cDesignPpi));
  Assert.AreEqual(0, MagnifierLogic.ToDesign(0, 96, cDesignPpi));
end;

procedure TAtlasMagnifierTests.DesignAt125;
begin
  Assert.AreEqual(100, MagnifierLogic.ToDesign(125, 120, cDesignPpi));
  Assert.AreEqual(8, MagnifierLogic.ToDesign(10, 120, cDesignPpi));
end;

procedure TAtlasMagnifierTests.DesignAt150;
begin
  // Left = 100 in der DFM liegt bei 150 % auf Bildschirmpixel 150.
  Assert.AreEqual(100, MagnifierLogic.ToDesign(150, 144, cDesignPpi));
  Assert.AreEqual(24, MagnifierLogic.ToDesign(36, 144, cDesignPpi));
end;

procedure TAtlasMagnifierTests.DesignAt200;
begin
  Assert.AreEqual(100, MagnifierLogic.ToDesign(200, 192, cDesignPpi));
  Assert.AreEqual(1, MagnifierLogic.ToDesign(1, 192, cDesignPpi));
end;

procedure TAtlasMagnifierTests.DesignRoundsHalfAway;
begin
  Assert.AreEqual(101, MagnifierLogic.ToDesign(151, 144, cDesignPpi));
  Assert.AreEqual(-101, MagnifierLogic.ToDesign(-151, 144, cDesignPpi));
  Assert.AreEqual(-100, MagnifierLogic.ToDesign(-150, 144, cDesignPpi));
  // Ungültige Skalierung: unverändert.
  Assert.AreEqual(77, MagnifierLogic.ToDesign(77, 0, cDesignPpi));
end;

procedure TAtlasMagnifierTests.ZoomSteps;
begin
  Assert.AreEqual(4, MagnifierLogic.NormalizeZoom(3));
  Assert.AreEqual(8, MagnifierLogic.NormalizeZoom(16));
  Assert.AreEqual(2, MagnifierLogic.NormalizeZoom(0));
  Assert.AreEqual(8, MagnifierLogic.NextZoom(4, 1));
  Assert.AreEqual(8, MagnifierLogic.NextZoom(8, 1));
  Assert.AreEqual(2, MagnifierLogic.NextZoom(4, -1));
  Assert.AreEqual(2, MagnifierLogic.NextZoom(2, -1));
  Assert.AreEqual(4, MagnifierLogic.NextZoom(4, 0));
end;

procedure TAtlasMagnifierTests.SourceRectAroundCenter;
var
  mRect: TRect;
begin
  mRect := MagnifierLogic.SourceRect(Point(100, 100), TSize.Create(240, 180), 4);
  Assert.AreEqual(70, mRect.Left);
  Assert.AreEqual(78, mRect.Top);
  Assert.AreEqual(60, mRect.Width);
  Assert.AreEqual(45, mRect.Height);
  // Nicht teilbar: aufgerundet, die Ansicht bleibt gefüllt.
  mRect := MagnifierLogic.SourceRect(Point(0, 0), TSize.Create(241, 179), 8);
  Assert.AreEqual(31, mRect.Width);
  Assert.AreEqual(23, mRect.Height);
end;

procedure TAtlasMagnifierTests.ViewMapping;
begin
  Assert.AreEqual(0, MagnifierLogic.ToView(70, 70, 4));
  Assert.AreEqual(120, MagnifierLogic.ToView(100, 70, 4));
  Assert.AreEqual(-8, MagnifierLogic.ToView(69, 70, 8));
end;

procedure TAtlasMagnifierTests.HexAndStandardNames;
begin
  Assert.AreEqual('#FFFFFF', MagnifierLogic.HexOf($FFFFFF));
  Assert.AreEqual('#0A0B0C', MagnifierLogic.HexOf($0A0B0C));
  Assert.AreEqual('clWhite', MagnifierLogic.StandardName($FFFFFF));
  Assert.AreEqual('clMoneyGreen', MagnifierLogic.StandardName($C0DCC0));
  Assert.AreEqual('clMaroon', MagnifierLogic.StandardName($800000));
  Assert.AreEqual('', MagnifierLogic.StandardName($123456));
end;

procedure TAtlasMagnifierTests.SystemNamesFirstInListOrder;
var
  mNames: TArray<string>;
begin
  mNames := MagnifierLogic.NamesOf($FFFFFF, [TAtlasNamedColor.Create('clWindow', $FFFFFF),
    TAtlasNamedColor.Create('clBtnFace', $F0F0F0), TAtlasNamedColor.Create('clHighlightText', $FFFFFF)]);
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('clWindow', mNames[0]);
  Assert.AreEqual('clHighlightText', mNames[1]);
  Assert.AreEqual(0, Integer(Length(MagnifierLogic.NamesOf($010203, [TAtlasNamedColor.Create('clWindow',
    $FFFFFF)]))));
end;

procedure TAtlasMagnifierTests.RefreshOnlyWhenDue;
begin
  Assert.IsTrue(MagnifierLogic.RefreshDue(True, False, 1000, 1000), 'erzwungen');
  Assert.IsTrue(MagnifierLogic.RefreshDue(False, True, 1000, 1000), 'Maus bewegt');
  Assert.IsFalse(MagnifierLogic.RefreshDue(False, False, 1000 + TAtlasMagnifier.cRefreshMs - 1, 1000));
  Assert.IsTrue(MagnifierLogic.RefreshDue(False, False, 1000 + TAtlasMagnifier.cRefreshMs, 1000));
end;

procedure TAtlasMagnifierTests.EdgesCrossingSource;
var
  mSource: TRect;
begin
  mSource := Rect(100, 100, 140, 130);
  Assert.IsTrue(MagnifierLogic.Crosses(Rect(90, 90, 110, 110), mSource), 'überlappt');
  Assert.IsTrue(MagnifierLogic.Crosses(Rect(140, 100, 150, 110), mSource), 'linke Kante auf rechtem Rand');
  Assert.IsFalse(MagnifierLogic.Crosses(Rect(141, 100, 150, 110), mSource), 'rechts daneben');
  Assert.IsFalse(MagnifierLogic.Crosses(Rect(100, 50, 140, 99), mSource), 'darüber');
end;

procedure TAtlasMagnifierTests.MenuZoomsAndRgb;
var
  mZooms: TArray<Integer>;
begin
  mZooms := MagnifierLogic.Zooms;
  Assert.AreEqual(3, Integer(Length(mZooms)));
  Assert.AreEqual(2, mZooms[0]);
  Assert.AreEqual(4, mZooms[1]);
  Assert.AreEqual(8, mZooms[2]);
  Assert.AreEqual(Cardinal($123456), MagnifierLogic.RgbOf($12, $34, $56));
end;

procedure TAtlasMagnifierTests.MapsAndZoomsForHosting;
var
  mMagnifier: IAtlasMagnifier;
  mRect: TRect;
begin
  mMagnifier := TAtlasMagnifier.Create;
  Assert.AreEqual(100, mMagnifier.ToDesign(150, 144, cDesignPpi));
  Assert.AreEqual(8, mMagnifier.NormalizeZoom(20));
  Assert.AreEqual(4, mMagnifier.NextZoom(8, -1));
  mRect := mMagnifier.SourceRect(Point(100, 100), TSize.Create(240, 180), 4);
  Assert.AreEqual(70, mRect.Left);
  Assert.AreEqual(45, mRect.Height);
  Assert.AreEqual(40, mMagnifier.ToView(80, 70, 4));
  Assert.IsFalse(mMagnifier.RefreshDue(False, False, 1001, 1000));
  Assert.IsTrue(mMagnifier.RefreshDue(False, True, 1001, 1000));
  Assert.IsTrue(mMagnifier.Crosses(Rect(90, 90, 110, 110), Rect(100, 100, 140, 130)));
  Assert.AreEqual(8, mMagnifier.Zooms[2]);
end;

procedure TAtlasMagnifierTests.NamesColorsForHosting;
var
  mMagnifier: IAtlasMagnifier;
  mNames: TArray<string>;
begin
  mMagnifier := TAtlasMagnifier.Create;
  Assert.AreEqual('#123456', mMagnifier.HexOf(mMagnifier.RgbOf($12, $34, $56)));
  Assert.AreEqual('clMaroon', mMagnifier.StandardName($800000));
  mNames := mMagnifier.NamesOf($F0F0F0, [TAtlasNamedColor.Create('clWindow', $FFFFFF),
    TAtlasNamedColor.Create('clBtnFace', $F0F0F0)]);
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('clBtnFace', mNames[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMagnifierTests);

end.
