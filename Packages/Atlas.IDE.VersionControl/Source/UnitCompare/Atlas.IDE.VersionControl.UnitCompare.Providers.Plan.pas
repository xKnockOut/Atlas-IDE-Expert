/// <summary>TAtlasUnitComparePlan: Antwort des Servers lesen, Baum, Zählung und Zeilenvergleich des Atlas-Vergleichs
/// (#2055).</summary>
/// <remarks>Reine Rechnung hinter IAtlasUnitComparePlan; ohne Zustand. Eine Antwort, die sich nicht ganz verstehen
/// lässt, gilt als keine: Dann bleibt der Zeilenvergleich, statt Einträge zu verschweigen.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Providers.Plan;

interface

uses
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
  /// <summary>IAtlasUnitComparePlan.</summary>
  TAtlasUnitComparePlan = class(TInterfacedObject, IAtlasUnitComparePlan)
  private
    /// <inheritdoc/>
    function Arguments(const AUnit: TAtlasCompareUnit): string;
    /// <inheritdoc/>
    function Read(const AUnit: TAtlasCompareUnit; const AJson: string): TAtlasCompareUnit;
    /// <inheritdoc/>
    function ByLines(const AUnit: TAtlasCompareUnit; AReason: TAtlasCompareReason): TAtlasCompareUnit;
    /// <inheritdoc/>
    function Rows(const AUnits: TArray<TAtlasCompareUnit>; ATree: Boolean;
      const AFilter: TAtlasCompareFilter): TArray<TAtlasCompareRow>;
    /// <inheritdoc/>
    function Totals(const AUnits: TArray<TAtlasCompareUnit>): TAtlasCompareTotals;
    /// <inheritdoc/>
    function Lines(const AUnit: TAtlasCompareUnit; const AEntries: TArray<Integer>): TArray<TAtlasCompareLine>;
    /// <inheritdoc/>
    function PlaceOf(const AUnit: TAtlasCompareUnit; const ARow: TAtlasCompareRow): Integer;
    /// <inheritdoc/>
    function PlaceIn(const AUnit: TAtlasCompareUnit; const AEditorText: string; ALine: Integer): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.NetEncoding,
  System.Generics.Collections,
  Atlas.Text.Diff,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.UnitCompare.Lines,
  Atlas.IDE.VersionControl.UnitCompare.Rows;

const
  /// <summary>Namen der Zustände in der Antwort des Servers.</summary>
  cStates: array[TAtlasCompareState] of string = ('same', 'moved', 'changed', 'added', 'removed', 'renamed');
  /// <summary>Namen der Richtungen; '' steht nicht in der Antwort.</summary>
  cMoves: array[TAtlasCompareMove] of string = ('', 'up', 'down');
  /// <summary>Namen der Arten.</summary>
  cKinds: array[TAtlasCompareKind] of string = ('uses', 'type', 'field', 'routine', 'property', 'value', 'section',
    'rest');

/// <summary>AText als UTF-8 in Base64, eine Zeile.</summary>
function Encoded(const AText: string): string;
var
  mBase64: TBase64Encoding;
begin
  mBase64 := TBase64Encoding.Create(0);
  try
    Result := mBase64.EncodeBytesToString(TEncoding.UTF8.GetBytes(AText));
  finally
    mBase64.Free;
  end;
end;

/// <summary>Zeilenblöcke AName von AEntry; False, wenn einer keine zwei Zahlen hat.</summary>
function ReadSpans(AEntry: TJSONObject; const AName: string; out ASpans: TArray<TAtlasCompareSpan>): Boolean;
var
  mNumbers: TArray<Integer>;
  mIndex: Integer;
begin
  ASpans := nil;
  mNumbers := TJsonRead.Ints(AEntry, AName);
  Result := not Odd(Length(mNumbers));
  if Result then
  begin
    SetLength(ASpans, Length(mNumbers) div 2);
    for mIndex := 0 to High(ASpans) do
    begin
      ASpans[mIndex].First := mNumbers[2 * mIndex];
      ASpans[mIndex].Last := mNumbers[2 * mIndex + 1];
    end;
  end;
end;

