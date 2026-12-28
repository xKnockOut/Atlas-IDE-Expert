/// <summary>Projektweite Symbolsuche (workspace/symbol) über den Symbolindex, sortiert nach TFuzzyMatch, dazu benannte
/// Stellen außerhalb des Index wie Lesezeichen.</summary>
/// <remarks>
/// Projektweite Symbolsuche (workspace/symbol) über den Symbolindex.
///
/// Treffer und Reihenfolge nach TFuzzyMatch: exakter Name, Namensanfang,
/// Teilstring, dann Teilfolge mit Kürzeln wie "TBB" für TBButton (#39);
/// innerhalb gleicher Güte Typen vor Mitgliedern und danach alphabetisch. Höchstens MaxResults Treffer.
/// Implementierungen von
/// Methoden (TFoo.Bar in implementation) erscheinen nicht doppelt. Lokale
/// Routinen der Projekt-Units (TUnitIndex.LocalRoutines) gehören dazu,
/// containerName ist dann Unit und umgebende Routine („uKunde.TFoo.Bar“).
/// Eine leere Anfrage liefert nichts, damit der Client nicht den ganzen
/// Index erhält. Eine Anfrage "fn(…)" sucht nach Signatur statt nach Namen
/// (#2610, TSignatureSearch); ein ungültiges Muster liefert nichts. Benannte Stellen außerhalb des Index (die Shell
/// reicht die
/// Lesezeichen "// @bookmark Name" aus Editing, #306) kommen vor den Symbolen,
/// wenn PlacesFor gesetzt ist. Als eigene Gruppe hinter den Symbolen stehen die Namen der Bibliotheks-Units, die nicht
/// im Index sind (#4020, LibraryNames); sie tragen "atlasLibrary": true.</remarks>
unit Lsp.WorkspaceSymbols;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

type
  TWorkspaceSymbol = record
    Symbol: TIndexSymbol;
    UnitName: string;
    FileName: string;
    /// <summary>Benannte Stelle statt Symbol aus dem Index.</summary>
    Place: Boolean;
    /// <summary>Aus dem Namensindex der Bibliothek: Die Unit ist nirgends eingebunden (#4020).</summary>
    Library_: Boolean;
  end;

  /// <summary>Benannte Stelle außerhalb des Index, etwa ein Lesezeichen (#306).</summary>
  TWorkspacePlace = record
    Name: string;
    FileName: string;
    Range: TTextRange;
  end;

  /// <summary>Alle bekannten benannten Stellen.</summary>
  TWorkspacePlaceSource = reference to function: TArray<TWorkspacePlace>;

  TLspWorkspaceSymbols = class
  public const
    cMethod = 'workspace/symbol';
    cMaxResults = 200;
    /// <summary>Höchstzahl der Namen aus nicht eingebundenen Units; so viel Platz bleibt ihnen auch bei vielen
    /// Treffern im Index.</summary>
    cMaxLibraryResults = 50;
    /// <summary>Ab dieser Länge sucht die Anfrage auch in nicht eingebundenen Units.</summary>
    cMinLibraryQuery = 2;
    /// <summary>SymbolKind.Key für benannte Stellen.</summary>
    cPlaceKind = 20;
  private
    FIndex: ISymbolIndex;
    FPlacesFor: TWorkspacePlaceSource;
    FLibraryNames: TLibraryNamesFunc;
    /// <summary>Beantwortet workspace/symbol (Arbeitsthread): Treffer zu query aus Index und benannten Stellen als
    /// SymbolInformation[]; EJsonRpcError ohne query.</summary>
    function HandleSymbol(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Suche über den Symbolindex AIndex.</summary>
    constructor Create(const AIndex: ISymbolIndex);
    /// <summary>Registriert workspace/symbol als nebenläufige Anfrage.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Sortierte Treffer für AQuery, höchstens AMax.</summary>
    class function Search(const AIndex: ISymbolIndex; const AQuery: string; AMax: Integer;
      const ACancellation: IJsonRpcCancellationToken): TArray<TWorkspaceSymbol>; overload; static;
    /// <summary>Wie oben ohne Abbruch (ACancellation = nil).</summary>
    class function Search(const AIndex: ISymbolIndex; const AQuery: string; AMax: Integer): TArray<TWorkspaceSymbol>;
      overload; static;
    /// <summary>Benannte Stellen aus APlaces, die zu AQuery passen, beste zuerst.</summary>
    class function SearchPlaces(const APlaces: TArray<TWorkspacePlace>; const AQuery: string):
      TArray<TWorkspaceSymbol>; static;
    /// <summary>Sortierte Treffer für AQuery unter den Namen ANames, deren Unit nicht in AIndex steht, höchstens AMax.
    /// Kurze Anfragen und Suchen nach Signatur liefern nichts.</summary>
    class function SearchLibrary(const AIndex: ISymbolIndex; const ANames: TLibraryNames; const AQuery: string;
      AMax: Integer; const ACancellation: IJsonRpcCancellationToken): TArray<TWorkspaceSymbol>; static;
    /// <summary>LSP-SymbolKind zur Symbolart.</summary>
    class function LspKind(AKind: TIndexSymbolKind): Integer; static;
    /// <summary>SymbolInformation[]. Der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const ASymbols: TArray<TWorkspaceSymbol>): TJSONArray; static;
    /// <summary>Liefert benannte Stellen außerhalb des Index (etwa Lesezeichen, #306), die die Suche zusätzlich
    /// durchsucht; ohne Zuweisung keine.</summary>
    property PlacesFor: TWorkspacePlaceSource read FPlacesFor write FPlacesFor;
    /// <summary>Namensindex der Bibliothek (#4020); ohne Zuweisung sucht die Anfrage nur im Index.</summary>
    property LibraryNames: TLibraryNamesFunc read FLibraryNames write FLibraryNames;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Completion.FuzzyMatch,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Semantics.SignatureSearch,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TWorkspaceSymbolsText = (FieldQueryMissingIn);

const
  cTexts: array[TWorkspaceSymbolsText] of TAtlasText = (
    (De: 'Feld "query" fehlt in '; En: 'Field "query" missing in '));

{$SCOPEDENUMS OFF}

type
  TCandidate = record
    Item: TWorkspaceSymbol;
    Rank: Integer;
  end;

const
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];

