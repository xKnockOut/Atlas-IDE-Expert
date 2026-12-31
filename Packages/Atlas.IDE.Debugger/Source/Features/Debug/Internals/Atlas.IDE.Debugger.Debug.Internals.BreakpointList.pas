/// <summary>Suche, Filter, Gruppen und Trefferzahlen des Haltepunktfensters, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Haltepunktfenster (#863):
///
/// - TAtlasBreakpointView.Filter: Suchtext und Filterchips. Der Suchtext wird an Leerzeichen geteilt; jedes Wort muss
///   im Dateinamen, in der Methode, in der Bedingung oder in einem Etikett vorkommen (Groß-/Kleinschreibung egal).
///   Mehrere Chips gelten zusammen („aktiv“ und „mit Bedingung“).
/// - TAtlasBreakpointView.Group: Gruppen nach Etikett, Datei oder Haltepunktgruppe der IDE. Ein Haltepunkt mit zwei
///   Etiketten steht in beiden Gruppen; ohne Etikett bzw. Gruppe in der Gruppe mit leerer Überschrift, die immer
///   zuletzt kommt. Gruppen nach Überschrift, Zeilen nach Datei und Zeile sortiert (eindeutig, da TArray.Sort nicht
///   stabil ist).
/// - TAtlasBreakpointHits: Trefferzahl je Datei und Zeile in dieser Sitzung. Start (Beginn einer Sitzung) und Reset
///   („Zähler zurücksetzen“) setzen auf 0; HasRun sagt, ob „nie getroffen“ schon etwas bedeutet.
/// Zeilen zählen ab 1 (wie im Editor).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointList;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList;

type
  /// <summary>Filter und Gruppen über den Zeilen; hält keinen Zustand.</summary>
  TAtlasBreakpointView = record
  public
    /// <summary>Passt ARow zu Filtern AFilters und Suchtext ASearch?</summary>
    class function Matches(const ARow: TAtlasBreakpointRow; const ASearch: string;
      AFilters: TAtlasBreakpointFilters): Boolean; static;
    /// <summary>Indizes der passenden Zeilen in der Reihenfolge von ARows.</summary>
    class function Filter(const ARows: TArray<TAtlasBreakpointRow>; const ASearch: string;
      AFilters: TAtlasBreakpointFilters): TArray<Integer>; static;
    /// <summary>Gruppen der Zeilen AIndices; bei None genau eine Gruppe mit leerer Überschrift (auch ohne
    /// Zeilen).</summary>
    class function Group(const ARows: TArray<TAtlasBreakpointRow>; const AIndices: TArray<Integer>;
      AGrouping: TAtlasBreakpointGrouping): TArray<TAtlasBreakpointGroupEntry>; static;
  end;

  /// <summary>Setzt IAtlasBreakpointHits um.</summary>
  TAtlasBreakpointHits = class(TInterfacedObject, IAtlasBreakpointHits)
  private
    FCounts: TDictionary<string, Integer>;
    FHasRun: Boolean;
    /// <summary>Schlüssel aus Datei und Zeile, unabhängig von Schrägstrich und Schreibweise.</summary>
    class function Key(const AFileName: string; ALine: Integer): string; static;
  public
    /// <summary>Legt die leere Zählung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    function Hit(const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    function Count(const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    function HasRun: Boolean;
  end;

  /// <summary>Setzt IAtlasBreakpointListLogic um.</summary>
  TAtlasBreakpointListLogic = class(TInterfacedObject, IAtlasBreakpointListLogic)
  public
    /// <inheritdoc/>
    function Filter(const ARows: TArray<TAtlasBreakpointRow>; const ASearch: string;
      AFilters: TAtlasBreakpointFilters): TArray<Integer>;
    /// <inheritdoc/>
    function Group(const ARows: TArray<TAtlasBreakpointRow>; const AIndices: TArray<Integer>;
      AGrouping: TAtlasBreakpointGrouping): TArray<TAtlasBreakpointGroupEntry>;
    /// <inheritdoc/>
    function NewHits: IAtlasBreakpointHits;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults;

const
  cKeySeparator = '|';

{ TAtlasBreakpointView }