/// <summary>Eintrag aus AObject; False, wenn ein Wort unbekannt ist.</summary>
function ReadEntry(AObject: TJSONObject; out AEntry: TAtlasCompareEntry): Boolean;
var
  mState, mMove, mKind: Integer;
begin
  AEntry := Default(TAtlasCompareEntry);
  mState := IndexStr(TJsonRead.Text(AObject, 'state'), cStates);
  mMove := IndexStr(TJsonRead.Text(AObject, 'move'), cMoves);
  mKind := IndexStr(TJsonRead.Text(AObject, 'kind'), cKinds);
  Result := (mState >= 0) and (mMove >= 0) and (mKind >= 0) and ReadSpans(AObject, 'old', AEntry.OldSpans) and
    ReadSpans(AObject, 'new', AEntry.NewSpans);
  if not Result then
  begin
    Exit;
  end;
  AEntry.State := TAtlasCompareState(mState);
  AEntry.Move := TAtlasCompareMove(mMove);
  AEntry.Kind := TAtlasCompareKind(mKind);
  AEntry.Owner := TJsonRead.Text(AObject, 'owner');
  AEntry.Name := TJsonRead.Text(AObject, 'name');
  AEntry.OldName := TJsonRead.Text(AObject, 'oldName');
  AEntry.Place := TJsonRead.Text(AObject, 'place');
  AEntry.OldPlace := TJsonRead.Text(AObject, 'oldPlace');
end;

/// <summary>Alle Einträge aus ATree; False, wenn einer nicht zu lesen ist.</summary>
function ReadEntries(ATree: TJSONObject; out AEntries: TArray<TAtlasCompareEntry>): Boolean;
var
  mObjects: TArray<TJSONObject>;
  mIndex: Integer;
begin
  Result := True;
  mObjects := TJsonRead.Objects(ATree, 'entries');
  AEntries := nil;
  SetLength(AEntries, Length(mObjects));
  for mIndex := 0 to High(mObjects) do
  begin
    Result := Result and ReadEntry(mObjects[mIndex], AEntries[mIndex]);
  end;
end;

{ TAtlasUnitComparePlan }

function TAtlasUnitComparePlan.Arguments(const AUnit: TAtlasCompareUnit): string;
var
  mList: TJSONArray;
  mItem: TJSONObject;
begin
  mList := TJSONArray.Create;
  mItem := TJSONObject.Create;
  mList.AddElement(mItem);
  mItem.AddPair('old', Encoded(AUnit.OldText));
  mItem.AddPair('new', Encoded(AUnit.NewText));
  mItem.AddPair('tree', TJSONBool.Create(True));
  Result := TJsonBuild.TextAndFree(mList);
end;

function TAtlasUnitComparePlan.ByLines(const AUnit: TAtlasCompareUnit;
  AReason: TAtlasCompareReason): TAtlasCompareUnit;
begin
  Result := AUnit;
  Result.Progress := TAtlasCompareProgress.ByLines;
  Result.Reason := AReason;
  Result.Entries := nil;
  TAtlasCompareLines.Count(AUnit.OldText, AUnit.NewText, Result.LinesAdded, Result.LinesRemoved);
end;

function TAtlasUnitComparePlan.Read(const AUnit: TAtlasCompareUnit; const AJson: string): TAtlasCompareUnit;
const
  cBroken: array[Boolean] of TAtlasCompareReason = (TAtlasCompareReason.NewBroken, TAtlasCompareReason.OldBroken);
var
  mAnswer, mTree: TJSONObject;
  mEntries: TArray<TAtlasCompareEntry>;
begin
  mAnswer := TJsonRead.ParseObject(AJson);
  try
    mTree := TJsonRead.Obj(mAnswer, 'tree');
    if (mTree <> nil) and not TJsonRead.FlagOr(mTree, 'parsed', True) then
    begin
      Result := ByLines(AUnit, cBroken[TJsonRead.Text(mTree, 'side') = 'old']);
      Result.BrokenLine := TJsonRead.Int(mTree, 'line');
    end
    else if (mTree <> nil) and ReadEntries(mTree, mEntries) then
    begin
      Result := AUnit;
      Result.Progress := TAtlasCompareProgress.Ready;
      Result.Entries := mEntries;
    end
    else
    begin
      Result := ByLines(AUnit, TAtlasCompareReason.NoAnswer);
    end;
  finally
    mAnswer.Free;
  end;