{ TLspWorkspaceSymbols }

constructor TLspWorkspaceSymbols.Create(const AIndex: ISymbolIndex);
begin
  inherited Create;
  FIndex := AIndex;
end;

function TLspWorkspaceSymbols.HandleSymbol(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mQuery: string;
  mFound, mLibrary: TArray<TWorkspaceSymbol>;
  mRoom: Integer;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('query', mQuery)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TWorkspaceSymbolsText.FieldQueryMissingIn].Text + cMethod);
  end;
  mLibrary := nil;
  if Assigned(FLibraryNames) then
  begin
    mLibrary := SearchLibrary(FIndex, FLibraryNames(), mQuery, cMaxLibraryResults, ACancellation);
  end;
  mFound := nil;
  if Assigned(FPlacesFor) then
  begin
    mFound := SearchPlaces(FPlacesFor(), mQuery);
  end;
  mFound := mFound + Search(FIndex, mQuery, cMaxResults, ACancellation);
  mRoom := cMaxResults - Length(mLibrary);
  if Length(mFound) > mRoom then
  begin
    SetLength(mFound, mRoom);
  end;
  Result := ToJson(mFound + mLibrary);
end;

procedure TLspWorkspaceSymbols.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  ADispatcher.RegisterConcurrentRequest(cMethod, HandleSymbol);
end;

/// <summary>Deklaration und Implementierung derselben Routine nur einmal: True, wenn ASymbol der Datei AFileName schon
/// in ASeen steht; sonst wird es eingetragen.</summary>
function IsRepeat(ASeen: TDictionary<string, Boolean>; const AFileName: string; const ASymbol: TIndexSymbol): Boolean;
var
  mKey: string;
begin
  Result := False;
  if not (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) then
  begin
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AFileName) + LowerCase('|' + ASymbol.Container + '|' + ASymbol.Name + '|' +
    IntToStr(Ord(ASymbol.Kind)));
  Result := ASeen.ContainsKey(mKey);
  if not Result then
  begin
    ASeen.Add(mKey, True);
  end;
end;

/// <summary>Treffer ASymbol der Unit AUnitName mit der Güte ARank; höhere Punktzahl zuerst, bei Gleichstand Typen vor
/// anderen Symbolen.</summary>
function NewCandidate(const AUnitName, AFileName: string; const ASymbol: TIndexSymbol; ARank: Integer): TCandidate;
begin
  Result.Item := Default(TWorkspaceSymbol);
  Result.Item.Symbol := ASymbol;
  Result.Item.UnitName := AUnitName;
  Result.Item.FileName := AFileName;
  Result.Rank := -ARank * 2;
  if not (ASymbol.Kind in cTypeKinds) then
  begin
    Inc(Result.Rank);
  end;
