/// <summary>Aufräumen des lokalen Verlaufs: welche Stände, Versionen und Inhalte bleiben.</summary>
/// <remarks>
/// Aufbewahrung im lokalen Verlauf (#4005), reine Rechnung auf dem Index; Dateien löscht die Ablage.
/// - Nach Alter gehen einfache Stände nach TAtlasLocalHistoryRules.Days Tagen, Marken nach cMarkFactor-mal so vielen.
/// - Belegen die Inhalte danach mehr als MaxBytes, gehen die ältesten einfachen Stände, dann die ältesten Marken, und
///   zwar nur so viele wie nötig. Reicht auch das nicht, weil schon die jüngsten Versionen mehr belegen, bleiben alle
///   Stände, die nichts zusätzlich kosten.
/// - Eine Version bleibt, solange ein Stand sie zeigt, die jüngste jeder Datei immer: Sie ist der Ausgangsstand der
///   nächsten Änderung.
/// - Der Nachfolger eines entfernten Stands merkt sich dessen Zeit (SinceUtc), sonst gehörten ihm plötzlich auch die
///   Dateien des Vorgängers.</remarks>
unit Atlas.Plugin.LocalHistory.Retention;

interface

uses
  Atlas.Plugin.LocalHistory.Contract;

type
  /// <summary>Rechnet aus, was beim Aufräumen bleibt.</summary>
  TAtlasLocalHistoryRetention = class
  private
    /// <summary>Stände, die nach Alter bleiben.</summary>
    class function KeptByAge(const AIndex: TAtlasLocalHistoryIndex; const ANowUtc: TDateTime;
      ADays: Integer): TArray<Boolean>; static;
    /// <summary>Stellen der Stände aus AKeep in der Reihenfolge, in der sie für Platz weichen.</summary>
    class function OrderToGo(const AIndex: TAtlasLocalHistoryIndex; const AKeep: TArray<Boolean>): TArray<Integer>;
      static;
    /// <summary>AKeep ohne die ersten ACount Stände aus AOrder.</summary>
    class function Without(const AKeep: TArray<Boolean>; const AOrder: TArray<Integer>;
      ACount: Integer): TArray<Boolean>; static;
    /// <summary>AKeep ohne die Stände, die für die Grenze AMaxBytes weichen müssen.</summary>
    class function KeptBySize(const AIndex: TAtlasLocalHistoryIndex; const AKeep: TArray<Boolean>;
      AMaxBytes: Int64): TArray<Boolean>; static;
    /// <summary>Stände aus AKeep, mit der Zeit ihrer entfernten Vorgänger.</summary>
    class function EntriesKept(const AEntries: TArray<TAtlasLocalHistoryEntry>;
      const AKeep: TArray<Boolean>): TArray<TAtlasLocalHistoryEntry>; static;
    /// <summary>Versionen, die ein Stand aus AEntries zeigt, und die jüngste; leer, wenn kein Inhalt bleibt.
    /// </summary>
    class function VersionsKept(const AVersions: TArray<TAtlasLocalHistoryVersion>;
      const AEntries: TArray<TAtlasLocalHistoryEntry>): TArray<TAtlasLocalHistoryVersion>; static;
    /// <summary>AIndex nur mit den Ständen aus AKeep.</summary>
    class function Kept(const AIndex: TAtlasLocalHistoryIndex;
      const AKeep: TArray<Boolean>): TAtlasLocalHistoryIndex; static;
    /// <summary>Hashwerte der Inhalte, die ABefore braucht und AAfter nicht mehr.</summary>
    class function Dropped(const ABefore, AAfter: TAtlasLocalHistoryIndex): TArray<string>; static;
  public
    /// <summary>Index nach dem Aufräumen nach ARules zur Zeit ANowUtc. ADropped nennt die Hashwerte der Inhalte, die
    /// er nicht mehr braucht.</summary>
    class function Reduce(const AIndex: TAtlasLocalHistoryIndex; const ANowUtc: TDateTime;
      const ARules: TAtlasLocalHistoryRules; out ADropped: TArray<string>): TAtlasLocalHistoryIndex; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Plugin.LocalHistory.Model;

