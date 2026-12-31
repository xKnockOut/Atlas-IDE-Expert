/// <summary>Breiten von erledigt, offen und blockiert im Balken einer Version, ohne Fenster prüfbar.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionShares;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Teilt den Balken einer Version auf.</summary>
  TAtlasVersionShares = record
  public const
    /// <summary>Kleinste Breite eines Teils im Balken.</summary>
    cMinShare = 2;
  public
    /// <summary>Breiten von erledigt, offen (ohne blockiert) und blockiert in einem Balken; Summe = AWidth. Alles 0
    /// ohne Zahlen oder ohne Issues. Teile über 0 sind mindestens cMinShare breit, soweit der Platz reicht.</summary>
    class function Widths(const ACounts: TAtlasTrackerVersionCounts; AWidth: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Teile des Balkens: erledigt, offen, blockiert.</summary>
  cShareCount = 3;

/// <summary>Platz des größten Werts in AParts; bei Gleichstand der erste.</summary>
function LargestOf(const AParts: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to High(AParts) do
  begin
    if AParts[mIndex] > AParts[Result] then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasVersionShares }

class function TAtlasVersionShares.Widths(const ACounts: TAtlasTrackerVersionCounts;
  AWidth: Integer): TArray<Integer>;
var
  mParts: TArray<Integer>;
  mBlocked, mLargest, mIndex, mRest, mMissing: Integer;
begin
  Result := TArray<Integer>.Create(0, 0, 0);
  if (ACounts.Total = 0) or (AWidth <= 0) then
  begin
    Exit;
  end;
  mBlocked := EnsureRange(ACounts.Blocked, 0, ACounts.Open);
  mParts := TArray<Integer>.Create(ACounts.Done, ACounts.Open - mBlocked, mBlocked);
  mLargest := LargestOf(mParts);
  mRest := AWidth;
  for mIndex := 0 to cShareCount - 1 do
  begin
    Result[mIndex] := Integer(Int64(mParts[mIndex]) * AWidth div ACounts.Total);
    Dec(mRest, Result[mIndex]);
  end;
  Inc(Result[mLargest], mRest);
  // Kleine Teile auf Kosten des größten verbreitern, solange auch der sichtbar bleibt.
  for mIndex := 0 to cShareCount - 1 do
  begin
    mMissing := cMinShare - Result[mIndex];
    if (mIndex <> mLargest) and (mParts[mIndex] > 0) and (mMissing > 0) and
      (Result[mLargest] - mMissing >= cMinShare) then
    begin
      Inc(Result[mIndex], mMissing);
      Dec(Result[mLargest], mMissing);
    end;
  end;
end;

end.
