/// <summary>Ordnet die Teile zweier Stände einer Unit einander zu (#2055).</summary>
/// <remarks>
/// Gemeinsamer Kern von TStructuredDiff, TStructuredChangeList (#3954) und TStructuredTree (#2055). Match sucht zu
/// jedem Teil des neuen Stands das Gegenstück im alten, in drei Schritten:
///
/// - gleicher Schlüssel;
/// - gleicher Name, wenn er unter den übrigen Teilen auf beiden Seiten genau einmal vorkommt (geänderte Signatur);
/// - fast gleicher Rumpf in derselben Gruppe (TSymbolSimilarity): vermutlich umbenannt. Das beste Paar zuerst: Teile
///   mit demselben Kurznamen (Methode ohne Klasse) vor anderen, darunter gleicher Text vor gleichem Bau vor ähnlichem.
///   Unter Gleichen zählt die Reihenfolge, so tauschen gleich gebaute Setter ihre Gegenstücke nicht.
///
/// Gleiche Rümpfe finden sich über eine Tabelle; erst was dann übrig ist, wird paarweise verglichen.
///
/// Moves sagt, welche Teile aus der Reihe sind: alle außerhalb der längsten gemeinsamen Folge.</remarks>
unit Atlas.Common.History.PartMatching;

interface

type
  /// <summary>Ein Teil eines Stands, wie ihn die Zuordnung sieht.</summary>
  TMatchPart = record
    /// <summary>Schlüssel; je Stand eindeutig. '' nimmt am ersten Schritt nicht teil.</summary>
    Key: string;
    /// <summary>Name für den zweiten Schritt; '' nimmt daran nicht teil.</summary>
    Name: string;
    /// <summary>Nur Teile derselben Gruppe gelten als umbenannt (etwa die Art der Deklaration).</summary>
    Group: Integer;
    /// <summary>Quelltext für den Vergleich der Rümpfe; '' nimmt daran nicht teil.</summary>
    Body: string;
    /// <summary>Name ohne Klasse, klein geschrieben: Unter ähnlichen Rümpfen geht derselbe Name vor; '' ohne.
    /// </summary>
    ShortName: string;
    /// <summary>Text hinter dem Namen: Sind er und ShortName gleich, passen auch Teile zusammen, die für einen
    /// Vergleich der Rümpfe zu kurz sind; '' nimmt daran nicht teil.</summary>
    Tail: string;
    /// <summary>Ab dieser Ähnlichkeit genügt derselbe ShortName; 0 = cRenameSimilarity.</summary>
    NameSimilarity: Double;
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
    /// <summary>Gegenstücke im alten Stand AOld zu jedem Teil von ANew; ohne ABodies nur nach Schlüssel und Name.
    /// </summary>
    class function Match(const AOld, ANew: TArray<TMatchPart>; ABodies: Boolean = True): TArray<TPartMatch>; static;
    /// <summary>Lage je Teil; AOldIndexes nennt je Teil in neuer Reihenfolge seine Stelle im alten Stand, -1 ohne
    /// Gegenstück (gilt als geblieben).</summary>
    class function Moves(const AOldIndexes: TArray<Integer>): TArray<TPartMove>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.History.Similarity;

