unit Atlas.Core.Search.RoutineGroups;

// Treffer der Atlas-Suche nach Routine gruppieren (#2286), ohne VCL und Open
// Tools API, für die Liste im Reiter „Atlas-Suche“ der Meldungen:
// - Jeder Treffer gehört zur innersten benannten Routine, die ihn umschließt;
//   jede Routine ergibt genau eine Gruppe, auch wenn eine innere Routine ihre
//   Treffer unterbricht. Die Gruppen stehen in Textreihenfolge nach ihrem
//   ersten Treffer.
// - Anonyme Methoden (procedure/function ohne Bezeichner) zählen zur
//   umgebenden Routine.
// - Treffer außerhalb jeder Routine (interface, initialization, Hauptprogramm,
//   Typdeklarationen) bilden die Gruppe der Unit-Ebene mit leerer Caption.
// - Die Caption ist der kurze Name (TAtlasSearchResults.RoutineName), bei
//   verschachtelten Routinen „Außen › Innen“.
// - Die Spalten der Treffer sind Editorspalten (Tabs aufgelöst); für den
//   Vergleich mit den Routinenbereichen (Zeichenindizes) werden sie
//   zurückgerechnet, die Kopfspalte kommt wieder als Editorspalte.
// - Die Routinen werden einmal je Text berechnet, nicht je Treffer.

interface

uses
  System.SysUtils,
  Atlas.Core.Search.Results;

