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
  TAtlasMagnifier = class(TInterfacedObject, IAtlasMagnifier)
  public const
    cMinZoom = 2;
    cMaxZoom = 8;
    cDefaultZoom = TAtlasMagnifierConsts.cDefaultZoom;
    cGridZoom = TAtlasMagnifierConsts.cGridZoom;
    /// <summary>Spätestens so oft neu holen, auch ohne Mausbewegung (Designer geändert).</summary>
    cRefreshMs = 300;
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

function TAtlasMagnifier.ToDesign(AValue, ACurrentPpi, ADesignPpi: Integer): Integer;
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

function TAtlasMagnifier.NormalizeZoom(AZoom: Integer): Integer;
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

function TAtlasMagnifier.NextZoom(AZoom, ADelta: Integer): Integer;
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

function TAtlasMagnifier.SourceRect(const ACenter: TPoint; const AView: TSize; AZoom: Integer): TRect;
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

function TAtlasMagnifier.ToView(AValue, ASourceOrigin, AZoom: Integer): Integer;
begin
  Result := (AValue - ASourceOrigin) * AZoom;
end;

function TAtlasMagnifier.HexOf(ARgb: Cardinal): string;
begin
  Result := '#' + IntToHex(ARgb and cRgbMask, cRgbHexDigits);
end;

function TAtlasMagnifier.StandardName(ARgb: Cardinal): string;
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

function TAtlasMagnifier.NamesOf(ARgb: Cardinal; const AColors: TArray<TAtlasNamedColor>): TArray<string>;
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

function TAtlasMagnifier.RgbOf(ARed, AGreen, ABlue: Byte): Cardinal;
begin
  Result := (Cardinal(ARed) shl cRedShift) or (Cardinal(AGreen) shl cGreenShift) or ABlue;
end;

function TAtlasMagnifier.RefreshDue(AForce, AMoved: Boolean; ANow, ALast: UInt64): Boolean;
begin
  Result := AForce or AMoved or (ANow - ALast >= cRefreshMs);
end;

function TAtlasMagnifier.Crosses(const ARect, ASource: TRect): Boolean;
begin
  Result := not ((ARect.Bottom < ASource.Top) or (ARect.Top > ASource.Bottom) or (ARect.Right < ASource.Left) or
    (ARect.Left > ASource.Right));
end;

function TAtlasMagnifier.Zooms: TArray<Integer>;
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

end.
