/// <summary>TAtlasUnitComparePlan: Antwort des Servers lesen, Baum, Zählung, Zeilenvergleich und Datei des
/// Atlas-Vergleichs (#2055).</summary>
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
    function Release(const AUnit: TAtlasCompareUnit): TAtlasCompareUnit;
    /// <inheritdoc/>
    function WithTexts(const AUnit, ARead: TAtlasCompareUnit): TAtlasCompareUnit;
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
    /// <inheritdoc/>
    function FileNameOf(const ANew, AOld: string): string;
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
  Atlas.Text.Names,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.UnitCompare.Internals.Lines,
  Atlas.IDE.VersionControl.UnitCompare.Internals.Rows;

const
  /// <summary>Namen der Zustände in der Antwort des Servers.</summary>
  cStates: array[TAtlasCompareState] of string = ('same', 'moved', 'changed', 'added', 'removed', 'renamed');
  /// <summary>Namen der Richtungen; '' steht nicht in der Antwort.</summary>
  cMoves: array[TAtlasCompareMove] of string = ('', 'up', 'down');
  /// <summary>Namen der Arten.</summary>
  cKinds: array[TAtlasCompareKind] of string = ('uses', 'type', 'field', 'routine', 'property', 'value', 'section',
    'rest');
  /// <summary>Anfang und Ende des Zusatzes, den die IDE an Sicherungen hängt (Kasse.pas.~2~).</summary>
  cBackupStart = '.~';
  cBackupEnd = '~';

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
  AEntry.Places := TJsonRead.IntOr(AObject, 'places', 0);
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

/// <summary>Hat AUnit keine Texte, weil sie freigegeben sind?</summary>
function WithoutTexts(const AUnit: TAtlasCompareUnit): Boolean;
begin
  Result := AUnit.Texts in [TAtlasCompareTexts.Released, TAtlasCompareTexts.Lost];
end;

/// <summary>Kennung von AText: Länge und Prüfsumme, ohne die Art der Zeilenenden und Leerzeilen am Schluss.</summary>
function FingerprintOf(const AText: string): Int64;
const
  /// <summary>Bits der Prüfsumme; die Länge steht darüber.</summary>
  cHashBits = 32;
var
  mText: string;
begin
  mText := AText.Replace(#13#10, #10).Replace(#13, #10).TrimRight([#10]);
  Result := (Int64(Length(mText)) shl cHashBits) or Int64(Cardinal(mText.GetHashCode));
end;

/// <summary>Prüfsumme je Zeile von AText.</summary>
function HashesOf(const AText: string): TArray<Integer>;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mLines := TTextLines.SplitLines(AText);
  SetLength(Result, Length(mLines));
  for mIndex := 0 to High(mLines) do
  begin
    Result[mIndex] := mLines[mIndex].GetHashCode;
  end;
end;

/// <summary>AHashes als Texte, wie sie der Zeilenvergleich braucht.</summary>
function HashLines(const AHashes: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AHashes));
  for mIndex := 0 to High(AHashes) do
  begin
    Result[mIndex] := IntToStr(AHashes[mIndex]);
  end;
end;

/// <summary>Zeile in ALater, die der Zeile ALine in AEarlier entspricht; ist sie dort geändert, der Anfang der
/// Änderung.</summary>
function LineIn(const ALater, AEarlier: TArray<string>; ALine: Integer): Integer;
var
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
begin
  mHunks := TTextDiff.Hunks(ALater, AEarlier);
  Result := TAtlasLineChanges.BlameLine(mHunks, ALine);
  for mHunk in mHunks do
  begin
    if (Result < 0) and (ALine < mHunk.NewStart + mHunk.NewCount) then
    begin
      Result := mHunk.OldStart;
    end;
  end;
end;

/// <summary>Zeile in AText, die der Zeile ALine im verglichenen Stand der freigegebenen Unit AUnit entspricht.
/// </summary>
function LineByHash(const AUnit: TAtlasCompareUnit; const AText: string; ALine: Integer): Integer;
begin
  Result := LineIn(HashLines(HashesOf(AText)), HashLines(AUnit.LineHashes), ALine);
end;

/// <summary>Zeile (0-basiert) der ersten neuen Zeile in ALines; 0 ohne.</summary>
function FirstAdded(const ALines: TArray<TAtlasCompareLine>): Integer;
var
  mLine: TAtlasCompareLine;