type
{$SCOPEDENUMS ON}
  /// <summary>Was an zwei Teilen gleich sein muss, damit sie ohne Vergleich zusammengehören: Kurzname und Text
  /// dahinter, Kurzname und Rumpf, Kurzname und Bau des Rumpfs, nur Rumpf, nur Bau.</summary>
  TEqualPart = (NameAndTail, NameAndCode, NameAndShape, Code, Shape);
{$SCOPEDENUMS OFF}

  /// <summary>Paar ähnlicher Teile.</summary>
  TSimilarPair = record
    /// <summary>Stelle im alten Stand.</summary>
    Old: Integer;
    /// <summary>Stelle im neuen Stand.</summary>
    New: Integer;
    /// <summary>Ähnlichkeit der Rümpfe (0–1).</summary>
    Score: Double;
  end;

  /// <summary>Zuordnung zweier Stände in Arbeit.</summary>
  TPartMatcher = class
  private
    FOld: TArray<TMatchPart>;
    FNew: TArray<TMatchPart>;
    FMatches: TArray<TPartMatch>;
    /// <summary>Je Teil des alten Stands, ob er vergeben ist.</summary>
    FTaken: TArray<Boolean>;
    /// <summary>Je Teil des alten Stands sein vorbereiteter Rumpf; leer, wenn er vergeben oder zu kurz ist.</summary>
    FOldPrints: TArray<TSymbolPrint>;
    /// <summary>Dasselbe für den neuen Stand.</summary>
    FNewPrints: TArray<TSymbolPrint>;
    procedure Take(ANew, AOld: Integer; ASimilarity: Double);
    procedure ByKey;
    procedure ByName;
    procedure ByBody;
    /// <summary>Bereitet die Rümpfe der freien Teile vor.</summary>
    procedure MakePrints;
    /// <summary>Ordnet freie Teile zu, die in APart gleich sind, das erste neue dem ersten alten.</summary>
    procedure ByEqual(APart: TEqualPart);
    /// <summary>Ordnet freie Teile mit ähnlichem Rumpf zu, das ähnlichste Paar zuerst; mit ASameName nur solche mit
    /// demselben Kurznamen.</summary>
    procedure BySimilarity(ASameName: Boolean);
    /// <summary>Freie Paare ab der nötigen Ähnlichkeit.</summary>
    function SimilarPairs(ASameName: Boolean): TArray<TSimilarPair>;
    /// <summary>Was in APart zu vergleichen ist, samt Gruppe; '' = das Teil nimmt nicht teil.</summary>
    class function EqualKey(const AItem: TMatchPart; const APrint: TSymbolPrint; APart: TEqualPart): string; static;
    /// <summary>Nötige Ähnlichkeit für AOld und ANew mit demselben Kurznamen.</summary>
    class function NameLimit(const AOld, ANew: TMatchPart): Double; static;
    /// <summary>Freie Teile je Name: ihr Index bzw. -1, wenn der Name mehrfach übrig ist.</summary>
    class function FreeNames(const AParts: TArray<TMatchPart>;
      const AIsFree: TArray<Boolean>): TDictionary<string, Integer>; static;
  public
    /// <summary>Zuordnung von ANew zu AOld.</summary>
    constructor Create(const AOld, ANew: TArray<TMatchPart>);
    /// <summary>Führt die drei Schritte aus, ohne ABodies nur die ersten beiden.</summary>
    function Run(ABodies: Boolean): TArray<TPartMatch>;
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

function TPartMatcher.Run(ABodies: Boolean): TArray<TPartMatch>;
begin
  ByKey;
  ByName;
  if ABodies then
  begin
    ByBody;
  end;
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
      if (FNew[mIndex].Key <> '') and mOldOf.TryGetValue(FNew[mIndex].Key, mFound) and not FTaken[mFound] then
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

procedure TPartMatcher.MakePrints;
var
  mPrints: TSymbolPrints;
  mIndex: Integer;
begin
  SetLength(FOldPrints, Length(FOld));
  SetLength(FNewPrints, Length(FNew));
  mPrints := TSymbolPrints.Create;
  try
    for mIndex := 0 to High(FOld) do
    begin
      if not FTaken[mIndex] and (FOld[mIndex].Body <> '') then
      begin
        FOldPrints[mIndex] := mPrints.PrintOf(FOld[mIndex].Body);
      end;
    end;
    for mIndex := 0 to High(FNew) do
    begin
      if (FMatches[mIndex].Old < 0) and (FNew[mIndex].Body <> '') then
      begin
        FNewPrints[mIndex] := mPrints.PrintOf(FNew[mIndex].Body);
      end;
    end;
  finally
    mPrints.Free;
  end;
end;

procedure TPartMatcher.ByBody;
begin
  MakePrints;
  ByEqual(TEqualPart.NameAndTail);
  ByEqual(TEqualPart.NameAndCode);
  ByEqual(TEqualPart.NameAndShape);
  BySimilarity(True);
  ByEqual(TEqualPart.Code);
  ByEqual(TEqualPart.Shape);
  BySimilarity(False);
end;

class function TPartMatcher.EqualKey(const AItem: TMatchPart; const APrint: TSymbolPrint; APart: TEqualPart): string;
begin
  Result := '';
  case APart of
    TEqualPart.NameAndTail:
      Result := AItem.Tail;
    TEqualPart.NameAndCode, TEqualPart.Code:
      Result := APrint.Code;
    TEqualPart.NameAndShape, TEqualPart.Shape:
      Result := APrint.Shape;
  end;
  if Result = '' then
  begin
    Exit;
  end;
  if APart in [TEqualPart.NameAndTail, TEqualPart.NameAndCode, TEqualPart.NameAndShape] then
  begin
    if AItem.ShortName = '' then
    begin
      Exit('');
    end;
    Result := AItem.ShortName + #2 + Result;
  end;
  Result := IntToStr(AItem.Group) + #2 + Result;
end;

procedure TPartMatcher.ByEqual(APart: TEqualPart);
var
  mFree: TObjectDictionary<string, TQueue<Integer>>;
  mWaiting: TQueue<Integer>;
  mKey: string;
  mIndex: Integer;
