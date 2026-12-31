/// <summary>Zeilen des Baums im Atlas-Vergleich (#2055): Units, Überschriften für uses und Klassen, Einträge nach
/// Filter.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Internals.Rows;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
  /// <summary>Baut die Zeilen des Baums.</summary>
  TAtlasCompareRows = class
  private type
    /// <summary>Überschrift mit ihren sichtbaren Einträgen; ohne Überschrift ein einzelner Eintrag.</summary>
    TGroup = record
      Kind: TAtlasCompareRowKind;
      Heading: string;
      /// <summary>Eintrag der Klasse selbst; -1 ohne.</summary>
      Own: Integer;
      Children: TArray<Integer>;
    end;
  private
    FUnits: TArray<TAtlasCompareUnit>;
    FFilter: TAtlasCompareFilter;
    FRows: TList<TAtlasCompareRow>;
    /// <summary>Steht ein Eintrag im Zustand AState im Baum?</summary>
    function Wanted(AState: TAtlasCompareState): Boolean;
    /// <summary>Einträge der Unit AUnit nach Überschriften, in ihrer Reihenfolge.</summary>
    function GroupsOf(AUnit: Integer): TArray<TGroup>;
    /// <summary>Zeilen der Gruppe AGroup ab der Tiefe ALevel.</summary>
    procedure AddGroup(AUnit, ALevel: Integer; const AGroup: TGroup);
    /// <summary>Zeile der Art AKind.</summary>
    procedure AddRow(AKind: TAtlasCompareRowKind; ALevel, AUnit, AEntry: Integer; const AHeading: string;
      const AShown: TArray<Integer>);
    /// <summary>Zeilen der Unit AUnit; mit ATree zuerst die Unit selbst.</summary>
    procedure AddUnit(AUnit: Integer; ATree: Boolean);
  public
    /// <summary>Zeilen zu AUnits nach AFilter, noch leer.</summary>
    constructor Create(const AUnits: TArray<TAtlasCompareUnit>; const AFilter: TAtlasCompareFilter);
    destructor Destroy; override;
    /// <summary>Zeilen des Baums wie IAtlasUnitComparePlan.Rows.</summary>
    class function Build(const AUnits: TArray<TAtlasCompareUnit>; ATree: Boolean;
      const AFilter: TAtlasCompareFilter): TArray<TAtlasCompareRow>; static;
    /// <summary>Zeile (0-basiert) des Eintrags AEntry im neuen Stand: bei Routinen der Rumpf; -1, wenn er dort fehlt.
    /// </summary>
    class function PlaceOf(const AUnit: TAtlasCompareUnit; AEntry: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Ist AEntry die Klasse selbst und nicht eines ihrer Mitglieder?</summary>
function IsOwner(const AEntry: TAtlasCompareEntry): Boolean;
begin
  Result := (AEntry.Kind = TAtlasCompareKind.TypeDecl) and (AEntry.Name = '');
end;

{ TAtlasCompareRows }

constructor TAtlasCompareRows.Create(const AUnits: TArray<TAtlasCompareUnit>; const AFilter: TAtlasCompareFilter);
begin
  inherited Create;
  FUnits := AUnits;
  FFilter := AFilter;
  FRows := TList<TAtlasCompareRow>.Create;
end;

destructor TAtlasCompareRows.Destroy;
begin
  FreeAndNil(FRows);
  inherited Destroy;
end;

function TAtlasCompareRows.Wanted(AState: TAtlasCompareState): Boolean;
begin
  Result := not (FFilter.OnlyChanges and (AState = TAtlasCompareState.Same)) and
    not (FFilter.HideMoved and (AState = TAtlasCompareState.Moved));
end;

function TAtlasCompareRows.GroupsOf(AUnit: Integer): TArray<TGroup>;
var
  mKnown: TDictionary<string, Integer>;
  mEntries: TArray<TAtlasCompareEntry>;
  mGroup: TGroup;
  mKey: string;
  mIndex, mAt, mCount: Integer;
begin
  mEntries := FUnits[AUnit].Entries;
  Result := nil;
  SetLength(Result, Length(mEntries));
  mCount := 0;
  mKnown := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(mEntries) do
    begin
      mGroup := Default(TGroup);
      mGroup.Own := -1;
      mGroup.Kind := TAtlasCompareRowKind.EntryRow;
      if mEntries[mIndex].Kind = TAtlasCompareKind.UsedUnit then
      begin
        mGroup.Kind := TAtlasCompareRowKind.UsesRow;
        mGroup.Heading := mEntries[mIndex].Place;
      end
      else if mEntries[mIndex].Owner <> '' then
      begin
        mGroup.Kind := TAtlasCompareRowKind.OwnerRow;
        mGroup.Heading := mEntries[mIndex].Owner;
      end;
      mKey := IntToStr(Ord(mGroup.Kind)) + mGroup.Heading.ToLower;
      if (mGroup.Kind = TAtlasCompareRowKind.EntryRow) or not mKnown.TryGetValue(mKey, mAt) then
      begin
        mAt := mCount;
        Result[mAt] := mGroup;
        mKnown.AddOrSetValue(mKey, mAt);
        Inc(mCount);
      end;
      // Gibt es den Typ in zwei Zweigen von $IFDEF, steht der zweite unter dem ersten.
      if IsOwner(mEntries[mIndex]) and (Result[mAt].Own < 0) then
      begin
        Result[mAt].Own := mIndex;
      end
      else if Wanted(mEntries[mIndex].State) then
      begin
        Result[mAt].Children := Result[mAt].Children + [mIndex];
      end;
    end;
  finally
    mKnown.Free;
  end;
  SetLength(Result, mCount);
end;

procedure TAtlasCompareRows.AddRow(AKind: TAtlasCompareRowKind; ALevel, AUnit, AEntry: Integer;
  const AHeading: string; const AShown: TArray<Integer>);
var
  mRow: TAtlasCompareRow;
begin
  mRow.Kind := AKind;
  mRow.Level := ALevel;
  mRow.UnitIndex := AUnit;
  mRow.Entry := AEntry;
  mRow.Heading := AHeading;
  mRow.Shown := AShown;
  FRows.Add(mRow);
end;

procedure TAtlasCompareRows.AddGroup(AUnit, ALevel: Integer; const AGroup: TGroup);
var
  mLevel, mChild: Integer;
  mShown: TArray<Integer>;
  mOwn: Boolean;
  mState: TAtlasCompareState;
begin
  mLevel := ALevel;
  if AGroup.Kind <> TAtlasCompareRowKind.EntryRow then
  begin
    mState := TAtlasCompareState.Same;
    if AGroup.Own >= 0 then
    begin
      mState := FUnits[AUnit].Entries[AGroup.Own].State;
    end;
    mOwn := (AGroup.Own >= 0) and Wanted(mState);
    if not mOwn and (AGroup.Children = nil) then
    begin
      Exit;
    end;
    mShown := AGroup.Children;
    if (AGroup.Own >= 0)
      and ((mShown = nil) or not (mState in [TAtlasCompareState.Same, TAtlasCompareState.Moved])) then
    begin
      mShown := TArray<Integer>.Create(AGroup.Own);
    end;
    AddRow(AGroup.Kind, ALevel, AUnit, AGroup.Own, AGroup.Heading, mShown);
    Inc(mLevel);
  end;
  for mChild in AGroup.Children do
  begin
    AddRow(TAtlasCompareRowKind.EntryRow, mLevel, AUnit, mChild, '', TArray<Integer>.Create(mChild));
  end;
end;

procedure TAtlasCompareRows.AddUnit(AUnit: Integer; ATree: Boolean);
var
  mGroup: TGroup;
begin
  if ATree then
  begin
    AddRow(TAtlasCompareRowKind.UnitRow, 0, AUnit, -1, '', nil);
  end;
  for mGroup in GroupsOf(AUnit) do
  begin
    AddGroup(AUnit, Ord(ATree), mGroup);
  end;
end;

class function TAtlasCompareRows.Build(const AUnits: TArray<TAtlasCompareUnit>; ATree: Boolean;
  const AFilter: TAtlasCompareFilter): TArray<TAtlasCompareRow>;
var
  mRows: TAtlasCompareRows;
  mUnit: Integer;
begin
  mRows := TAtlasCompareRows.Create(AUnits, AFilter);
  try
    for mUnit := 0 to High(AUnits) do
    begin
      mRows.AddUnit(mUnit, ATree);
    end;
    Result := mRows.FRows.ToArray;
  finally
    mRows.Free;
  end;
end;

class function TAtlasCompareRows.PlaceOf(const AUnit: TAtlasCompareUnit; AEntry: Integer): Integer;
var
  mSpans: TArray<TAtlasCompareSpan>;
begin
  Result := -1;
  if (AEntry < 0) or (AUnit.Entries[AEntry].NewSpans = nil) then
  begin
    Exit;
  end;
  mSpans := AUnit.Entries[AEntry].NewSpans;
  Result := mSpans[0].First - 1;
  if AUnit.Entries[AEntry].Kind = TAtlasCompareKind.Routine then
  begin
    Result := mSpans[High(mSpans)].First - 1;
  end;
end;

end.
