/// <summary>Rechnung zum Reiter „Stabilität“ des Diagnosefensters (#4016), ohne VCL: Höhen seiner Teile und Lage der
/// Tagesbalken.</summary>
/// <remarks>
/// Aufbau des Reiters von oben: feste Zeilen (Befehle, Filter, Meldung, Überschrift, Status, Tasten), Tagesbalken und
/// Tabelle je Version; unter dem Teiler die Ereignisse des gewählten Tages. Wird die Höhe knapp, geben zuerst die
/// Ereignisse ab, dann die Balken; reicht auch das nicht, rollt der Reiter (cMinHeight, bei stark umgebrochenen
/// Zeilen schon früher: Needed). Alle Konstanten gelten bei 96 dpi, alle Parameter sind Gerätepixel.</remarks>
unit Atlas.Plugin.Diagnostics.StabilityLayout;

interface

uses
  System.Types,
  Atlas.Text.Stability.Contract;

type
  /// <summary>Platz im Reiter.</summary>
  TAtlasStabilitySpace = record
    /// <summary>Höhe des Inhalts.</summary>
    Height: Integer;
    /// <summary>Feste Zeilen über dem Teiler, ohne Balken und Tabelle.</summary>
    Fixed: Integer;
    /// <summary>Höhe des Teilers.</summary>
    Splitter: Integer;
    /// <summary>Höhe, bei der die Tabelle je Version ganz zu sehen ist.</summary>
    Versions: Integer;
    /// <summary>Zuletzt gezogene Höhe der Ereignisse samt Überschrift; 0 = nie gezogen.</summary>
    Events: Integer;
  end;

  /// <summary>Höhen der Teile, die der Platz bestimmt; die Tabelle je Version nimmt, was oben übrig bleibt.</summary>
  TAtlasStabilityHeights = record
    /// <summary>Tagesbalken.</summary>
    Bars: Integer;
    /// <summary>Teil unter dem Teiler.</summary>
    Events: Integer;
  end;

  /// <summary>Höhenrechnung des Reiters.</summary>
  TAtlasStabilityLayout = record
  public const
    /// <summary>Kleinste Breite des Reiters; darunter rollt er.</summary>
    cMinWidth = 300;
    /// <summary>Kleinste Höhe, siehe cMinWidth.</summary>
    cMinHeight = 380;
    /// <summary>Höhe der Tagesbalken bei genug Platz.</summary>
    cBars = 110;
    /// <summary>Mindesthöhe der Tagesbalken.</summary>
    cMinBars = 70;
    /// <summary>Mindesthöhe der Ereignisse samt Überschrift.</summary>
    cMinEvents = 60;
    /// <summary>Mindesthöhe der Tabelle je Version.</summary>
    cMinVersions = 60;
    /// <summary>So hoch wird die Tabelle je Version höchstens, solange niemand am Teiler zieht.</summary>
    cMaxVersions = 160;
  public
    /// <summary>Höhen für ASpace bei APpi.</summary>
    class function Split(const ASpace: TAtlasStabilitySpace; APpi: Integer): TAtlasStabilityHeights; static;
    /// <summary>Höhe, bei der neben den festen Zeilen von ASpace alle Teile ihre Mindesthöhe haben.</summary>
    class function Needed(const ASpace: TAtlasStabilitySpace; APpi: Integer): Integer; static;
    /// <summary>Größe des Inhalts in einer Rollfläche der Größe AWidth × AHeight (samt Rollbalken der Dicke
    /// AScrollBar): so groß wie der freie Platz, mindestens cMinWidth × cMinHeight und so hoch wie ANeeded (Needed;
    /// 0 = noch unbekannt).</summary>
    class function Body(AWidth, AHeight, AScrollBar, ANeeded, APpi: Integer): TSize; static;
    /// <summary>AValue (96 dpi) in Gerätepixeln bei APpi.</summary>
    class function Scaled(AValue, APpi: Integer): Integer; static;
  end;

  /// <summary>Ein Stück eines Tagesbalkens: Zahl der Ereignisse einer Art.</summary>
  TAtlasStabilitySegment = record
    /// <summary>Ereignisart; bestimmt die Farbe.</summary>
    Kind: TStabilityKind;
    /// <summary>Obere Kante.</summary>
    Top: Integer;
    /// <summary>Untere Kante.</summary>
    Bottom: Integer;
  end;

  /// <summary>Lage der Tagesbalken in ihrer Fläche.</summary>
  TAtlasStabilityBarMath = record
  public
    /// <summary>Linke und rechte Kante der Spalte AIndex von ACount in der Breite AWidth; ohne Lücken.</summary>
    class function Column(AIndex, ACount, AWidth: Integer): TPoint; static;
    /// <summary>Tag an der Stelle AX; -1 daneben.</summary>
    class function DayAt(AX, ACount, AWidth: Integer): Integer; static;
    /// <summary>Gestapelte Stücke eines Tages von ABottom nach oben, je Art mit Ereignissen eins, mindestens AMinSize
    /// hoch. AHighest Ereignisse reichen bis ATop.</summary>
    class function Segments(const ACounts: TStabilityCounts; AHighest, ATop, ABottom, AMinSize: Integer):
      TArray<TAtlasStabilitySegment>; static;
    /// <summary>Tage aus ADays, an denen der Name einer Version steht: der erste mit Version und jede Grenze.</summary>
    class function VersionDays(const ADays: TArray<TStabilityDay>): TArray<Integer>; static;
    /// <summary>Größte Zahl der Ereignisse eines Tages, mindestens 1.</summary>
    class function Highest(const ADays: TArray<TStabilityDay>): Integer; static;
  end;

