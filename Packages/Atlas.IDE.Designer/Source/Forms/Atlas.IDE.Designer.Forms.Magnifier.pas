/// <summary>Lupe für den Designer, ohne VCL und Windows.</summary>
/// <remarks>
/// Lupe für den Designer (#743), ohne VCL und Windows:
/// - ToDesign rechnet Bildschirmpixel über die aktuelle Skalierung in Pixel
///   der DFM um (PixelsPerInch des Formulars).
/// - Stufen 2×, 4× und 8×: NormalizeZoom, NextZoom (Mausrad).
/// - SourceRect: Bildschirmausschnitt für eine Ansicht der Größe AView um
///   einen Mittelpunkt; ToView bildet Bildschirmkoordinaten in die Ansicht ab
///   (Kanten der Auswahl einzeichnen).
/// - Farben: HexOf (#RRGGBB) und StandardName (VCL-Name der festen Farben
///   wie clWhite); NamesOf sucht in einer Liste (Systemfarben, die die IDE zur
///   Laufzeit ermittelt). Farben hier immer als $RRGGBB.
/// - RefreshDue: neu holen nur bei Mausbewegung oder nach cRefreshMs; Crosses
///   wählt die Kanten, die den Ausschnitt schneiden; Zooms listet die Stufen
///   fürs Menü.</remarks>
unit Atlas.IDE.Designer.Forms.Magnifier;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Magnifier;

type
  TAtlasMagnifier = class
  public const
    cMinZoom = 2;
    cMaxZoom = 8;
    cDefaultZoom = TAtlasMagnifierConsts.cDefaultZoom;
    cGridZoom = TAtlasMagnifierConsts.cGridZoom;
    /// <summary>Spätestens so oft neu holen, auch ohne Mausbewegung (Designer geändert).</summary>
    cRefreshMs = 300;
  public
    /// <summary>Bildschirmpixel in Pixel der DFM: AValue × ADesignPpi / ACurrentPpi, gerundet.</summary>
    class function ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer; static;
    /// <summary>Stufe 2, 4 oder 8; anderes wird auf die nächste gültige gesetzt.</summary>
    class function NormalizeZoom(AZoom: Integer): Integer; static;
    /// <summary>Nächste Stufe: ADelta positiv größer, negativ kleiner, an den Enden bleibt sie.</summary>
    class function NextZoom(AZoom, ADelta: Integer): Integer; static;
    /// <summary>Bildschirmausschnitt, den eine Ansicht der Größe AView in Stufe AZoom um ACenter zeigt;
    /// ACenter liegt im Pixel in der Mitte der Ansicht.</summary>
    class function SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect; static;
    /// <summary>Bildschirmkoordinate in die Ansicht (linke bzw. obere Kante des Pixels).</summary>
    class function ToView(AValue, ASourceOrigin, AZoom: Integer): Integer; static;
    /// <summary>Farbe ARgb als „#RRGGBB“.</summary>
    class function HexOf(ARgb: Cardinal): string; static;
    /// <summary>VCL-Name einer festen Farbe (clWhite, clMoneyGreen …); leer ohne.</summary>
    class function StandardName(ARgb: Cardinal): string; static;
    /// <summary>Namen aller Einträge mit diesem Wert, in der Reihenfolge der Liste.</summary>
    class function NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>; static;
    /// <summary>$RRGGBB aus den Anteilen.</summary>
    class function RgbOf(ARed, AGreen, ABlue: Byte): Cardinal; static;
    /// <summary>Ausschnitt neu holen? AForce, Maus bewegt oder seit ALast cRefreshMs vergangen.</summary>
    class function RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean; static;
    /// <summary>Schneidet der Umriss ARect (Bildschirm) den Ausschnitt ASource? Rechte und untere Kante liegen
    /// hinter dem letzten Pixel.</summary>
    class function Crosses(const ARect, ASource: TRect): Boolean; static;
    /// <summary>Alle Stufen von cMinZoom bis cMaxZoom.</summary>
    class function Zooms: TArray<Integer>; static;
  end;

  /// <summary>IAtlasMagnifier über die Klassenmethoden von TAtlasMagnifier (für das Hosting).</summary>
  TAtlasMagnifierService = class(TInterfacedObject, IAtlasMagnifier)
  public
    /// <inheritdoc/>
    function ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
    /// <inheritdoc/>
    function NormalizeZoom(AZoom: Integer): Integer;
    /// <inheritdoc/>
    function NextZoom(AZoom, ADelta: Integer): Integer;
    /// <inheritdoc/>
    function SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
    /// <inheritdoc/>
    function ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
    /// <inheritdoc/>
    function HexOf(ARgb: Cardinal): string;
    /// <inheritdoc/>
    function StandardName(ARgb: Cardinal): string;
    /// <inheritdoc/>
    function NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
    /// <inheritdoc/>
    function RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
    /// <inheritdoc/>
    function RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
    /// <inheritdoc/>
    function Crosses(const ARect, ASource: TRect): Boolean;
    /// <inheritdoc/>
    function Zooms: TArray<Integer>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  /// <summary>Farbe ohne das oberste Byte ($RRGGBB) und ihre Länge als Hex-Zahl.</summary>
  cRgbMask = $FFFFFF;
  cRgbHexDigits = 6;
  /// <summary>Stufen der Vergrößerung; dazwischen gilt die nächste.</summary>
  cZoomSmall = 2;
  cZoomMedium = 4;
  cZoomLarge = 8;
  /// <summary>Lage der Anteile in $RRGGBB.</summary>
  cRedShift = 16;
  cGreenShift = 8;
  cStandardNames: array[0..19] of string = ('clBlack', 'clMaroon', 'clGreen', 'clOlive', 'clNavy', 'clPurple',
    'clTeal', 'clGray', 'clSilver', 'clRed', 'clLime', 'clYellow', 'clBlue', 'clFuchsia', 'clAqua', 'clWhite',
    'clMoneyGreen', 'clSkyBlue', 'clCream', 'clMedGray');
  cStandardRgb: array[0..19] of Cardinal = ($000000, $800000, $008000, $808000, $000080, $800080, $008080, $808080,
    $C0C0C0, $FF0000, $00FF00, $FFFF00, $0000FF, $FF00FF, $00FFFF, $FFFFFF, $C0DCC0, $A6CAF0, $FFFBF0, $A0A0A4);

