/// <summary>Tests zum Zeichnen des Boards (#2455): Zuständiger als Kreis rechts oben in der Karte samt Tooltip, mit
/// ausgeschalteten Bildern das eckige Kürzel wie zuvor.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardPainter.Tests;

interface

uses
  System.Types,
  Vcl.Graphics,
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout;

type
  /// <summary>Tests von TAtlasBoardPainter auf einer Bitmap.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardPainterTests = class
  private
    /// <summary>Fläche zum Zeichnen.</summary>
    FTarget: TBitmap;
    /// <summary>Farben des Boards.</summary>
    FColors: TAtlasColors;
    /// <summary>Board mit vier Karten; die ersten beiden gehören Marco und Anna.</summary>
    FBoard: TAtlasBoardSnapshot;
    /// <summary>Anordnung von FBoard.</summary>
    FLayout: TAtlasBoardLayout;
    /// <summary>Bilder aus dem Test.</summary>
    FAvatars: TAtlasFakeAvatars;
    /// <summary>Hält FAvatars.</summary>
    FAvatarsRef: IAtlasAvatars;
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>FBoard auf FTarget zeichnen.</summary>
    procedure Paint;
    /// <summary>Höhe einer Textzeile auf FTarget.</summary>
    function Line: Integer;
    /// <summary>Lage der Karte ACard.</summary>
    function CardBounds(ACard: Integer): TRect;
    /// <summary>Fläche für den Kreis in der Karte ACard.</summary>
    function Circle(ACard: Integer): TRect;
    /// <summary>Farbe des Punkts AX, AY.</summary>
    function ColorAt(AX, AY: Integer): TColor;
    /// <summary>Tooltip an APoint.</summary>
    function HintAt(const APoint: TPoint): string;
  public
    /// <summary>Board auf leerer Fläche, Bilder eingeschaltet, noch keins da.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Zeichner zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Kreis sitzt rechts oben und ist so hoch wie die Kopfzeile.</summary>
    [Test]
    procedure CircleFitsHeadLine;
    /// <summary>Karte mit Person: Kreis in deren Farbe, die Ecken bleiben frei.</summary>
    [Test]
    procedure CardShowsPerson;
    /// <summary>Das eingetroffene Bild ersetzt die Initialen.</summary>
    [Test]
    procedure CardShowsPicture;
    /// <summary>Karte ohne Zuständigen: kein Kreis, kein Tooltip.</summary>
    [Test]
    procedure CardWithoutPerson;
    /// <summary>Einstellung aus: Kürzel im Rechteck wie vor #2455, kein Bild gefragt, kein Tooltip.</summary>
    [Test]
    procedure SwitchedOffKeepsMark;
    /// <summary>Tooltip mit dem Namen nur über dem Kreis; seine Fläche begrenzt ihn.</summary>
    [Test]
    procedure HintNamesPerson;
    /// <summary>Ein eingetroffenes Bild und der Schalter zeichnen das angemeldete Steuerelement neu.</summary>
    [Test]
    procedure PictureRepaints;
  end;

implementation

uses
  System.SysUtils,
  System.NetEncoding,
  Vcl.Controls,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook,
  Atlas.IDE.Tracker.Issues.Hosting.BoardCards,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.BoardPainter;

const
  cUrl = 'https://firma.youtrack.cloud/hub/marco.png';
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';
  /// <summary>Fläche des Boards: breit genug für Spalten nebeneinander.</summary>
  cWidth = 800;
  cHeight = 400;
  /// <summary>So weit links vom Kreis ist die Karte leer (Abstand zur Kennung).</summary>
  cBeside = 2;
  /// <summary>Karten mit und ohne Zuständigen in FBoard.</summary>
  cMarco = 0;
  cAnna = 1;
  cNobody = 3;

/// <summary>AColor der Palette als Farbe zum Vergleichen.</summary>
function Shade(AColor: TAtlasColor): TColor;
begin
  Result := TColor(ColorToRGB(TColor(AColor)));
end;