implementation

uses
  System.Math;

const
  cDefaultPpi = 96;

/// <summary>Index des ersten größten Werts von AValues; 0 ohne Werte.</summary>
function IndexOfLargest(const AValues: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to High(AValues) do
  begin
    if AValues[mIndex] > AValues[Result] then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Verteilt AHeight auf die Stücke ACounts, jedes mindestens AMinSize; den Rest nimmt das größte. AHeight
/// reicht für die Mindesthöhe aller Stücke.</summary>
function ShareHeight(const ACounts: TArray<Integer>; AHeight, AMinSize: Integer): TArray<Integer>;
var
  mIndex, mTotal, mUsed: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ACounts));
  mTotal := 0;
  for mIndex := 0 to High(ACounts) do
  begin
    Inc(mTotal, ACounts[mIndex]);
  end;
  mUsed := 0;
  for mIndex := 0 to High(ACounts) do
  begin
    Result[mIndex] := Max(AMinSize, Integer(Int64(ACounts[mIndex]) * AHeight div mTotal));
    Inc(mUsed, Result[mIndex]);
  end;
  // Was die Mindesthöhe zu viel vergibt, geht Punkt für Punkt vom jeweils höchsten Stück ab.
  while mUsed > AHeight do
  begin
    Dec(Result[IndexOfLargest(Result)]);
    Dec(mUsed);
  end;
  if Length(Result) > 0 then
  begin
    Inc(Result[IndexOfLargest(ACounts)], AHeight - mUsed);
  end;
end;

{ TAtlasStabilityLayout }

class function TAtlasStabilityLayout.Scaled(AValue, APpi: Integer): Integer;
begin
  Result := Round(AValue * APpi / cDefaultPpi);
end;

class function TAtlasStabilityLayout.Needed(const ASpace: TAtlasStabilitySpace; APpi: Integer): Integer;
begin
  Result := ASpace.Fixed + ASpace.Splitter + Scaled(cMinBars, APpi) + Scaled(cMinVersions, APpi) +
    Scaled(cMinEvents, APpi);
end;

class function TAtlasStabilityLayout.Body(AWidth, AHeight, AScrollBar, ANeeded, APpi: Integer): TSize;
var
  mHeight, mMinHeight, mMinWidth, mWidth: Integer;
