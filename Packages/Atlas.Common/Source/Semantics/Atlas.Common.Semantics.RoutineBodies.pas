/// <summary>Rümpfe der Routinen für Analysen über Aufrufebenen und ein threadsicherer Cache ihrer Befunde.</summary>
/// <remarks>
/// Rümpfe der Routinen für die Analysen über Aufrufebenen hinweg: „Kann auslösen“ (#2598) und Wirkungen (#3928).
/// - TRoutineBodies liest und parst je Lauf jede Datei einmal und liefert den Rumpf einer Routine samt Schlüssel.
///   Welcher Rumpf gilt, entscheiden die Stelle des Namens und die Parametertypen (Überladungen, gleichnamige lokale
///   Routinen), nicht der Name allein.
/// - TFactCache hält, was eine Analyse je Rumpf gefunden hat, über Hover-Anfragen hinweg, threadsicher. Der
///   Schlüssel (KeyOf) enthält Datei, Routine, Prüfsumme des Dateiinhalts und Indexstand; ein veralteter Eintrag
///   wird also nicht mehr gefragt. Ab cMaxEntries wird geleert.</remarks>
unit Atlas.Common.Semantics.RoutineBodies;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver;

type
  /// <summary>Werte vom Typ T nach Schlüssel, threadsicher.</summary>
  TFactCache<T> = class
  public const
    cMaxEntries = 4096;
    /// <summary>Anfangsgröße des Wörterbuchs (Rümpfe eines Hovers).</summary>
    cInitialCapacity = 64;
  private
    FLock: TObject;
    FFacts: TDictionary<string, T>;
  public
    /// <summary>Leerer, threadsicherer Cache.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>False und Default(T), wenn der Schlüssel fehlt.</summary>
    function TryGet(const AKey: string; out AFacts: T): Boolean;
    /// <summary>Merkt AFacts unter AKey; ist der Cache voll, wird er vorher geleert. Threadsicher.</summary>
    procedure Put(const AKey: string; const AFacts: T);
    /// <summary>Zahl der gemerkten Einträge; threadsicher.</summary>
    function Count: Integer;
  end;

  /// <summary>Texte, Bäume und Rümpfe eines Laufs; gibt die Bäume mit sich frei.</summary>
  TRoutineBodies = class
  private
    FReadText: TDocumentReadText;
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FHashes: TDictionary<string, string>;
    FTrees: TObjectDictionary<string, TSyntaxTree>;
  public
    /// <summary>AReadText und AIndex dürfen nil sein: ohne Leser keine Rümpfe, ohne Index Stand 0.</summary>
    constructor Create(const AReadText: TDocumentReadText; const AIndex: ISymbolIndex);
    destructor Destroy; override;
    /// <summary>Text der Datei, je Lauf einmal gelesen; False, wenn sie sich nicht lesen lässt.</summary>
    function TextOf(const AFileName: string; out AText: string): Boolean;
    /// <summary>Baum der Datei, je Lauf einmal geparst; nil, wenn sie sich nicht lesen lässt.</summary>
    function TreeOf(const AFileName: string): TSyntaxTree;
    /// <summary>Schlüssel für TFactCache: RoutineKey, Prüfsumme des Dateiinhalts, Indexstand; False ohne Text.
    /// </summary>
    function KeyOf(const ASymbol: TResolvedSymbol; out AKey: string): Boolean;
    /// <summary>Anweisungsteil (Block) des Rumpfs von ASymbol und sein Baum: der Rumpf an der Stelle des Symbols,
    /// zu einer Deklaration der gleichnamige mit denselben Parametertypen. Der Name allein genügt nur bei einem
    /// einzigen Kandidaten (die Implementierung darf ihre Parameterliste weglassen). nil ohne Rumpf und wenn mehrere
    /// in Frage kommen.</summary>
    function BlockOf(const ASymbol: TResolvedSymbol; out ATree: TSyntaxTree): TSyntaxNode;
    /// <summary>Datei und Stelle des Namens: „C:\P\A.PAS|12:10“.</summary>
    class function RoutineKey(const ASymbol: TResolvedSymbol): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Cache,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Arrays,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys;

constructor TFactCache<T>.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FFacts := TDictionary<string, T>.Create(cInitialCapacity);
end;

destructor TFactCache<T>.Destroy;
begin
  FFacts.Free;
  FLock.Free;
  inherited Destroy;
end;

function TFactCache<T>.TryGet(const AKey: string; out AFacts: T): Boolean;
var
  mFacts: T;
begin
  TMonitor.Enter(FLock);
  try
    Result := FFacts.TryGetValue(AKey, mFacts);
  finally
    TMonitor.Exit(FLock);
  end;
  AFacts := Default(T);
  if Result then
  begin
    AFacts := mFacts;
  end;
end;

procedure TFactCache<T>.Put(const AKey: string; const AFacts: T);
begin
  TMonitor.Enter(FLock);
  try
    if FFacts.Count >= cMaxEntries then
    begin
      FFacts.Clear;
    end;
    FFacts.AddOrSetValue(AKey, AFacts);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TFactCache<T>.Count: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Result := FFacts.Count;
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TRoutineBodies }

constructor TRoutineBodies.Create(const AReadText: TDocumentReadText; const AIndex: ISymbolIndex);
begin
  inherited Create;
  FReadText := AReadText;
  FIndex := AIndex;
  FTexts := TDictionary<string, string>.Create;
  FHashes := TDictionary<string, string>.Create;
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues]);
end;

destructor TRoutineBodies.Destroy;
begin
  FTrees.Free;
  FHashes.Free;
  FTexts.Free;
  inherited Destroy;
end;