{ TAtlasMagnifier }

class function TAtlasMagnifier.ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
var
  mScaled: Int64;
begin
  if (ACurrentPpi <= 0) or (ADesignPpi <= 0) or (ACurrentPpi = ADesignPpi) then
  begin
    Exit(AValue);
  end;
  // Kaufmännisch runden, auch für negative Werte (links bzw. über dem Formular).
  mScaled := Int64(Abs(AValue)) * ADesignPpi * 2 + ACurrentPpi;
  Result := Integer(mScaled div (Int64(ACurrentPpi) * 2));
  if AValue < 0 then
  begin
    Result := -Result;
  end;
end;

class function TAtlasMagnifier.NormalizeZoom(AZoom: Integer): Integer;
begin
  if AZoom <= cZoomSmall then
  begin
    Result := cZoomSmall;
  end
  else if AZoom < (cZoomMedium + cZoomLarge) div 2 then
  begin
    Result := cZoomMedium;
  end
  else
  begin
    Result := cZoomLarge;
  end;
end;

class function TAtlasMagnifier.NextZoom(AZoom, ADelta: Integer): Integer;
begin
  Result := NormalizeZoom(AZoom);
  if ADelta > 0 then
  begin
    Result := Min(Result * 2, cMaxZoom);
  end
  else if ADelta < 0 then
  begin
    Result := Max(Result div 2, cMinZoom);
  end;
end;

class function TAtlasMagnifier.SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
var
  mZoom, mWidth, mHeight: Integer;
begin
  mZoom := Max(AZoom, 1);
  // Aufrunden, damit die Ansicht bis zum Rand gefüllt ist.
  mWidth := Max((AView.cx + mZoom - 1) div mZoom, 1);
  mHeight := Max((AView.cy + mZoom - 1) div mZoom, 1);
  Result := Rect(ACenter.X - mWidth div 2, ACenter.Y - mHeight div 2, 0, 0);
  Result.Right := Result.Left + mWidth;
  Result.Bottom := Result.Top + mHeight;
