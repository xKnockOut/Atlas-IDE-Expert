/// <summary>Rechnung zu gezeichneten Tabellen (Diagnosefenster; das Mausrad auch im Einrichtungsfenster), ohne VCL:
/// Spaltenkanten, Zeilenwahl mit der Tastatur, Bildlauf auch mit dem Mausrad und Zeilen der Reiterleiste.</summary>
/// <remarks>
/// Eine Tabelle hat eine Restspalte, die übrigen haben feste Breiten. Reicht die Breite nicht, werden die festen
/// anteilig schmaler; ihre Texte enden dann mit „…“. Vorher behielten sie ihre Breite und ragten in der Startgröße des
/// Fensters über den Rand, oder die erste Spalte (etwa die Anfrage im Reiter „Server“) war nur 80 Pixel breit. Zeilen
/// sind gleich hoch und beginnen unter der Kopfzeile, die mitrollt.</remarks>
unit Atlas.Plugin.Diagnostics.GridLayout;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  /// <summary>Bewegung der gewählten Zeile: Pfeiltasten, Bild auf und ab, Pos1 und Ende.</summary>
  TAtlasGridMove = (Up, Down, PageUp, PageDown, First, Last);
{$SCOPEDENUMS OFF}

  /// <summary>Rechnung der gezeichneten Tabellen: Spaltenkanten, Zeilenwahl und Bildlauf.</summary>
  TAtlasGridLayout = record
  public const
    /// <summary>WHEEL_DELTA: eine Raste des Mausrads.</summary>
    cWheelDelta = 120;
  public
    /// <summary>Linke und rechte Kante je Spalte in der Breite AWidth. AFill nimmt den Rest, mindestens AFillMin
    /// (AWidths[AFill] wird nicht gelesen, ein unbekannter Index gilt als 0); reicht die Breite dafür nicht, werden
    /// die übrigen anteilig schmaler, jede höchstens bis AFixedMin.</summary>
    class function Spans(const AWidths: TArray<Integer>; AWidth, AFill, AFillMin, AFixedMin: Integer): TArray<TPoint>;
      overload; static;
    /// <summary>Wie oben mit der ersten Spalte als Restspalte.</summary>
    class function Spans(const AWidths: TArray<Integer>; AWidth, AFirstMin, AFixedMin: Integer): TArray<TPoint>;
      overload; static;
    /// <summary>Spalte mit den Kanten ASpans (Spans) an der Stelle AX; -1 daneben.</summary>
    class function ColumnAt(const ASpans: TArray<TPoint>; AX: Integer): Integer; static;
    /// <summary>Kleinste Breite, in der jede Spalte ihre Mindestbreite hat; darunter ragen die Spalten über den Rand.
    /// </summary>
    class function LeastWidth(const AWidths: TArray<Integer>; AFill, AFillMin, AFixedMin: Integer): Integer; static;
    /// <summary>Breite der Zeichenfläche mit der Höhe ABoxHeight in einem Rollbereich der Größe AWidth × AHeight
    /// samt Rollbalken der Dicke AScrollBar: füllt den freien Platz, mindestens ALeast.</summary>
    class function BoxWidth(AWidth, AHeight, ABoxHeight, ALeast, AScrollBar: Integer): Integer; static;
    /// <summary>Zeile nach der Bewegung AMove ab ARow in ACount Zeilen, eine Seite hat APage Zeilen. Ohne Wahl (-1)
    /// beginnt es bei der ersten; -1 ohne Zeilen.</summary>
    class function RowAfter(AMove: TAtlasGridMove; ARow, ACount, APage: Integer): Integer; static;
    /// <summary>Bildlauf, bei dem die Zeile ARow in der Höhe AHeight ganz zu sehen ist; APosition, wenn sie es schon
    /// ist. Die erste Zeile zeigt auch die Kopfzeile.</summary>
    class function ScrollTo(ARow, ARowHeight, APosition, AHeight: Integer): Integer; static;
    /// <summary>Pixel, um die das Mausrad den Bildlauf ändert (positiv = nach unten): ADelta wie WM_MOUSEWHEEL, ALines
    /// Zeilen der Höhe ALineHeight je Raste, kleiner 0 (WHEEL_PAGESCROLL) eine Seite der Höhe APage. ARest sammelt
    /// die kleinen Schritte eines Touchpads und beginnt in der anderen Richtung neu.</summary>
    class function WheelPixels(var ARest: Integer; ADelta, ALines, ALineHeight, APage: Integer): Integer; static;
    /// <summary>Erste (X) und letzte (Y) von ACount Zeilen, die zwischen ATop und ABottom liegen.</summary>
    class function RowsIn(ATop, ABottom, ARowHeight, ACount: Integer): TPoint; static;
  end;

  /// <summary>Lage der gezeichneten Reiter in ihrer Leiste.</summary>
  TAtlasTabLayout = record
  public
    /// <summary>Flächen der Reiter mit den Breiten AWidths, je AHeight hoch, nebeneinander; was nicht mehr in AWidth
    /// passt, beginnt eine neue Zeile. Ein Reiter breiter als AWidth steht allein in seiner Zeile.</summary>
    class function Rects(const AWidths: TArray<Integer>; AWidth, AHeight: Integer): TArray<TRect>; static;
  end;