function TRoutineBodies.TextOf(const AFileName: string; out AText: string): Boolean;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FTexts.TryGetValue(mKey, AText) then
  begin
    Exit(True);
  end;
  AText := '';
  Result := (AFileName <> '') and Assigned(FReadText) and FReadText(AFileName, AText);
  if Result then
  begin
    FTexts.Add(mKey, AText);
    FHashes.Add(mKey, TIndexCache.HashOf(AText));
  end;
end;

function TRoutineBodies.TreeOf(const AFileName: string): TSyntaxTree;
var
  mText: string;
begin
  if FTrees.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if TextOf(AFileName, mText) then
  begin
    Result := TSyntaxTreeCache.Parse(mText);
    FTrees.Add(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

class function TRoutineBodies.RoutineKey(const ASymbol: TResolvedSymbol): string;
begin
  Result := TPathKeys.KeyOf(ASymbol.FileName) + '|' + IntToStr(ASymbol.SelectionRange.StartPos.Line) + ':' +
    IntToStr(ASymbol.SelectionRange.StartPos.Character);
end;

function TRoutineBodies.KeyOf(const ASymbol: TResolvedSymbol; out AKey: string): Boolean;
var
  mText: string;
  mGeneration: Int64;
begin
  AKey := '';
  Result := TextOf(ASymbol.FileName, mText);
  if not Result then
  begin
    Exit;
  end;
  mGeneration := 0;
  if FIndex <> nil then
  begin
    mGeneration := FIndex.Generation;
  end;
  AKey := RoutineKey(ASymbol) + '|' + FHashes[TPathKeys.KeyOf(ASymbol.FileName)] + '|' + IntToStr(mGeneration);
end;

const
  /// <summary>Knoten, in denen lokale Routinen stehen.</summary>
  cScopeKinds = [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod];

/// <summary>Routine im Baum, in deren Kopf der Name von ASymbol an seiner Stelle steht (mit oder ohne Rumpf); nil bei
/// Methodenköpfen in einem Typ und wenn dort ein anderer Name steht.</summary>
function RoutineNodeAt(ATree: TSyntaxTree; const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mToken, mOffset: Integer;
  mHeader: TSyntaxNode;
begin
  Result := nil;
  mToken := ATree.IdentifierAt(ASymbol.SelectionRange.StartPos);
  if (mToken < 0) or not SameText(ATree.Tokens[mToken].Text.TrimLeft(['&']), ASymbol.Name) then
  begin
    Exit;
  end;
  mOffset := ATree.Tokens[mToken].Offset;
  Result := ATree.InnermostAt(mOffset);
  while (Result <> nil) and (Result.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    Result := Result.Parent;
  end;
  if Result <> nil then
  begin
    mHeader := Result.FindChild(TSyntaxKind.RoutineHeader);
    if (mHeader = nil) or (mOffset < mHeader.StartOffset) or (mOffset >= mHeader.EndOffset) then
    begin
      Result := nil;
    end;
  end;
end;

/// <summary>Routinen mit Rumpf namens AQualified („TFoo.Bar“, „Bar“): neben ADeclared, wenn das eine lokale Routine
/// ist, sonst auf der Ebene der Unit. ADeclared darf nil sein; lokale Routinen anderer Routinen zählen nicht.
/// </summary>
function BodiesNamed(ATree: TSyntaxTree; ADeclared: TSyntaxNode; const AQualified: string): TArray<TSyntaxNode>;
var
  mRoot: TSyntaxNode;
  mFound: TArray<TSyntaxNode>;
  mName: string;
begin
  mRoot := ATree.Root;
  if (ADeclared <> nil) and (ADeclared.Parent.Kind in cScopeKinds) then
  begin
    mRoot := ADeclared.Parent;
  end;
  mFound := nil;
  mName := AQualified;
  mRoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode = mRoot) or not (ANode.Kind in cScopeKinds);
      if (ANode <> mRoot) and (ANode.Kind = TSyntaxKind.RoutineDecl) and SameText(ANode.Name, mName) and
        (ANode.FindChild(TSyntaxKind.Block) <> nil) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  Result := mFound;
end;

/// <summary>Der Rumpf aus ABodies zu ASymbol: der erste mit denselben Parametertypen, sonst der einzige; nil ohne.
/// </summary>
function MatchingBody(const ABodies: TArray<TSyntaxNode>; const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mBody: TSyntaxNode;
  mMinArgs, mMaxArgs: Integer;
  mTypes: TArray<string>;
begin
  for mBody in ABodies do
  begin
    TIndexExtractor.ParamInfo(mBody, mMinArgs, mMaxArgs, mTypes);
    if TTextArrays.SameTexts(mTypes, ASymbol.ParamTypes) then
    begin
      Exit(mBody);
    end;
  end;
  Result := nil;
  if Length(ABodies) = 1 then
  begin
    Result := ABodies[0];
  end;
end;

function TRoutineBodies.BlockOf(const ASymbol: TResolvedSymbol; out ATree: TSyntaxTree): TSyntaxNode;
var
  mRoutine: TSyntaxNode;
begin
  Result := nil;
  ATree := TreeOf(ASymbol.FileName);
  if ATree = nil then
  begin
    Exit;
  end;
  mRoutine := RoutineNodeAt(ATree, ASymbol);
  if mRoutine <> nil then
  begin
    Result := mRoutine.FindChild(TSyntaxKind.Block);
  end;
  if Result = nil then
  begin
    mRoutine := MatchingBody(BodiesNamed(ATree, mRoutine, ASymbol.QualifiedName), ASymbol);
    if mRoutine <> nil then
    begin
      Result := mRoutine.FindChild(TSyntaxKind.Block);
    end;
  end;
end;

end.
