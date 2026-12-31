/// <summary>Lage der Knöpfe einer Marke im Editor ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Lage der Knöpfe einer Marke im Editor (Code Lens „Test ausführen“ #69, „getestet von“ #1778, „n von m“ #1783),
/// ohne VCL und Open Tools API: Rechtecke der Knöpfe, Knopf unter der Maus, rechte Kante, Schrift und Rechteck
/// eines Knopfs.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.LensLayout;

interface

uses
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Lens;

type
  /// <summary>Gezeichnete Rechtecke der Knöpfe einer Marke (Koordinaten des Editors, leer ohne).</summary>
  TAtlasTestLensRects = array[TAtlasTestLensButton] of TRect;

  TAtlasTestLensLayout = class
  public const
    /// <summary>Kleinste Schrift einer Marke.</summary>
    cMinFontSize = 6;
    /// <summary>Rand links und rechts vom Text einer Marke in Punkten.</summary>
    cPillPadding = 5;
    /// <summary>Abstand zwischen zwei Knöpfen einer Marke (Pixel).</summary>
    cPillGap = 6;
  public
    /// <summary>Knopf unter APoint in ARects (in der Reihenfolge der Knöpfe); False ohne.</summary>
    class function Hit(const ARects: TAtlasTestLensRects; const APoint: TPoint;
      out AButton: TAtlasTestLensButton): Boolean; static;
    /// <summary>Rechte Kante der Marke mit ihren Knöpfen (weiter zeichnet der nächste Zeichner der Zeile);
    /// ALeft, wenn kein Rechteck gesetzt ist.</summary>
    class function RightOf(const ARects: TAtlasTestLensRects; ALeft: Integer): Integer; static;
    /// <summary>Schrift einer Marke: einen Punkt kleiner als ASize, nicht unter cMinFontSize.</summary>
    class function PillFontSize(ASize: Integer): Integer; static;
    /// <summary>Rechteck einer Marke ab ALeft in der Zeile ARow für Text der Breite AWidth und Höhe AHeight:
    /// cPillPadding Rand links und rechts, 1 oben und unten, senkrecht mittig.</summary>
    class function PillRect(const ARow: TRect; ALeft, AWidth, AHeight: Integer): TRect; static;
  end;

implementation

uses
  System.Math;

{ TAtlasTestLensLayout }

class function TAtlasTestLensLayout.Hit(const ARects: TAtlasTestLensRects; const APoint: TPoint;
  out AButton: TAtlasTestLensButton): Boolean;
var
  mButton: TAtlasTestLensButton;
begin
  AButton := TAtlasTestLensButton.Run;
  for mButton := Low(TAtlasTestLensButton) to High(TAtlasTestLensButton) do
  begin
    if not ARects[mButton].IsEmpty and ARects[mButton].Contains(APoint) then
    begin
      AButton := mButton;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTestLensLayout.RightOf(const ARects: TAtlasTestLensRects; ALeft: Integer): Integer;
var
  mButton: TAtlasTestLensButton;
begin
  Result := ALeft;
  for mButton := Low(TAtlasTestLensButton) to High(TAtlasTestLensButton) do
  begin
    if not ARects[mButton].IsEmpty and (ARects[mButton].Right > Result) then
    begin
      Result := ARects[mButton].Right;
    end;
  end;
end;

class function TAtlasTestLensLayout.PillFontSize(ASize: Integer): Integer;
begin
  Result := Max(cMinFontSize, ASize - 1);
end;

class function TAtlasTestLensLayout.PillRect(const ARow: TRect; ALeft, AWidth, AHeight: Integer): TRect;
var
  mTop: Integer;
begin
  mTop := ARow.Top + Max(0, (ARow.Bottom - ARow.Top - AHeight - 2) div 2);
  Result := TRect.Create(ALeft, mTop, ALeft + AWidth + 2 * cPillPadding, mTop + AHeight + 2);
end;

end.
