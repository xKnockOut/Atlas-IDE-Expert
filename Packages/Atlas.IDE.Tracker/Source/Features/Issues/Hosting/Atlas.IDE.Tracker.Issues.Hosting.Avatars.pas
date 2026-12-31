/// <summary>Zeichner für Personen (#2455): Bild rund ausgeschnitten, sonst farbiger Kreis mit Initialen.</summary>
/// <remarks>
/// Zeichner für Personen (#2455), reine VCL ohne Open Tools API. Jedes Fenster zeichnet Personen damit auf seine
/// Leinwand; ein Steuerelement gibt es nicht, weil Listen, Board und Vorschläge selbst zeichnen.
/// - Die Bilder kommen aus Source; die setzt nur die Shell. Ohne Source ist die Einstellung aus (Enabled): Fenster
///   lassen die Fläche dann weg. Paint zeichnet trotzdem Initialen.
/// - Ein fehlendes Bild lädt Source im Hintergrund. Trifft es ein, ruft der Zeichner, wer sich mit Listen gemeldet
///   hat; das Fenster zeichnet dann neu.
/// - Fertige Kreise bleiben als Bitmap mit vormultipliziertem Alpha im Speicher, je Adresse bzw. Farbe und Größe. Der
///   Rand ist weich, und dieselbe Bitmap passt auf jeden Untergrund, auch auf eine gewählte Zeile.
/// - Paint wirft nie: Ein unlesbares oder zu großes Bild wird zu Initialen und erst mit dem nächsten Eintreffen wieder
///   versucht.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Avatars;

interface

uses
  // Vor Vcl.Graphics: Beide kennen TBitmap, es gilt das spätere.
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars;