begin
  mFree := TObjectDictionary<string, TQueue<Integer>>.Create([doOwnsValues]);
  try
    for mIndex := 0 to High(FOld) do
    begin
      mKey := '';
      if not FTaken[mIndex] then
      begin
        mKey := EqualKey(FOld[mIndex], FOldPrints[mIndex], APart);
      end;
      if mKey = '' then
      begin
        Continue;
      end;
      if not mFree.TryGetValue(mKey, mWaiting) then
      begin
        mWaiting := TQueue<Integer>.Create;
        mFree.Add(mKey, mWaiting);
      end;
      mWaiting.Enqueue(mIndex);
    end;
    for mIndex := 0 to High(FNew) do
    begin
      if (FMatches[mIndex].Old < 0) and
        mFree.TryGetValue(EqualKey(FNew[mIndex], FNewPrints[mIndex], APart), mWaiting) and (mWaiting.Count > 0) then
      begin
        Take(mIndex, mWaiting.Dequeue, 1);
      end;
    end;
  finally
    mFree.Free;
  end;
end;

class function TPartMatcher.NameLimit(const AOld, ANew: TMatchPart): Double;
begin
  Result := TPartMatching.cRenameSimilarity;
  if (AOld.NameSimilarity > 0) and (ANew.NameSimilarity > 0) then
  begin
    Result := Max(AOld.NameSimilarity, ANew.NameSimilarity);
  end;
end;

function TPartMatcher.SimilarPairs(ASameName: Boolean): TArray<TSimilarPair>;
var
  mPairs: TList<TSimilarPair>;
  mPair: TSimilarPair;
  mNew, mOld: Integer;
  mLimit: Double;
begin
  mPairs := TList<TSimilarPair>.Create;
  try
    for mNew := 0 to High(FNew) do
    begin
      if (FMatches[mNew].Old >= 0) or not FNewPrints[mNew].Comparable or
        (ASameName and (FNew[mNew].ShortName = '')) then
      begin
        Continue;
      end;
      for mOld := 0 to High(FOld) do
      begin
        if FTaken[mOld] or (FOld[mOld].Group <> FNew[mNew].Group) or
          (ASameName and (FOld[mOld].ShortName <> FNew[mNew].ShortName)) then
        begin
          Continue;
        end;
        mLimit := TPartMatching.cRenameSimilarity;
        if ASameName then
        begin
          mLimit := NameLimit(FOld[mOld], FNew[mNew]);
        end;
        mPair.Old := mOld;
        mPair.New := mNew;
        mPair.Score := TSymbolPrints.Compare(FOldPrints[mOld], FNewPrints[mNew], mLimit);
        if mPair.Score >= mLimit then
        begin
          mPairs.Add(mPair);
        end;
      end;
    end;
    Result := mPairs.ToArray;
  finally
    mPairs.Free;
  end;
end;

/// <summary>Reihenfolge der Vergabe: das ähnlichere Paar zuerst, dann das mit dem kleineren Abstand, dann nach der
/// Stelle im neuen und im alten Stand.</summary>
function ComparePairs(const ALeft, ARight: TSimilarPair): Integer;
begin
  Result := CompareValue(ARight.Score, ALeft.Score);
  if Result = 0 then
  begin
    Result := CompareValue(Abs(ALeft.New - ALeft.Old), Abs(ARight.New - ARight.Old));
  end;
  if Result = 0 then
  begin
    Result := CompareValue(ALeft.New, ARight.New);
  end;
  if Result = 0 then
  begin
    Result := CompareValue(ALeft.Old, ARight.Old);
  end;
end;

procedure TPartMatcher.BySimilarity(ASameName: Boolean);
var
  mPairs: TArray<TSimilarPair>;
  mPair: TSimilarPair;
begin
  mPairs := SimilarPairs(ASameName);
  TArray.Sort<TSimilarPair>(mPairs, TComparer<TSimilarPair>.Construct(
    function(const ALeft, ARight: TSimilarPair): Integer
    begin
      Result := ComparePairs(ALeft, ARight);
    end));
  for mPair in mPairs do
  begin
    if (FMatches[mPair.New].Old < 0) and not FTaken[mPair.Old] then
    begin
      Take(mPair.New, mPair.Old, mPair.Score);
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

class function TPartMatching.Match(const AOld, ANew: TArray<TMatchPart>; ABodies: Boolean): TArray<TPartMatch>;
var
  mMatcher: TPartMatcher;
begin
  mMatcher := TPartMatcher.Create(AOld, ANew);
  try
    Result := mMatcher.Run(ABodies);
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
