/// <summary>Lage von Knöpfen, Zahlen und Zeilen in eigenen Kacheln, ohne VCL.</summary>
/// <remarks>
/// Rechnung zu den Ansichten der eigenen Kacheln (#3807), alles in Pixeln der aktuellen Skalierung. Knöpfe und Zahlen
/// stehen nebeneinander und brechen um; nichts verschwindet und nichts ragt hinaus (R-GROESSE-01, -03).</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout;

interface

uses
  System.Types;

type
  /// <summary>Fläche und Maße für gleich hohe Elemente.</summary>
  TAtlasOwnTileArea = record
    /// <summary>Linke Kante.</summary>
    Left: Integer;
    /// <summary>Obere Kante.</summary>
    Top: Integer;
    /// <summary>Rechte Kante (gehört nicht mehr dazu).</summary>
    Right: Integer;
    /// <summary>Höhe eines Elements.</summary>
    ItemHeight: Integer;
    /// <summary>Abstand nebeneinander.</summary>
    GapX: Integer;
    /// <summary>Abstand untereinander.</summary>
    GapY: Integer;
  end;

  /// <summary>Lage der Elemente einer Kachel.</summary>
  TAtlasOwnTileLayout = class
  private const
    // Schmaler sagt ein gekürzter Zusatz nichts mehr (Pixel).
    cMinNote = 32;
  public
    /// <summary>Elemente der Breiten AWidths von links nach rechts in AArea; was nicht mehr passt, beginnt eine neue
    /// Reihe. Ein Element, das allein nicht passt, wird so breit wie die Fläche.</summary>
    class function Flow(const AWidths: TArray<Integer>; const AArea: TAtlasOwnTileArea): TArray<TRect>; static;
    /// <summary>ACount Zeilen über die ganze Breite von AArea.</summary>
    class function Rows(ACount: Integer; const AArea: TAtlasOwnTileArea): TArray<TRect>; static;
    /// <summary>Untere Kante von ARects; ATop ohne Elemente.</summary>
    class function BottomOf(const ARects: TArray<TRect>; ATop: Integer): Integer; static;
    /// <summary>Element an der Stelle AX, AY; -1 ohne.</summary>
    class function IndexAt(const ARects: TArray<TRect>; AX, AY: Integer): Integer; static;
    /// <summary>Breite der Spalte mit den Kennungen: die breiteste (AWidest), höchstens zwei Fünftel von AAvailable,
    /// damit der Titel lesbar bleibt.</summary>
    class function KeyWidth(AWidest, AAvailable: Integer): Integer; static;
    /// <summary>Breite des Zusatzes rechts in der Titelzeile: AText breit, solange der Titel (bis ATitleRight) und
    /// der Abstand AGap in ABar daneben passen, sonst gekürzt; 0 = nicht zeigen.</summary>
    class function NoteWidth(AText, ABar, ATitleRight, AGap: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Die Spalte der Schlüssel nimmt höchstens zwei Fünftel der Breite.</summary>
  cKeyShare = 2;
  cKeyShares = 5;

{ TAtlasOwnTileLayout }

class function TAtlasOwnTileLayout.Flow(const AWidths: TArray<Integer>;
  const AArea: TAtlasOwnTileArea): TArray<TRect>;
var
  mIndex, mLeft, mTop, mWidth: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AWidths));
  mLeft := AArea.Left;
  mTop := AArea.Top;
  for mIndex := 0 to High(AWidths) do
  begin
    mWidth := Max(0, Min(AWidths[mIndex], AArea.Right - AArea.Left));
    if (mIndex > 0) and ((mWidth = 0) or (mLeft + mWidth > AArea.Right)) then
    begin
      mLeft := AArea.Left;
      Inc(mTop, AArea.ItemHeight + AArea.GapY);
    end;
    Result[mIndex] := TRect.Create(mLeft, mTop, mLeft + mWidth, mTop + AArea.ItemHeight);
    Inc(mLeft, mWidth + AArea.GapX);
  end;
end;

class function TAtlasOwnTileLayout.Rows(ACount: Integer; const AArea: TAtlasOwnTileArea): TArray<TRect>;
var
  mIndex, mTop: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mTop := AArea.Top + mIndex * (AArea.ItemHeight + AArea.GapY);
    Result[mIndex] := TRect.Create(AArea.Left, mTop, Max(AArea.Left, AArea.Right), mTop + AArea.ItemHeight);
  end;
end;

class function TAtlasOwnTileLayout.BottomOf(const ARects: TArray<TRect>; ATop: Integer): Integer;
begin
  Result := ATop;
  if ARects <> nil then
  begin
    Result := ARects[High(ARects)].Bottom;
  end;
end;

class function TAtlasOwnTileLayout.IndexAt(const ARects: TArray<TRect>; AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARects) do
  begin
    if ARects[mIndex].Contains(TPoint.Create(AX, AY)) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasOwnTileLayout.KeyWidth(AWidest, AAvailable: Integer): Integer;
begin
  Result := Max(0, Min(AWidest, AAvailable * cKeyShare div cKeyShares));
end;

class function TAtlasOwnTileLayout.NoteWidth(AText, ABar, ATitleRight, AGap: Integer): Integer;
begin
  Result := Min(AText, ABar - ATitleRight - AGap);
  if Result < Min(AText, cMinNote) then
  begin
    Result := 0;
  end;
end;

end.
