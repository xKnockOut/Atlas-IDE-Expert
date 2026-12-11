unit Rules.Builtin.PublicMembers.Files;

// Welche Dateien des Suchbereichs muss unused-public-member für ein Symbol ansehen, und welche Syntaxbäume hat sie
// schon? Gemessen (08.12.2026, 150 Units, kalter Lauf): Die Regel fragte für jedes öffentliche Symbol jede Datei
// des Projekts einzeln, ob der Name darin vorkommt, und parste jede Datei mit Treffer für jedes Symbol neu. Beides
// zusammen war fast die ganze Laufzeit der Regel.
//
// Der Wortindex des Index (ISymbolIndex.UsageFiles) nennt die Dateien mit dem Namen direkt. Dateien, über die er
// nichts sagt (nicht im Index, ohne gezählte Verwendungen, mit Include-Dateien), bleiben immer Kandidaten; der
// Aufrufer prüft jeden Kandidaten weiter wie bisher. Die Bäume hält TPublicMemberTrees für einen Lauf, höchstens
// cMaxTrees Stück (zuletzt gebrauchte bleiben).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  TPublicMemberFiles = class
  private
    FIndex: ISymbolIndex;
    FFiles: TArray<string>;
    // AnsiUpperCase(Datei) → Platz in FFiles; nil, bis die erste Anfrage kommt.
    FByKey: TDictionary<string, Integer>;
    // Plätze der Dateien, über die der Wortindex nichts sagt.
    FUncertain: TArray<Integer>;
    procedure Prepare;
    procedure AddFilesOf(const AName: string; ASeen: TDictionary<Integer, Boolean>);
  public
    /// <summary>AIndex nil: Candidates sagt immer False (alle Dateien ansehen).</summary>
    constructor Create(const AIndex: ISymbolIndex; const AFiles: TArray<string>);
    destructor Destroy; override;
    /// <summary>Plätze (aufsteigend) der Dateien in AFiles, in denen einer der Namen ANames stehen kann. False:
    /// Der Wortindex kann es nicht sagen (kein Index, Name wird nicht gezählt); dann alle Dateien ansehen.
    /// </summary>
    function Candidates(const ANames: TArray<string>; out AIndexes: TArray<Integer>): Boolean;
  end;

  TPublicMemberTrees = class
  public const
    cMaxTrees = 32;
  private
    FTrees: TObjectDictionary<string, TSyntaxTree>;
    // Schlüssel in der Reihenfolge des letzten Gebrauchs, ältester zuerst.
    FOrder: TList<string>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Syntaxbaum zu AText der Datei AFile, je Lauf einmal geparst; gehört dieser Liste.</summary>
    function Get(const AFile, AText: string): TSyntaxTree;
    function Count: Integer;
  end;

implementation

uses
  Atlas.Common.Index.Usages,
  Atlas.Common.Pascal.TreeCache;

{ TPublicMemberFiles }

constructor TPublicMemberFiles.Create(const AIndex: ISymbolIndex; const AFiles: TArray<string>);
begin
  inherited Create;
  FIndex := AIndex;
  FFiles := AFiles;
end;

destructor TPublicMemberFiles.Destroy;
begin
  FByKey.Free;
  inherited;
end;

procedure TPublicMemberFiles.Prepare;
var
  mPlace: Integer;
  mUnit: TUnitIndex;
  mKey: string;
begin
  FreeAndNil(FByKey);
  FByKey := TDictionary<string, Integer>.Create(Length(FFiles));
  FUncertain := nil;
  for mPlace := 0 to High(FFiles) do
  begin
    mKey := AnsiUpperCase(FFiles[mPlace]);
    if not FByKey.ContainsKey(mKey) then
    begin
      FByKey.Add(mKey, mPlace);
    end;
    // Bezeichner aus Include-Dateien stehen nicht in den Verwendungen der Unit.
    if not FIndex.UsagesCounted(FFiles[mPlace]) or not FIndex.FindFile(FFiles[mPlace], mUnit) or
      (mUnit.Includes <> nil) then
    begin
      FUncertain := FUncertain + [mPlace];
    end;
  end;
end;

procedure TPublicMemberFiles.AddFilesOf(const AName: string; ASeen: TDictionary<Integer, Boolean>);
var
  mFile: string;
  mPlace: Integer;
begin
  for mFile in FIndex.UsageFiles(AName) do
  begin
    if FByKey.TryGetValue(mFile, mPlace) then
    begin
      ASeen.AddOrSetValue(mPlace, True);
    end;
  end;
end;

function TPublicMemberFiles.Candidates(const ANames: TArray<string>; out AIndexes: TArray<Integer>): Boolean;
var
  mName: string;
  mSeen: TDictionary<Integer, Boolean>;
  mPlace: Integer;
begin
  AIndexes := nil;
  if FIndex = nil then
  begin
    Exit(False);
  end;
  for mName in ANames do
  begin
    if (mName <> '') and not TIndexUsages.Counted(mName) then
    begin
      Exit(False);
    end;
  end;
  if FByKey = nil then
  begin
    Prepare;
  end;
  mSeen := TDictionary<Integer, Boolean>.Create;
  try
    for mPlace in FUncertain do
    begin
      mSeen.AddOrSetValue(mPlace, True);
    end;
    for mName in ANames do
    begin
      if mName <> '' then
      begin
        AddFilesOf(mName, mSeen);
      end;
    end;
    AIndexes := mSeen.Keys.ToArray;
  finally
    mSeen.Free;
  end;
  TArray.Sort<Integer>(AIndexes);
  Result := True;
end;

{ TPublicMemberTrees }

constructor TPublicMemberTrees.Create;
begin
  inherited Create;
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues], cMaxTrees + 1);
  FOrder := TList<string>.Create;
end;

destructor TPublicMemberTrees.Destroy;
begin
  FOrder.Free;
  FTrees.Free;
  inherited;
end;

function TPublicMemberTrees.Get(const AFile, AText: string): TSyntaxTree;
var
  mKey: string;
begin
  mKey := AnsiUpperCase(AFile);
  if FTrees.TryGetValue(mKey, Result) then
  begin
    FOrder.Remove(mKey);
    FOrder.Add(mKey);
    Exit;
  end;
  if FTrees.Count >= cMaxTrees then
  begin
    FTrees.Remove(FOrder[0]);
    FOrder.Delete(0);
  end;
  Result := TSyntaxTreeCache.Parse(AText);
  FTrees.Add(mKey, Result);
  FOrder.Add(mKey);
end;

function TPublicMemberTrees.Count: Integer;
begin
  Result := FTrees.Count;
end;

end.
