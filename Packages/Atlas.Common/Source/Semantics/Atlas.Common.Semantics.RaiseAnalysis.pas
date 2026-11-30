unit Atlas.Common.Semantics.RaiseAnalysis;

// „Kann auslösen“ (#2598): welche Exceptions eine Routine auslösen kann, auch über mehrere Aufrufebenen.
// - Je Rumpf: raise EFoo.Create… (Klasse über TExitPoints.RaisedClassOf) und jeder Aufruf, genau aufgelöst über
//   TNameResolver (eine Namenssuche fände für „Create“ über 2000 Routinen); dazu die except-Teile um jede Stelle.
//   Ein except fängt, was seine Handler nennen (Vorfahren über den Index), ein bloßes except bzw. ein else-Teil
//   alles; wer im Handler mit „raise;“ bzw. „raise E“ weiterreicht, fängt nicht.
// - Aufgerufene Routinen mit Quelltext werden in der Breite bis ASource.Depth verfolgt (der erste Weg ist der
//   kürzeste); Routinen der Bibliothek liefern ihre XMLDoc (über ASource.Docs) und die bekannten Fälle der RTL
//   (TKnownRaises). Aufrufe über virtual bzw. ein Interface und Methodenzeiger werden nicht geraten, sondern
//   gezählt; Konstruktoren gelten als statisch gebunden.
// - Grenzen: MaxRoutines Rümpfe und TimeLimitMs je Lauf; danach Truncated. Was je Rumpf gefunden wurde, hält
//   TRaiseCache je Routine, Dateiinhalt und Indexstand, so dass der nächste Hover weiterkommt.
// - Nicht erfasst: Funktionsaufrufe ohne Klammern in Ausdrücken (X := GetValue), raise mit einer Variablen.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RaisedExceptions;

type
  /// <summary>Klassen aus &lt;exception cref&gt; der Routine ASymbol; nil ohne.</summary>
  TRaiseDocLookup = reference to function(const ASymbol: TResolvedSymbol): TArray<string>;

  /// <summary>Ein except-Teil um eine Stelle: was er fängt und nicht weiterreicht.</summary>
  TRaiseCatchLayer = record
    All: Boolean;
    /// <summary>Klassen der Handler ohne Unit.</summary>
    Classes: TArray<string>;
  end;

  TRaiseCatchLayers = TArray<TRaiseCatchLayer>;

  /// <summary>raise in einem Rumpf.</summary>
  TRaiseStatementFact = record
    ClassName: string;
    Line: Integer;
    Layers: TRaiseCatchLayers;
  end;

  /// <summary>Aufruf in einem Rumpf.</summary>
  TRaiseCallFact = record
    Callee: TResolvedSymbol;
    /// <summary>„TFileStream.Create“ bzw. „ReadText“.</summary>
    Display: string;
    Line: Integer;
    Layers: TRaiseCatchLayers;
    /// <summary>Routine einer Bibliothek bzw. ohne Quelltext: nicht verfolgen.</summary>
    Library_: Boolean;
    /// <summary>Aufruf über virtual bzw. ein Interface: nicht verfolgen.</summary>
    Dispatched: Boolean;
  end;

  /// <summary>Was ein Rumpf selbst auslöst und aufruft.</summary>
  TRaiseRoutineFacts = record
    /// <summary>False, wenn kein Rumpf gefunden wurde.</summary>
    Found: Boolean;
    Raises: TArray<TRaiseStatementFact>;
    Calls: TArray<TRaiseCallFact>;
    Pointers: Integer;
  end;

  /// <summary>Zwischenspeicher der Rümpfe über Läufe hinweg, threadsicher. Der Schlüssel enthält Datei, Routine,
  /// Prüfsumme des Dateiinhalts und Indexstand; ab cMaxEntries wird geleert.</summary>
  TRaiseCache = class
  public const
    cMaxEntries = 4096;
  private
    FLock: TObject;
    FFacts: TDictionary<string, TRaiseRoutineFacts>;
  public
    constructor Create;
    destructor Destroy; override;
    function TryGet(const AKey: string; out AFacts: TRaiseRoutineFacts): Boolean;
    procedure Put(const AKey: string; const AFacts: TRaiseRoutineFacts);
    function Count: Integer;
  end;

  TRaiseSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>Darf nil sein.</summary>
    Docs: TRaiseDocLookup;
    /// <summary>Darf nil sein: dann nur innerhalb des Laufs.</summary>
    Cache: TRaiseCache;
    Depth: Integer;
    MaxRoutines: Integer;
    TimeLimitMs: Integer;
    /// <summary>Mit den Grenzen aus TRaiseAnalysis; ADepth wird auf cMinDepth..cMaxDepth begrenzt.</summary>
    class function Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
      const ADocs: TRaiseDocLookup; ACache: TRaiseCache; ADepth: Integer): TRaiseSource; static;
  end;

  TRaiseAnalysis = class
  public const
    cDefaultDepth = 3;
    cMinDepth = 1;
    cMaxDepth = 5;
    cMaxRoutines = 250;
    cTimeLimitMs = 300;
  public
    /// <summary>Was die Routine ARoutine (Deklaration oder Rumpf) auslösen kann.</summary>
    class function Collect(const ASource: TRaiseSource; const ARoutine: TResolvedSymbol): TRaisedExceptions; static;
  end;

