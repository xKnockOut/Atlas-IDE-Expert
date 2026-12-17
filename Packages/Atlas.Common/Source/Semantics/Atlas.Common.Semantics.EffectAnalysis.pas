/// <summary>Sammelt die Wirkungen einer Routine über mehrere Aufrufebenen: blockierende Aufrufe, VCL- bzw. FMX-Zugriff
/// und Threads.</summary>
/// <remarks>
/// Wirkungen einer Routine (#3928), auch über mehrere Aufrufebenen: blockierende Aufrufe (Datei, Netz, Prozess,
/// Warten), Zugriff auf VCL bzw. FMX und gestartete Threads. Wie „Kann auslösen“ (#2598, RaiseAnalysis) und die
/// Aufrufketten von blocking-call-in-main-thread (#3635), nur vorwärts: von der Routine zu dem, was sie aufruft.
/// - Je Rumpf: jeder Aufruf, genau aufgelöst über TNameResolver. Ein Aufruf mit Quelltext außerhalb der Bibliothek
///   wird in der Breite bis ASource.Depth verfolgt (der erste Weg ist der kürzeste); ein Aufruf der Bibliothek bzw.
///   ohne Auflösung wird nach Typ und Name eingeordnet (TKnownEffects, z. B. TFile.*, Sleep, TTask.Run). Der Typ ist
///   der des aufgelösten Symbols, sonst der Name vor dem Punkt (TFile.ReadAllText ohne indizierte RTL).
/// - VCL-Zugriff: ein aufgerufenes oder gelesenes Mitglied (FLabel.Caption) aus einer Unit Vcl.* bzw. FMX.*.
/// - Threads: die Tabelle und Konstruktoren von TThread-Nachfahren.
/// - Code in anonymen Methoden zählt nicht: TTask.Run(procedure …) läuft nicht im Aufrufer.
/// - Aufrufe über virtual bzw. ein Interface und Methodenzeiger werden nicht geraten, sondern gezählt.
/// - Grenzen: MaxRoutines Rümpfe und TimeLimitMs je Lauf; danach Truncated. Was je Rumpf gefunden wurde, hält
///   TEffectCache je Routine, Dateiinhalt und Indexstand.</remarks>
unit Atlas.Common.Semantics.EffectAnalysis;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RoutineBodies,
  Atlas.Common.Semantics.RoutineEffects;

type
  /// <summary>Aufruf in einem Rumpf, der verfolgt wird bzw. als nicht verfolgt zählt.</summary>
  TEffectCallFact = record
    Callee: TResolvedSymbol;
    /// <summary>„TDienst.LadeIndex“ bzw. „LadeIndex“.</summary>
    Display: string;
    Line: Integer;
    /// <summary>Aufruf über virtual bzw. ein Interface: nicht verfolgen.</summary>
    Dispatched: Boolean;
  end;

  /// <summary>Was ein Rumpf selbst bewirkt (je Art die erste Stelle, ohne Weg) und aufruft.</summary>
  TEffectRoutineFacts = record
    /// <summary>False, wenn kein Rumpf gefunden wurde.</summary>
    Found: Boolean;
    Direct: TArray<TEffectSite>;
    Calls: TArray<TEffectCallFact>;
    Pointers: Integer;
    Unresolved: Integer;
  end;

  /// <summary>Zwischenspeicher der Rümpfe über Läufe hinweg (TFactCache).</summary>
  TEffectCache = class(TFactCache<TEffectRoutineFacts>)
  end;

  TEffectSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>Darf nil sein: dann nur innerhalb des Laufs.</summary>
    Cache: TEffectCache;
    Depth: Integer;
    MaxRoutines: Integer;
    TimeLimitMs: Integer;
    /// <summary>Mit den Grenzen aus TEffectAnalysis; ADepth wird auf cMinDepth..cMaxDepth begrenzt.</summary>
    class function Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
      ACache: TEffectCache; ADepth: Integer): TEffectSource; static;
  end;

  TEffectAnalysis = class
  public const
    cDefaultDepth = 4;
    cMinDepth = 1;
    cMaxDepth = 6;
    cMaxRoutines = 250;
    cTimeLimitMs = 200;
  public
    /// <summary>Wirkungen der Routine ARoutine (Deklaration oder Rumpf); Raises bleibt leer.</summary>
    class function Collect(const ASource: TEffectSource; const ARoutine: TResolvedSymbol): TRoutineEffects; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Diagnostics,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.StepCalls,
  Atlas.Text.Names;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cPointerKinds = [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_];
  cMaxAncestors = 32;