begin
  Result := 0;
  for mLine in ALines do
  begin
    if mLine.Kind = TAtlasCompareLineKind.Added then
    begin
      Exit(mLine.NewNumber - 1);
    end;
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

function TAtlasUnitComparePlan.Release(const AUnit: TAtlasCompareUnit): TAtlasCompareUnit;
begin
  Result := AUnit;
  Result.OldText := '';
  Result.NewText := '';
  if AUnit.Texts = TAtlasCompareTexts.Present then
  begin
    Result.Fingerprint := FingerprintOf(AUnit.NewText);
    Result.FirstChange := FirstAdded(Lines(AUnit, nil));
    Result.LineHashes := HashesOf(AUnit.NewText);
  end;
  Result.Texts := TAtlasCompareTexts.Released;
end;

function TAtlasUnitComparePlan.WithTexts(const AUnit, ARead: TAtlasCompareUnit): TAtlasCompareUnit;
begin
  Result := AUnit;
  Result.Texts := TAtlasCompareTexts.Lost;
  if ARead.Progress = TAtlasCompareProgress.Unreadable then
  begin
    Exit;
  end;
  Result.OldText := ARead.OldText;
  Result.NewText := ARead.NewText;
  Result.Texts := TAtlasCompareTexts.Present;
  if FingerprintOf(ARead.NewText) <> AUnit.Fingerprint then
  begin
    Result.Texts := TAtlasCompareTexts.Outdated;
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
  mEntries: TArray<Integer>;
  mEntry: Integer;
begin
  Result := nil;
  if WithoutTexts(AUnit) then
  begin
    Exit;
  end;
  mEntries := AEntries;
  if AUnit.Texts = TAtlasCompareTexts.Outdated then
  begin
    // Die Zeilen der Einträge gehören zu einem Stand, den es nicht mehr gibt.
    mEntries := nil;
  end;
  mLines := TAtlasCompareLines.Create(AUnit.OldText, AUnit.NewText);
  try
    if mEntries = nil then
    begin
      mLines.AddAll;
    end;
    for mEntry in mEntries do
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
  mEntry: Integer;
begin
  Result := -1;
  if AUnit.Kind = TAtlasCompareUnitKind.RemovedUnit then
  begin
    Exit;
  end;
  if ARow.Kind = TAtlasCompareRowKind.UnitRow then
  begin
    if WithoutTexts(AUnit) then
    begin
      Exit(AUnit.FirstChange);
    end;
    Exit(FirstAdded(Lines(AUnit, nil)));
  end;
  Result := TAtlasCompareRows.PlaceOf(AUnit, ARow.Entry);
  for mEntry in ARow.Shown do
  begin
    if Result < 0 then
    begin
      Result := TAtlasCompareRows.PlaceOf(AUnit, mEntry);
    end;
  end;
  if (Result >= 0) and (AUnit.Texts = TAtlasCompareTexts.Outdated) then
  begin
    // Die Einträge gehören zum verglichenen Stand, der Zeilenvergleich zum neu gelesenen.
    Result := LineByHash(AUnit, AUnit.NewText, Result);
  end;
end;

function TAtlasUnitComparePlan.PlaceIn(const AUnit: TAtlasCompareUnit; const AEditorText: string;
  ALine: Integer): Integer;
begin
  Result := ALine;
  if (AEditorText = '') or (ALine < 0) then
  begin
    Exit;
  end;
  if WithoutTexts(AUnit) then
  begin
    Result := LineByHash(AUnit, AEditorText, ALine);
  end
  else
  begin
    Result := LineIn(TTextLines.SplitLines(AEditorText), TTextLines.SplitLines(AUnit.NewText), ALine);
  end;
end;

/// <summary>AFileName ohne den Zusatz einer Sicherung: Kasse.pas.~2~ wird Kasse.pas.</summary>
function WithoutBackup(const AFileName: string): string;
var
  mStart: Integer;
begin
  Result := AFileName;
  mStart := AFileName.LastIndexOf(cBackupStart);
  if (mStart > 0) and AFileName.EndsWith(cBackupEnd) then
  begin
    Result := AFileName.Substring(0, mStart);
  end;
end;

function TAtlasUnitComparePlan.FileNameOf(const ANew, AOld: string): string;
begin
  Result := ANew;
  if TTextNames.IsPascalFile(ANew) then
  begin
    Exit;
  end;
  if (ANew = '') or TTextNames.IsPascalFile(AOld) then
  begin
    Result := AOld;
  end;
  Result := WithoutBackup(Result);
end;

end.