const
  /// <summary>So viel länger als einfache Stände bleiben Marken.</summary>
  cMarkFactor = 4;

{ TAtlasLocalHistoryRetention }

class function TAtlasLocalHistoryRetention.KeptByAge(const AIndex: TAtlasLocalHistoryIndex;
  const ANowUtc: TDateTime; ADays: Integer): TArray<Boolean>;
var
  mAt, mDays: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AIndex.Entries));
  for mAt := 0 to High(Result) do
  begin
    mDays := ADays;
    if AIndex.Entries[mAt].Kind in cAtlasLocalHistoryMarks then
    begin
      mDays := cMarkFactor * ADays;
    end;
    Result[mAt] := (ADays <= 0) or (AIndex.Entries[mAt].TimeUtc >= ANowUtc - mDays);
  end;
end;

class function TAtlasLocalHistoryRetention.OrderToGo(const AIndex: TAtlasLocalHistoryIndex;
  const AKeep: TArray<Boolean>): TArray<Integer>;
var
  mMarks: Boolean;
  mAt, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AKeep));
  mCount := 0;
  for mMarks := False to True do
  begin
    for mAt := 0 to High(AKeep) do
    begin
      if AKeep[mAt] and ((AIndex.Entries[mAt].Kind in cAtlasLocalHistoryMarks) = mMarks) then
      begin
        Result[mCount] := mAt;
        Inc(mCount);
      end;
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryRetention.Without(const AKeep: TArray<Boolean>; const AOrder: TArray<Integer>;
  ACount: Integer): TArray<Boolean>;
var
  mAt: Integer;
begin
  Result := Copy(AKeep);
  for mAt := 0 to ACount - 1 do
  begin
    Result[AOrder[mAt]] := False;
  end;
end;

class function TAtlasLocalHistoryRetention.KeptBySize(const AIndex: TAtlasLocalHistoryIndex;
  const AKeep: TArray<Boolean>; AMaxBytes: Int64): TArray<Boolean>;
var
  mOrder: TArray<Integer>;
  mTarget: Int64;
  mLow, mHigh, mMiddle: Integer;

  /// <summary>Platz, wenn die ersten ACount Stände gehen.</summary>
  function SizeWithout(ACount: Integer): Int64;
  begin
    Result := TAtlasLocalHistoryModel.TotalBytes(Kept(AIndex, Without(AKeep, mOrder, ACount)));
  end;

begin
  mOrder := OrderToGo(AIndex, AKeep);
  mLow := 0;
  if SizeWithout(0) > AMaxBytes then
  begin
    mHigh := Length(mOrder);
    mTarget := Max(AMaxBytes, SizeWithout(mHigh));
    while mLow < mHigh do
    begin
      mMiddle := (mLow + mHigh) div 2;
      if SizeWithout(mMiddle) > mTarget then
      begin
        mLow := mMiddle + 1;
      end
      else
      begin
        mHigh := mMiddle;
      end;
    end;
  end;
  Result := Without(AKeep, mOrder, mLow);
end;

class function TAtlasLocalHistoryRetention.EntriesKept(const AEntries: TArray<TAtlasLocalHistoryEntry>;
  const AKeep: TArray<Boolean>): TArray<TAtlasLocalHistoryEntry>;
var
  mAt, mCount: Integer;
  mGone, mGoneMark: TDateTime;
  mEntry: TAtlasLocalHistoryEntry;
  mIsMark: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(AEntries));
  mCount := 0;
  mGone := 0;
  mGoneMark := 0;
  for mAt := 0 to High(AEntries) do
  begin
    mEntry := AEntries[mAt];
    mIsMark := mEntry.Kind in cAtlasLocalHistoryMarks;
    if AKeep[mAt] then
    begin
      // Vorgänger eines einfachen Stands ist jeder Stand, der einer Marke nur eine Marke.
      if mIsMark then
      begin
        mEntry.SinceUtc := Max(mEntry.SinceUtc, mGoneMark);
        mGoneMark := 0;
      end
      else
      begin
        mEntry.SinceUtc := Max(mEntry.SinceUtc, mGone);
      end;
      mGone := 0;
      Result[mCount] := mEntry;
      Inc(mCount);
    end
    else
    begin
      mGone := mEntry.TimeUtc;
      if mIsMark then
      begin
        mGoneMark := mEntry.TimeUtc;
      end;
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryRetention.VersionsKept(const AVersions: TArray<TAtlasLocalHistoryVersion>;
  const AEntries: TArray<TAtlasLocalHistoryEntry>): TArray<TAtlasLocalHistoryVersion>;
