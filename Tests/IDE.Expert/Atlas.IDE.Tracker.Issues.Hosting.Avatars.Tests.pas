/// <summary>Tests des Zeichners für Personen (#2455): Bild rund, sonst Kreis mit Initialen, Zwischenspeicher und
/// Meldung an die Fenster.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Graphics,
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars;

type
  /// <summary>Bilder aus dem Test.</summary>
  TAtlasFakeAvatars = class(TInterfacedObject, IAtlasAvatars)
  private
    /// <summary>Bilder nach Adresse.</summary>
    FImages: TDictionary<string, TBytes>;
    /// <summary>Empfänger; nil ohne.</summary>
    FChanged: TProc<string>;
    /// <summary>Gefragte Adressen.</summary>
    FAsked: Integer;
    /// <summary>Griff der letzten Abmeldung; 0 ohne.</summary>
    FReleased: Integer;
  public const
    /// <summary>Griff jeder Anmeldung.</summary>
    cHandle = 17;
  public
    /// <summary>Noch keine Bilder.</summary>
    constructor Create;
    /// <summary>Gibt die Bilder frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function TryGet(const AUrl: string; out AData: TBytes): Boolean;
    /// <inheritdoc/>
    function Subscribe(const AChanged: TProc<string>): Integer;
    /// <inheritdoc/>
    procedure Unsubscribe(AHandle: Integer);
    /// <summary>Bild AData zu AUrl trifft ein.</summary>
    procedure Arrive(const AUrl: string; const AData: TBytes);
    /// <summary>Bilder nach Adresse.</summary>
    property Images: TDictionary<string, TBytes> read FImages;
    /// <summary>Zahl der Fragen.</summary>
    property Asked: Integer read FAsked;
    /// <summary>Griff der letzten Abmeldung; 0 ohne.</summary>
    property Released: Integer read FReleased;
  end;

  /// <summary>Tests von TAtlasAvatarImages.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarImagesTests = class
  public
    /// <summary>Höchstens so viele wie erlaubt; das älteste fällt weg.</summary>
    [Test]
    procedure OldestFallsOut;
    /// <summary>Ein neues Bild wirft alle Größen des alten hinaus, andere bleiben.</summary>
    [Test]
    procedure DropRemovesAllSizes;
    /// <summary>„Nicht darstellbar“ ist auch ein Ergebnis.</summary>
    [Test]
    procedure MissingImageIsRemembered;
  end;

  /// <summary>Tests von TAtlasAvatarPainter auf einer Bitmap.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarPainterTests = class
  private
    /// <summary>Fläche zum Zeichnen.</summary>
    FTarget: TBitmap;
    /// <summary>Bilder aus dem Test.</summary>
    FAvatars: TAtlasFakeAvatars;
    /// <summary>Hält FAvatars.</summary>
    FAvatarsRef: IAtlasAvatars;
    /// <summary>Farben des Fensters.</summary>
    FColors: TAtlasColors;
    /// <summary>Meldungen an das Fenster.</summary>
    FChanges: Integer;
    /// <summary>AUser auf frischer Fläche in ARect zeichnen.</summary>
    procedure Paint(const AUser: TAtlasTrackerUser; const ARect: TRect);
    /// <summary>Punkt AX, AY hat die Farbe AColor?</summary>
    function IsColor(AX, AY: Integer; AColor: TColor): Boolean;
    /// <summary>Farbe des Kreises zu AUser.</summary>
    function DiscColor(const AUser: TAtlasTrackerUser): TColor;
  public
    /// <summary>Fläche in Fensterfarbe, Bilder eingeschaltet, noch keins da.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Zeichner zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle ausgeschaltet; gezeichnet wird trotzdem.</summary>
    [Test]
    procedure WithoutSourceDisabled;
    /// <summary>Ohne Bild: Kreis in der Farbe der Person, Ecken bleiben frei, Schrift und Pinsel unverändert.
    /// </summary>
    [Test]
    procedure WithoutImageInitials;
    /// <summary>Bild rund ausgeschnitten.</summary>
    [Test]
    procedure ImageIsRound;
    /// <summary>In einer breiten Fläche sitzt der Kreis in der Mitte.</summary>
    [Test]
    procedure CircleIsCentered;
    /// <summary>Leere Fläche: nichts, auch keine Frage nach dem Bild.</summary>
    [Test]
    procedure EmptyAreaPaintsNothing;
    /// <summary>Unlesbares Bild: Initialen, bis ein anderes eintrifft.</summary>
    [Test]
    procedure UnreadableImageShowsInitials;
    /// <summary>Zu großes Bild: Initialen, denn das Dekodieren hielte das Fenster auf.</summary>
    [Test]
    procedure HugeImageShowsInitials;
    /// <summary>Die Quelle wird bei jedem Zeichnen gefragt, damit sie erneuern kann; das fertige Bild gilt auch, wenn
    /// sie es nicht mehr hat.</summary>
    [Test]
    procedure FinishedImageOutlivesSource;
    /// <summary>Forget gibt die Bitmaps frei; danach entstehen sie neu.</summary>
    [Test]
    procedure ForgetKeepsWorking;
    /// <summary>Fenster hören jedes Eintreffen, bis ihr Besitzer endet.</summary>
    [Test]
    procedure ListenersEndWithOwner;
    /// <summary>Gibt eine Meldung ein anderes Fenster frei, hört es nichts mehr.</summary>
    [Test]
    procedure ListenerMayFreeAnother;
    /// <summary>Quelle abgeschaltet: abgemeldet, Fenster zeichnen neu.</summary>
    [Test]
    procedure SwitchingOffUnsubscribes;
  end;