type
  TAtlasSearchRoutineGroup = record
    /// <summary>„TFoo.Bar“, „TFoo.Bar › Inner“; '' = Unit-Ebene.</summary>
    Caption: string;
    /// <summary>Position des Routinenkopfs wie bei den Treffern: Zeile 1-basiert, Spalte als Editorspalte (Tabs
    /// aufgelöst); Unit-Ebene: erster Treffer.</summary>
    HeadLine, HeadColumn: Integer;
    Entries: TArray<TAtlasSearchEntry>;
  end;

  TAtlasSearchRoutineGroups = record
    /// <summary>Gruppen der Treffer AEntries (in Textreihenfolge) im Text AText. Die Spalten der Treffer sind
    /// Editorspalten mit Tabs der Breite ATabWidth (wie TAtlasSearchResults.Entries).</summary>
    class function Group(const AText: string; const AEntries: TArray<TAtlasSearchEntry>;
      ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>; static;
    /// <summary>Wie Group für Text, der nur als Zeilen vorliegt (Plattendateien); die Zeilen sind 0-basiert wie die
    /// Treffer.</summary>
    class function GroupLines(const ALines: TArray<string>; const AEntries: TArray<TAtlasSearchEntry>;
      ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>; static;
    /// <summary>Anzahl der Gruppen mit Routine, ohne die Unit-Ebene.</summary>
    class function RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Chars,
  Atlas.Text.Lines,
  Atlas.Text.Columns,
  Atlas.Core.Search.Matching,
  Atlas.Core.Search.Scopes;

const
  /// <summary>Trenner zwischen äußerer und innerer Routine in der Caption.</summary>
  cNestedSeparator = ' › ';
  /// <summary>Schlüssel der Gruppe für Treffer außerhalb jeder Routine.</summary>
  cUnitLevelKey = -1;
  cInitialCapacity = 8;

type
  /// <summary>Wachsende Liste der Gruppen mit Zähler je Gruppe für die Treffer (die Kapazität verdoppelt sich).</summary>
  TGroupBuilder = record
    Groups: TArray<TAtlasSearchRoutineGroup>;
    Counts: TArray<Integer>;
    Count: Integer;
    function Add(const AGroup: TAtlasSearchRoutineGroup): Integer;
    procedure AddEntry(AGroup: Integer; const AEntry: TAtlasSearchEntry);
    function ToArray: TArray<TAtlasSearchRoutineGroup>;
  end;

function TGroupBuilder.Add(const AGroup: TAtlasSearchRoutineGroup): Integer;
begin
  if Count = Length(Groups) then
  begin
    SetLength(Groups, Max(cInitialCapacity, Count * 2));
    SetLength(Counts, Length(Groups));
  end;
  Groups[Count] := AGroup;
  Counts[Count] := 0;
  Result := Count;
  Inc(Count);
end;

procedure TGroupBuilder.AddEntry(AGroup: Integer; const AEntry: TAtlasSearchEntry);
begin
  if Counts[AGroup] = Length(Groups[AGroup].Entries) then
  begin
    SetLength(Groups[AGroup].Entries, Max(cInitialCapacity, Counts[AGroup] * 2));
  end;
  Groups[AGroup].Entries[Counts[AGroup]] := AEntry;
  Inc(Counts[AGroup]);
end;

function TGroupBuilder.ToArray: TArray<TAtlasSearchRoutineGroup>;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
  begin
    SetLength(Groups[I].Entries, Counts[I]);
  end;
  SetLength(Groups, Count);
  Result := Groups;
end;

/// <summary>Hat die Routine einen Bezeichner nach den Schlüsselwörtern? Anonyme Methoden nicht (Absicherung:
/// Atlas.Core.Editor.Pairs meldet sie bisher gar nicht als Routine).</summary>
function IsNamed(const ACaption: string): Boolean;
var
  mText, mWord: string;
  mStop: Integer;
begin
  mText := Trim(ACaption);
  repeat
    mStop := 1;
    while (mStop <= Length(mText)) and TTextChars.IsIdentChar(mText[mStop]) do
    begin
      Inc(mStop);
    end;
    mWord := Copy(mText, 1, mStop - 1);
    if not MatchText(mWord, ['class', 'procedure', 'function', 'constructor', 'destructor', 'operator']) then
    begin
      Break;
    end;
    mText := TrimLeft(Copy(mText, mStop, MaxInt));
  until False;
  Result := mWord <> '';
end;

/// <summary>Vergleich nach Anfang im Text; die Anfänge der Routinen sind eindeutig.</summary>
function CompareByStart(const ALeft, ARight: TAtlasSearchRoutine): Integer;
begin
  Result := TAtlasSearchPos.Compare(ALeft.Area.Start, ARight.Area.Start);
end;

/// <summary>Benannte Routinen nach Anfang im Text, die äußeren vor den inneren.</summary>
function NamedRoutines(const AText: string): TArray<TAtlasSearchRoutine>;
var
  mRoutine: TAtlasSearchRoutine;
  mCount: Integer;
  mComparison: TComparison<TAtlasSearchRoutine>;
begin
  Result := nil;
  mCount := 0;
  for mRoutine in TAtlasSearchScopes.Routines(AText) do
  begin
    if IsNamed(mRoutine.Caption) then
    begin
      if mCount = Length(Result) then
      begin
        SetLength(Result, Max(cInitialCapacity, mCount * 2));
      end;
      Result[mCount] := mRoutine;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  mComparison := CompareByStart;
  TArray.Sort<TAtlasSearchRoutine>(Result, TComparer<TAtlasSearchRoutine>.Construct(mComparison));
end;

/// <summary>Zeichenindex (0-basiert) in ALine zur 1-basierten Editorspalte AColumn, Tabs aufgelöst; hinter dem
/// Zeilenende zählt jede weitere Spalte ein Zeichen.</summary>
function CharOfColumn(const ALine: string; AColumn, ATabWidth: Integer): Integer;
var
  mColumn, mNext, I: Integer;
begin
  mColumn := 1;
  for I := 1 to Length(ALine) do
  begin
    if (ALine[I] = #9) and (ATabWidth > 0) then
    begin
      mNext := ((mColumn - 1) div ATabWidth + 1) * ATabWidth + 1;
    end
    else
    begin
      mNext := mColumn + 1;
    end;
    if mNext > AColumn then
    begin
      Result := I - 1;
      Exit;
    end;
    mColumn := mNext;
  end;
  Result := Length(ALine) + Max(0, AColumn - mColumn);
end;

/// <summary>Position des Treffers als Zeichenposition (0-basiert) im Text.</summary>
function EntryPos(const ALines: TArray<string>; const AEntry: TAtlasSearchEntry;
  ATabWidth: Integer): TAtlasSearchPos;
begin
  if (AEntry.Line >= 1) and (AEntry.Line <= Length(ALines)) then
  begin
    Result := TAtlasSearchPos.Create(AEntry.Line - 1, CharOfColumn(ALines[AEntry.Line - 1], AEntry.Column,
      ATabWidth));
  end
  else
  begin
    Result := TAtlasSearchPos.Create(AEntry.Line - 1, AEntry.Column - 1);
  end;
end;

/// <summary>Index der innersten Routine, die APos umschließt; cUnitLevelKey ohne.</summary>
function InnermostIndex(const ARoutines: TArray<TAtlasSearchRoutine>; const APos: TAtlasSearchPos): Integer;
var
  I: Integer;
begin
  Result := cUnitLevelKey;
  for I := 0 to High(ARoutines) do
  begin
    if ARoutines[I].Area.Contains(APos) then
    begin
      Result := I;
    end;
  end;
end;

/// <summary>Caption aus den Namen aller Routinen um APos, die äußerste zuerst.</summary>
function NestedCaption(const ARoutines: TArray<TAtlasSearchRoutine>; const APos: TAtlasSearchPos): string;
var
  mRoutine: TAtlasSearchRoutine;
begin
  Result := '';
  for mRoutine in ARoutines do
  begin
    if mRoutine.Area.Contains(APos) then
    begin
      if Result <> '' then
      begin
        Result := Result + cNestedSeparator;
      end;
      Result := Result + TAtlasSearchResults.RoutineName(mRoutine.Caption);
    end;
  end;
end;

/// <summary>Neue Gruppe zum ersten Treffer AEntry (an APos) der Routine mit dem Index AKey.</summary>
function NewGroup(const ARoutines: TArray<TAtlasSearchRoutine>; const ALines: TArray<string>; AKey: Integer;
  const AEntry: TAtlasSearchEntry; const APos: TAtlasSearchPos; ATabWidth: Integer): TAtlasSearchRoutineGroup;
var
  mStart: TAtlasSearchPos;
begin
  Result := Default(TAtlasSearchRoutineGroup);
  if AKey = cUnitLevelKey then
  begin
    Result.HeadLine := AEntry.Line;
    Result.HeadColumn := AEntry.Column;
    Exit;
  end;
  mStart := ARoutines[AKey].Area.Start;
  Result.Caption := NestedCaption(ARoutines, APos);
  Result.HeadLine := mStart.Line + 1;
  Result.HeadColumn := mStart.Character + 1;
  if mStart.Line <= High(ALines) then
  begin
    Result.HeadColumn := TTextColumns.ColumnOf(ALines[mStart.Line], mStart.Character, ATabWidth);
  end;
end;

{ TAtlasSearchRoutineGroups }

class function TAtlasSearchRoutineGroups.Group(const AText: string; const AEntries: TArray<TAtlasSearchEntry>;
  ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
var
  mRoutines: TArray<TAtlasSearchRoutine>;
  mLines: TArray<string>;
  mKeys: TDictionary<Integer, Integer>;
  mBuilder: TGroupBuilder;
  mEntry: TAtlasSearchEntry;
  mPos: TAtlasSearchPos;
  mKey, mGroup: Integer;
begin
  Result := nil;
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  mRoutines := NamedRoutines(AText);
  mLines := TTextLines.SplitLines(AText);
  mBuilder := Default(TGroupBuilder);
  mKeys := TDictionary<Integer, Integer>.Create;
  try
    for mEntry in AEntries do
    begin
      mPos := EntryPos(mLines, mEntry, ATabWidth);
      mKey := InnermostIndex(mRoutines, mPos);
      if not mKeys.TryGetValue(mKey, mGroup) then
      begin
        mGroup := mBuilder.Add(NewGroup(mRoutines, mLines, mKey, mEntry, mPos, ATabWidth));
        mKeys.Add(mKey, mGroup);
      end;
      mBuilder.AddEntry(mGroup, mEntry);
    end;
  finally
    mKeys.Free;
  end;
  Result := mBuilder.ToArray;
end;

class function TAtlasSearchRoutineGroups.GroupLines(const ALines: TArray<string>;
  const AEntries: TArray<TAtlasSearchEntry>; ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
begin
  Result := Group(string.Join(#10, ALines), AEntries, ATabWidth);
end;

class function TAtlasSearchRoutineGroups.RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer;
var
  mGroup: TAtlasSearchRoutineGroup;
begin
  Result := 0;
  for mGroup in AGroups do
  begin
    if mGroup.Caption <> '' then
    begin
      Inc(Result);
    end;
  end;
end;

end.
