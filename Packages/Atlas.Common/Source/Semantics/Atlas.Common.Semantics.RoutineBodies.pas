/// <summary>Rümpfe der Routinen für Analysen über Aufrufebenen und ein threadsicherer Cache ihrer Befunde.</summary>
/// <remarks>
/// Rümpfe der Routinen für die Analysen über Aufrufebenen hinweg: „Kann auslösen“ (#2598) und Wirkungen (#3928).
/// - TRoutineBodies liest und parst je Lauf jede Datei einmal und liefert den Rumpf einer Routine samt Schlüssel.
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
    /// <summary>Anweisungsteil (Block) des Rumpfs von ASymbol und sein Baum; nil ohne Rumpf.</summary>
    function BlockOf(const ASymbol: TResolvedSymbol; out ATree: TSyntaxTree): TSyntaxNode;
    /// <summary>Datei und Stelle des Namens: „C:\P\A.PAS|12:10“.</summary>
    class function RoutineKey(const ASymbol: TResolvedSymbol): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Cache,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Text.Locked;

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
  mKey := UpperCase(AFileName);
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
  if FTrees.TryGetValue(UpperCase(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if TextOf(AFileName, mText) then
  begin
    Result := TSyntaxTreeCache.Parse(mText);
    FTrees.Add(UpperCase(AFileName), Result);
  end;
end;

class function TRoutineBodies.RoutineKey(const ASymbol: TResolvedSymbol): string;
begin
  Result := UpperCase(ASymbol.FileName) + '|' + IntToStr(ASymbol.SelectionRange.StartPos.Line) + ':' +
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
  AKey := RoutineKey(ASymbol) + '|' + FHashes[UpperCase(ASymbol.FileName)] + '|' + IntToStr(mGeneration);
end;

function TRoutineBodies.BlockOf(const ASymbol: TResolvedSymbol; out ATree: TSyntaxTree): TSyntaxNode;
var
  mBody: TSyntaxNode;
begin
  Result := nil;
  ATree := TreeOf(ASymbol.FileName);
  if ATree = nil then
  begin
    Exit;
  end;
  mBody := THierarchies.BodyOf(ATree, THierarchies.ItemOfResolved(ASymbol));
  if mBody <> nil then
  begin
    Result := mBody.FindChild(TSyntaxKind.Block);
  end;
end;

end.