{ TEffectSource }

class function TEffectSource.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; ACache: TEffectCache; ADepth: Integer): TEffectSource;
begin
  Result := Default(TEffectSource);
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.ReadText := AReadText;
  Result.Cache := ACache;
  Result.Depth := EnsureRange(ADepth, TEffectAnalysis.cMinDepth, TEffectAnalysis.cMaxDepth);
  Result.MaxRoutines := TEffectAnalysis.cMaxRoutines;
  Result.TimeLimitMs := TEffectAnalysis.cTimeLimitMs;
end;

{ Rümpfe }

/// <summary>Stammt die Klasse AClassName (ohne Unit) laut Index von TThread ab oder ist sie es?</summary>
function IsThreadClass(const AIndex: ISymbolIndex; const AClassName: string): Boolean;
var
  mName, mNext: string;
  mLocation: TSymbolLocation;
  mStep: Integer;
begin
  mName := AClassName;
  for mStep := 1 to cMaxAncestors do
  begin
    if SameText(mName, 'TThread') then
    begin
      Exit(True);
    end;
    mNext := '';
    for mLocation in AIndex.FindSymbols(mName) do
    begin
      if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (Length(mLocation.Symbol.Ancestors) > 0) then
      begin
        mNext := TTextNames.BareTypeName(mLocation.Symbol.Ancestors[0]);
        Break;
      end;
    end;
    if mNext = '' then
    begin
      Break;
    end;
    mName := mNext;
  end;
  Result := False;
end;

type
  /// <summary>Durchgang durch einen Rumpf.</summary>
  TEffectScan = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    FileName: string;
    Facts: TEffectRoutineFacts;
    procedure Visit(ANode: TSyntaxNode);
    procedure VisitNode(ANode: TSyntaxNode);
    function Has(AKind: TEffectKind): Boolean;
    procedure AddDirect(AKind: TEffectKind; const ACall: string; ANode: TSyntaxNode);
    function Resolve(ACallee: TSyntaxNode; out AResolved: TResolvedSymbol): Boolean;
    function IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
    function KindOf(const AResolved: TResolvedSymbol; out AKind: TEffectKind): Boolean;
    procedure AddUnresolved(ACallee: TSyntaxNode);
    procedure AddFollowed(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; const ADisplay: string);
    procedure AddCall(ACallee: TSyntaxNode; AParens: Boolean);
    procedure CheckAccess(ANode: TSyntaxNode);
  end;

/// <summary>„TFile.ReadAllText“ bzw. „Sleep“ aus Typ ohne Unit und Name.</summary>
function DisplayOf(const AContainer, AName: string): string;
begin
  Result := AName;
  if AContainer <> '' then
  begin
    Result := TTextNames.BareTypeName(AContainer) + '.' + AName;
  end;
end;

/// <summary>Steht ANode als Aufgerufenes in einem Aufruf (dort schon gezählt)?</summary>
function IsCallee(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind in [TSyntaxKind.Call, TSyntaxKind.CallStatement]) and
    (ANode.Parent.ChildCount > 0) and (ANode.Parent[0] = ANode);
end;