type
  /// <summary>Fertige Kreise als Bitmaps; sie gehören dem Speicher.</summary>
  TAtlasAvatarImages = class
  public const
    /// <summary>Höchstens so viele Bitmaps; danach fällt die älteste weg.</summary>
    cMaxImages = 200;
  private
    /// <summary>Bitmaps nach Schlüssel; nil = nicht darstellbar.</summary>
    FItems: TObjectDictionary<string, TBitmap>;
    /// <summary>Schlüssel in der Reihenfolge des Anlegens.</summary>
    FOrder: TList<string>;
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    /// <summary>Gibt alle Bitmaps frei.</summary>
    destructor Destroy; override;
    /// <summary>Schlüssel zu AName (Adresse bzw. Farbe) in der Kantenlänge ASize.</summary>
    class function KeyOf(const AName: string; ASize: Integer): string; static;
    /// <summary>Bitmap zu AKey; True auch, wenn es keine gibt, weil sie sich nicht darstellen ließ (AImage = nil).
    /// </summary>
    function TryGet(const AKey: string; out AImage: TBitmap): Boolean;
    /// <summary>AImage (auch nil) unter dem neuen Schlüssel AKey übernehmen.</summary>
    procedure Add(const AKey: string; AImage: TBitmap);
    /// <summary>Alle Größen zu AName freigeben.</summary>
    procedure Drop(const AName: string);
    /// <summary>Alles freigeben.</summary>
    procedure Clear;
    /// <summary>Zahl der Einträge.</summary>
    function Count: Integer;
  end;

  /// <summary>Anmeldung eines Fensters; gehört ihm und endet mit ihm.</summary>
  TAtlasAvatarListener = class(TComponent)
  private
    /// <summary>Neu zeichnen.</summary>
    FChanged: TProc;
  public
    /// <summary>Anmeldung von AOwner, der mit AChanged neu zeichnet.</summary>
    constructor CreateListener(AOwner: TComponent; const AChanged: TProc);
    /// <summary>Meldet sich beim Zeichner ab.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Zeichnet Personen.</summary>
  TAtlasAvatarPainter = class
  private class var
    /// <summary>Bilder; nil = Einstellung aus.</summary>
    FSource: IAtlasAvatars;
    /// <summary>Griff der Anmeldung bei FSource.</summary>
    FHandle: Integer;
    /// <summary>Fertige Kreise.</summary>
    FImages: TAtlasAvatarImages;
    /// <summary>Angemeldete Fenster.</summary>
    FListeners: TList<TAtlasAvatarListener>;
  private
    /// <summary>Andere Quelle: ab- und anmelden, Bitmaps freigeben, Fenster neu zeichnen lassen.</summary>
    class procedure SetSource(const AValue: IAtlasAvatars); static;
    /// <summary>Bild zu AUrl ist eingetroffen: alte Bitmaps freigeben und melden.</summary>
    class procedure Arrived(const AUrl: string); static;
    /// <summary>Alle angemeldeten Fenster neu zeichnen lassen.</summary>
    class procedure NotifyListeners; static;
    /// <summary>Bitmap zu AKey aus dem Speicher, sonst aus den Bildpunkten von APixels; nil, wenn das scheitert.
    /// </summary>
    class function ImageOf(const AKey: string; ASize: Integer; const APixels: TFunc<TArray<Cardinal>>): TBitmap;
      static;
    /// <summary>Rundes Bild zu AUrl in der Kantenlänge ASize; nil ohne.</summary>
    class function PhotoOf(const AUrl: string; ASize: Integer): TBitmap; static;
    /// <summary>Kreis mit Initialen zu AUser in AArea.</summary>
    class procedure PaintInitials(ACanvas: TCanvas; const AArea: TRect; const AUser: TAtlasTrackerUser;
      const AColors: TAtlasColors); static;
  public
    /// <summary>Leere Speicher anlegen.</summary>
    class constructor Create;
    /// <summary>Quelle und Speicher freigeben.</summary>
    class destructor Destroy;
    /// <summary>Sind Bilder eingeschaltet? Sonst lassen die Fenster die Fläche weg.</summary>
    class function Enabled: Boolean; static;
    /// <summary>AUser als größten Kreis in der Mitte von ARect zeichnen: sein Bild, ohne eins die Initialen. Schrift
    /// und Pinsel von ACanvas bleiben erhalten.</summary>
    class procedure Paint(ACanvas: TCanvas; const ARect: TRect; const AUser: TAtlasTrackerUser;
      const AColors: TAtlasColors); static;
    /// <summary>AChanged rufen, sobald Bilder eintreffen oder die Quelle wechselt; endet mit AOwner.</summary>
    class procedure Listen(AOwner: TComponent; const AChanged: TProc); static;
    /// <summary>Fertige Bitmaps freigeben (Entladen, Themenwechsel, andere Pixeldichte); sie entstehen beim nächsten
    /// Zeichnen neu.</summary>
    class procedure Forget; static;
    /// <summary>Bilder der Personen; nur die Shell setzt sie, nil = Einstellung aus und beim Entladen.</summary>
    class property Source: IAtlasAvatars read FSource write SetSource;
  end;

implementation

uses
  Winapi.Wincodec,
  System.Math,
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Popup.Draw,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

const
  /// <summary>Trennt Größe und Name im Schlüssel.</summary>
  cKeyBreak = '|';
  /// <summary>Platz für so viele Anmeldungen ohne neue Belegung.</summary>
  cListenerCapacity = 16;
  /// <summary>Volle Deckung beim Überblenden.</summary>
  cOpaque = 255;
  /// <summary>Schrift der Initialen in Prozent des Kreises: zwei Großbuchstaben passen nebeneinander.</summary>
  cFontPercent = 45;
  cPercent = 100;

/// <summary>Größtes Quadrat in der Mitte von ARect; leer, wenn ARect leer ist.</summary>
function SquareOf(const ARect: TRect): TRect;
var
  mSide: Integer;
begin
  Result := Default(TRect);
  mSide := Min(ARect.Width, ARect.Height);
  if mSide > 0 then
  begin
    Result.Left := ARect.Left + (ARect.Width - mSide) div 2;
    Result.Top := ARect.Top + (ARect.Height - mSide) div 2;
    Result.Right := Result.Left + mSide;
    Result.Bottom := Result.Top + mSide;
  end;
end;

