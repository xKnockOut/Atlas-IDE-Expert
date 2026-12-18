/// <summary>Ansichtsmodell des Blasendiagramms „Atlas-Hotspots“ ohne Steuerelemente: Lage, Treffer und Farbe der
/// Blasen.</summary>
/// <remarks>
/// Ansichtsmodell des Blasendiagramms im Fenster „Atlas-Hotspots“ (#1354) ohne Steuerelemente: Lage der Blasen
/// (x = Änderungen, y = Komplexität, Radius nach Zeilen), die Blase unter der Maus (die kleinste, die den Punkt
/// enthält) und die Farbe nach Wert. Gezeichnet wird in Atlas.IDE.Analysis.Hotspots.Hosting.Chart.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.ChartLayout;

interface

uses
  Atlas.IDE.Analysis.Hotspots.Contract;

type
  TAtlasHotspotBubble = record
    /// <summary>Nummer in Entries.</summary>
    Entry: Integer;
    X: Integer;
    Y: Integer;
    Radius: Integer;
  end;

  TAtlasHotspotChart = record
  public const
    /// <summary>Platz für die Achsen links und unten bzw. oben und rechts.</summary>
    cMarginLeft = 44;
    cMarginBottom = 28;
    cMarginTop = 10;
    cMarginRight = 14;
    cMinRadius = 3;
    cMaxRadius = 22;
    /// <summary>Höchstens so viele Blasen (die obersten der Rangliste).</summary>
    cLimit = 200;
  public
    /// <summary>Blasen der Zeilen AShown (Nummern in AEntries) in einem Feld AWidth × AHeight; größte zuerst
    /// (gezeichnet wird in dieser Reihenfolge, kleine bleiben oben sichtbar). AScale: Bildpunkte je 96 dpi.</summary>
    class function Layout(const AEntries: TArray<TAtlasHotspotEntry>; const AShown: TArray<Integer>;
      AWidth, AHeight: Integer; AScale: Double): TArray<TAtlasHotspotBubble>; static;
    /// <summary>Zeile (Nummer in Entries) der kleinsten Blase, die den Punkt enthält; -1 ohne.</summary>
    class function HitTest(const ABubbles: TArray<TAtlasHotspotBubble>; AX, AY: Integer): Integer; static;
    /// <summary>Farbe nach Wert als $00BBGGRR: grün (0) über gelb nach rot (1).</summary>
    class function ScoreColor(AScore: Double): Cardinal; static;
    /// <summary>Größte Änderungszahl bzw. Komplexität der Zeilen AShown (mindestens 1) für die Achsen.</summary>
    class procedure Extent(const AEntries: TArray<TAtlasHotspotEntry>; const AShown: TArray<Integer>;
      out AMaxChanges, AMaxComplexity: Integer); static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Style.Color;

{ TAtlasHotspotChart }

class function TAtlasHotspotChart.Layout(const AEntries: TArray<TAtlasHotspotEntry>; const AShown: TArray<Integer>;
  AWidth, AHeight: Integer; AScale: Double): TArray<TAtlasHotspotBubble>;
var
  mList: TList<TAtlasHotspotBubble>;
  mBubble: TAtlasHotspotBubble;
  mMaxChanges, mMaxComplexity, mMaxLines, mIndex, mLeft, mBottom, mTop, mRight: Integer;
  mEntry: TAtlasHotspotEntry;
begin
  Result := nil;
  if (AWidth <= 0) or (AHeight <= 0) or (Length(AShown) = 0) then
  begin
    Exit;
  end;
  Extent(AEntries, AShown, mMaxChanges, mMaxComplexity);
  mMaxLines := 1;
  for mIndex := 0 to Min(Length(AShown), cLimit) - 1 do
  begin
    mMaxLines := Max(mMaxLines, AEntries[AShown[mIndex]].Lines);
  end;
  mLeft := Round(cMarginLeft * AScale);
  mBottom := AHeight - Round(cMarginBottom * AScale);
  mTop := Round(cMarginTop * AScale);
  mRight := AWidth - Round(cMarginRight * AScale);
  if (mRight <= mLeft) or (mBottom <= mTop) then
  begin
    Exit;
  end;
  mList := TList<TAtlasHotspotBubble>.Create;
  try
    for mIndex := 0 to Min(Length(AShown), cLimit) - 1 do
    begin
      mEntry := AEntries[AShown[mIndex]];
      mBubble.Entry := AShown[mIndex];
      mBubble.X := mLeft + Round((mRight - mLeft) * mEntry.Changes / mMaxChanges);
      mBubble.Y := mBottom - Round((mBottom - mTop) * mEntry.Complexity / mMaxComplexity);
      mBubble.Radius := Round((cMinRadius + (cMaxRadius - cMinRadius) * Sqrt(Max(0, mEntry.Lines) / mMaxLines)) *
        AScale);
      mList.Add(mBubble);
    end;
    // Größte zuerst; bei Gleichstand die Rangfolge, damit die Reihenfolge eindeutig bleibt.
    mList.Sort(TComparer<TAtlasHotspotBubble>.Construct(
      function(const ALeft, ARight: TAtlasHotspotBubble): Integer
      begin
        Result := ARight.Radius - ALeft.Radius;
        if Result = 0 then
        begin
          Result := ARight.Entry - ALeft.Entry;
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasHotspotChart.HitTest(const ABubbles: TArray<TAtlasHotspotBubble>; AX, AY: Integer): Integer;
var
  mIndex, mBest: Integer;
  mBubble: TAtlasHotspotBubble;
begin
  Result := -1;
  mBest := MaxInt;
  // Die zuletzt gezeichnete (kleinere) liegt oben.
  for mIndex := High(ABubbles) downto 0 do
  begin
    mBubble := ABubbles[mIndex];
    if (Sqr(AX - mBubble.X) + Sqr(AY - mBubble.Y) <= Sqr(mBubble.Radius)) and (mBubble.Radius < mBest) then
    begin
      mBest := mBubble.Radius;
      Result := mBubble.Entry;
    end;
  end;
end;

class function TAtlasHotspotChart.ScoreColor(AScore: Double): Cardinal;
const
  // Farbanteile wie im HTML-Bericht; bei cMiddle sind Rot und Grün beide voll (Gelb).
  cMiddle = 0.5;
  cFullRed = 200;
  cFullGreen = 170;
  cBlue = 40;
var
  mScore: Double;
  mRed, mGreen: Integer;
begin
  // Grün → Gelb → Rot wie im HTML-Bericht (hsl 120 → 0).
  mScore := EnsureRange(AScore, 0, 1);
  if mScore < cMiddle then
  begin
    mRed := Round(cFullRed * mScore * 2);
    mGreen := cFullGreen;
  end
  else
  begin
    mRed := cFullRed;
    mGreen := Round(cFullGreen * (1 - mScore) * 2);
  end;
  Result := TAtlasColorMath.Rgb(mRed, mGreen, cBlue);
end;

class procedure TAtlasHotspotChart.Extent(const AEntries: TArray<TAtlasHotspotEntry>; const AShown: TArray<Integer>;
  out AMaxChanges, AMaxComplexity: Integer);
var
  mIndex: Integer;
begin
  AMaxChanges := 1;
  AMaxComplexity := 1;
  for mIndex := 0 to Min(Length(AShown), cLimit) - 1 do
  begin
    AMaxChanges := Max(AMaxChanges, AEntries[AShown[mIndex]].Changes);
    AMaxComplexity := Max(AMaxComplexity, AEntries[AShown[mIndex]].Complexity);
  end;
end;
end.