implementation

uses
  System.Math,
  System.Diagnostics,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Cache,
  Atlas.Common.Semantics.ExitPoints,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.KnownRaises,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Text.Locked,
  Atlas.Text.Names;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cPointerKinds = [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_];
  cNestedKinds = [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod];
  cMaxChain = 32;

{ TRaiseCache }

constructor TRaiseCache.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FFacts := TDictionary<string, TRaiseRoutineFacts>.Create(64);
end;

destructor TRaiseCache.Destroy;
begin
  FFacts.Free;
  FLock.Free;
  inherited Destroy;
end;

function TRaiseCache.TryGet(const AKey: string; out AFacts: TRaiseRoutineFacts): Boolean;
var
  mFacts: TRaiseRoutineFacts;
begin
  TMonitor.Enter(FLock);
  try
    Result := FFacts.TryGetValue(AKey, mFacts);
  finally
    TMonitor.Exit(FLock);
  end;
  AFacts := Default(TRaiseRoutineFacts);
  if Result then
  begin
    AFacts := mFacts;
  end;
end;

procedure TRaiseCache.Put(const AKey: string; const AFacts: TRaiseRoutineFacts);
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

function TRaiseCache.Count: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Result := FFacts.Count;
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TRaiseSource }

class function TRaiseSource.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const ADocs: TRaiseDocLookup; ACache: TRaiseCache;
  ADepth: Integer): TRaiseSource;
begin
  Result := Default(TRaiseSource);
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.ReadText := AReadText;
  Result.Docs := ADocs;
  Result.Cache := ACache;
  Result.Depth := EnsureRange(ADepth, TRaiseAnalysis.cMinDepth, TRaiseAnalysis.cMaxDepth);
  Result.MaxRoutines := TRaiseAnalysis.cMaxRoutines;
  Result.TimeLimitMs := TRaiseAnalysis.cTimeLimitMs;
end;

{ Rümpfe }

/// <summary>Enthält ANode (ohne verschachtelte Routinen) ein raise, das weiterreicht: „raise;“ bzw. „raise
/// AVariable“?</summary>
function PassesOn(ANode: TSyntaxNode; const AVariable: string): Boolean;
var
  mRoot: TSyntaxNode;
  mFound: Boolean;
  mVariable: string;
begin
  mRoot := ANode;
  mFound := False;
  mVariable := AVariable;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if mFound or ((AChild <> mRoot) and (AChild.Kind in cNestedKinds)) then
      begin
        Exit(False);
      end;
      if AChild.Kind = TSyntaxKind.RaiseStatement then
      begin
        mFound := (AChild.ChildCount = 0) or ((mVariable <> '') and (AChild[0].Kind = TSyntaxKind.Identifier) and
          SameText(AChild[0].Name, mVariable));
      end;
      Result := not mFound;
    end);
  Result := mFound;
end;

function HandlerClass(AHandler: TSyntaxNode): string;
var
  mType: TSyntaxNode;
begin
  Result := '';
  mType := AHandler.FindChild(TSyntaxKind.TypeReference);
  if mType <> nil then
  begin
    Result := TTextNames.BareTypeName(mType.Name);
  end;