begin
  mMinWidth := Scaled(cMinWidth, APpi);
  mMinHeight := Max(ANeeded, Scaled(cMinHeight, APpi));
  mWidth := AWidth;
  mHeight := AHeight;
  // Ein Rollbalken nimmt der anderen Richtung Platz weg und kann dort den zweiten nötig machen.
  if mHeight < mMinHeight then
  begin
    Dec(mWidth, AScrollBar);
  end;
  if mWidth < mMinWidth then
  begin
    Dec(mHeight, AScrollBar);
    if (AHeight >= mMinHeight) and (mHeight < mMinHeight) then
    begin
      Dec(mWidth, AScrollBar);
    end;
  end;
  Result.cx := Max(mMinWidth, mWidth);
  Result.cy := Max(mMinHeight, mHeight);
end;

class function TAtlasStabilityLayout.Split(const ASpace: TAtlasStabilitySpace; APpi: Integer):
  TAtlasStabilityHeights;
var
  mFree, mWanted, mMinEvents, mMinVersions: Integer;
begin
  mMinEvents := Scaled(cMinEvents, APpi);
  mMinVersions := Scaled(cMinVersions, APpi);
  // Platz für Tabelle und Ereignisse neben einem Balken in voller Höhe.
  mFree := ASpace.Height - ASpace.Splitter - ASpace.Fixed - Scaled(cBars, APpi);
  mWanted := ASpace.Events;
  if mWanted <= 0 then
  begin
    mWanted := mFree - EnsureRange(ASpace.Versions, mMinVersions, Scaled(cMaxVersions, APpi));
  end;
  Result.Events := Max(mMinEvents, Min(mWanted, mFree - mMinVersions));
  Result.Bars := EnsureRange(Scaled(cBars, APpi) + mFree - Result.Events - mMinVersions, Scaled(cMinBars, APpi),
    Scaled(cBars, APpi));
end;

{ TAtlasStabilityBarMath }

class function TAtlasStabilityBarMath.Column(AIndex, ACount, AWidth: Integer): TPoint;
begin
  Result := Point(AIndex * AWidth div ACount, (AIndex + 1) * AWidth div ACount);
end;

class function TAtlasStabilityBarMath.DayAt(AX, ACount, AWidth: Integer): Integer;
begin
  Result := -1;
  if (ACount > 0) and (AX >= 0) and (AX < AWidth) then
  begin
    // Umkehrung von Column: die letzte Spalte, deren linke Kante nicht hinter AX liegt.
    Result := ((AX + 1) * ACount - 1) div AWidth;
  end;
end;

class function TAtlasStabilityBarMath.Segments(const ACounts: TStabilityCounts; AHighest, ATop, ABottom,
  AMinSize: Integer): TArray<TAtlasStabilitySegment>;
var
  mKind: TStabilityKind;
  mCounts, mHeights: TArray<Integer>;
  mIndex, mCount, mTotal, mBottom: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ACounts));
  SetLength(mCounts, Length(ACounts));
  mCount := 0;
  mTotal := 0;
  for mKind := Low(TStabilityKind) to High(TStabilityKind) do
  begin
    if ACounts[mKind] > 0 then
    begin
      Result[mCount].Kind := mKind;
      mCounts[mCount] := ACounts[mKind];
      Inc(mTotal, ACounts[mKind]);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  SetLength(mCounts, mCount);
  mHeights := ShareHeight(mCounts, Max(mCount * AMinSize, Integer(Int64(ABottom - ATop) * mTotal div
    Max(1, AHighest))), AMinSize);
  mBottom := ABottom;
  for mIndex := 0 to mCount - 1 do
  begin
    Result[mIndex].Bottom := mBottom;
    Dec(mBottom, mHeights[mIndex]);
    Result[mIndex].Top := mBottom;
  end;
end;

class function TAtlasStabilityBarMath.VersionDays(const ADays: TArray<TStabilityDay>): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ADays) do
  begin
    // Vor dem ersten Ereignis des Buchs haben die Tage keine Version.
    if ADays[mIndex].VersionStart or ((Result = nil) and (ADays[mIndex].Version <> '')) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasStabilityBarMath.Highest(const ADays: TArray<TStabilityDay>): Integer;
var
  mDay: TStabilityDay;
begin
  Result := 1;
  for mDay in ADays do
  begin
    Result := Max(Result, mDay.Total);
  end;
end;

end.