implementation

uses
  System.Math;

/// <summary>Restspalte AFill; ein unbekannter Index gilt als 0.</summary>
function FillOf(const AWidths: TArray<Integer>; AFill: Integer): Integer;
begin
  Result := AFill;
  if (Result < 0) or (Result > High(AWidths)) then
  begin
    Result := 0;
  end;
end;

/// <summary>Summe der festen Spalten außer AFill in voller Breite (AFixed) und in Mindestbreite (AMinimum).</summary>
procedure SumFixed(const AWidths: TArray<Integer>; AFill, AFixedMin: Integer; out AFixed, AMinimum: Integer);
var
  mIndex: Integer;
begin
  AFixed := 0;
  AMinimum := 0;
  for mIndex := 0 to High(AWidths) do
  begin
    if mIndex <> AFill then
    begin
      Inc(AFixed, AWidths[mIndex]);
      Inc(AMinimum, Min(AFixedMin, AWidths[mIndex]));
    end;
  end;
end;

{ TAtlasGridLayout }

class function TAtlasGridLayout.Spans(const AWidths: TArray<Integer>; AWidth, AFill, AFillMin,
  AFixedMin: Integer): TArray<TPoint>;
var
  mFill, mFixed, mIndex, mLeast, mLeft, mMinimum, mSpare, mWidth: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AWidths));
  mFill := FillOf(AWidths, AFill);
  SumFixed(AWidths, mFill, AFixedMin, mFixed, mMinimum);
  // Was über die Mindestbreiten hinaus da ist, verteilt sich anteilig auf die festen Spalten.
  mSpare := EnsureRange(AWidth - AFillMin - mMinimum, 0, mFixed - mMinimum);
  mLeft := 0;
  for mIndex := 0 to High(AWidths) do
  begin
    mWidth := AWidths[mIndex];
    if mIndex = mFill then
    begin
      mWidth := Max(AFillMin, AWidth - mFixed);
    end
    else if mSpare < mFixed - mMinimum then
    begin
      mLeast := Min(AFixedMin, mWidth);
      mWidth := mLeast + Integer(Int64(mWidth - mLeast) * mSpare div (mFixed - mMinimum));
    end;
    Result[mIndex] := Point(mLeft, mLeft + mWidth);
    Inc(mLeft, mWidth);
  end;
end;

class function TAtlasGridLayout.Spans(const AWidths: TArray<Integer>; AWidth, AFirstMin,
  AFixedMin: Integer): TArray<TPoint>;
begin
  Result := Spans(AWidths, AWidth, 0, AFirstMin, AFixedMin);
end;

class function TAtlasGridLayout.ColumnAt(const ASpans: TArray<TPoint>; AX: Integer): Integer;
var
  mColumn: Integer;