implementation

uses
  System.UITypes, // Inline-Funktion TFont.GetStyle (H2443)
  System.NetEncoding,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

const
  cUrl = 'https://firma.youtrack.cloud/hub/anna.png';
  cSize = 40;
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';
  /// <summary>PNG, 1025 × 1 Pixel, ganz rot.</summary>
  cHugePng = 'iVBORw0KGgoAAAANSUhEUgAABAEAAAABCAIAAAAgriBcAAAAG0lEQVR42u3CAQ0AAAzDoPo3/QsZhK5UVdWdD2S2/S1p5SAeAAAA' +
    'AElFTkSuQmCC';
  /// <summary>Nur die ersten acht Bytes eines PNG.</summary>
  cBrokenPng = 'iVBORw0KGgo=';

/// <summary>Bytes aus Base64.</summary>
function Bytes(const ABase64: string): TBytes;
begin
  Result := TNetEncoding.Base64.DecodeStringToBytes(ABase64);
end;

/// <summary>Person mit dem Bild cUrl.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := cUrl;
end;

/// <summary>Quadrat der Kantenlänge cSize ab 0, 0.</summary>
function Area: TRect;
begin
  Result := TRect.Create(0, 0, cSize, cSize);
end;

{ TAtlasFakeAvatars }

constructor TAtlasFakeAvatars.Create;
begin
  inherited Create;
  FImages := TDictionary<string, TBytes>.Create;
end;

destructor TAtlasFakeAvatars.Destroy;
begin
  FImages.Free;
  inherited;
end;

function TAtlasFakeAvatars.TryGet(const AUrl: string; out AData: TBytes): Boolean;
begin
  AData := nil;
  Inc(FAsked);
  Result := FImages.TryGetValue(AUrl, AData);
end;

function TAtlasFakeAvatars.Subscribe(const AChanged: TProc<string>): Integer;
begin
  FChanged := AChanged;
  Result := cHandle;
end;

procedure TAtlasFakeAvatars.Unsubscribe(AHandle: Integer);
begin
  FChanged := nil;
  FReleased := AHandle;
end;

procedure TAtlasFakeAvatars.Arrive(const AUrl: string; const AData: TBytes);
begin
  FImages.AddOrSetValue(AUrl, AData);
  FChanged(AUrl);
end;

{ TAtlasAvatarImagesTests }

procedure TAtlasAvatarImagesTests.OldestFallsOut;
var
  mImages: TAtlasAvatarImages;
  mIndex: Integer;
  mImage: TBitmap;
begin
  mImages := TAtlasAvatarImages.Create;
  try
    for mIndex := 0 to TAtlasAvatarImages.cMaxImages + 1 do
    begin
      mImages.Add(TAtlasAvatarImages.KeyOf(IntToStr(mIndex), cSize), TBitmap.Create);
    end;
    Assert.AreEqual(TAtlasAvatarImages.cMaxImages, mImages.Count);
    Assert.IsFalse(mImages.TryGet(TAtlasAvatarImages.KeyOf('1', cSize), mImage));
    Assert.IsTrue(mImages.TryGet(TAtlasAvatarImages.KeyOf('2', cSize), mImage));
  finally
    mImages.Free;
  end;
end;

procedure TAtlasAvatarImagesTests.DropRemovesAllSizes;
var
  mImages: TAtlasAvatarImages;
  mImage: TBitmap;
begin
  mImages := TAtlasAvatarImages.Create;
  try
    mImages.Add(TAtlasAvatarImages.KeyOf(cUrl, 16), TBitmap.Create);
    mImages.Add(TAtlasAvatarImages.KeyOf(cUrl, 32), TBitmap.Create);
    mImages.Add(TAtlasAvatarImages.KeyOf(cUrl + '2', 16), TBitmap.Create);
    mImages.Drop(cUrl);
    Assert.AreEqual(1, mImages.Count);
    Assert.IsTrue(mImages.TryGet(TAtlasAvatarImages.KeyOf(cUrl + '2', 16), mImage));
    mImages.Clear;
    Assert.AreEqual(0, mImages.Count);
  finally
    mImages.Free;
  end;
