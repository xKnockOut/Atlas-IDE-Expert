/// <summary>Sammelt die Wirkungen einer Routine über mehrere Aufrufebenen: blockierende Aufrufe, VCL- bzw. FMX-Zugriff
/// und Threads.</summary>
/// <remarks>
/// Wirkungen einer Routine (#3928), auch über mehrere Aufrufebenen: blockierende Aufrufe (Datei, Netz, Prozess,
/// Warten), Zugriff auf VCL bzw. FMX und gestartete Threads. Wie „Kann auslösen“ (#2598, RaiseAnalysis) und die
/// Aufrufketten von blocking-call-in-main-thread (#3635), nur vorwärts: von der Routine zu dem, was sie aufruft.
/// - Je Rumpf: jeder Aufruf, genau aufgelöst über TNameResolver. Ein Aufruf mit Quelltext außerhalb der Bibliothek
///   wird in der Breite bis ASource.Depth verfolgt (der erste Weg ist der kürzeste); ein Aufruf der Bibliothek bzw.
///   ohne Auflösung wird nach Typ und Name eingeordnet (TKnownEffects, z. B. TFile.*, Sleep, TTask.Run). Der Typ ist
///   die Klasse, die den Aufgerufenen deklariert, sonst der Typ des Empfängers oder einer seiner Vorfahren bis zu
///   dieser Klasse (TIdHTTP.Get aus TIdCustomHTTP); ohne Auflösung der Name vor dem Punkt (TFile.ReadAllText ohne
///   indizierte RTL).
/// - VCL-Zugriff: ein aufgerufenes oder gelesenes Mitglied (FLabel.Caption) aus einer Unit Vcl.* bzw. FMX.*.
/// - Threads: die Tabelle und Konstruktoren von TThread-Nachfahren.
/// - Code in anonymen Methoden zählt nicht: TTask.Run(procedure …) läuft nicht im Aufrufer.
/// - Aufrufe über virtual bzw. ein Interface: verfolgt werden bis zu MaxTargets Umsetzungen aus dem Index
///   (TImplementationSites), nach allen sicheren Aufrufen. Ihre Stellen zählen als möglich (TEffectSite.Possible) und
///   nur, wenn es für die Art keine sichere gibt. Bleibt eine Umsetzung offen (Bibliothek, ohne Rumpf, zu viele), zählt
///   der Aufruf in Virtuals. „inherited“ ist statisch gebunden.
/// - Methodenzeiger werden nicht geraten, sondern gezählt, mit und ohne Klammern (AProc(); AProc; FProcs[0]();).
/// - Grenzen: MaxRoutines Rümpfe und TimeLimitMs je Lauf; danach Truncated. Die Zeit gilt vor jedem Rumpf und vor
///   jeder Suche nach Umsetzungen, die je Methode nur einmal läuft. Bleibt unterhalb von Depth eine Routine
///   ungelesen, die auch kein kürzerer Weg erreicht: DepthReached. Was je Rumpf gefunden wurde, hält TEffectCache je
///   Routine, Dateiinhalt und Indexstand.</remarks>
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
    /// <summary>Aufruf über virtual bzw. ein Interface: Statt Callee gelten die Umsetzungen in Targets.</summary>
    Dispatched: Boolean;
    /// <summary>Umsetzungen mit Rumpf im eigenen Quelltext, höchstens TEffectAnalysis.cMaxTargets.</summary>
    Targets: TArray<TResolvedSymbol>;
    /// <summary>Es gibt Umsetzungen, die nicht in Targets stehen, oder gar keine bekannte.</summary>
    OpenTargets: Boolean;
  end;

  /// <summary>Was ein Rumpf selbst bewirkt (je Art die erste Stelle, ohne Weg) und aufruft.</summary>
  TEffectRoutineFacts = record
    /// <summary>False, wenn kein Rumpf gefunden wurde.</summary>
    Found: Boolean;
    Direct: TArray<TEffectSite>;
    Calls: TArray<TEffectCallFact>;
    Pointers: Integer;
    Unresolved: Integer;
    /// <summary>Die Zeitgrenze endete mitten im Rumpf: Was danach kommt, fehlt. Kommt nicht in den Zwischenspeicher.
    /// </summary>
    Cut: Boolean;
  end;

  /// <summary>Zwischenspeicher der Rümpfe über Läufe hinweg (TFactCache).</summary>
  TEffectCache = class(TFactCache<TEffectRoutineFacts>)
  end;

  /// <summary>Vergangene Millisekunden seit Beginn des Laufs.</summary>
  TEffectClock = reference to function: Int64;

  TEffectSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    ReadText: TDocumentReadText;
    /// <summary>Darf nil sein: dann nur innerhalb des Laufs.</summary>
    Cache: TEffectCache;
    Depth: Integer;
    MaxRoutines: Integer;
    TimeLimitMs: Integer;
    /// <summary>Uhr für TimeLimitMs; nil = eigene Stoppuhr je Lauf.</summary>
    Clock: TEffectClock;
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
    /// <summary>So viele Umsetzungen eines virtuellen Aufrufs bzw. eines Interfaces werden verfolgt.</summary>
    cMaxTargets = 8;
    cTimeLimitMs = 200;
  public
    /// <summary>Wirkungen der Routine ARoutine (Deklaration oder Rumpf); Raises bleibt leer.</summary>
    class function Collect(const ASource: TEffectSource; const ARoutine: TResolvedSymbol): TRoutineEffects; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Diagnostics,
  Atlas.Common.Index.ImplementationSites,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.StepCalls,
  Atlas.Text.Names;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cPointerKinds = [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_];
  /// <summary>Aufgerufene Ausdrücke ohne eigenen Namen (FProcs[0](), FZeiger^(), Hole()()): immer ein Zeiger.
  /// </summary>
  cPointerNodes = [TSyntaxKind.IndexAccess, TSyntaxKind.Dereference, TSyntaxKind.Call];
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