type
  /// <summary>Zählt, wie oft es neu gezeichnet werden soll.</summary>
  TRepaintCounter = class(TGraphicControl)
  public
    /// <summary>Aufrufe von Invalidate.</summary>
    Count: Integer;
    /// <inheritdoc/>
    procedure Invalidate; override;
  end;

procedure TRepaintCounter.Invalidate;
begin
  Inc(Count);
end;

{ TAtlasBoardPainterTests }

procedure TAtlasBoardPainterTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FColors := TAtlasColors.Light;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf32bit;
  FTarget.SetSize(cWidth, cHeight);
  FBoard := SampleBoard;
  FBoard.Cards[cMarco].Assignee := 'Marco Bähring';
  FBoard.Cards[cMarco].Avatar := cUrl;
  FBoard.Cards[cAnna].Assignee := 'Anna Berger';
  FLayout := TAtlasBoardLayout.Build(FBoard, TArray<Integer>.Create(0, 1, 2, 3), cWidth, nil,
    TAtlasBoardMetrics.Create(Line, 0));
  FAvatars := TAtlasFakeAvatars.Create;
  FAvatarsRef := FAvatars;
  TAtlasAvatarPainter.Source := FAvatarsRef;
end;

procedure TAtlasBoardPainterTests.TearDown;
begin
  TAtlasAvatarPainter.Source := nil;
  FAvatars := nil;
  FAvatarsRef := nil;
  FBoard := Default(TAtlasBoardSnapshot);
  FLayout := Default(TAtlasBoardLayout);
  FreeAndNil(FTarget);
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBoardPainterTests.Paint;
var
  mInput: TAtlasBoardPaintInput;
  mPainter: TAtlasBoardPainter;
begin
  mInput := Default(TAtlasBoardPaintInput);
  mInput.Snapshot := FBoard;
  mInput.Layout := FLayout;
  mInput.Colors := FColors;
  mInput.PixelsPerInch := 96;
  mPainter := TAtlasBoardPainter.Create(FTarget.Canvas, mInput);
  try
    mPainter.Paint(TRect.Create(0, 0, cWidth, cHeight));
  finally
    mPainter.Free;
  end;
end;

function TAtlasBoardPainterTests.Line: Integer;
begin
  Result := FTarget.Canvas.TextHeight('Ag');
end;

function TAtlasBoardPainterTests.CardBounds(ACard: Integer): TRect;
var
  mPlace: TAtlasBoardPlace;
begin
  Assert.IsTrue(FLayout.PlaceOf(ACard, mPlace));
  Result := mPlace.Bounds;
end;

function TAtlasBoardPainterTests.Circle(ACard: Integer): TRect;
begin
  Result := TAtlasBoardPainter.PersonArea(CardBounds(ACard), Line);
end;

function TAtlasBoardPainterTests.ColorAt(AX, AY: Integer): TColor;
begin
  Result := TColor(ColorToRGB(FTarget.Canvas.Pixels[AX, AY]));
end;

function TAtlasBoardPainterTests.HintAt(const APoint: TPoint): string;
var
  mArea: TRect;
begin
  Result := TAtlasBoardPainter.PersonHint(FBoard, FLayout, APoint, Line, mArea);
end;

procedure TAtlasBoardPainterTests.CircleFitsHeadLine;
var
  mCard, mCircle: TRect;
begin
  mCard := CardBounds(cMarco);
  mCircle := Circle(cMarco);
  Assert.AreEqual(Line, Integer(mCircle.Width));
  Assert.AreEqual(Line, Integer(mCircle.Height));
  Assert.IsTrue(mCard.Contains(mCircle), 'in der Karte');
  Assert.IsTrue(mCard.Right - mCircle.Right < mCircle.Width, 'am rechten Rand');
  Assert.IsTrue(mCircle.Top - mCard.Top < mCircle.Height, 'oben');
end;

procedure TAtlasBoardPainterTests.CardShowsPerson;
var
  mCircle: TRect;
  mLook: TAtlasBadgeColors;
  mPerson: TAtlasTrackerUser;