/// <summary>Bildpunkte von AImage als 32 Bit PBGRA, Zeile für Zeile; leer, wenn WIC nicht umwandelt.</summary>
/// <remarks>Eigene Routine, damit der Konverter und der Zwischenwert von TWICImage.ImagingFactory an ihrem Ende
/// freigegeben werden, vor dem Free des Aufrufers: TWICImage zählt die gemeinsame Factory von Hand und setzt sie nur
/// bei Zähler 0 auf nil. Hält beim letzten Free noch ein Interface die Factory, bleibt danach ein hängender Zeiger
/// zurück (Heap-Beschädigung beim nächsten TWICImage oder beim Beenden).</remarks>
function PixelsOf(AImage: TWICImage): TArray<Cardinal>;
var
  mConverter: IWICFormatConverter;
  mStride: Integer;
begin
  Result := nil;
  if Failed(TWICImage.ImagingFactory.CreateFormatConverter(mConverter)) or
    Failed(mConverter.Initialize(AImage.Handle, GUID_WICPixelFormat32bppPBGRA, WICBitmapDitherTypeNone, nil, 0,
    WICBitmapPaletteTypeCustom)) then
  begin
    Exit;
  end;
  SetLength(Result, AImage.Width * AImage.Height);
  mStride := AImage.Width * SizeOf(Cardinal);
  if Failed(mConverter.CopyPixels(nil, mStride, mStride * AImage.Height, PByte(@Result[0]))) then
  begin
    Result := nil;
  end;
end;

/// <summary>Bilddatei AData lesen, verkleinern und rund ausschneiden; leer, wenn sie zu groß ist oder WIC sie nicht
/// umwandelt.</summary>
function DecodePhoto(const AData: TBytes; ASize: Integer): TArray<Cardinal>;
var
  mStream: TBytesStream;
  mImage: TWICImage;
  mPixels: TArray<Cardinal>;
begin
  Result := nil;
  mImage := TWICImage.Create;
  try
    mStream := TBytesStream.Create(AData);
    try
      mImage.LoadFromStream(mStream);
    finally
      mStream.Free;
    end;
    if (Min(mImage.Width, mImage.Height) <= 0) or (Max(mImage.Width, mImage.Height) > cAtlasAvatarMaxEdge) then
    begin
      Exit;
    end;
    mPixels := PixelsOf(mImage);
    if mPixels <> nil then
    begin
      Result := TAtlasAvatarPixels.Photo(mPixels, mImage.Width, mImage.Height, ASize);
    end;
  finally
    mImage.Free;
  end;
end;

/// <summary>Bitmap der Kantenlänge ASize aus den Bildpunkten APixels; nil ohne Bildpunkte.</summary>
function BitmapOf(const APixels: TArray<Cardinal>; ASize: Integer): TBitmap;
var
  mRow: Integer;
begin
  Result := nil;
  if Length(APixels) = 0 then
  begin
    Exit;
  end;
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(ASize, ASize);
    // $AARRGGBB liegt im Speicher als B, G, R, A: genau die Zeile eines 32-Bit-DIB.
    for mRow := 0 to ASize - 1 do
    begin
      Move(APixels[mRow * ASize], Result.ScanLine[mRow]^, ASize * SizeOf(Cardinal));
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// <summary>AImage mit seinem Alphakanal über AArea legen.</summary>
procedure Blend(ACanvas: TCanvas; const AArea: TRect; AImage: TBitmap);
var
  mFunction: TBlendFunction;
begin
  mFunction.BlendOp := AC_SRC_OVER;
  mFunction.BlendFlags := 0;
  mFunction.SourceConstantAlpha := cOpaque;
  mFunction.AlphaFormat := AC_SRC_ALPHA;
  AlphaBlend(ACanvas.Handle, AArea.Left, AArea.Top, AArea.Width, AArea.Height, AImage.Canvas.Handle, 0, 0,
    AImage.Width, AImage.Height, mFunction);
end;

/// <summary>Kreis ohne weichen Rand; nur, wenn sich keine Bitmap anlegen ließ.</summary>
procedure DrawEllipse(ACanvas: TCanvas; const AArea: TRect; AColor: TAtlasColor);
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := ToColor(AColor);
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := ToColor(AColor);
  ACanvas.Ellipse(AArea.Left, AArea.Top, AArea.Right, AArea.Bottom);
end;