end;

/// <summary>Was das except AExcept fängt und nicht weiterreicht.</summary>
function LayerOf(AExcept: TSyntaxNode): TRaiseCatchLayer;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mHandlers, mElsePassesOn, mHasElse: Boolean;
begin
  Result := Default(TRaiseCatchLayer);
  mHandlers := False;
  mHasElse := False;
  mElsePassesOn := False;
  for mIndex := 0 to AExcept.ChildCount - 1 do
  begin
    mChild := AExcept[mIndex];
    if mChild.Kind = TSyntaxKind.ExceptionHandler then
    begin
      mHandlers := True;
      if not PassesOn(mChild, mChild.Name) then
      begin
        Result.Classes := Result.Classes + [HandlerClass(mChild)];
      end;
    end
    else
    begin
      mHasElse := True;
      mElsePassesOn := mElsePassesOn or PassesOn(mChild, '');
    end;
  end;
  // Bloßes except bzw. else-Teil: fängt alles, was er nicht weiterreicht.
  Result.All := (not mHandlers or mHasElse) and not mElsePassesOn;
end;

type
  /// <summary>Durchgang durch einen Rumpf.</summary>
  TFactScan = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    FileName: string;
    Facts: TRaiseRoutineFacts;
    procedure Visit(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
    procedure VisitNode(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
    procedure VisitTry(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
    procedure AddRaise(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
    function NamePosition(ACallee: TSyntaxNode; out APosition: TTextPosition): Boolean;
    function IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
    procedure AddCall(ACallee: TSyntaxNode; AParens: Boolean; const ALayers: TRaiseCatchLayers);
  end;

procedure TFactScan.Visit(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    VisitNode(ANode[mIndex], ALayers);
  end;
end;

procedure TFactScan.VisitNode(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
begin
  case ANode.Kind of
    TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod:
      Exit;
    TSyntaxKind.TryStatement:
      begin
        VisitTry(ANode, ALayers);
        Exit;
      end;
    TSyntaxKind.RaiseStatement:
      AddRaise(ANode, ALayers);
    TSyntaxKind.Call:
      if ANode.ChildCount > 0 then
      begin
        AddCall(ANode[0], True, ALayers);
      end;
    TSyntaxKind.CallStatement:
      // Foo(1); steht als CallStatement über einem Call: der zählt beim Abstieg.
      if (ANode.ChildCount > 0) and (ANode[0].Kind <> TSyntaxKind.Call) then
      begin
        AddCall(ANode[0], False, ALayers);
      end;
  end;
  Visit(ANode, ALayers);
end;

procedure TFactScan.VisitTry(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
var
  mExcept, mChild: TSyntaxNode;
  mInner: TRaiseCatchLayers;
  mIndex: Integer;
begin
  mInner := ALayers;
  mExcept := ANode.FindChild(TSyntaxKind.ExceptBlock);
  if mExcept <> nil then
  begin
    mInner := ALayers + [LayerOf(mExcept)];
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    // Handler und finally laufen außerhalb des geschützten Teils.
    if mChild.Kind in [TSyntaxKind.ExceptBlock, TSyntaxKind.FinallyBlock] then
    begin
      Visit(mChild, ALayers);
    end
    else
    begin
      VisitNode(mChild, mInner);
    end;
  end;
end;

procedure TFactScan.AddRaise(ANode: TSyntaxNode; const ALayers: TRaiseCatchLayers);
var
  mFact: TRaiseStatementFact;
begin
  mFact.ClassName := TExitPoints.RaisedClassOf(ANode);
  if mFact.ClassName = '' then
  begin
    Exit;
  end;
  mFact.Line := ANode.StartPos.Line;
  mFact.Layers := ALayers;
  Facts.Raises := Facts.Raises + [mFact];
end;

function TFactScan.NamePosition(ACallee: TSyntaxNode; out APosition: TTextPosition): Boolean;
var
  mIndex: Integer;
  mToken: TPascalToken;
begin
  APosition := ACallee.StartPos;
  if ACallee.Kind = TSyntaxKind.Identifier then
  begin
    Exit(True);
  end;
  Result := False;
  if ACallee.Kind <> TSyntaxKind.MemberAccess then
  begin
    Exit;
  end;
  // A.B.Foo: das letzte Token Foo im Bereich des Ausdrucks.
  for mIndex := Tree.FirstTokenFrom(ACallee.StartOffset) to High(Tree.Tokens) do
  begin
    mToken := Tree.Tokens[mIndex];
    if mToken.Offset >= ACallee.EndOffset then
    begin
      Break;
    end;
    if (mToken.Kind = TPascalTokenKind.Identifier) and SameText(mToken.Text, ACallee.Name) then
    begin
      APosition := mToken.StartPos;
      Result := True;
    end;
  end;
end;

function TFactScan.IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
begin
  Result := (ASymbol.FileName = '') or (Resolver.DeclaringUnit(ASymbol, mUnit) and mUnit.Library_);
end;

procedure TFactScan.AddCall(ACallee: TSyntaxNode; AParens: Boolean; const ALayers: TRaiseCatchLayers);
var
  mPosition: TTextPosition;
  mResolved: TResolvedSymbol;
  mCall: TRaiseCallFact;
  mImplementations: Integer;
begin
  if (ACallee.Name = '') or not NamePosition(ACallee, mPosition) then
  begin
    Exit;
  end;
  mResolved := Resolver.Resolve(Tree, FileName, mPosition);
  if not (mResolved.Kind in [TResolvedKind.Symbol, TResolvedKind.Local]) then
  begin
    Exit;
  end;
  if not (mResolved.SymbolKind in cRoutineKinds) then
  begin
    // Variable, Feld oder Property mit Klammern: Methodenzeiger bzw. prozeduraler Typ.
    if AParens and (mResolved.SymbolKind in cPointerKinds) then
    begin
      Inc(Facts.Pointers);
    end;
    Exit;
  end;
  mCall.Callee := mResolved;
  mCall.Display := mResolved.Name;
  if mResolved.Container <> '' then
  begin
    mCall.Display := TTextNames.BareTypeName(mResolved.Container) + '.' + mResolved.Name;
  end;
  mCall.Line := ACallee.StartPos.Line;
  mCall.Layers := ALayers;
  mCall.Library_ := IsLibrary(mResolved);
  mCall.Dispatched := (mResolved.SymbolKind <> TIndexSymbolKind.Constructor_) and
    (THierarchies.DispatchOf(Index, mResolved, mImplementations) <> TReferenceReason.None);
  Facts.Calls := Facts.Calls + [mCall];
end;

type
  /// <summary>Ein Schritt der Breitensuche.</summary>
  TRaiseStep = record
    Symbol: TResolvedSymbol;
    Path: TArray<string>;
    Layers: TRaiseCatchLayers;
    Level: Integer;
    /// <summary>Aufrufstelle in der Routine davor; Line -1 beim Ziel.</summary>
    CallFile: string;
    CallLine: Integer;
  end;

  /// <summary>Ein Lauf von TRaiseAnalysis.Collect.</summary>
  TRaiseRun = class
  private
    FSource: TRaiseSource;
    FResult: TRaisedExceptions;
    FTexts: TDictionary<string, string>;
    FHashes: TDictionary<string, string>;
    FTrees: TDictionary<string, TSyntaxTree>;
    FChains: TDictionary<string, TArray<string>>;
    FFound: TDictionary<string, Boolean>;
    FVisited: TDictionary<string, Boolean>;
    FQueue: TList<TRaiseStep>;
    function TextOf(const AFileName: string; out AText: string): Boolean;
    function TreeOf(const AFileName: string): TSyntaxTree;
    function FactsKey(const ASymbol: TResolvedSymbol; const AText: string): string;
    function FactsOf(const ASymbol: TResolvedSymbol): TRaiseRoutineFacts;
    function ScanFacts(const ASymbol: TResolvedSymbol): TRaiseRoutineFacts;
    function ChainOf(const AClassName: string): TArray<string>;
    function Caught(const AClassName: string; const ALayers: TRaiseCatchLayers): Boolean;
    procedure Add(const AItem: TRaisedException; const ALayers: TRaiseCatchLayers);
    procedure AddLibrary(const AStep: TRaiseStep);
    procedure AddDocs(const AStep: TRaiseStep);
    procedure AddCalls(const AStep: TRaiseStep; const AFacts: TRaiseRoutineFacts);
    procedure Process(const AStep: TRaiseStep);
  public
    constructor Create(const ASource: TRaiseSource);
    destructor Destroy; override;
    function Run(const ARoutine: TResolvedSymbol): TRaisedExceptions;
  end;

constructor TRaiseRun.Create(const ASource: TRaiseSource);
begin
  inherited Create;
  FSource := ASource;
  FTexts := TDictionary<string, string>.Create;
  FHashes := TDictionary<string, string>.Create;
  FTrees := TDictionary<string, TSyntaxTree>.Create;
  FChains := TDictionary<string, TArray<string>>.Create;
  FFound := TDictionary<string, Boolean>.Create;
  FVisited := TDictionary<string, Boolean>.Create;
  FQueue := TList<TRaiseStep>.Create;
end;

destructor TRaiseRun.Destroy;
var
  mTree: TSyntaxTree;
begin
  for mTree in FTrees.Values do
  begin
    mTree.Free;
  end;
  FQueue.Free;
  FVisited.Free;
  FFound.Free;
  FChains.Free;
  FTrees.Free;
  FHashes.Free;
  FTexts.Free;
  inherited Destroy;
end;

function TRaiseRun.TextOf(const AFileName: string; out AText: string): Boolean;
var
  mKey: string;
begin
  mKey := UpperCase(AFileName);
  if FTexts.TryGetValue(mKey, AText) then
  begin
    Exit(True);
  end;
  AText := '';
  Result := (AFileName <> '') and Assigned(FSource.ReadText) and FSource.ReadText(AFileName, AText);
  if Result then
  begin
    FTexts.Add(mKey, AText);
    FHashes.Add(mKey, TIndexCache.HashOf(AText));
  end;
end;

function TRaiseRun.TreeOf(const AFileName: string): TSyntaxTree;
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

function TRaiseRun.FactsKey(const ASymbol: TResolvedSymbol; const AText: string): string;
var
  mGeneration: Int64;
begin
  mGeneration := 0;
  if FSource.Index <> nil then
  begin
    mGeneration := FSource.Index.Generation;
  end;
  Result := UpperCase(ASymbol.FileName) + '|' + IntToStr(ASymbol.SelectionRange.StartPos.Line) + ':' +
    IntToStr(ASymbol.SelectionRange.StartPos.Character) + '|' + FHashes[UpperCase(ASymbol.FileName)] + '|' +
    IntToStr(mGeneration);
end;

function TRaiseRun.ScanFacts(const ASymbol: TResolvedSymbol): TRaiseRoutineFacts;
var
  mScan: TFactScan;
  mTree: TSyntaxTree;
  mBody, mBlock: TSyntaxNode;
begin
  Result := Default(TRaiseRoutineFacts);
  mTree := TreeOf(ASymbol.FileName);
  if mTree = nil then
  begin
    Exit;
  end;
  mBody := THierarchies.BodyOf(mTree, THierarchies.ItemOfResolved(ASymbol));
  mBlock := nil;
  if mBody <> nil then
  begin
    mBlock := mBody.FindChild(TSyntaxKind.Block);
  end;
  if mBlock = nil then
  begin
    Exit;
  end;
  mScan := Default(TFactScan);
  mScan.Resolver := FSource.Resolver;
  mScan.Index := FSource.Index;
  mScan.Tree := mTree;
  mScan.FileName := ASymbol.FileName;
  mScan.Facts.Found := True;
  mScan.Visit(mBlock, nil);
  Result := mScan.Facts;
end;

function TRaiseRun.FactsOf(const ASymbol: TResolvedSymbol): TRaiseRoutineFacts;
var
  mText, mKey: string;
begin
  Result := Default(TRaiseRoutineFacts);
  if not TextOf(ASymbol.FileName, mText) then
  begin
    Exit;
  end;
  mKey := FactsKey(ASymbol, mText);
  if Assigned(FSource.Cache) and FSource.Cache.TryGet(mKey, Result) then
  begin
    Exit;
  end;
  Result := ScanFacts(ASymbol);
  if Assigned(FSource.Cache) then
  begin
    FSource.Cache.Put(mKey, Result);
  end;
end;

function TRaiseRun.ChainOf(const AClassName: string): TArray<string>;
var
  mName, mNext: string;
  mLocation: TSymbolLocation;
  mStep: Integer;
begin
  if FChains.TryGetValue(UpperCase(AClassName), Result) then
  begin
    Exit;
  end;
  // Die Klasse selbst und ihre Vorfahren; endet die Kette nicht bei TObject, ist sie offen.
  Result := [AClassName];
  mName := AClassName;
  for mStep := 1 to cMaxChain do
  begin
    mNext := '';
    if FSource.Index <> nil then
    begin
      for mLocation in FSource.Index.FindSymbols(mName) do
      begin
        if mLocation.Symbol.Kind = TIndexSymbolKind.ClassType then
        begin
          mNext := 'TObject';
          if Length(mLocation.Symbol.Ancestors) > 0 then
          begin
            mNext := TTextNames.BareTypeName(mLocation.Symbol.Ancestors[0]);
          end;
          Break;
        end;
      end;
    end;
    if mNext = '' then
    begin
      Break;
    end;
    Result := Result + [mNext];
    if SameText(mNext, 'TObject') then
    begin
      Break;
    end;
    mName := mNext;
  end;
  FChains.Add(UpperCase(AClassName), Result);
end;

/// <summary>Fängt der Handler AHandler eine Klasse mit der Kette AChain?</summary>
function Catches(const AHandler: string; const AChain: TArray<string>): Boolean;
var
  mName: string;
begin
  if SameText(AHandler, 'TObject') then
  begin
    Exit(True);
  end;
  for mName in AChain do
  begin
    if SameText(mName, AHandler) then
    begin
      Exit(True);
    end;
  end;
  // Offene Kette: Nach der Namenskonvention stammt jede Exception von Exception ab.
  Result := SameText(AHandler, 'Exception') and not SameText(AChain[High(AChain)], 'TObject');
end;

function TRaiseRun.Caught(const AClassName: string; const ALayers: TRaiseCatchLayers): Boolean;
var
  mLayer: TRaiseCatchLayer;
  mHandler: string;
  mChain: TArray<string>;
begin
  mChain := ChainOf(AClassName);
  for mLayer in ALayers do
  begin
    if mLayer.All then
    begin
      Exit(True);
    end;
    for mHandler in mLayer.Classes do
    begin
      if Catches(mHandler, mChain) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

procedure TRaiseRun.Add(const AItem: TRaisedException; const ALayers: TRaiseCatchLayers);
var
  mKey: string;
begin
  mKey := UpperCase(AItem.ClassName);
  if (AItem.ClassName = '') or FFound.ContainsKey(mKey) or Caught(AItem.ClassName, ALayers) then
  begin
    Exit;
  end;
  FFound.Add(mKey, True);
  FResult.Items := FResult.Items + [AItem];
end;

/// <summary>Eintrag an der Aufrufstelle von AStep.</summary>
function StepItem(const AStep: TRaiseStep; const AClassName: string; AOrigin: TRaiseOrigin): TRaisedException;
begin
  Result := Default(TRaisedException);
  Result.ClassName := TTextNames.BareTypeName(AClassName);
  Result.Origin := AOrigin;
  Result.Path := AStep.Path;
  Result.FileName := AStep.CallFile;
  Result.Line := AStep.CallLine;
end;

procedure TRaiseRun.AddDocs(const AStep: TRaiseStep);
var
  mClass: string;
begin
  if not Assigned(FSource.Docs) then
  begin
    Exit;
  end;
  for mClass in FSource.Docs(AStep.Symbol) do
  begin
    Add(StepItem(AStep, mClass, TRaiseOrigin.XmlDoc), AStep.Layers);
  end;
end;

procedure TRaiseRun.AddLibrary(const AStep: TRaiseStep);
var
  mKnown: TKnownRaise;
  mItem: TRaisedException;
begin
  AddDocs(AStep);
  for mKnown in TKnownRaises.Find(AStep.Symbol.Name) do
  begin
    mItem := StepItem(AStep, mKnown.ClassName, TRaiseOrigin.Library_);
    mItem.UnitName := mKnown.UnitName;
    Add(mItem, AStep.Layers);
  end;
end;

procedure TRaiseRun.AddCalls(const AStep: TRaiseStep; const AFacts: TRaiseRoutineFacts);
var
  mCall: TRaiseCallFact;
  mNext: TRaiseStep;
begin
  for mCall in AFacts.Calls do
  begin
    mNext.Symbol := mCall.Callee;
    mNext.Path := AStep.Path + [mCall.Display];
    mNext.Layers := AStep.Layers + mCall.Layers;
    mNext.Level := AStep.Level + 1;
    mNext.CallFile := AStep.Symbol.FileName;
    mNext.CallLine := mCall.Line;
    if mCall.Dispatched then
    begin
      // Nicht geraten: nur die Doku der Deklaration, der Aufruf zählt als nicht verfolgt.
      Inc(FResult.Virtuals);
      AddDocs(mNext);
    end
    else if mCall.Library_ then
    begin
      AddLibrary(mNext);
    end
    else if mNext.Level <= FSource.Depth then
    begin
      FQueue.Add(mNext);
    end;
  end;
end;

/// <summary>Schlüssel der Routine samt der except-Teile, unter denen sie erreicht wird.</summary>
function StepKey(const AStep: TRaiseStep): string;
var
  mLayer: TRaiseCatchLayer;
begin
  Result := UpperCase(AStep.Symbol.FileName) + '|' + IntToStr(AStep.Symbol.SelectionRange.StartPos.Line) + ':' +
    IntToStr(AStep.Symbol.SelectionRange.StartPos.Character);
  for mLayer in AStep.Layers do
  begin
    Result := Result + '|' + BoolToStr(mLayer.All, True) + ':' + UpperCase(string.Join(',', mLayer.Classes));
  end;
end;

procedure TRaiseRun.Process(const AStep: TRaiseStep);
var
  mFacts: TRaiseRoutineFacts;
  mRaise: TRaiseStatementFact;
  mItem: TRaisedException;
begin
  mFacts := FactsOf(AStep.Symbol);
  if not mFacts.Found then
  begin
    AddLibrary(AStep);
    Exit;
  end;
  AddDocs(AStep);
  for mRaise in mFacts.Raises do
  begin
    mItem := StepItem(AStep, mRaise.ClassName, TRaiseOrigin.Statement);
    mItem.FileName := AStep.Symbol.FileName;
    mItem.Line := mRaise.Line;
    Add(mItem, AStep.Layers + mRaise.Layers);
  end;
  Inc(FResult.Pointers, mFacts.Pointers);
  AddCalls(AStep, mFacts);
end;

function TRaiseRun.Run(const ARoutine: TResolvedSymbol): TRaisedExceptions;
var
  mStart: TRaiseStep;
  mStep: TRaiseStep;
  mNext, mDone: Integer;
  mClock: TStopwatch;
  mKey: string;
begin
  FResult := Default(TRaisedExceptions);
  FResult.Target := ARoutine.Name;
  FResult.Depth := FSource.Depth;
  mStart := Default(TRaiseStep);
  mStart.Symbol := ARoutine;
  mStart.Level := 1;
  mStart.CallLine := -1;
  FQueue.Add(mStart);
  mClock := TStopwatch.StartNew;
  mNext := 0;
  mDone := 0;
  while mNext < FQueue.Count do
  begin
    if (mDone >= FSource.MaxRoutines) or (mClock.ElapsedMilliseconds > FSource.TimeLimitMs) then
    begin
      FResult.Truncated := True;
      Break;
    end;
    mStep := FQueue[mNext];
    Inc(mNext);
    mKey := StepKey(mStep);
    if not FVisited.ContainsKey(mKey) then
    begin
      FVisited.Add(mKey, True);
      Inc(mDone);
      Process(mStep);
    end;
  end;
  Result := FResult;
end;

{ TRaiseAnalysis }

class function TRaiseAnalysis.Collect(const ASource: TRaiseSource; const ARoutine: TResolvedSymbol):
  TRaisedExceptions;
var
  mRun: TRaiseRun;
begin
  mRun := TRaiseRun.Create(ASource);
  try
    Result := mRun.Run(ARoutine);
  finally
    mRun.Free;
  end;
end;

end.