end;

/// <summary>Treffer unter ASymbols der Unit AUnit für AQuery (klein geschrieben) an ACandidates anhängen.</summary>
procedure AddSymbolCandidates(ACandidates: TList<TCandidate>; ASeen: TDictionary<string, Boolean>;
  const AUnit: TUnitIndex; const ASymbols: TArray<TIndexSymbol>; const AQuery: string);
var
  mSymbol: TIndexSymbol;
  mRank: Integer;
begin
  for mSymbol in ASymbols do
  begin
    mRank := TFuzzyMatch.Score(mSymbol.Name, AQuery);
    if (mRank <> TFuzzyMatch.cNoMatch) and not IsRepeat(ASeen, AUnit.FileName, mSymbol) then
    begin
      ACandidates.Add(NewCandidate(AUnit.UnitName, AUnit.FileName, mSymbol, mRank));
    end;
  end;
end;

/// <summary>Treffer der Unit AUnit für AQuery: ihre Symbole und lokalen Routinen.</summary>
procedure AddUnitCandidates(ACandidates: TList<TCandidate>; ASeen: TDictionary<string, Boolean>;
  const AUnit: TUnitIndex; const AQuery: string);
begin
  AddSymbolCandidates(ACandidates, ASeen, AUnit, AUnit.Symbols, AQuery);
  AddSymbolCandidates(ACandidates, ASeen, AUnit, AUnit.LocalRoutines, AQuery);
end;

/// <summary>Reihenfolge: Güte, Name, Klasse, Unit.</summary>
function CompareCandidates(const A, B: TCandidate): Integer;
begin
  Result := A.Rank - B.Rank;
  if Result = 0 then
  begin
    Result := CompareText(A.Item.Symbol.Name, B.Item.Symbol.Name);
  end;
  if Result = 0 then
  begin
    Result := CompareText(A.Item.Symbol.Container, B.Item.Symbol.Container);
  end;
  if Result = 0 then
  begin
    Result := CompareText(A.Item.UnitName, B.Item.UnitName);
  end;
end;

/// <summary>Die besten AMax Treffer aus ACandidates in Reihenfolge.</summary>
function BestOf(ACandidates: TList<TCandidate>; AMax: Integer): TArray<TWorkspaceSymbol>;
var
  mIndex: Integer;
begin
  Result := nil;
  ACandidates.Sort(TComparer<TCandidate>.Construct(
    function(const A, B: TCandidate): Integer
    begin
      Result := CompareCandidates(A, B);
    end));
  SetLength(Result, Min(AMax, ACandidates.Count));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := ACandidates[mIndex].Item;
  end;
end;

/// <summary>Treffer der Suche nach Signatur (#2610) in deren Rangfolge, höchstens AMax.</summary>
function SignatureSymbols(const AIndex: ISymbolIndex; const AQuery: string; AMax: Integer): TArray<TWorkspaceSymbol>;
var
  mPattern: TSignaturePattern;
  mError: TSignatureError;
  mHits: TArray<TSignatureHit>;
  mIndex: Integer;
begin
  Result := nil;
  if not TSignaturePattern.TryParse(AQuery, mPattern, mError) then
  begin
    Exit;
  end;
  mHits := TSignatureSearch.Search(AIndex, mPattern);
  SetLength(Result, Min(AMax, Length(mHits)));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Default(TWorkspaceSymbol);
    Result[mIndex].Symbol := mHits[mIndex].Location.Symbol;
    Result[mIndex].UnitName := mHits[mIndex].Location.UnitName;
    Result[mIndex].FileName := mHits[mIndex].Location.FileName;
  end;
end;

class function TLspWorkspaceSymbols.Search(const AIndex: ISymbolIndex; const AQuery: string; AMax: Integer;
  const ACancellation: IJsonRpcCancellationToken): TArray<TWorkspaceSymbol>;
var
  mQuery: string;
  mCandidates: TList<TCandidate>;
  mSeen: TDictionary<string, Boolean>;
  mUnit: TUnitIndex;