procedure TEffectScan.Visit(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    VisitNode(ANode[mIndex]);
  end;
end;

procedure TEffectScan.VisitNode(ANode: TSyntaxNode);
begin
  case ANode.Kind of
    TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod:
      Exit;
    TSyntaxKind.Call:
      if ANode.ChildCount > 0 then
      begin
        AddCall(ANode[0], True);
      end;
    TSyntaxKind.CallStatement:
      // Foo(1); steht als CallStatement über einem Call: der zählt beim Abstieg.
      if (ANode.ChildCount > 0) and (ANode[0].Kind <> TSyntaxKind.Call) then
      begin
        AddCall(ANode[0], False);
      end;
    TSyntaxKind.MemberAccess:
      if not IsCallee(ANode) then
      begin
        CheckAccess(ANode);
      end;
  else
    // Übrige Arten: nur absteigen.
  end;
  Visit(ANode);
end;

function TEffectScan.Has(AKind: TEffectKind): Boolean;
var
  mSite: TEffectSite;
begin
  for mSite in Facts.Direct do
  begin
    if mSite.Kind = AKind then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TEffectScan.AddDirect(AKind: TEffectKind; const ACall: string; ANode: TSyntaxNode);
var
  mSite: TEffectSite;
begin
  if Has(AKind) then
  begin
    Exit;
  end;
  mSite := Default(TEffectSite);
  mSite.Kind := AKind;
  mSite.Call := ACall;
  mSite.FileName := FileName;
  mSite.Line := ANode.StartPos.Line;
  Facts.Direct := Facts.Direct + [mSite];
end;

function TEffectScan.Resolve(ACallee: TSyntaxNode; out AResolved: TResolvedSymbol): Boolean;
var
  mPosition: TTextPosition;
begin
  AResolved := TResolvedSymbol.Empty;
  if (ACallee.Name = '') or not TStepCalls.NamePosition(ACallee, mPosition) then
  begin
    Exit(False);
  end;
  AResolved := Resolver.Resolve(Tree, FileName, mPosition);
  Result := AResolved.Kind in [TResolvedKind.Symbol, TResolvedKind.Local];
end;

function TEffectScan.IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
begin
  Result := (ASymbol.FileName = '') or (Resolver.DeclaringUnit(ASymbol, mUnit) and mUnit.Library_);
end;

/// <summary>Wirkung eines aufgelösten Symbols der Bibliothek: Tabelle, Konstruktor eines Threads, Unit der VCL.
/// </summary>
function TEffectScan.KindOf(const AResolved: TResolvedSymbol; out AKind: TEffectKind): Boolean;
var
  mContainer: string;
begin
  mContainer := TTextNames.BareTypeName(AResolved.Container);
  Result := True;
  if TKnownEffects.Classify(mContainer, AResolved.Name, AKind) then
  begin
    Exit;
  end;
  if (AResolved.SymbolKind = TIndexSymbolKind.Constructor_) and (mContainer <> '') and
    IsThreadClass(Index, mContainer) then
  begin
    AKind := TEffectKind.Thread;
    Exit;
  end;
  AKind := TEffectKind.Vcl;
  Result := TKnownEffects.IsUiUnit(AResolved.UnitName);
end;

procedure TEffectScan.AddUnresolved(ACallee: TSyntaxNode);
var
  mReceiver: TSyntaxNode;
  mContainer: string;
  mKind: TEffectKind;
begin
  // Ohne Auflösung zählt der Name vor dem Punkt als Typ: TFile.ReadAllText, Sleep.
  mContainer := '';
  mReceiver := TStepCalls.ReceiverOf(ACallee);
  if mReceiver <> nil then
  begin
    mContainer := mReceiver.Name;
  end;
  if TKnownEffects.Classify(mContainer, ACallee.Name, mKind) then
  begin
    AddDirect(mKind, DisplayOf(mContainer, ACallee.Name), ACallee);
  end
  else
  begin
    Inc(Facts.Unresolved);
  end;
end;

procedure TEffectScan.AddFollowed(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; const ADisplay: string);
var
  mCall: TEffectCallFact;
  mImplementations: Integer;
begin
  mCall.Callee := AResolved;
  mCall.Display := ADisplay;
  mCall.Line := ACallee.StartPos.Line;
  mCall.Dispatched := (AResolved.SymbolKind <> TIndexSymbolKind.Constructor_) and
    (THierarchies.DispatchOf(Index, AResolved, mImplementations) <> TReferenceReason.None);
  Facts.Calls := Facts.Calls + [mCall];
end;

procedure TEffectScan.AddCall(ACallee: TSyntaxNode; AParens: Boolean);
var
  mResolved: TResolvedSymbol;
  mKind: TEffectKind;
  mDisplay: string;
begin
  if ACallee.Name = '' then
  begin
    Exit;
  end;
  if not Resolve(ACallee, mResolved) then
  begin
    AddUnresolved(ACallee);
    Exit;
  end;
  if not (mResolved.SymbolKind in cRoutineKinds) then
  begin
    // Variable, Feld oder Property mit Klammern: Methodenzeiger bzw. prozeduraler Typ.
    if AParens and (mResolved.SymbolKind in cPointerKinds) then
    begin
      Inc(Facts.Pointers);
    end;
    CheckAccess(ACallee);
    Exit;
  end;
  mDisplay := DisplayOf(mResolved.Container, mResolved.Name);
  if not IsLibrary(mResolved) then
  begin
    AddFollowed(ACallee, mResolved, mDisplay);
  end
  else if KindOf(mResolved, mKind) then
  begin
    AddDirect(mKind, mDisplay, ACallee);
  end;
end;

procedure TEffectScan.CheckAccess(ANode: TSyntaxNode);
var
  mResolved: TResolvedSymbol;
begin
  // Nur bis zum ersten Fund: Jeder weitere Zugriff kostet eine Auflösung und ändert nichts.
  if Has(TEffectKind.Vcl) or (ANode.Kind <> TSyntaxKind.MemberAccess) or not Resolve(ANode, mResolved) then
  begin
    Exit;
  end;
  if TKnownEffects.IsUiUnit(mResolved.UnitName) then
  begin
    AddDirect(TEffectKind.Vcl, DisplayOf(mResolved.Container, mResolved.Name), ANode);
  end;
end;

type
  /// <summary>Ein Schritt der Breitensuche.</summary>
  TEffectStep = record
    Symbol: TResolvedSymbol;
    /// <summary>Aufgerufene Routinen vom Ziel bis zu dieser (ohne das Ziel).</summary>
    Path: TArray<string>;
    Level: Integer;
  end;

  /// <summary>Ein Lauf von TEffectAnalysis.Collect.</summary>
  TEffectRun = class
  private
    FSource: TEffectSource;
    FResult: TRoutineEffects;
    FBodies: TRoutineBodies;
    FVisited: TDictionary<string, Boolean>;
    FQueue: TList<TEffectStep>;
    function ScanFacts(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
    function FactsOf(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
    procedure AddSites(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
    procedure AddCalls(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
    procedure Process(const AStep: TEffectStep);
  public
    constructor Create(const ASource: TEffectSource);
    destructor Destroy; override;
    function Run(const ARoutine: TResolvedSymbol): TRoutineEffects;
  end;

constructor TEffectRun.Create(const ASource: TEffectSource);
begin
  inherited Create;
  FSource := ASource;
  FBodies := TRoutineBodies.Create(ASource.ReadText, ASource.Index);
  FVisited := TDictionary<string, Boolean>.Create;
  FQueue := TList<TEffectStep>.Create;
end;

destructor TEffectRun.Destroy;
begin
  FQueue.Free;
  FVisited.Free;
  FBodies.Free;
  inherited Destroy;
end;

function TEffectRun.ScanFacts(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
var
  mScan: TEffectScan;
  mTree: TSyntaxTree;
  mBlock: TSyntaxNode;
begin
  Result := Default(TEffectRoutineFacts);
  mBlock := FBodies.BlockOf(ASymbol, mTree);
  if mBlock = nil then
  begin
    Exit;
  end;
  mScan := Default(TEffectScan);
  mScan.Resolver := FSource.Resolver;
  mScan.Index := FSource.Index;
  mScan.Tree := mTree;
  mScan.FileName := ASymbol.FileName;
  mScan.Facts.Found := True;
  mScan.Visit(mBlock);
  Result := mScan.Facts;
end;

function TEffectRun.FactsOf(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
var
  mKey: string;
begin
  Result := Default(TEffectRoutineFacts);
  if not FBodies.KeyOf(ASymbol, mKey) then
  begin
    Exit;
  end;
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

procedure TEffectRun.AddSites(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
var
  mDirect, mFound: TEffectSite;
  mSite: TEffectSite;
begin
  // Die Breitensuche kommt zuerst auf dem kürzesten Weg an: Je Art zählt die erste Stelle.
  for mDirect in AFacts.Direct do
  begin
    if not FResult.Find(mDirect.Kind, mFound) then
    begin
      mSite := mDirect;
      mSite.Path := AStep.Path;
      FResult.Sites := FResult.Sites + [mSite];
    end;
  end;
end;

procedure TEffectRun.AddCalls(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
var
  mCall: TEffectCallFact;
  mNext: TEffectStep;
begin
  for mCall in AFacts.Calls do
  begin
    if mCall.Dispatched then
    begin
      Inc(FResult.Virtuals);
      Continue;
    end;
    mNext.Symbol := mCall.Callee;
    mNext.Path := AStep.Path + [mCall.Display];
    mNext.Level := AStep.Level + 1;
    if mNext.Level <= FSource.Depth then
    begin
      FQueue.Add(mNext);
    end;
  end;
end;

procedure TEffectRun.Process(const AStep: TEffectStep);
var
  mFacts: TEffectRoutineFacts;
begin
  mFacts := FactsOf(AStep.Symbol);
  if not mFacts.Found then
  begin
    Exit;
  end;
  AddSites(AStep, mFacts);
  Inc(FResult.Pointers, mFacts.Pointers);
  Inc(FResult.Unresolved, mFacts.Unresolved);
  AddCalls(AStep, mFacts);
end;

function TEffectRun.Run(const ARoutine: TResolvedSymbol): TRoutineEffects;
var
  mStart, mStep: TEffectStep;
  mNext, mDone: Integer;
  mClock: TStopwatch;
begin
  FResult := Default(TRoutineEffects);
  FResult.Target := ARoutine.Name;
  FResult.Depth := FSource.Depth;
  mStart := Default(TEffectStep);
  mStart.Symbol := ARoutine;
  mStart.Level := 1;
  FQueue.Add(mStart);
  mClock := TStopwatch.StartNew;
  mNext := 0;
  mDone := 0;
  while mNext < FQueue.Count do
  begin
    mStep := FQueue[mNext];
    Inc(mNext);
    if FVisited.ContainsKey(TRoutineBodies.RoutineKey(mStep.Symbol)) then
    begin
      Continue;
    end;
    if (mDone >= FSource.MaxRoutines) or (mClock.ElapsedMilliseconds > FSource.TimeLimitMs) then
    begin
      FResult.Truncated := True;
      Break;
    end;
    FVisited.Add(TRoutineBodies.RoutineKey(mStep.Symbol), True);
    Inc(mDone);
    Process(mStep);
  end;
  Result := FResult;
end;

{ TEffectAnalysis }

class function TEffectAnalysis.Collect(const ASource: TEffectSource; const ARoutine: TResolvedSymbol):
  TRoutineEffects;
var
  mRun: TEffectRun;
begin
  mRun := TEffectRun.Create(ASource);
  try
    Result := mRun.Run(ARoutine);
  finally
    mRun.Free;
  end;
end;

end.