/// <summary>Direkter Vorfahr der Klasse AClassName (ohne Unit) laut Index, ohne Unit und Typargumente; '' ohne.
/// </summary>
function AncestorName(const AIndex: ISymbolIndex; const AClassName: string): string;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in AIndex.FindSymbols(AClassName) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (Length(mLocation.Symbol.Ancestors) > 0) then
    begin
      Exit(TTextNames.BareTypeName(mLocation.Symbol.Ancestors[0]));
    end;
  end;
  Result := '';
end;

/// <summary>Stammt die Klasse AClassName (ohne Unit) laut Index von TThread ab oder ist sie es?</summary>
function IsThreadClass(const AIndex: ISymbolIndex; const AClassName: string): Boolean;
var
  mName: string;
  mStep: Integer;
begin
  mName := AClassName;
  for mStep := 1 to cMaxAncestors do
  begin
    if SameText(mName, 'TThread') then
    begin
      Exit(True);
    end;
    mName := AncestorName(AIndex, mName);
    if mName = '' then
    begin
      Break;
    end;
  end;
  Result := False;
end;

/// <summary>Uhr, die mit dem Aufruf beginnt.</summary>
function StopwatchClock: TEffectClock;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result :=
    function: Int64
    begin
      Result := mWatch.ElapsedMilliseconds;
    end;
end;

type
  /// <summary>Verfolgte Umsetzungen einer Methode, wie in TEffectCallFact.</summary>
  TEffectTargets = record
    Targets: TArray<TResolvedSymbol>;
    OpenTargets: Boolean;
  end;

  /// <summary>Was ein Lauf im Index nachschlägt und sich über seine Rümpfe merkt, dazu seine Zeitgrenze.</summary>
  TEffectLookup = class
  private
    FIndex: ISymbolIndex;
    FClock: TEffectClock;
    FTimeLimitMs: Integer;
    /// <summary>Umsetzungen je Methode (TRoutineBodies.RoutineKey): Die Suche geht über alle Nachfahren.</summary>
    FTargets: TDictionary<string, TEffectTargets>;
    /// <summary>„THANDLEOBJECT.WAITFOR“, „TIDCUSTOMHTTP.*“: Methoden von Vorfahren der Klassen aus der Tabelle.
    /// </summary>
    FInherited: TDictionary<string, Boolean>;
    procedure FillInherited;
  public
    constructor Create(const ASource: TEffectSource);
    destructor Destroy; override;
    /// <summary>Ist die Zeit des Laufs abgelaufen?</summary>
    function IsTimeUp: Boolean;
    /// <summary>Schon gesuchte Umsetzungen je Methode.</summary>
    property Targets: TDictionary<string, TEffectTargets> read FTargets;
    /// <summary>Kann eine Klasse der Tabelle die Methode ADeclarer.AName geerbt haben? Erspart sonst je Aufruf der
    /// Bibliothek, den Typ des Empfängers zu bestimmen.</summary>
    function MayBeInherited(const ADeclarer, AName: string): Boolean;
  end;