/// <summary>AText fett in AColor mitten in AArea.</summary>
procedure DrawInitials(ACanvas: TCanvas; const AArea: TRect; const AText: string; AColor: TAtlasColor);
var
  mArea: TRect;
begin
  mArea := AArea;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Height := -MulDiv(AArea.Height, cFontPercent, cPercent);
  ACanvas.Font.Style := [TFontStyle.fsBold];
  ACanvas.Font.Color := ToColor(AColor);
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mArea, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
end;

{ TAtlasAvatarImages }

constructor TAtlasAvatarImages.Create;
begin
  inherited Create;
  FItems := TObjectDictionary<string, TBitmap>.Create([doOwnsValues]);
  FOrder := TList<string>.Create;
end;

destructor TAtlasAvatarImages.Destroy;
begin
  FOrder.Free;
  FItems.Free;
  inherited;
end;

class function TAtlasAvatarImages.KeyOf(const AName: string; ASize: Integer): string;
begin
  Result := IntToStr(ASize) + cKeyBreak + AName;
end;

function TAtlasAvatarImages.TryGet(const AKey: string; out AImage: TBitmap): Boolean;
begin
  Result := FItems.TryGetValue(AKey, AImage);
end;

procedure TAtlasAvatarImages.Add(const AKey: string; AImage: TBitmap);
begin
  FItems.Add(AKey, AImage);
  FOrder.Add(AKey);
  if FOrder.Count > cMaxImages then
  begin
    FItems.Remove(FOrder[0]);
    FOrder.Delete(0);
  end;
end;

procedure TAtlasAvatarImages.Drop(const AName: string);
var
  mIndex: Integer;
begin
  for mIndex := FOrder.Count - 1 downto 0 do
  begin
    if FOrder[mIndex].EndsWith(cKeyBreak + AName) then
    begin
      FItems.Remove(FOrder[mIndex]);
      FOrder.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasAvatarImages.Clear;
begin
  FItems.Clear;
  FOrder.Clear;
end;

function TAtlasAvatarImages.Count: Integer;
begin
  Result := FOrder.Count;
end;

{ TAtlasAvatarListener }

constructor TAtlasAvatarListener.CreateListener(AOwner: TComponent; const AChanged: TProc);
begin
  inherited Create(AOwner);
  FChanged := AChanged;
end;

destructor TAtlasAvatarListener.Destroy;
begin
  if TAtlasAvatarPainter.FListeners <> nil then
  begin
    TAtlasAvatarPainter.FListeners.Remove(Self);
  end;
  inherited;
end;

{ TAtlasAvatarPainter }

class constructor TAtlasAvatarPainter.Create;
begin
  FImages := TAtlasAvatarImages.Create;
  FListeners := TList<TAtlasAvatarListener>.Create;
  FListeners.Capacity := cListenerCapacity;
end;

class destructor TAtlasAvatarPainter.Destroy;
begin
  FreeAndNil(FListeners);
  Source := nil;
  FreeAndNil(FImages);
end;

class procedure TAtlasAvatarPainter.SetSource(const AValue: IAtlasAvatars);
begin
  if AValue = FSource then
  begin
    Exit;
  end;
  if FSource <> nil then
  begin
    FSource.Unsubscribe(FHandle);
  end;
  FSource := AValue;
  Forget;
  if FSource <> nil then
  begin
    FHandle := FSource.Subscribe(
      procedure(AUrl: string)
      begin
        Arrived(AUrl);
      end);
  end;
  NotifyListeners;
end;

class procedure TAtlasAvatarPainter.Arrived(const AUrl: string);
begin
  FImages.Drop(AUrl);
  NotifyListeners;
end;

class procedure TAtlasAvatarPainter.NotifyListeners;
var
  mListener: TAtlasAvatarListener;
begin
  if FListeners = nil then
  begin
    Exit;
  end;
  // Kopie: Eine Meldung darf dieses oder ein anderes Fenster freigeben.
  for mListener in FListeners.ToArray do
  begin
    if FListeners.Contains(mListener) then
    begin
      mListener.FChanged();
    end;
  end;
end;

class procedure TAtlasAvatarPainter.Listen(AOwner: TComponent; const AChanged: TProc);
begin
  FListeners.Add(TAtlasAvatarListener.CreateListener(AOwner, AChanged));