function ContainsWord(const ARow: TAtlasBreakpointRow; const AWord: string): Boolean;
var
  mTag: string;
begin
  Result := ARow.ShortName.ToLower.Contains(AWord) or
    ARow.Method.ToLower.Contains(AWord) or ARow.Condition.ToLower.Contains(AWord);
  if Result then
  begin
    Exit;
  end;
  for mTag in ARow.Tags do
  begin
    if mTag.ToLower.Contains(AWord) then
    begin
      Exit(True);
    end;
  end;
end;

function MatchesSearch(const ARow: TAtlasBreakpointRow; const ASearch: string): Boolean;
var
  mWord: string;
begin
  for mWord in ASearch.ToLower.Split([' ', #9], TStringSplitOptions.ExcludeEmpty) do
  begin
    if not ContainsWord(ARow, mWord) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function MatchesFilters(const ARow: TAtlasBreakpointRow; AFilters: TAtlasBreakpointFilters): Boolean;
begin
  Result := not ((TAtlasBreakpointFilter.Active in AFilters) and not ARow.Enabled);
  Result := Result and not ((TAtlasBreakpointFilter.WithCondition in AFilters) and (Trim(ARow.Condition) = ''));
  Result := Result and not ((TAtlasBreakpointFilter.NeverHit in AFilters) and (ARow.Hits > 0));
  Result := Result and not ((TAtlasBreakpointFilter.NotEffective in AFilters) and not ARow.NotEffective);
end;

class function TAtlasBreakpointView.Matches(const ARow: TAtlasBreakpointRow; const ASearch: string;
  AFilters: TAtlasBreakpointFilters): Boolean;
begin
  Result := MatchesFilters(ARow, AFilters) and MatchesSearch(ARow, ASearch);
end;

class function TAtlasBreakpointView.Filter(const ARows: TArray<TAtlasBreakpointRow>; const ASearch: string;
  AFilters: TAtlasBreakpointFilters): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  SetLength(Result, Length(ARows));
  mCount := 0;
  for mIndex := 0 to High(ARows) do
  begin
    if Matches(ARows[mIndex], ASearch, AFilters) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function CompareRows(const ARows: TArray<TAtlasBreakpointRow>; ALeft, ARight: Integer): Integer;
begin
  Result := CompareText(ARows[ALeft].ShortName, ARows[ARight].ShortName);
  if Result = 0 then
  begin
    Result := CompareText(ARows[ALeft].FileName, ARows[ARight].FileName);
  end;
  if Result = 0 then
  begin
    Result := ARows[ALeft].Line - ARows[ARight].Line;
  end;
  if Result = 0 then
  begin
    Result := ALeft - ARight;
  end;
end;

procedure SortRows(const ARows: TArray<TAtlasBreakpointRow>; var AIndices: TArray<Integer>);
begin
  TArray.Sort<Integer>(AIndices, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareRows(ARows, ALeft, ARight);
    end));
end;

function CompareCaptions(const ALeft, ARight: TAtlasBreakpointGroupEntry): Integer;
begin
  // Ohne Überschrift ("ohne Etikett") immer zuletzt.
  Result := Ord(ALeft.Caption = '') - Ord(ARight.Caption = '');
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Caption, ARight.Caption);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Caption, ARight.Caption);
  end;
end;

function CaptionsOf(const ARow: TAtlasBreakpointRow; AGrouping: TAtlasBreakpointGrouping): TArray<string>;
begin
  case AGrouping of
    TAtlasBreakpointGrouping.None:
      Result := nil;
    TAtlasBreakpointGrouping.ByTag:
      Result := ARow.Tags;
    TAtlasBreakpointGrouping.ByFile:
      Result := TArray<string>.Create(ARow.ShortName);
    TAtlasBreakpointGrouping.ByGroup:
      Result := TArray<string>.Create(Trim(ARow.Group));
  end;
  if Length(Result) = 0 then
  begin
    Result := TArray<string>.Create('');
  end;
end;

procedure AddToGroup(AGroups: TDictionary<string, Integer>; var AEntries: TArray<TAtlasBreakpointGroupEntry>;
  const ACaption: string; ARow: Integer);