end;

function TAtlasUnitComparePlan.Rows(const AUnits: TArray<TAtlasCompareUnit>; ATree: Boolean;
  const AFilter: TAtlasCompareFilter): TArray<TAtlasCompareRow>;
begin
  Result := TAtlasCompareRows.Build(AUnits, ATree, AFilter);
end;

function TAtlasUnitComparePlan.Totals(const AUnits: TArray<TAtlasCompareUnit>): TAtlasCompareTotals;
var
  mUnit: TAtlasCompareUnit;
  mCounts: TAtlasCompareCounts;
  mState: TAtlasCompareState;
begin
  Result := Default(TAtlasCompareTotals);
  for mUnit in AUnits do
  begin
    mCounts := mUnit.Counts;
    for mState := Low(TAtlasCompareState) to High(TAtlasCompareState) do
    begin
      Inc(Result.States[mState], mCounts[mState]);
    end;
    Inc(Result.NewUnits, Ord(mUnit.Kind = TAtlasCompareUnitKind.NewUnit));
    Inc(Result.RemovedUnits, Ord(mUnit.Kind = TAtlasCompareUnitKind.RemovedUnit));
    Inc(Result.Waiting, Ord(mUnit.Progress = TAtlasCompareProgress.Waiting));
    if mUnit.Kind = TAtlasCompareUnitKind.Both then
    begin
      // Neue und entfernte Units zählen als Unit, nicht nach Zeilen.
      Inc(Result.LinesAdded, mUnit.LinesAdded);
      Inc(Result.LinesRemoved, mUnit.LinesRemoved);
    end;
  end;
end;

function TAtlasUnitComparePlan.Lines(const AUnit: TAtlasCompareUnit;
  const AEntries: TArray<Integer>): TArray<TAtlasCompareLine>;
var
  mLines: TAtlasCompareLines;
  mEntry: Integer;
begin
  mLines := TAtlasCompareLines.Create(AUnit.OldText, AUnit.NewText);
  try
    if AEntries = nil then
    begin
      mLines.AddAll;
    end;
    for mEntry in AEntries do
    begin
      mLines.AddSpans(AUnit.Entries[mEntry].OldSpans, AUnit.Entries[mEntry].NewSpans);
    end;
    Result := mLines.ToArray;
  finally
    mLines.Free;
  end;
end;

function TAtlasUnitComparePlan.PlaceOf(const AUnit: TAtlasCompareUnit; const ARow: TAtlasCompareRow): Integer;
var
  mLine: TAtlasCompareLine;
  mEntry: Integer;
begin
  Result := -1;
  if AUnit.Kind = TAtlasCompareUnitKind.RemovedUnit then
  begin
    Exit;
  end;
  if ARow.Kind = TAtlasCompareRowKind.UnitRow then
  begin
    for mLine in Lines(AUnit, nil) do
    begin
      if (Result < 0) and (mLine.Kind = TAtlasCompareLineKind.Added) then
      begin
        Result := mLine.NewNumber - 1;
      end;
    end;
    if Result < 0 then
    begin
      Result := 0;
    end;
    Exit;
  end;
  Result := TAtlasCompareRows.PlaceOf(AUnit, ARow.Entry);
  for mEntry in ARow.Shown do
  begin
    if Result < 0 then
    begin
      Result := TAtlasCompareRows.PlaceOf(AUnit, mEntry);
    end;
  end;
end;

function TAtlasUnitComparePlan.PlaceIn(const AUnit: TAtlasCompareUnit; const AEditorText: string;
  ALine: Integer): Integer;
var
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
begin
  Result := ALine;
  if (AEditorText = '') or (ALine < 0) then
  begin
    Exit;
  end;
  mHunks := TTextDiff.Hunks(TTextLines.SplitLines(AEditorText), TTextLines.SplitLines(AUnit.NewText));
  Result := TAtlasLineChanges.BlameLine(mHunks, ALine);
  for mHunk in mHunks do
  begin
    if (Result < 0) and (ALine < mHunk.NewStart + mHunk.NewCount) then
    begin
      Result := mHunk.OldStart;
    end;
  end;
end;

end.