end;

procedure TAtlasAvatarImagesTests.MissingImageIsRemembered;
var
  mImages: TAtlasAvatarImages;
  mImage: TBitmap;
begin
  mImages := TAtlasAvatarImages.Create;
  try
    mImages.Add(TAtlasAvatarImages.KeyOf(cUrl, 16), nil);
    Assert.IsTrue(mImages.TryGet(TAtlasAvatarImages.KeyOf(cUrl, 16), mImage));
    Assert.IsFalse(Assigned(mImage));
  finally
    mImages.Free;
  end;
end;

{ TAtlasAvatarPainterTests }

procedure TAtlasAvatarPainterTests.Setup;
begin
  FColors := TAtlasColors.Light;
  FChanges := 0;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf32bit;
  FTarget.SetSize(100, 100);
  FAvatars := TAtlasFakeAvatars.Create;
  FAvatarsRef := FAvatars;
  TAtlasAvatarPainter.Source := FAvatarsRef;
end;

procedure TAtlasAvatarPainterTests.TearDown;
begin
  TAtlasAvatarPainter.Source := nil;
  // Eigens leeren: Source := nil steigt bei schon leerer Quelle sofort aus, und die Kreise des Tests blieben im
  // klassenweiten Zwischenspeicher (Leckmeldung).
  TAtlasAvatarPainter.Forget;
  FAvatars := nil;
  FAvatarsRef := nil;
  FreeAndNil(FTarget);
end;

procedure TAtlasAvatarPainterTests.Paint(const AUser: TAtlasTrackerUser; const ARect: TRect);
begin
  FTarget.Canvas.Brush.Style := bsSolid;
  FTarget.Canvas.Brush.Color := TColor(FColors.Surface);
  FTarget.Canvas.FillRect(TRect.Create(0, 0, 100, 100));
  TAtlasAvatarPainter.Paint(FTarget.Canvas, ARect, AUser, FColors);
end;

function TAtlasAvatarPainterTests.IsColor(AX, AY: Integer; AColor: TColor): Boolean;
begin
  Result := ColorToRGB(FTarget.Canvas.Pixels[AX, AY]) = ColorToRGB(AColor);
end;

function TAtlasAvatarPainterTests.DiscColor(const AUser: TAtlasTrackerUser): TColor;
begin
  Result := TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(AUser, TAtlasAvatarLook.cColorCount),
    FColors).Background);
end;

procedure TAtlasAvatarPainterTests.WithoutSourceDisabled;
begin
  Assert.IsTrue(TAtlasAvatarPainter.Enabled);
  TAtlasAvatarPainter.Source := nil;
  Assert.IsFalse(TAtlasAvatarPainter.Enabled);
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)));
end;

procedure TAtlasAvatarPainterTests.WithoutImageInitials;
begin
  FTarget.Canvas.Font.Height := -13;
  FTarget.Canvas.Font.Color := clGreen;
  FTarget.Canvas.Font.Style := [fsItalic];
  Paint(Anna, Area);
  // Über den Initialen.
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)), 'Kreis');
  Assert.IsTrue(IsColor(0, 0, TColor(FColors.Surface)), 'Ecke');
  Assert.IsTrue(IsColor(cSize - 1, cSize - 1, TColor(FColors.Surface)), 'Ecke gegenüber');
  Assert.AreEqual(-13, FTarget.Canvas.Font.Height);
  Assert.AreEqual(Integer(clGreen), Integer(FTarget.Canvas.Font.Color));
  Assert.IsTrue(fsItalic in FTarget.Canvas.Font.Style, 'kursiv');
  Assert.IsFalse(fsBold in FTarget.Canvas.Font.Style, 'nicht fett');
  Assert.AreEqual(Ord(bsSolid), Ord(FTarget.Canvas.Brush.Style), 'Pinsel');
  Assert.AreEqual(Integer(FColors.Surface), Integer(FTarget.Canvas.Brush.Color));
end;

procedure TAtlasAvatarPainterTests.ImageIsRound;
begin
  FAvatars.Images.Add(cUrl, Bytes(cRedPng));
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, cSize div 2, clRed), 'Mitte');
  Assert.IsTrue(IsColor(cSize div 2, 1, clRed), 'oben');
  Assert.IsTrue(IsColor(0, 0, TColor(FColors.Surface)), 'Ecke');
  // Am Rand schräg: weder ganz rot noch ganz Fläche.
  Assert.IsFalse(IsColor(5, 6, clRed) or IsColor(5, 6, TColor(FColors.Surface)), 'weicher Rand');