var
  mSlot: Integer;
begin
  if not AGroups.TryGetValue(ACaption.ToLower, mSlot) then
  begin
    mSlot := Length(AEntries);
    SetLength(AEntries, mSlot + 1);
    AEntries[mSlot].Caption := ACaption;
    AEntries[mSlot].Rows := nil;
    AGroups.Add(ACaption.ToLower, mSlot);
  end;
  AEntries[mSlot].Rows := AEntries[mSlot].Rows + [ARow];
end;

class function TAtlasBreakpointView.Group(const ARows: TArray<TAtlasBreakpointRow>;
  const AIndices: TArray<Integer>; AGrouping: TAtlasBreakpointGrouping): TArray<TAtlasBreakpointGroupEntry>;
var
  mGroups: TDictionary<string, Integer>;
  mRow, mSlot: Integer;
  mCaption: string;
begin
  if AGrouping = TAtlasBreakpointGrouping.None then
  begin
    SetLength(Result, 1);
    Result[0].Caption := '';
    Result[0].Rows := Copy(AIndices);
    SortRows(ARows, Result[0].Rows);
    Exit;
  end;
  Result := nil;
  mGroups := TDictionary<string, Integer>.Create;
  try
    for mRow in AIndices do
    begin
      for mCaption in CaptionsOf(ARows[mRow], AGrouping) do
      begin
        AddToGroup(mGroups, Result, mCaption, mRow);
      end;
    end;
  finally
    mGroups.Free;
  end;
  for mSlot := 0 to High(Result) do
  begin
    SortRows(ARows, Result[mSlot].Rows);
  end;
  TArray.Sort<TAtlasBreakpointGroupEntry>(Result, TComparer<TAtlasBreakpointGroupEntry>.Construct(CompareCaptions));
end;

{ TAtlasBreakpointHits }

constructor TAtlasBreakpointHits.Create;
begin
  inherited Create;
  FCounts := TDictionary<string, Integer>.Create;
end;

destructor TAtlasBreakpointHits.Destroy;
begin
  FCounts.Free;
  inherited Destroy;
end;

class function TAtlasBreakpointHits.Key(const AFileName: string; ALine: Integer): string;
begin
  Result := AFileName.Replace('/', '\').ToLower + cKeySeparator + IntToStr(ALine);
end;

function TAtlasBreakpointHits.HasRun: Boolean;
begin
  Result := FHasRun;
end;

procedure TAtlasBreakpointHits.Start;
begin
  FCounts.Clear;
  FHasRun := True;
end;

procedure TAtlasBreakpointHits.Reset;
begin
  FCounts.Clear;
end;

function TAtlasBreakpointHits.Hit(const AFileName: string; ALine: Integer): Integer;
var
  mKey: string;
begin
  mKey := Key(AFileName, ALine);
  if not FCounts.TryGetValue(mKey, Result) then
  begin
    Result := 0;
  end;
  Inc(Result);
  FCounts.AddOrSetValue(mKey, Result);
end;

function TAtlasBreakpointHits.Count(const AFileName: string; ALine: Integer): Integer;
begin
  if not FCounts.TryGetValue(Key(AFileName, ALine), Result) then
  begin
    Result := 0;
  end;
end;

{ TAtlasBreakpointListLogic }

function TAtlasBreakpointListLogic.Filter(const ARows: TArray<TAtlasBreakpointRow>; const ASearch: string;
  AFilters: TAtlasBreakpointFilters): TArray<Integer>;
begin
  Result := TAtlasBreakpointView.Filter(ARows, ASearch, AFilters);
end;

function TAtlasBreakpointListLogic.Group(const ARows: TArray<TAtlasBreakpointRow>; const AIndices: TArray<Integer>;
  AGrouping: TAtlasBreakpointGrouping): TArray<TAtlasBreakpointGroupEntry>;
begin
  Result := TAtlasBreakpointView.Group(ARows, AIndices, AGrouping);
end;

function TAtlasBreakpointListLogic.NewHits: IAtlasBreakpointHits;
begin
  Result := TAtlasBreakpointHits.Create;
end;

end.
