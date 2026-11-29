unit Atlas.Core.Search.RoutineGroups;

// Treffer der Atlas-Suche nach Routine gruppieren (#2286), ohne VCL und Open
// Tools API, für die Liste im Reiter „Atlas-Suche“ der Meldungen:
// - Jeder Treffer gehört zur innersten benannten Routine, die ihn umschließt;
//   jede Routine ergibt genau eine Gruppe, auch wenn eine innere Routine ihre
//   Treffer unterbricht. Die Gruppen stehen in Textreihenfolge nach ihrem
//   ersten Treffer.
// - Anonyme Methoden (procedure/function ohne Bezeichner) zählen zur
//   umgebenden Routine.
// - Treffer außerhalb jeder Routine (interface, initialization, Hauptprogramm)
//   bilden die Gruppe der Unit-Ebene mit leerer Caption.
// - Die Caption ist der kurze Name (TAtlasSearchResults.RoutineName), bei
//   verschachtelten Routinen „Außen › Innen“.
// - Die Routinen werden einmal je Text berechnet, nicht je Treffer.

interface

uses
  System.SysUtils,
  Atlas.Core.Search.Results;

type
  TAtlasSearchRoutineGroup = record
    /// <summary>„TFoo.Bar“, „TFoo.Bar › Inner“; '' = Unit-Ebene.</summary>
    Caption: string;
    /// <summary>Position des Routinenkopfs, 1-basiert; Unit-Ebene: erster Treffer.</summary>
    HeadLine, HeadColumn: Integer;
    Entries: TArray<TAtlasSearchEntry>;
  end;

  TAtlasSearchRoutineGroups = record
    /// <summary>Gruppen der Treffer AEntries (in Textreihenfolge) im Text AText.</summary>
    class function Group(const AText: string;
      const AEntries: TArray<TAtlasSearchEntry>): TArray<TAtlasSearchRoutineGroup>; static;
    /// <summary>Anzahl der Gruppen mit Routine, ohne die Unit-Ebene.</summary>
    class function RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Chars,
  Atlas.Core.Search.Matching,
  Atlas.Core.Search.Scopes;

const
  /// <summary>Trenner zwischen äußerer und innerer Routine in der Caption.</summary>
  cNestedSeparator = ' › ';
  /// <summary>Schlüssel der Gruppe für Treffer außerhalb jeder Routine.</summary>
  cUnitLevelKey = -1;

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

/// <summary>Benannte Routinen nach Anfang im Text, die äußeren vor den inneren.</summary>
function NamedRoutines(const AText: string): TArray<TAtlasSearchRoutine>;
var
  mRoutine, mSwap: TAtlasSearchRoutine;
  I, J: Integer;
begin
  Result := nil;
  for mRoutine in TAtlasSearchScopes.Routines(AText) do
  begin
    if IsNamed(mRoutine.Caption) then
    begin
      Result := Result + [mRoutine];
    end;
  end;
  for I := 1 to High(Result) do
  begin
    for J := I downto 1 do
    begin
      if TAtlasSearchPos.Compare(Result[J].Area.Start, Result[J - 1].Area.Start) < 0 then
      begin
        mSwap := Result[J];
        Result[J] := Result[J - 1];
        Result[J - 1] := mSwap;
      end;
    end;
  end;
end;

/// <summary>Index der innersten Routine, die den Treffer umschließt; cUnitLevelKey ohne.</summary>
function InnermostIndex(const ARoutines: TArray<TAtlasSearchRoutine>; const AEntry: TAtlasSearchEntry): Integer;
var
  mPos: TAtlasSearchPos;
  I: Integer;
begin
  Result := cUnitLevelKey;
  mPos := TAtlasSearchPos.Create(AEntry.Line - 1, AEntry.Column - 1);
  for I := 0 to High(ARoutines) do
  begin
    if ARoutines[I].Area.Contains(mPos) then
    begin
      Result := I;
    end;
  end;
end;

/// <summary>Caption aus den Namen aller Routinen um den Treffer, die äußerste zuerst.</summary>
function NestedCaption(const ARoutines: TArray<TAtlasSearchRoutine>; const AEntry: TAtlasSearchEntry): string;
var
  mPos: TAtlasSearchPos;
  mRoutine: TAtlasSearchRoutine;
begin
  Result := '';
  mPos := TAtlasSearchPos.Create(AEntry.Line - 1, AEntry.Column - 1);
  for mRoutine in ARoutines do
  begin
    if mRoutine.Area.Contains(mPos) then
    begin
      if Result <> '' then
      begin
        Result := Result + cNestedSeparator;
      end;
      Result := Result + TAtlasSearchResults.RoutineName(mRoutine.Caption);
    end;
  end;
end;

/// <summary>Neue Gruppe zum ersten Treffer AEntry der Routine mit dem Index AKey.</summary>
function NewGroup(const ARoutines: TArray<TAtlasSearchRoutine>; AKey: Integer;
  const AEntry: TAtlasSearchEntry): TAtlasSearchRoutineGroup;
begin
  Result := Default(TAtlasSearchRoutineGroup);
  if AKey = cUnitLevelKey then
  begin
    Result.HeadLine := AEntry.Line;
    Result.HeadColumn := AEntry.Column;
  end
  else
  begin
    Result.Caption := NestedCaption(ARoutines, AEntry);
    Result.HeadLine := ARoutines[AKey].Area.Start.Line + 1;
    Result.HeadColumn := ARoutines[AKey].Area.Start.Character + 1;
  end;
end;

{ TAtlasSearchRoutineGroups }

class function TAtlasSearchRoutineGroups.Group(const AText: string;
  const AEntries: TArray<TAtlasSearchEntry>): TArray<TAtlasSearchRoutineGroup>;
var
  mRoutines: TArray<TAtlasSearchRoutine>;
  mKeys: TDictionary<Integer, Integer>;
  mEntry: TAtlasSearchEntry;
  mKey, mGroup: Integer;
begin
  Result := nil;
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  mRoutines := NamedRoutines(AText);
  mKeys := TDictionary<Integer, Integer>.Create;
  try
    for mEntry in AEntries do
    begin
      mKey := InnermostIndex(mRoutines, mEntry);
      if not mKeys.TryGetValue(mKey, mGroup) then
      begin
        mGroup := Length(Result);
        mKeys.Add(mKey, mGroup);
        Result := Result + [NewGroup(mRoutines, mKey, mEntry)];
      end;
      Result[mGroup].Entries := Result[mGroup].Entries + [mEntry];
    end;
  finally
    mKeys.Free;
  end;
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