end;

class function TAtlasMagnifier.ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
begin
  Result := (AValue - ASourceOrigin) * AZoom;
end;

class function TAtlasMagnifier.HexOf(ARgb: Cardinal): string;
begin
  Result := '#' + IntToHex(ARgb and cRgbMask, cRgbHexDigits);
end;

class function TAtlasMagnifier.StandardName(ARgb: Cardinal): string;
var
  mIndex: Integer;
begin
  for mIndex := Low(cStandardRgb) to High(cStandardRgb) do
  begin
    if cStandardRgb[mIndex] = (ARgb and cRgbMask) then
    begin
      Exit(cStandardNames[mIndex]);
    end;
  end;
  Result := '';
end;

class function TAtlasMagnifier.NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
var
  mColor: TAtlasNamedColor;
begin
  Result := nil;
  for mColor in AColors do
  begin
    if (mColor.Rgb and cRgbMask) = (ARgb and cRgbMask) then
    begin
      Result := Result + [mColor.Name];
    end;
  end;
end;

class function TAtlasMagnifier.RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
begin
  Result := (Cardinal(ARed) shl cRedShift) or (Cardinal(AGreen) shl cGreenShift) or ABlue;
end;

class function TAtlasMagnifier.RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
begin
  Result := AForce or AMoved or (ANow - ALast >= cRefreshMs);
end;

class function TAtlasMagnifier.Crosses(const ARect, ASource: TRect): Boolean;
begin
  Result := not ((ARect.Bottom < ASource.Top) or (ARect.Top > ASource.Bottom) or (ARect.Right < ASource.Left) or
    (ARect.Left > ASource.Right));
end;

class function TAtlasMagnifier.Zooms: TArray<Integer>;
var
  mZoom: Integer;
begin
  Result := nil;
  mZoom := cMinZoom;
  while mZoom <= cMaxZoom do
  begin
    Result := Result + [mZoom];
    mZoom := mZoom * 2;
  end;
end;

{ TAtlasMagnifierService }

function TAtlasMagnifierService.ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
begin
  Result := TAtlasMagnifier.ToDesign(AValue, ACurrentPpi, ADesignPpi);
end;

function TAtlasMagnifierService.NormalizeZoom(AZoom: Integer): Integer;
begin
  Result := TAtlasMagnifier.NormalizeZoom(AZoom);
end;

function TAtlasMagnifierService.NextZoom(AZoom, ADelta: Integer): Integer;
begin
  Result := TAtlasMagnifier.NextZoom(AZoom, ADelta);
end;

function TAtlasMagnifierService.SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
begin
  Result := TAtlasMagnifier.SourceRect(ACenter, AView, AZoom);
end;

function TAtlasMagnifierService.ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
begin
  Result := TAtlasMagnifier.ToView(AValue, ASourceOrigin, AZoom);
end;

function TAtlasMagnifierService.HexOf(ARgb: Cardinal): string;
begin
  Result := TAtlasMagnifier.HexOf(ARgb);
end;

function TAtlasMagnifierService.StandardName(ARgb: Cardinal): string;
begin
  Result := TAtlasMagnifier.StandardName(ARgb);
end;

function TAtlasMagnifierService.NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
begin
  Result := TAtlasMagnifier.NamesOf(ARgb, AColors);
end;

function TAtlasMagnifierService.RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
begin
  Result := TAtlasMagnifier.RgbOf(ARed, AGreen, ABlue);
end;

function TAtlasMagnifierService.RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
begin
  Result := TAtlasMagnifier.RefreshDue(AForce, AMoved, ANow, ALast);
end;

function TAtlasMagnifierService.Crosses(const ARect, ASource: TRect): Boolean;
begin
  Result := TAtlasMagnifier.Crosses(ARect, ASource);
end;

function TAtlasMagnifierService.Zooms: TArray<Integer>;
begin
  Result := TAtlasMagnifier.Zooms;
end;

end.