begin
  Result := nil;
  mQuery := LowerCase(Trim(AQuery));
  if mQuery = '' then
  begin
    Exit;
  end;
  if TSignaturePattern.IsPattern(mQuery) then
  begin
    Exit(SignatureSymbols(AIndex, AQuery, AMax));
  end;
  mCandidates := TList<TCandidate>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mUnit in AIndex.Units do
    begin
      if ACancellation <> nil then
      begin
        ACancellation.ThrowIfCancellationRequested;
      end;
      AddUnitCandidates(mCandidates, mSeen, mUnit, mQuery);
    end;
    Result := BestOf(mCandidates, AMax);
  finally
    mSeen.Free;
    mCandidates.Free;
  end;
end;

class function TLspWorkspaceSymbols.Search(const AIndex: ISymbolIndex; const AQuery: string;
  AMax: Integer): TArray<TWorkspaceSymbol>;
begin
  Result := Search(AIndex, AQuery, AMax, nil);
end;

class function TLspWorkspaceSymbols.SearchPlaces(const APlaces: TArray<TWorkspacePlace>;
  const AQuery: string): TArray<TWorkspaceSymbol>;
var
  mQuery: string;
  mPlace: TWorkspacePlace;
  mCandidates: TList<TCandidate>;
  mCandidate: TCandidate;
  mRank: Integer;
begin
  Result := nil;
  mQuery := LowerCase(Trim(AQuery));
  if mQuery = '' then
  begin
    Exit;
  end;
  mCandidates := TList<TCandidate>.Create;
  try
    for mPlace in APlaces do
    begin
      mRank := TFuzzyMatch.Score(mPlace.Name, mQuery);
      if mRank = TFuzzyMatch.cNoMatch then
      begin
        Continue;
      end;
      mCandidate.Item := Default(TWorkspaceSymbol);
      mCandidate.Item.Symbol.Name := mPlace.Name;
      mCandidate.Item.Symbol.Range := mPlace.Range;
      mCandidate.Item.Symbol.SelectionRange := mPlace.Range;
      mCandidate.Item.UnitName := ChangeFileExt(ExtractFileName(mPlace.FileName), '');
      mCandidate.Item.FileName := mPlace.FileName;
      mCandidate.Item.Place := True;
      mCandidate.Rank := -mRank;
      mCandidates.Add(mCandidate);
    end;
    mCandidates.Sort(TComparer<TCandidate>.Construct(
      function(const A, B: TCandidate): Integer
      begin
        Result := A.Rank - B.Rank;
        if Result = 0 then
        begin
          Result := CompareText(A.Item.Symbol.Name, B.Item.Symbol.Name);
        end;
      end));
    for mCandidate in mCandidates do
    begin
      Result := Result + [mCandidate.Item];
    end;
  finally
    mCandidates.Free;
  end;
end;

/// <summary>Treffer für ANames.Entries[AEntry] mit der Güte ARank.</summary>
function LibraryCandidate(const ANames: TLibraryNames; const AEntry: TLibraryNameEntry; ARank: Integer): TCandidate;
var
  mName: TLibraryName;
  mSymbol: TIndexSymbol;
begin
  mName := ANames.Units[AEntry.UnitPos].Names[AEntry.NamePos];
  mSymbol := Default(TIndexSymbol);
  mSymbol.Name := mName.Name;
  mSymbol.Kind := mName.Kind;
  // Die Spalte steht nicht im Namensindex.
  mSymbol.SelectionRange.StartPos.Line := mName.Line;
  mSymbol.SelectionRange.EndPos.Line := mName.Line;
  mSymbol.Range := mSymbol.SelectionRange;
  Result := NewCandidate(ANames.Units[AEntry.UnitPos].UnitName, ANames.Units[AEntry.UnitPos].FileName, mSymbol, ARank);
  Result.Item.Library_ := True;
end;

/// <summary>Alle Treffer für AQuery (klein geschrieben) unter ANames, deren Unit nicht in AIndex steht, an ACandidates
/// anhängen.</summary>
procedure AddLibraryCandidates(ACandidates: TList<TCandidate>; ASeen: TDictionary<string, Boolean>;
  const AIndex: ISymbolIndex; const ANames: TLibraryNames; const AQuery: string;
  const ACancellation: IJsonRpcCancellationToken);
var
  mEntry: TLibraryNameEntry;
  mCandidate: TCandidate;
  mUnit: TUnitIndex;
  mMask: UInt64;
  mRank, mUnitPos: Integer;
  mIndexed: Boolean;