begin
  Paint;
  mCircle := Circle(cAnna);
  Assert.IsTrue(TAtlasBoardCards.TryPerson(FBoard.Cards[cAnna], mPerson));
  mLook := TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(mPerson, TAtlasAvatarLook.cColorCount), FColors);
  Assert.AreEqual(Integer(Shade(mLook.Background)), Integer(ColorAt(mCircle.CenterPoint.X, mCircle.Top + 1)), 'Kreis');
  Assert.AreEqual(Integer(ColorAt(mCircle.Left - cBeside, mCircle.Bottom - 1)),
    Integer(ColorAt(mCircle.Left, mCircle.Bottom - 1)), 'Ecke wie die Karte daneben');
end;

procedure TAtlasBoardPainterTests.CardShowsPicture;
var
  mCircle: TRect;
begin
  Paint;
  mCircle := Circle(cMarco);
  Assert.AreNotEqual(Integer(clRed), Integer(ColorAt(mCircle.CenterPoint.X, mCircle.CenterPoint.Y)), 'noch keins');
  FAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
  Paint;
  Assert.AreEqual(Integer(clRed), Integer(ColorAt(mCircle.CenterPoint.X, mCircle.CenterPoint.Y)));
end;

procedure TAtlasBoardPainterTests.CardWithoutPerson;
var
  mCircle: TRect;
begin
  Paint;
  mCircle := Circle(cNobody);
  Assert.AreEqual(Integer(ColorAt(mCircle.Left - cBeside, mCircle.Top + 1)),
    Integer(ColorAt(mCircle.CenterPoint.X, mCircle.Top + 1)), 'nur die Karte');
  Assert.AreEqual('', HintAt(mCircle.CenterPoint));
end;

procedure TAtlasBoardPainterTests.SwitchedOffKeepsMark;
var
  mCircle: TRect;
begin
  TAtlasAvatarPainter.Source := nil;
  Paint;
  mCircle := Circle(cMarco);
  Assert.AreEqual(Integer(Shade(FColors.AccentSoft)), Integer(ColorAt(mCircle.Right - 1, mCircle.Top)),
    'Rechteck bis in die Ecke');
  Assert.AreEqual(0, FAvatars.Asked, 'kein Bild gefragt');
  Assert.AreEqual('', HintAt(mCircle.CenterPoint));
end;

procedure TAtlasBoardPainterTests.HintNamesPerson;
var
  mCard, mCircle, mArea: TRect;
begin
  mCard := CardBounds(cMarco);
  mCircle := Circle(cMarco);
  Assert.AreEqual('Zuständig: Marco Bähring', TAtlasBoardPainter.PersonHint(FBoard, FLayout, mCircle.CenterPoint, Line,
    mArea));
  Assert.AreEqual(mCircle.Left, mArea.Left, 'Fläche des Hinweises: links');
  Assert.AreEqual(mCircle.Bottom, mArea.Bottom, 'Fläche des Hinweises: unten');
  Assert.AreEqual('', HintAt(TPoint.Create(mCard.Left + 1, mCircle.CenterPoint.Y)), 'über der Kennung');
  Assert.AreEqual('', HintAt(TPoint.Create(mCard.Left, mCard.Top - 1)), 'neben der Karte');
  // Nur der Anmeldename bekannt: der steht im Hinweis.
  FBoard.Cards[cMarco].Assignee := '';
  Assert.AreEqual('Zuständig: marco', HintAt(mCircle.CenterPoint));
end;

procedure TAtlasBoardPainterTests.PictureRepaints;
var
  mView: TRepaintCounter;
begin
  mView := TRepaintCounter.Create(nil);
  try
    TAtlasBoardPainter.RepaintOnPictures(mView);
    mView.Count := 0;
    FAvatars.Arrive(cUrl, nil);
    Assert.AreEqual(1, mView.Count, 'Bild');
    TAtlasAvatarPainter.Source := nil;
    Assert.AreEqual(2, mView.Count, 'ausgeschaltet');
  finally
    mView.Free;
  end;
  TAtlasAvatarPainter.Source := FAvatarsRef;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardPainterTests);

end.
