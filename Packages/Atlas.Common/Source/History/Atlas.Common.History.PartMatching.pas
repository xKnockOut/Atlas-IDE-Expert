/// <summary>Ordnet die Teile zweier Stände einer Unit einander zu (#2055).</summary>
/// <remarks>
/// Gemeinsamer Kern von TStructuredDiff (#3954) und TStructuredTree (#2055). Match sucht zu jedem Teil des neuen Stands
/// das Gegenstück im alten, in drei Schritten:
///
/// - gleicher Schlüssel;
/// - gleicher Name, wenn er unter den übrigen Teilen auf beiden Seiten genau einmal vorkommt (geänderte Signatur);
/// - fast gleicher Rumpf in derselben Gruppe (TSymbolSimilarity): vermutlich umbenannt.
///
/// Moves sagt, welche Teile aus der Reihe sind: alle außerhalb der längsten gemeinsamen Folge.</remarks>
unit Atlas.Common.History.PartMatching;

interface

type
  /// <summary>Ein Teil eines Stands, wie ihn die Zuordnung sieht.</summary>
  TMatchPart = record
    /// <summary>Schlüssel; je Stand eindeutig.</summary>
    Key: string;
    /// <summary>Name für den zweiten Schritt; '' nimmt daran nicht teil.</summary>
    Name: string;
    /// <summary>Nur Teile derselben Gruppe gelten als umbenannt (etwa die Art der Deklaration).</summary>
    Group: Integer;
    /// <summary>Quelltext für den Vergleich der Rümpfe; '' nimmt daran nicht teil.</summary>
    Body: string;
  end;

  /// <summary>Gegenstück eines Teils des neuen Stands.</summary>
  TPartMatch = record
    /// <summary>Index im alten Stand; -1 ohne Gegenstück.</summary>
    Old: Integer;
    /// <summary>Ähnlichkeit der Rümpfe (0–1), wenn das Gegenstück nur darüber gefunden wurde; sonst 0.</summary>
    Similarity: Double;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Lage eines Teils gegenüber dem alten Stand: geblieben, weiter oben, weiter unten.</summary>
  TPartMove = (Stayed, Up, Down);
{$SCOPEDENUMS OFF}

  TPartMatching = class
  public const
    /// <summary>Ab dieser Ähnlichkeit der Rümpfe gilt ein entfernter und ein neuer Teil als umbenannt.</summary>
    cRenameSimilarity = 0.8;
  public
    /// <summary>Gegenstücke im alten Stand AOld zu jedem Teil von ANew.</summary>
    class function Match(const AOld, ANew: TArray<TMatchPart>): TArray<TPartMatch>; static;
    /// <summary>Lage je Teil; AOldIndexes nennt je Teil in neuer Reihenfolge seine Stelle im alten Stand, -1 ohne
    /// Gegenstück (gilt als geblieben).</summary>
    class function Moves(const AOldIndexes: TArray<Integer>): TArray<TPartMove>; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.History.Similarity;

type
  /// <summary>Zuordnung zweier Stände in Arbeit.</summary>
  TPartMatcher = class
  private
    FOld: TArray<TMatchPart>;
    FNew: TArray<TMatchPart>;
    FMatches: TArray<TPartMatch>;
    /// <summary>Je Teil des alten Stands, ob er vergeben ist.</summary>
    FTaken: TArray<Boolean>;
    procedure Take(ANew, AOld: Integer; ASimilarity: Double);
    procedure ByKey;
    procedure ByName;
    procedure ByBody;
    /// <summary>Freie Teile je Name: ihr Index bzw. -1, wenn der Name mehrfach übrig ist.</summary>
    class function FreeNames(const AParts: TArray<TMatchPart>;
      const AIsFree: TArray<Boolean>): TDictionary<string, Integer>; static;
    /// <summary>Freies altes Teil mit dem ähnlichsten Rumpf zu ANew; -1 ohne.</summary>
    function MostSimilar(ANew: Integer; const AShapes: TArray<TArray<string>>; out AScore: Double): Integer;
  public
    /// <summary>Zuordnung von ANew zu AOld.</summary>
    constructor Create(const AOld, ANew: TArray<TMatchPart>);
    /// <summary>Führt die drei Schritte aus.</summary>
    function Run: TArray<TPartMatch>;
  end;

{ TPartMatcher }