begin
  Result := -1;
  for mColumn := 0 to High(ASpans) do
  begin
    if (AX >= ASpans[mColumn].X) and (AX < ASpans[mColumn].Y) then
    begin
      Result := mColumn;
    end;
  end;
end;

class function TAtlasGridLayout.LeastWidth(const AWidths: TArray<Integer>; AFill, AFillMin,
  AFixedMin: Integer): Integer;
var
  mFixed: Integer;
begin
  SumFixed(AWidths, FillOf(AWidths, AFill), AFixedMin, mFixed, Result);
  Inc(Result, AFillMin);
end;

class function TAtlasGridLayout.BoxWidth(AWidth, AHeight, ABoxHeight, ALeast, AScrollBar: Integer): Integer;
begin
  Result := AWidth;
  if ABoxHeight > AHeight then
  begin
    Dec(Result, AScrollBar);
  end;
  Result := Max(Result, ALeast);
end;

class function TAtlasGridLayout.RowAfter(AMove: TAtlasGridMove; ARow, ACount, APage: Integer): Integer;
begin
  Result := ARow;
  case AMove of
    TAtlasGridMove.Up:
      Dec(Result);
    TAtlasGridMove.Down:
      Inc(Result);
    TAtlasGridMove.PageUp:
      Dec(Result, APage);
    TAtlasGridMove.PageDown:
      Inc(Result, APage);
    TAtlasGridMove.First:
      Result := 0;
    TAtlasGridMove.Last:
      Result := ACount - 1;
  end;
  // Ohne Zeilen bleibt -1.
  Result := Min(Max(Result, 0), ACount - 1);
end;

class function TAtlasGridLayout.ScrollTo(ARow, ARowHeight, APosition, AHeight: Integer): Integer;
var
  mTop, mBottom: Integer;
begin
  Result := APosition;
  // Unter der Kopfzeile; vor der ersten Zeile soll sie zu sehen sein.
  mTop := (ARow + 1) * ARowHeight;
  mBottom := mTop + ARowHeight;
  if ARow = 0 then
  begin
    mTop := 0;
  end;
  if mBottom > Result + AHeight then
  begin
    Result := mBottom - AHeight;
  end;
  // Zuletzt: Passt die Zeile nicht ganz, zählt ihr Anfang.
  if mTop < Result then
  begin
    Result := mTop;
  end;
end;

class function TAtlasGridLayout.WheelPixels(var ARest: Integer; ADelta, ALines, ALineHeight, APage: Integer): Integer;
var
  mNotch: Integer;
begin
  mNotch := ALines * ALineHeight;
  if ALines < 0 then
  begin
    mNotch := APage;
  end;
  if (ARest < 0) <> (ADelta < 0) then
  begin
    ARest := 0;
  end;
  Inc(ARest, ADelta * mNotch);
  Result := -(ARest div cWheelDelta);
  ARest := ARest mod cWheelDelta;
end;

class function TAtlasGridLayout.RowsIn(ATop, ABottom, ARowHeight, ACount: Integer): TPoint;
begin
  Result.X := Max(0, ATop div ARowHeight - 1);
  Result.Y := Min(ACount - 1, ABottom div ARowHeight - 1);
end;

{ TAtlasTabLayout }

class function TAtlasTabLayout.Rects(const AWidths: TArray<Integer>; AWidth, AHeight: Integer): TArray<TRect>;
var
  mIndex, mLeft, mTop: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AWidths));
  mLeft := 0;
  mTop := 0;
  for mIndex := 0 to High(AWidths) do
  begin
    if (mLeft > 0) and (mLeft + AWidths[mIndex] > AWidth) then
    begin
      mLeft := 0;
      Inc(mTop, AHeight);
    end;
    Result[mIndex] := TRect.Create(mLeft, mTop, mLeft + AWidths[mIndex], mTop + AHeight);
    Inc(mLeft, AWidths[mIndex]);
  end;
end;

end.