end;

class procedure TAtlasAvatarPainter.Forget;
begin
  FImages.Clear;
end;

class function TAtlasAvatarPainter.Enabled: Boolean;
begin
  Result := FSource <> nil;
end;

class function TAtlasAvatarPainter.ImageOf(const AKey: string; ASize: Integer;
  const APixels: TFunc<TArray<Cardinal>>): TBitmap;
begin
  if FImages.TryGet(AKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  try
    Result := BitmapOf(APixels(), ASize);
  except
    // Im Zeichnen darf nichts durchschlagen: WIC lehnt das Bild ab, oder Windows gibt keine Bitmap mehr her.
    on E: Exception do
    begin
      TAtlasGuard.Log('Tracker: avatar could not be drawn, ' + E.ClassName);
    end;
  end;
  FImages.Add(AKey, Result);
end;

class function TAtlasAvatarPainter.PhotoOf(const AUrl: string; ASize: Integer): TBitmap;
var
  mData: TBytes;
  mKey: string;
  mImage: TBitmap;
begin
  Result := nil;
  if (FSource = nil) or (AUrl = '') then
  begin
    Exit;
  end;
  mKey := TAtlasAvatarImages.KeyOf(AUrl, ASize);
  // Die Quelle auch mit fertiger Bitmap fragen: So behält und erneuert sie, was zu sehen ist.
  if FSource.TryGet(AUrl, mData) then
  begin
    Result := ImageOf(mKey, ASize,
      function: TArray<Cardinal>
      begin
        Result := DecodePhoto(mData, ASize);
      end);
  end
  else if FImages.TryGet(mKey, mImage) then
  begin
    Result := mImage;
  end;
end;

class procedure TAtlasAvatarPainter.PaintInitials(ACanvas: TCanvas; const AArea: TRect;
  const AUser: TAtlasTrackerUser; const AColors: TAtlasColors);
var
  mLook: TAtlasBadgeColors;
  mDisc: TBitmap;
  mSize: Integer;
begin
  mLook := TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(AUser, TAtlasAvatarLook.cColorCount), AColors);
  mSize := AArea.Width;
  mDisc := ImageOf(TAtlasAvatarImages.KeyOf(TAtlasColorMath.ToHex(mLook.Background), mSize), mSize,
    function: TArray<Cardinal>
    begin
      Result := TAtlasAvatarPixels.Disc(mLook.Background, mSize);
    end);
  if mDisc <> nil then
  begin
    Blend(ACanvas, AArea, mDisc);
  end
  else
  begin
    DrawEllipse(ACanvas, AArea, mLook.Background);
  end;
  DrawInitials(ACanvas, AArea, TAtlasAvatarLook.Initials(AUser), mLook.Text);
end;

class procedure TAtlasAvatarPainter.Paint(ACanvas: TCanvas; const ARect: TRect; const AUser: TAtlasTrackerUser;
  const AColors: TAtlasColors);
var
  mArea: TRect;
  mPhoto: TBitmap;
  mHeight: Integer;
  mStyle: TFontStyles;
  mFontColor, mBrushColor: TColor;
  mBrushStyle: TBrushStyle;
begin
  mArea := SquareOf(ARect);
  if mArea.Width = 0 then
  begin
    Exit;
  end;
  mPhoto := PhotoOf(AUser.Avatar, mArea.Width);
  if mPhoto <> nil then
  begin
    Blend(ACanvas, mArea, mPhoto);
    Exit;
  end;
  mHeight := ACanvas.Font.Height;
  mStyle := ACanvas.Font.Style;
  mFontColor := ACanvas.Font.Color;
  mBrushColor := ACanvas.Brush.Color;
  mBrushStyle := ACanvas.Brush.Style;
  PaintInitials(ACanvas, mArea, AUser, AColors);
  ACanvas.Font.Height := mHeight;
  ACanvas.Font.Style := mStyle;
  ACanvas.Font.Color := mFontColor;
  // Erst die Farbe: Sie macht einen leeren Pinsel wieder deckend.
  ACanvas.Brush.Color := mBrushColor;
  ACanvas.Brush.Style := mBrushStyle;
end;

end.