constructor TEffectLookup.Create(const ASource: TEffectSource);
begin
  inherited Create;
  FIndex := ASource.Index;
  FTimeLimitMs := ASource.TimeLimitMs;
  FClock := ASource.Clock;
  if not Assigned(FClock) then
  begin
    FClock := StopwatchClock();
  end;
  FTargets := TDictionary<string, TEffectTargets>.Create;
  FInherited := nil;
end;

destructor TEffectLookup.Destroy;
begin
  FInherited.Free;
  FTargets.Free;
  inherited Destroy;
end;

function TEffectLookup.IsTimeUp: Boolean;
begin
  Result := FClock() > FTimeLimitMs;
end;

procedure TEffectLookup.FillInherited;
var
  mEntry, mName, mMember: string;
  mDot, mStep: Integer;
begin
  for mEntry in TKnownEffects.ClassEntries do
  begin
    mDot := Pos('.', mEntry);
    mMember := Copy(mEntry, mDot, MaxInt);
    mName := AncestorName(FIndex, Copy(mEntry, 1, mDot - 1));
    for mStep := 1 to cMaxAncestors do
    begin
      if (mName = '') or TKnownEffects.IsCommonBase(mName) then
      begin
        Break;
      end;
      FInherited.AddOrSetValue(UpperCase(mName + mMember), True);
      mName := AncestorName(FIndex, mName);
    end;
  end;
end;

function TEffectLookup.MayBeInherited(const ADeclarer, AName: string): Boolean;
begin
  if FInherited = nil then
  begin
    FInherited := TDictionary<string, Boolean>.Create;
    FillInherited;
  end;
  Result := FInherited.ContainsKey(UpperCase(ADeclarer + '.' + AName)) or
    FInherited.ContainsKey(UpperCase(ADeclarer + '.*'));
end;

type
  /// <summary>Durchgang durch einen Rumpf.</summary>
  TEffectScan = record
    /// <summary>Gehört dem Lauf.</summary>
    Lookup: TEffectLookup;
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    FileName: string;
    /// <summary>Name der untersuchten Routine, für „inherited;“ ohne Namen.</summary>
    Routine: string;
    /// <summary>Klasse der untersuchten Routine, für Aufrufe ohne Empfänger; '' ohne.</summary>
    Container: string;
    Facts: TEffectRoutineFacts;
    procedure Visit(ANode: TSyntaxNode);
    procedure VisitNode(ANode: TSyntaxNode);
    function Has(AKind: TEffectKind): Boolean;
    procedure AddDirect(AKind: TEffectKind; const ACall: string; ANode: TSyntaxNode);
    function ResolveInherited(ACallee: TSyntaxNode): TResolvedSymbol;
    function Resolve(ACallee: TSyntaxNode; out AResolved: TResolvedSymbol): Boolean;
    function IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
    function UsedClass(ACallee: TSyntaxNode): string;
    function KindOfUse(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; out AKind: TEffectKind): Boolean;
    function KindOf(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; out AKind: TEffectKind): Boolean;
    procedure AddUnresolved(ACallee: TSyntaxNode);
    function FindTargets(const ACallee: TResolvedSymbol; AInterface: Boolean): TEffectTargets;
    function AddTargets(var ACall: TEffectCallFact; AInterface: Boolean): Boolean;
    procedure AddFollowed(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; const ADisplay: string);
    procedure AddCall(ACallee: TSyntaxNode);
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
    if Facts.Cut then
    begin
      Exit;
    end;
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
        AddCall(ANode[0]);
      end;
    TSyntaxKind.CallStatement:
      // Foo(1); steht als CallStatement über einem Call: der zählt beim Abstieg.
      if (ANode.ChildCount > 0) and (ANode[0].Kind <> TSyntaxKind.Call) then
      begin
        AddCall(ANode[0]);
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

/// <summary>Methode des Vorfahren, die ACallee („inherited Lade“, „inherited“) aufruft.</summary>
function TEffectScan.ResolveInherited(ACallee: TSyntaxNode): TResolvedSymbol;
var
  mName: string;