constructor TPartMatcher.Create(const AOld, ANew: TArray<TMatchPart>);
var
  mIndex: Integer;
begin
  inherited Create;
  FOld := AOld;
  FNew := ANew;
  SetLength(FTaken, Length(AOld));
  SetLength(FMatches, Length(ANew));
  for mIndex := 0 to High(FMatches) do
  begin
    FMatches[mIndex].Old := -1;
  end;
end;

function TPartMatcher.Run: TArray<TPartMatch>;
begin
  ByKey;
  ByName;
  ByBody;
  Result := FMatches;
end;

procedure TPartMatcher.Take(ANew, AOld: Integer; ASimilarity: Double);
begin
  FMatches[ANew].Old := AOld;
  FMatches[ANew].Similarity := ASimilarity;
  FTaken[AOld] := True;
end;

procedure TPartMatcher.ByKey;
var
  mOldOf: TDictionary<string, Integer>;
  mIndex, mFound: Integer;
begin
  mOldOf := TDictionary<string, Integer>.Create(Length(FOld));
  try
    for mIndex := 0 to High(FOld) do
    begin
      mOldOf.AddOrSetValue(FOld[mIndex].Key, mIndex);
    end;
    for mIndex := 0 to High(FNew) do
    begin
      if mOldOf.TryGetValue(FNew[mIndex].Key, mFound) then
      begin
        Take(mIndex, mFound, 0);
      end;
    end;
  finally
    mOldOf.Free;
  end;
end;

class function TPartMatcher.FreeNames(const AParts: TArray<TMatchPart>;
  const AIsFree: TArray<Boolean>): TDictionary<string, Integer>;
var
  mIndex: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  for mIndex := 0 to High(AParts) do
  begin
    if not AIsFree[mIndex] or (AParts[mIndex].Name = '') then
    begin
      Continue;
    end;
    if Result.ContainsKey(AParts[mIndex].Name) then
    begin
      Result[AParts[mIndex].Name] := -1;
    end
    else
    begin
      Result.Add(AParts[mIndex].Name, mIndex);
    end;
  end;
end;

procedure TPartMatcher.ByName;
var
  mFreeOld, mFreeNew: TArray<Boolean>;
  mOldOf, mNewOf: TDictionary<string, Integer>;
  mPair: TPair<string, Integer>;
  mIndex, mFound: Integer;
begin
  SetLength(mFreeOld, Length(FOld));
  for mIndex := 0 to High(FOld) do
  begin
    mFreeOld[mIndex] := not FTaken[mIndex];
  end;
  SetLength(mFreeNew, Length(FNew));
  for mIndex := 0 to High(FNew) do
  begin
    mFreeNew[mIndex] := FMatches[mIndex].Old < 0;
  end;
  mNewOf := nil;
  mOldOf := FreeNames(FOld, mFreeOld);
  try
    mNewOf := FreeNames(FNew, mFreeNew);
    for mPair in mNewOf do
    begin
      if (mPair.Value >= 0) and mOldOf.TryGetValue(mPair.Key, mFound) and (mFound >= 0) then
      begin
        Take(mPair.Value, mFound, 0);
      end;
    end;
  finally
    mNewOf.Free;
    mOldOf.Free;
  end;
end;

function TPartMatcher.MostSimilar(ANew: Integer; const AShapes: TArray<TArray<string>>; out AScore: Double): Integer;
var
  mShape: TArray<string>;
  mOld: Integer;
  mScore: Double;
begin
  Result := -1;
  AScore := TPartMatching.cRenameSimilarity;
  mShape := TSymbolSimilarity.Shape(FNew[ANew].Body);
  for mOld := 0 to High(FOld) do
  begin
    if FTaken[mOld] or (FOld[mOld].Body = '') or (FOld[mOld].Group <> FNew[ANew].Group) then
    begin
      Continue;
    end;
    mScore := TSymbolSimilarity.Compare(AShapes[mOld], mShape);
    if mScore >= AScore then
    begin
      Result := mOld;
      AScore := mScore;
    end;
  end;
end;

procedure TPartMatcher.ByBody;
var
  mShapes: TArray<TArray<string>>;
  mIndex, mBest: Integer;
  mScore: Double;