begin
  mMask := TImportNameIndex.MaskOf(AQuery);
  mUnitPos := -1;
  mIndexed := False;
  for mEntry in ANames.Entries do
  begin
    if mEntry.UnitPos <> mUnitPos then
    begin
      mUnitPos := mEntry.UnitPos;
      mIndexed := AIndex.FindUnit(ANames.Units[mUnitPos].UnitName, mUnit);
      if ACancellation <> nil then
      begin
        ACancellation.ThrowIfCancellationRequested;
      end;
    end;
    if mIndexed or not TImportNameIndex.MayMatch(mEntry.Mask, mMask) then
    begin
      Continue;
    end;
    mRank := TFuzzyMatch.Score(ANames.Units[mUnitPos].Names[mEntry.NamePos].Name, AQuery);
    if mRank <> TFuzzyMatch.cNoMatch then
    begin
      mCandidate := LibraryCandidate(ANames, mEntry, mRank);
      if not IsRepeat(ASeen, mCandidate.Item.FileName, mCandidate.Item.Symbol) then
      begin
        ACandidates.Add(mCandidate);
      end;
    end;
  end;
end;

class function TLspWorkspaceSymbols.SearchLibrary(const AIndex: ISymbolIndex; const ANames: TLibraryNames;
  const AQuery: string; AMax: Integer; const ACancellation: IJsonRpcCancellationToken): TArray<TWorkspaceSymbol>;
var
  mQuery: string;
  mCandidates: TList<TCandidate>;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mQuery := LowerCase(Trim(AQuery));
  if (Length(mQuery) < cMinLibraryQuery) or TSignaturePattern.IsPattern(mQuery) then
  begin
    Exit;
  end;
  mCandidates := TList<TCandidate>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    AddLibraryCandidates(mCandidates, mSeen, AIndex, ANames, mQuery, ACancellation);
    Result := BestOf(mCandidates, AMax);
  finally
    mSeen.Free;
    mCandidates.Free;
  end;
end;

class function TLspWorkspaceSymbols.LspKind(AKind: TIndexSymbolKind): Integer;
begin
  case AKind of
    TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.HelperType,
    TIndexSymbolKind.TypeAlias:
      Result := 5;
    TIndexSymbolKind.RecordType:
      Result := 23;
    TIndexSymbolKind.InterfaceType:
      Result := 11;
    TIndexSymbolKind.EnumType:
      Result := 10;
    TIndexSymbolKind.EnumMember:
      Result := 22;
    TIndexSymbolKind.Constant:
      Result := 14;
    TIndexSymbolKind.Variable:
      Result := 13;
    TIndexSymbolKind.Field:
      Result := 8;
    TIndexSymbolKind.Property_:
      Result := 7;
    TIndexSymbolKind.Method:
      Result := 6;
    TIndexSymbolKind.Constructor_:
      Result := 9;
  else
    Result := 12;
  end;
end;

class function TLspWorkspaceSymbols.ToJson(const ASymbols: TArray<TWorkspaceSymbol>): TJSONArray;
var
  mItem: TWorkspaceSymbol;
  mInfo, mLocation: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mItem in ASymbols do
  begin
    mInfo := TJSONObject.Create;
    mInfo.AddPair('name', mItem.Symbol.Name);
    if mItem.Place then
    begin
      mInfo.AddPair('kind', TJSONNumber.Create(cPlaceKind));
    end
    else
    begin
      mInfo.AddPair('kind', TJSONNumber.Create(LspKind(mItem.Symbol.Kind)));
    end;
    if mItem.Symbol.Container <> '' then
    begin
      mInfo.AddPair('containerName', mItem.UnitName + '.' + mItem.Symbol.Container);
    end
    else
    begin
      mInfo.AddPair('containerName', mItem.UnitName);
    end;
    mLocation := TJSONObject.Create;
    mLocation.AddPair('uri', TDocumentUris.FromPath(mItem.FileName));
    mLocation.AddPair('range', TLspPositions.RangeToJson(mItem.Symbol.SelectionRange));
    mInfo.AddPair('location', mLocation);
    if mItem.Library_ then
    begin
      mInfo.AddPair('atlasLibrary', TJSONBool.Create(True));
    end;
    Result.AddElement(mInfo);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.WorkspaceSymbols', cTexts);

end.