begin
  if (ACallee.Name <> '') and (ACallee.ChildCount = 0) then
  begin
    // Der Name endet mit dem Knoten; an seiner Stelle bestimmen die Argumente die Überladung.
    Result := Resolver.Resolve(Tree, FileName, TTextPosition.Create(ACallee.EndPos.Line,
      ACallee.EndPos.Character - Length(ACallee.Name)));
    Exit;
  end;
  // Ohne Namen gilt die gleichnamige Methode.
  mName := ACallee.Name;
  if mName = '' then
  begin
    mName := Routine;
  end;
  Result := Resolver.ResolveChain(Tree, FileName, TArray<string>.Create(mName), ACallee.StartOffset, True);
end;

function TEffectScan.Resolve(ACallee: TSyntaxNode; out AResolved: TResolvedSymbol): Boolean;
var
  mPosition: TTextPosition;
begin
  AResolved := TResolvedSymbol.Empty;
  if ACallee.Kind = TSyntaxKind.InheritedExpr then
  begin
    AResolved := ResolveInherited(ACallee);
  end
  else if (ACallee.Name <> '') and TStepCalls.NamePosition(ACallee, mPosition) then
  begin
    AResolved := Resolver.Resolve(Tree, FileName, mPosition);
  end;
  Result := AResolved.Kind in [TResolvedKind.Symbol, TResolvedKind.Local];
end;