begin
  SetLength(mShapes, Length(FOld));
  for mIndex := 0 to High(FOld) do
  begin
    if not FTaken[mIndex] and (FOld[mIndex].Body <> '') then
    begin
      mShapes[mIndex] := TSymbolSimilarity.Shape(FOld[mIndex].Body);
    end;
  end;
  for mIndex := 0 to High(FNew) do
  begin
    if (FMatches[mIndex].Old >= 0) or (FNew[mIndex].Body = '') then
    begin
      Continue;
    end;
    mBest := MostSimilar(mIndex, mShapes, mScore);
    if mBest >= 0 then
    begin
      Take(mIndex, mBest, mScore);
    end;
  end;
end;

/// <summary>Teile aus AOldIndexes auf der längsten aufsteigenden Folge (Patience-Verfahren).</summary>
function LongestRun(const AOldIndexes: TArray<Integer>): TArray<Boolean>;
var
  mTails, mPrevious, mNewOfTail: TArray<Integer>;
  mIndex, mLength, mLow, mHigh, mMiddle: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AOldIndexes));
  SetLength(mTails, Length(AOldIndexes) + 1);
  SetLength(mNewOfTail, Length(AOldIndexes) + 1);
  SetLength(mPrevious, Length(AOldIndexes));
  mNewOfTail[0] := -1;
  mLength := 0;
  for mIndex := 0 to High(AOldIndexes) do
  begin
    if AOldIndexes[mIndex] < 0 then
    begin
      Continue;
    end;
    mLow := 1;
    mHigh := mLength;
    while mLow <= mHigh do
    begin
      mMiddle := (mLow + mHigh) div 2;
      if mTails[mMiddle] < AOldIndexes[mIndex] then
      begin
        mLow := mMiddle + 1;
      end
      else
      begin
        mHigh := mMiddle - 1;
      end;
    end;
    mPrevious[mIndex] := mNewOfTail[mLow - 1];
    mTails[mLow] := AOldIndexes[mIndex];
    mNewOfTail[mLow] := mIndex;
    if mLow > mLength then
    begin
      mLength := mLow;
    end;
  end;
  mIndex := mNewOfTail[mLength];
  while mIndex >= 0 do
  begin
    Result[mIndex] := True;
    mIndex := mPrevious[mIndex];
  end;
end;

/// <summary>Rang je Teil unter den zugeordneten, nach der Stelle im alten Stand; -1 ohne Gegenstück.</summary>
function OldRanks(const AOldIndexes: TArray<Integer>): TArray<Integer>;
var
  mSorted: TArray<Integer>;
  mRanks: TDictionary<Integer, Integer>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AOldIndexes));
  mSorted := Copy(AOldIndexes);
  TArray.Sort<Integer>(mSorted);
  mRanks := TDictionary<Integer, Integer>.Create(Length(mSorted));
  try
    for mIndex := 0 to High(mSorted) do
    begin
      if mSorted[mIndex] >= 0 then
      begin
        mRanks.AddOrSetValue(mSorted[mIndex], mRanks.Count);
      end;
    end;
    for mIndex := 0 to High(AOldIndexes) do
    begin
      if not mRanks.TryGetValue(AOldIndexes[mIndex], Result[mIndex]) then
      begin
        Result[mIndex] := -1;
      end;
    end;
  finally
    mRanks.Free;
  end;
end;

{ TPartMatching }

class function TPartMatching.Match(const AOld, ANew: TArray<TMatchPart>): TArray<TPartMatch>;
var
  mMatcher: TPartMatcher;
begin
  mMatcher := TPartMatcher.Create(AOld, ANew);
  try
    Result := mMatcher.Run;
  finally
    mMatcher.Free;
  end;
end;

class function TPartMatching.Moves(const AOldIndexes: TArray<Integer>): TArray<TPartMove>;
var
  mRun: TArray<Boolean>;
  mRanks: TArray<Integer>;
  mIndex, mRank: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AOldIndexes));
  mRun := LongestRun(AOldIndexes);
  mRanks := OldRanks(AOldIndexes);
  mRank := 0;
  for mIndex := 0 to High(AOldIndexes) do
  begin
    if AOldIndexes[mIndex] < 0 then
    begin
      Continue;
    end;
    if not mRun[mIndex] then
    begin
      Result[mIndex] := TPartMove.Up;
      if mRank > mRanks[mIndex] then
      begin
        Result[mIndex] := TPartMove.Down;
      end;
    end;
    Inc(mRank);
  end;
end;

end.