var
  mAt, mEntry, mCount: Integer;
  mNext: TDateTime;
  mKeep, mContent: Boolean;
  mVersion: TAtlasLocalHistoryVersion;
begin
  Result := nil;
  SetLength(Result, Length(AVersions));
  mCount := 0;
  mNext := Infinity;
  mContent := False;
  // Von hinten: Eine Version gilt, bis die nächste auf der Platte beginnt.
  for mAt := High(AVersions) downto 0 do
  begin
    mVersion := AVersions[mAt];
    mEntry := TAtlasLocalHistoryModel.FirstFrom(AEntries, mVersion.ValidFrom);
    if mVersion.FromBuffer then
    begin
      mKeep := (mEntry < Length(AEntries)) and (AEntries[mEntry].TimeUtc = mVersion.ValidFrom);
    end
    else
    begin
      mKeep := IsInfinite(mNext) or ((mEntry < Length(AEntries)) and (AEntries[mEntry].TimeUtc < mNext));
      mNext := mVersion.ValidFrom;
    end;
    if mKeep then
    begin
      Inc(mCount);
      Result[Length(Result) - mCount] := mVersion;
      mContent := mContent or not mVersion.Deleted;
    end;
  end;
  if not mContent then
  begin
    mCount := 0;
  end;
  Result := Copy(Result, Length(Result) - mCount, mCount);
end;

class function TAtlasLocalHistoryRetention.Kept(const AIndex: TAtlasLocalHistoryIndex;
  const AKeep: TArray<Boolean>): TAtlasLocalHistoryIndex;
var
  mFile: TAtlasLocalHistoryFile;
  mCount: Integer;
begin
  Result := AIndex;
  Result.Entries := EntriesKept(AIndex.Entries, AKeep);
  Result.Files := nil;
  SetLength(Result.Files, Length(AIndex.Files));
  mCount := 0;
  for mFile in AIndex.Files do
  begin
    Result.Files[mCount].FileName := mFile.FileName;
    Result.Files[mCount].Versions := VersionsKept(mFile.Versions, Result.Entries);
    if Result.Files[mCount].Versions <> nil then
    begin
      Inc(mCount);
    end;
  end;
  SetLength(Result.Files, mCount);
end;

class function TAtlasLocalHistoryRetention.Dropped(const ABefore, AAfter: TAtlasLocalHistoryIndex): TArray<string>;
var
  mBefore, mAfter: TDictionary<string, Int64>;
  mHash: string;
begin
  mAfter := nil;
  mBefore := TAtlasLocalHistoryModel.Contents(ABefore);
  try
    mAfter := TAtlasLocalHistoryModel.Contents(AAfter);
    for mHash in mAfter.Keys do
    begin
      mBefore.Remove(mHash);
    end;
    Result := mBefore.Keys.ToArray;
  finally
    mAfter.Free;
    mBefore.Free;
  end;
end;

class function TAtlasLocalHistoryRetention.Reduce(const AIndex: TAtlasLocalHistoryIndex; const ANowUtc: TDateTime;
  const ARules: TAtlasLocalHistoryRules; out ADropped: TArray<string>): TAtlasLocalHistoryIndex;
var
  mKeep: TArray<Boolean>;
begin
  mKeep := KeptByAge(AIndex, ANowUtc, ARules.Days);
  if ARules.MaxBytes > 0 then
  begin
    mKeep := KeptBySize(AIndex, mKeep, ARules.MaxBytes);
  end;
  Result := Kept(AIndex, mKeep);
  TAtlasLocalHistoryModel.CountFiles(Result);
  ADropped := Dropped(AIndex, Result);
end;

end.
