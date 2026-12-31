/// <summary>Rechnung hinter dem Fenster „Atlas-Lokaler Verlauf“: Zeitleiste, Zahlen und Dateien eines Stands (#4005).
/// </summary>
/// <remarks>
/// Reine Funktionen über dem Index; nur Files und Measure lesen Dateien. Texte formt das Fenster selbst
/// (Hosting.View), die Rücknahme plant TAtlasLocalHistoryRestorePlan.
/// - Zu einem Stand gehören seine Dateien und dahinter alle, die sich seitdem geändert haben: So zeigt das Fenster, was
///   „alle Dateien auf den Stand“ ändern würde.
/// - Ob eine Datei seitdem anders ist, sagt zuerst der Index, dann ihr Puffer und zuletzt die Platte; dort zählen
///   Schreibzeit und Größe, erst bei einer Abweichung der Inhalt.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Plan;

interface

uses
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
  /// <summary>Rechnung hinter IAtlasLocalHistoryPlan; die Einzelheiten stehen dort.</summary>
  TAtlasLocalHistoryPlan = class
  public
    /// <summary>Gezeigte Stände, der neueste zuerst.</summary>
    class function Entries(const AIndex: TAtlasLocalHistoryIndex; const AQuery: TAtlasLocalHistoryQuery;
      const ARoot: string; const ACaption: TAtlasLocalHistoryCaption): TArray<TAtlasLocalHistoryEntry>; static;
    /// <summary>Zahlen der Statuszeile.</summary>
    class function Totals(const AIndex: TAtlasLocalHistoryIndex; ABytes: Int64;
      const ANowUtc: TDateTime): TAtlasLocalHistoryTotals; static;
    /// <summary>Stand AEntryId; Id 0 ohne.</summary>
    class function EntryOf(const AIndex: TAtlasLocalHistoryIndex;
      AEntryId: Integer): TAtlasLocalHistoryEntry; static;
    /// <summary>Dateien des Stands AEntryId und die seitdem geänderten.</summary>
    class function Files(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string; AEntryId: Integer;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TArray<TAtlasLocalHistoryFileRow>; static;
    /// <summary>ARow mit gemessenem Unterschied.</summary>
    class function Measure(const AHistory: IAtlasLocalHistory; const ARow: TAtlasLocalHistoryFileRow;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryFileRow; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Current;

const
  /// <summary>Arten je Auswahl; All nimmt jede.</summary>
  cShown: array[TAtlasLocalHistoryShow] of TAtlasLocalHistoryKinds = (
    [Low(TAtlasLocalHistoryKind)..High(TAtlasLocalHistoryKind)],
    [TAtlasLocalHistoryKind.BuildOk..TAtlasLocalHistoryKind.Own],
    [TAtlasLocalHistoryKind.BuildOk, TAtlasLocalHistoryKind.BuildFailed],
    [TAtlasLocalHistoryKind.TestsGreen, TAtlasLocalHistoryKind.TestsRed],
    [TAtlasLocalHistoryKind.BeforeEdit, TAtlasLocalHistoryKind.BeforeVcs, TAtlasLocalHistoryKind.BeforeRestore],
    [TAtlasLocalHistoryKind.Own]);

/// <summary>APath mit einheitlichem Trenner, für die Suche.</summary>
function Slashed(const APath: string): string;
begin
  Result := APath.Replace('\', '/');
end;

/// <summary>Zahl der Dateien je Stand, wenn nur die zählen, deren Pfad ab ARoot ASearch enthält; in der Reihenfolge der
/// Stände.</summary>
function FoundFiles(const AIndex: TAtlasLocalHistoryIndex; const ARoot, ASearch: string)
  : TArray<TAtlasLocalHistoryEntry>;
var
  mIndex: TAtlasLocalHistoryIndex;
  mFile: TAtlasLocalHistoryFile;
  mFound: Integer;
begin
  mIndex := TAtlasLocalHistoryModel.Detached(AIndex);
  mFound := 0;
  for mFile in AIndex.Files do
  begin
    if Slashed(TTextNames.RelativeTo(ARoot, mFile.FileName)).ToLower.Contains(ASearch) then
    begin
      mIndex.Files[mFound] := mFile;
      Inc(mFound);
    end;
  end;
  SetLength(mIndex.Files, mFound);
  TAtlasLocalHistoryModel.CountFiles(mIndex);
  Result := mIndex.Entries;
end;

/// <summary>Vergleich für zwei Zeilen: eigene Dateien des Stands zuerst, dann nach Pfad.</summary>
function ByPlace: IComparer<TAtlasLocalHistoryFileRow>;
begin
  Result := TComparer<TAtlasLocalHistoryFileRow>.Construct(
    function(const ALeft, ARight: TAtlasLocalHistoryFileRow): Integer
    begin
      Result := Ord(ARight.OfEntry) - Ord(ALeft.OfEntry);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Relative, ARight.Relative);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Relative, ARight.Relative);
      end;
    end);
end;

/// <summary>Ist die erste Version von AFile ein Ausgangsstand?</summary>
function StartsWithBaseline(const AFile: TAtlasLocalHistoryFile): Boolean;
begin
  Result := (AFile.Versions <> nil) and AFile.Versions[0].Baseline;
end;

/// <summary>Weicht die Datei auf der Platte oder ihr Puffer von der jüngsten Version ab?</summary>
function DiffersFromNewest(const AFile: TAtlasLocalHistoryFile; const ACurrent: TAtlasLocalHistoryCurrent): Boolean;
var
  mNewest: TAtlasLocalHistoryVersion;
begin
  Result := ACurrent.Buffered;
  if not Result and TAtlasLocalHistoryModel.TryNewest(AFile, mNewest) then
  begin
    if mNewest.Deleted or not ACurrent.Exists then
    begin
      Result := mNewest.Deleted = ACurrent.Exists;
    end
    else
    begin
      Result := ((mNewest.SeenUtc <> ACurrent.Stamp.WriteUtc) or (mNewest.Size <> ACurrent.Stamp.Size)) and
        not ACurrent.HasHash(mNewest.Hash);
    end;
  end;
end;

{ TAtlasLocalHistoryPlan }

class function TAtlasLocalHistoryPlan.Entries(const AIndex: TAtlasLocalHistoryIndex;
  const AQuery: TAtlasLocalHistoryQuery; const ARoot: string;
  const ACaption: TAtlasLocalHistoryCaption): TArray<TAtlasLocalHistoryEntry>;
var
  mSearch: string;
  mFound: TArray<TAtlasLocalHistoryEntry>;
  mAt, mCount: Integer;
begin
  Result := nil;
  mSearch := AQuery.Search.Trim.ToLower;
  if mSearch <> '' then
  begin
    mFound := FoundFiles(AIndex, ARoot, Slashed(mSearch));
  end;
  SetLength(Result, Length(AIndex.Entries));
  mCount := 0;
  for mAt := High(AIndex.Entries) downto 0 do
  begin
    if (AIndex.Entries[mAt].Kind in cShown[AQuery.Show]) and ((mSearch = '') or (mFound[mAt].FileCount > 0) or
      ACaption(AIndex.Entries[mAt]).ToLower.Contains(mSearch)) then
    begin
      Result[mCount] := AIndex.Entries[mAt];
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryPlan.Totals(const AIndex: TAtlasLocalHistoryIndex; ABytes: Int64;
  const ANowUtc: TDateTime): TAtlasLocalHistoryTotals;
var
  mEntry: TAtlasLocalHistoryEntry;
  mFirst, mToday: Integer;
begin
  Result := Default(TAtlasLocalHistoryTotals);
  Result.Bytes := ABytes;
  Result.Stands := Length(AIndex.Entries);
  for mEntry in AIndex.Entries do
  begin
    if mEntry.Kind in cAtlasLocalHistoryMarks then
    begin
      Inc(Result.Marks);
    end;
  end;
  if AIndex.Entries <> nil then
  begin
    mFirst := Trunc(TTimeZone.Local.ToLocalTime(AIndex.Entries[0].TimeUtc));
    mToday := Trunc(TTimeZone.Local.ToLocalTime(ANowUtc));
    Result.Days := 1;
    if mToday > mFirst then
    begin
      Result.Days := mToday - mFirst + 1;
    end;
  end;
end;

class function TAtlasLocalHistoryPlan.EntryOf(const AIndex: TAtlasLocalHistoryIndex;
  AEntryId: Integer): TAtlasLocalHistoryEntry;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := Default(TAtlasLocalHistoryEntry);
  for mEntry in AIndex.Entries do
  begin
    if mEntry.Id = AEntryId then
    begin
      Result := mEntry;
    end;
  end;
end;

class function TAtlasLocalHistoryPlan.Files(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string;
  AEntryId: Integer; const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TArray<TAtlasLocalHistoryFileRow>;
var
  mEntry: TAtlasLocalHistoryEntry;
  mStates: TArray<TAtlasLocalHistoryFileState>;
  mOwn: TDictionary<string, Boolean>;
  mState: TAtlasLocalHistoryFileState;
  mRow: TAtlasLocalHistoryFileRow;
  mCurrent: TAtlasLocalHistoryCurrent;
  mAt, mCount: Integer;
begin
  Result := nil;
  mEntry := EntryOf(AIndex, AEntryId);
  if mEntry.Id = 0 then
  begin
    Exit;
  end;
  mOwn := TDictionary<string, Boolean>.Create;
  try
    for mState in TAtlasLocalHistoryModel.FilesOf(AIndex, AEntryId) do
    begin
      mOwn.AddOrSetValue(mState.FileName, True);
    end;
    // FilesAt hält die Reihenfolge der Dateien im Index.
    mStates := TAtlasLocalHistoryModel.FilesAt(AIndex, mEntry.TimeUtc);
    SetLength(Result, Length(mStates));
    mCount := 0;
    for mAt := 0 to High(mStates) do
    begin
      mCurrent := TAtlasLocalHistoryCurrent.Look(mStates[mAt].FileName, ABuffers);
      mRow := Default(TAtlasLocalHistoryFileRow);
      mRow.FileName := mStates[mAt].FileName;
      mRow.Relative := TTextNames.RelativeTo(ARoot, mRow.FileName);
      mRow.Known := mStates[mAt].Known;
      mRow.Version := mStates[mAt].Version;
      mRow.Baseline := not mRow.Known and StartsWithBaseline(AIndex.Files[mAt]);
      mRow.OfEntry := mOwn.ContainsKey(mRow.FileName);
      mRow.NowKey := mCurrent.Key;
      // Zum Stand noch nicht da und jetzt nicht mehr: nichts zu zeigen.
      if mRow.OfEntry or ((mRow.Known or mCurrent.Exists) and
        (mStates[mAt].ChangedSince or DiffersFromNewest(AIndex.Files[mAt], mCurrent))) then
      begin
        Result[mCount] := mRow;
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  finally
    mOwn.Free;
  end;
  TArray.Sort<TAtlasLocalHistoryFileRow>(Result, ByPlace);
end;

/// <summary>Zählt die Zeilen zwischen dem Text AThen und dem Text ANow.</summary>
function Compared(const AThen, ANow: string): TAtlasLocalHistoryMeasure;
var
  mHunk: TTextLineHunk;
begin
  Result := Default(TAtlasLocalHistoryMeasure);
  Result.Difference := TAtlasLocalHistoryDifference.Same;
  for mHunk in TTextDiff.Hunks(TTextLines.SplitLikeStrings(AThen), TTextLines.SplitLikeStrings(ANow)) do
  begin
    Inc(Result.Added, mHunk.NewCount);
    Inc(Result.Removed, mHunk.OldCount);
  end;
  if (Result.Added = 0) and (Result.Removed = 0) and
    (Length(TTextLines.SplitLines(AThen)) <> Length(TTextLines.SplitLines(ANow))) then
  begin
    // Nur der letzte Zeilenumbruch: Wie git zählt die letzte Zeile als geändert.
    Result.Added := 1;
    Result.Removed := 1;
  end;
  if Result.Added + Result.Removed > 0 then
  begin
    Result.Difference := TAtlasLocalHistoryDifference.Changed;
  end;
end;

/// <summary>Unterschied zwischen der bekannten Version AVersion und dem vorhandenen Inhalt ACurrent.</summary>
function MeasureContents(const AHistory: IAtlasLocalHistory; const ARow: TAtlasLocalHistoryFileRow;
  const ACurrent: TAtlasLocalHistoryCurrent): TAtlasLocalHistoryMeasure;
var
  mThen, mNow: TAtlasLocalHistoryContent;
begin
  Result := Default(TAtlasLocalHistoryMeasure);
  if ACurrent.HasHash(ARow.Version.Hash) then
  begin
    Result.Difference := TAtlasLocalHistoryDifference.Same;
    Exit;
  end;
  mThen := AHistory.ReadContent(ARow.FileName, ARow.Version);
  mNow := ACurrent.Read;
  if (mThen.Error <> '') or (mNow.Error <> '') then
  begin
    Result.Difference := TAtlasLocalHistoryDifference.Unreadable;
    Result.Error := mThen.Error;
    if Result.Error = '' then
    begin
      Result.Error := mNow.Error;
    end;
  end
  else
  begin
    Result := Compared(mThen.Decoded.Text, mNow.Decoded.Text);
  end;
end;

class function TAtlasLocalHistoryPlan.Measure(const AHistory: IAtlasLocalHistory;
  const ARow: TAtlasLocalHistoryFileRow;
  const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryFileRow;
const
  // Zum Stand gab es die Datei nicht: jetzt schon oder auch nicht.
  cAbsent: array[Boolean] of TAtlasLocalHistoryDifference = (TAtlasLocalHistoryDifference.Gone,
    TAtlasLocalHistoryDifference.Created);
var
  mCurrent: TAtlasLocalHistoryCurrent;
begin
  Result := ARow;
  Result.Measure := Default(TAtlasLocalHistoryMeasure);
  mCurrent := TAtlasLocalHistoryCurrent.Look(ARow.FileName, ABuffers);
  Result.NowKey := mCurrent.Key;
  if ARow.Baseline and mCurrent.Exists then
  begin
    Result.Measure.Difference := TAtlasLocalHistoryDifference.Unknown;
  end
  else if not ARow.Known or ARow.Version.Deleted then
  begin
    Result.Measure.Difference := cAbsent[mCurrent.Exists];
  end
  else if not mCurrent.Exists then
  begin
    Result.Measure.Difference := TAtlasLocalHistoryDifference.Missing;
  end
  else
  begin
    Result.Measure := MeasureContents(AHistory, ARow, mCurrent);
  end;
end;

end.