end;

procedure TAtlasAvatarPainterTests.CircleIsCentered;
begin
  FAvatars.Images.Add(cUrl, Bytes(cRedPng));
  Paint(Anna, TRect.Create(0, 20, 80, 20 + cSize));
  Assert.IsTrue(IsColor(18, 40, TColor(FColors.Surface)), 'links davon');
  Assert.IsTrue(IsColor(22, 40, clRed), 'linker Rand');
  Assert.IsTrue(IsColor(57, 40, clRed), 'rechter Rand');
  Assert.IsTrue(IsColor(61, 40, TColor(FColors.Surface)), 'rechts davon');
  Assert.IsTrue(IsColor(40, 18, TColor(FColors.Surface)), 'darüber');
end;

procedure TAtlasAvatarPainterTests.EmptyAreaPaintsNothing;
begin
  Paint(Anna, TRect.Create(10, 10, 10, 50));
  Paint(Anna, TRect.Create(50, 10, 10, 50));
  Assert.AreEqual(0, FAvatars.Asked);
  Assert.IsTrue(IsColor(10, 20, TColor(FColors.Surface)));
end;

procedure TAtlasAvatarPainterTests.UnreadableImageShowsInitials;
begin
  FAvatars.Images.Add(cUrl, Bytes(cBrokenPng));
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)));
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)));
  FAvatars.Arrive(cUrl, Bytes(cRedPng));
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, clRed), 'neues Bild');
end;

procedure TAtlasAvatarPainterTests.HugeImageShowsInitials;
begin
  FAvatars.Images.Add(cUrl, Bytes(cHugePng));
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)));
end;

procedure TAtlasAvatarPainterTests.FinishedImageOutlivesSource;
begin
  FAvatars.Images.Add(cUrl, Bytes(cRedPng));
  Paint(Anna, Area);
  FAvatars.Images.Clear;
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, clRed));
  Assert.AreEqual(2, FAvatars.Asked);
end;

procedure TAtlasAvatarPainterTests.ForgetKeepsWorking;
begin
  FAvatars.Images.Add(cUrl, Bytes(cRedPng));
  Paint(Anna, Area);
  TAtlasAvatarPainter.Forget;
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, clRed));
  FAvatars.Images.Clear;
  TAtlasAvatarPainter.Forget;
  Paint(Anna, Area);
  Assert.IsTrue(IsColor(cSize div 2, 4, DiscColor(Anna)));
end;

procedure TAtlasAvatarPainterTests.ListenersEndWithOwner;
var
  mOwner: TComponent;
begin
  mOwner := TComponent.Create(nil);
  try
    TAtlasAvatarPainter.Listen(mOwner,
      procedure
      begin
        Inc(FChanges);
      end);
    FAvatars.Arrive(cUrl, Bytes(cRedPng));
    FAvatars.Arrive(cUrl, Bytes(cRedPng));
    Assert.AreEqual(2, FChanges);
  finally
    mOwner.Free;
  end;
  FAvatars.Arrive(cUrl, Bytes(cRedPng));
  Assert.AreEqual(2, FChanges, 'Besitzer beendet');
end;

procedure TAtlasAvatarPainterTests.ListenerMayFreeAnother;
var
  mFirst, mSecond: TComponent;
begin
  mSecond := nil;
  mFirst := TComponent.Create(nil);
  try
    mSecond := TComponent.Create(nil);
    TAtlasAvatarPainter.Listen(mFirst,
      procedure
      begin
        FreeAndNil(mSecond);
      end);
    TAtlasAvatarPainter.Listen(mSecond,
      procedure
      begin
        Inc(FChanges);
      end);
    FAvatars.Arrive(cUrl, Bytes(cRedPng));
    Assert.AreEqual(0, FChanges);
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

procedure TAtlasAvatarPainterTests.SwitchingOffUnsubscribes;
var
  mOwner: TComponent;
begin
  mOwner := TComponent.Create(nil);
  try
    TAtlasAvatarPainter.Listen(mOwner,
      procedure
      begin
        Inc(FChanges);
      end);
    TAtlasAvatarPainter.Source := FAvatarsRef;
    Assert.AreEqual(0, FChanges, 'dieselbe Quelle');
    TAtlasAvatarPainter.Source := nil;
    Assert.AreEqual(TAtlasFakeAvatars.cHandle, FAvatars.Released);
    Assert.AreEqual(1, FChanges, 'Fenster zeichnen neu');
  finally
    mOwner.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAvatarImagesTests);
  TDUnitX.RegisterTestFixture(TAtlasAvatarPainterTests);

end.