function TEffectScan.IsLibrary(const ASymbol: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
begin
  Result := (ASymbol.FileName = '') or (Resolver.DeclaringUnit(ASymbol, mUnit) and mUnit.Library_);
end;

/// <summary>Klasse (ohne Unit), an der ACallee aufgerufen wird: Typ des Empfängers, ohne ihn die der untersuchten
/// Routine; '' bei unbekanntem Typ.</summary>
function TEffectScan.UsedClass(ACallee: TSyntaxNode): string;
var
  mReceiver: TSyntaxNode;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  mReceiver := TStepCalls.ReceiverOf(ACallee);
  if mReceiver = nil then
  begin
    Exit(TTextNames.BareTypeName(Container));
  end;
  Result := '';
  if Resolver.NodeType(Tree, FileName, mReceiver, mSymbol, mType, mTypeFound) and mTypeFound then
  begin
    Result := TTextNames.BareTypeName(mType.Name);
  end;
end;

/// <summary>Wirkung einer geerbten Methode nach der Klasse, an der sie aufgerufen wird, und deren Vorfahren bis zu der,
/// die sie deklariert.</summary>
function TEffectScan.KindOfUse(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; out AKind: TEffectKind):
  Boolean;
var
  mDeclarer, mName: string;
  mStep: Integer;
  mFound: Boolean;
begin
  Result := False;
  AKind := TEffectKind.Wait;
  mDeclarer := TTextNames.BareTypeName(AResolved.Container);
  // Ein geerbter Konstruktor legt nur an: TIdHTTP.Create ist kein Netzzugriff.
  if (mDeclarer = '') or (AResolved.SymbolKind = TIndexSymbolKind.Constructor_) or
    not Lookup.MayBeInherited(mDeclarer, AResolved.Name) then
  begin
    Exit;
  end;
  mFound := False;
  mName := UsedClass(ACallee);
  for mStep := 1 to cMaxAncestors do
  begin
    if (mName = '') or SameText(mName, mDeclarer) then
    begin
      Break;
    end;
    mFound := mFound or TKnownEffects.Classify(mName, AResolved.Name, AKind);
    mName := AncestorName(Index, mName);
  end;
  // Nur wenn der Weg bei der deklarierenden Klasse ankommt, ist die Methode auch geerbt.
  Result := mFound and SameText(mName, mDeclarer);
end;

/// <summary>Wirkung des Aufrufs ACallee eines aufgelösten Symbols der Bibliothek: Tabelle, Konstruktor eines Threads,
/// Unit der VCL.</summary>
function TEffectScan.KindOf(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; out AKind: TEffectKind): Boolean;
var
  mContainer: string;
begin
  mContainer := TTextNames.BareTypeName(AResolved.Container);
  Result := True;
  if TKnownEffects.Classify(mContainer, AResolved.Name, AKind) or KindOfUse(ACallee, AResolved, AKind) then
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

/// <summary>Die aufgerufene Methode ACallee für die Suche nach Umsetzungen, bei Überladungen nur diese Fassung.
/// </summary>
function MethodOf(const ACallee: TResolvedSymbol; AInterface: Boolean): TImplementationMethod;
begin
  Result := TImplementationMethod.Create(ACallee.Container, ACallee.Name, ACallee.FileName, AInterface);
  // Eine überschreibende Methode wiederholt „overload“ nicht, hat aber genau die Parameter ihrer Fassung.
  Result.Overloaded := MatchText('overload', ACallee.Directives) or MatchText('override', ACallee.Directives);
  Result.ParamTypes := ACallee.ParamTypes;
end;

/// <summary>Die Methode der Umsetzung ASite als Ziel eines Aufrufs.</summary>
function TargetOf(const ASite: TImplementationSite): TResolvedSymbol;
begin
  Result := TResolvedSymbol.Empty;
  Result.Kind := TResolvedKind.Symbol;
  Result.SymbolKind := TIndexSymbolKind.Method;
  Result.Name := ASite.MethodName;
  Result.Container := ASite.DeclaringType;
  Result.UnitName := ASite.UnitName;
  Result.FileName := ASite.FileName;
  Result.Range := ASite.Range;
  Result.SelectionRange := ASite.SelectionRange;
end;

/// <summary>Sucht die Umsetzungen von ACallee; abstrakte Deklarationen laufen nie und zählen nicht.</summary>
function TEffectScan.FindTargets(const ACallee: TResolvedSymbol; AInterface: Boolean): TEffectTargets;
var
  mSite: TImplementationSite;
  mTarget: TResolvedSymbol;
begin
  Result := Default(TEffectTargets);
  for mSite in TImplementationSites.Find(Index, MethodOf(ACallee, AInterface)) do
  begin
    if mSite.Kind = TImplementationKind.Abstract_ then
    begin
      Continue;
    end;
    mTarget := TargetOf(mSite);
    if mSite.HasBody and (Length(Result.Targets) < TEffectAnalysis.cMaxTargets) and not IsLibrary(mTarget) then
    begin
      Result.Targets := Result.Targets + [mTarget];
    end
    else
    begin
      Result.OpenTargets := True;
    end;
  end;
  if Length(Result.Targets) = 0 then
  begin
    Result.OpenTargets := True;
  end;
end;

/// <summary>Trägt die Umsetzungen des Aufrufs ACall ein, gesucht je Methode nur einmal im Lauf; False, wenn die Zeit
/// für die Suche nicht mehr reicht.</summary>
function TEffectScan.AddTargets(var ACall: TEffectCallFact; AInterface: Boolean): Boolean;
var
  mKey: string;
  mTargets: TEffectTargets;
begin
  mKey := TRoutineBodies.RoutineKey(ACall.Callee);
  Result := Lookup.Targets.TryGetValue(mKey, mTargets);
  if not Result then
  begin
    if Lookup.IsTimeUp then
    begin
      Exit;
    end;
    mTargets := FindTargets(ACall.Callee, AInterface);
    Lookup.Targets.Add(mKey, mTargets);
    Result := True;
  end;
  ACall.Targets := mTargets.Targets;
  ACall.OpenTargets := mTargets.OpenTargets;
end;

procedure TEffectScan.AddFollowed(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol; const ADisplay: string);
var
  mCall: TEffectCallFact;
  mReason: TReferenceReason;
begin
  mCall := Default(TEffectCallFact);
  mCall.Callee := AResolved;
  mCall.Display := ADisplay;
  mCall.Line := ACallee.StartPos.Line;
  // Konstruktoren über den Klassennamen und inherited sind statisch gebunden.
  if (AResolved.SymbolKind <> TIndexSymbolKind.Constructor_) and (ACallee.Kind <> TSyntaxKind.InheritedExpr) then
  begin
    mReason := THierarchies.DispatchKindOf(Index, AResolved);
    mCall.Dispatched := mReason <> TReferenceReason.None;
    if mCall.Dispatched and not AddTargets(mCall, mReason = TReferenceReason.Interface_) then
    begin
      Facts.Cut := True;
      Exit;
    end;
  end;
  Facts.Calls := Facts.Calls + [mCall];
end;

procedure TEffectScan.AddCall(ACallee: TSyntaxNode);
var
  mResolved: TResolvedSymbol;
  mKind: TEffectKind;
  mDisplay: string;
begin
  if ACallee.Kind in cPointerNodes then
  begin
    Inc(Facts.Pointers);
    Exit;
  end;
  if (ACallee.Name = '') and (ACallee.Kind <> TSyntaxKind.InheritedExpr) then
  begin
    Exit;
  end;
  if not Resolve(ACallee, mResolved) then
  begin
    // „inherited;“ ohne gleichnamige Methode im Vorfahren ruft nichts auf.
    if ACallee.Name <> '' then
    begin
      AddUnresolved(ACallee);
    end;
    Exit;
  end;
  if not (mResolved.SymbolKind in cRoutineKinds) then
  begin
    // Variable, Feld oder Property als Aufruf, auch ohne Klammern: Methodenzeiger bzw. prozeduraler Typ.
    if mResolved.SymbolKind in cPointerKinds then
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
  else if KindOf(ACallee, mResolved, mKind) then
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
    /// <summary>Hinter einem Aufruf über virtual bzw. ein Interface.</summary>
    Possible: Boolean;
  end;

  /// <summary>Ein Lauf von TEffectAnalysis.Collect.</summary>
  TEffectRun = class
  private
    FSource: TEffectSource;
    FResult: TRoutineEffects;
    FBodies: TRoutineBodies;
    FLookup: TEffectLookup;
    FVisited: TDictionary<string, Boolean>;
    /// <summary>Schlüssel der Routinen, die auf einem Weg unter der Tiefe lagen.</summary>
    FCutOff: TDictionary<string, Boolean>;
    /// <summary>Sichere Aufrufe und solche hinter virtual bzw. einem Interface, je Liste in der Reihenfolge des
    /// Fundes.</summary>
    FCertain: TList<TEffectStep>;
    FPossible: TList<TEffectStep>;
    function ScanFacts(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
    function FactsOf(const ASymbol: TResolvedSymbol): TEffectRoutineFacts;
    procedure AddSites(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
    procedure AddStep(const AFrom: TEffectStep; const ASymbol: TResolvedSymbol; const ADisplay: TArray<string>;
      APossible: Boolean);
    procedure AddTargets(const AStep: TEffectStep; const ACall: TEffectCallFact);
    procedure AddCalls(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
    procedure Process(const AStep: TEffectStep);
    procedure Visit(const AStep: TEffectStep);
    procedure Follow(ASteps: TList<TEffectStep>);
    function IsCutOff: Boolean;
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
  FLookup := TEffectLookup.Create(ASource);
  FVisited := TDictionary<string, Boolean>.Create;
  FCutOff := TDictionary<string, Boolean>.Create;
  FCertain := TList<TEffectStep>.Create;
  FPossible := TList<TEffectStep>.Create;
end;

destructor TEffectRun.Destroy;
begin
  FPossible.Free;
  FCertain.Free;
  FCutOff.Free;
  FVisited.Free;
  FLookup.Free;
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
  mScan.Lookup := FLookup;
  mScan.Resolver := FSource.Resolver;
  mScan.Index := FSource.Index;
  mScan.Tree := mTree;
  mScan.FileName := ASymbol.FileName;
  mScan.Routine := ASymbol.Name;
  mScan.Container := ASymbol.Container;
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
  if Assigned(FSource.Cache) and not Result.Cut then
  begin
    FSource.Cache.Put(mKey, Result);
  end;
end;

procedure TEffectRun.AddSites(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
var
  mDirect, mFound: TEffectSite;
  mSite: TEffectSite;
begin
  // Die Breitensuche kommt zuerst auf dem kürzesten Weg an und verfolgt sichere Aufrufe vor möglichen: Je Art zählt
  // die erste Stelle.
  for mDirect in AFacts.Direct do
  begin
    if not FResult.Find(mDirect.Kind, mFound) then
    begin
      mSite := mDirect;
      mSite.Path := AStep.Path;
      mSite.Possible := AStep.Possible;
      FResult.Sites := FResult.Sites + [mSite];
    end;
  end;
end;

/// <summary>Merkt ASymbol als nächsten Schritt hinter AFrom, tiefer als Depth nur in FCutOff.</summary>
procedure TEffectRun.AddStep(const AFrom: TEffectStep; const ASymbol: TResolvedSymbol; const ADisplay: TArray<string>;
  APossible: Boolean);
var
  mNext: TEffectStep;
begin
  if AFrom.Level >= FSource.Depth then
  begin
    FCutOff.AddOrSetValue(TRoutineBodies.RoutineKey(ASymbol), True);
    Exit;
  end;
  mNext.Symbol := ASymbol;
  mNext.Path := AFrom.Path + ADisplay;
  mNext.Level := AFrom.Level + 1;
  mNext.Possible := APossible;
  if APossible then
  begin
    FPossible.Add(mNext);
  end
  else
  begin
    FCertain.Add(mNext);
  end;
end;

/// <summary>Umsetzungen des Aufrufs ACall; der Weg nennt sie hinter dem Aufruf, wenn sie anders heißen
/// („IStore.Load → TFileStore.Load“).</summary>
procedure TEffectRun.AddTargets(const AStep: TEffectStep; const ACall: TEffectCallFact);
var
  mTarget: TResolvedSymbol;
  mWay: TArray<string>;
  mDisplay: string;
begin
  if ACall.OpenTargets then
  begin
    Inc(FResult.Virtuals);
  end;
  for mTarget in ACall.Targets do
  begin
    mWay := TArray<string>.Create(ACall.Display);
    mDisplay := DisplayOf(mTarget.Container, mTarget.Name);
    if not SameText(mDisplay, ACall.Display) then
    begin
      mWay := mWay + [mDisplay];
    end;
    AddStep(AStep, mTarget, mWay, True);
  end;
end;

procedure TEffectRun.AddCalls(const AStep: TEffectStep; const AFacts: TEffectRoutineFacts);
var
  mCall: TEffectCallFact;
begin
  for mCall in AFacts.Calls do
  begin
    if mCall.Dispatched then
    begin
      AddTargets(AStep, mCall);
    end
    else
    begin
      AddStep(AStep, mCall.Callee, TArray<string>.Create(mCall.Display), AStep.Possible);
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
  FResult.Truncated := FResult.Truncated or mFacts.Cut;
  AddSites(AStep, mFacts);
  Inc(FResult.Pointers, mFacts.Pointers);
  Inc(FResult.Unresolved, mFacts.Unresolved);
  AddCalls(AStep, mFacts);
end;

/// <summary>Untersucht den Rumpf von AStep, wenn er noch nicht dran war und die Grenzen es erlauben.</summary>
procedure TEffectRun.Visit(const AStep: TEffectStep);
var
  mKey: string;
begin
  mKey := TRoutineBodies.RoutineKey(AStep.Symbol);
  if FVisited.ContainsKey(mKey) then
  begin
    Exit;
  end;
  if (FVisited.Count >= FSource.MaxRoutines) or FLookup.IsTimeUp then
  begin
    FResult.Truncated := True;
    Exit;
  end;
  FVisited.Add(mKey, True);
  Process(AStep);
end;

/// <summary>Arbeitet ASteps Ebene für Ebene ab, damit der erste Weg der kürzeste ist. Die Liste wächst dabei nur um
/// Schritte der nächsten Ebene.</summary>
procedure TEffectRun.Follow(ASteps: TList<TEffectStep>);
var
  mLevel, mNext: Integer;
begin
  for mLevel := 1 to FSource.Depth do
  begin
    mNext := 0;
    while (mNext < ASteps.Count) and not FResult.Truncated do
    begin
      if ASteps[mNext].Level = mLevel then
      begin
        Visit(ASteps[mNext]);
      end;
      Inc(mNext);
    end;
  end;
end;

/// <summary>Blieb eine Routine unter der Tiefe ungelesen? Erst am Ende zu fragen: Ein kürzerer Weg kann sie später
/// erreicht haben.</summary>
function TEffectRun.IsCutOff: Boolean;
var
  mKey: string;
begin
  for mKey in FCutOff.Keys do
  begin
    if not FVisited.ContainsKey(mKey) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TEffectRun.Run(const ARoutine: TResolvedSymbol): TRoutineEffects;
var
  mStart: TEffectStep;
begin
  FResult := Default(TRoutineEffects);
  FResult.Target := ARoutine.Name;
  FResult.Depth := FSource.Depth;
  mStart := Default(TEffectStep);
  mStart.Symbol := ARoutine;
  mStart.Level := 1;
  FCertain.Add(mStart);
  Follow(FCertain);
  Follow(FPossible);
  FResult.DepthReached := IsCutOff;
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
