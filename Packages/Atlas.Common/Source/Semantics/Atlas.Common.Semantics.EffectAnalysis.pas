/// <summary>Sammelt die Wirkungen einer Routine über mehrere Aufrufebenen: blockierende Aufrufe, VCL- bzw. FMX-Zugriff
/// und Threads.</summary>
/// <remarks>
/// Wirkungen einer Routine (#3928), auch über mehrere Aufrufebenen: blockierende Aufrufe (Datei, Netz, Prozess,
/// Warten), Zugriff auf VCL bzw. FMX und gestartete Threads. Wie „Kann auslösen“ (#2598, RaiseAnalysis) und die
/// Aufrufketten von blocking-call-in-main-thread (#3635), nur vorwärts: von der Routine zu dem, was sie aufruft.
/// - Je Rumpf: jeder Aufruf, genau aufgelöst über TNameResolver, auch ohne Klammern im Ausdruck (S := LadeText) und
///   über Getter und Setter einer Eigenschaft. Ein Aufruf mit Quelltext außerhalb der Bibliothek wird in der Breite bis
///   ASource.Depth verfolgt (der erste Weg ist der kürzeste); ein Aufruf der Bibliothek bzw. ohne Auflösung wird nach
///   Typ und Name eingeordnet (TKnownEffects, z. B. TFile.*, Sleep, TTask.Run). Der Typ ist die Klasse, die den
///   Aufgerufenen deklariert, sonst der Typ des Empfängers oder einer seiner Vorfahren bis zu dieser Klasse
///   (TIdHTTP.Get aus TIdCustomHTTP); ohne Auflösung der Name vor dem Punkt (TFile.ReadAllText ohne indizierte RTL).
/// - VCL-Zugriff: eine Routine, Eigenschaft, Variable oder ein Feld aus einer Unit Vcl.* bzw. FMX.*, mit Empfänger
///   (FLabel.Caption), ohne (Caption) und in with; auch hinter einer Eigenschaft, die ein eigener Nachfahre neu
///   deklariert. Typen, Konstanten und Aufzählungswerte sind kein Zugriff.
/// - Kein Aufruf ist eine Routine als Wert: @Routine, das Ergebnis der eigenen Funktion (LadeText := …), eine Prozedur
///   oder eine Funktion mit Parametern ohne Klammern und eine Funktion dort, wo ein Ereignis- oder Prozedurtyp steht.
/// - Offen (Unresolved, kein „kein VCL“) bleiben Namen, die sich nicht auflösen lassen, Eigenschaften ohne bekannten
///   Zugriff, asm-Blöcke und Routinen ohne lesbaren Rumpf. Nicht erfasst: was der Compiler selbst ruft (Operatoren,
///   Enumeratoren von for-in, Freigaben).
/// - Threads: die Tabelle und Konstruktoren von TThread-Nachfahren.
/// - Code in anonymen Methoden zählt nicht: TTask.Run(procedure …) läuft nicht im Aufrufer.
/// - Aufrufe über virtual bzw. ein Interface: verfolgt werden bis zu MaxTargets Umsetzungen aus dem Index
///   (TImplementationSites), nach allen sicheren Aufrufen. Ihre Stellen zählen als möglich (TEffectSite.Possible) und
///   nur, wenn es für die Art keine sichere gibt. Bleibt eine Umsetzung offen (Bibliothek, ohne Rumpf, zu viele), zählt
///   der Aufruf in Virtuals. „inherited“ ist statisch gebunden.
/// - Methodenzeiger werden nicht geraten, sondern gezählt, mit und ohne Klammern (AProc(); AProc; FProcs[0]();
///   if FFilter then; if (FFilter) or FFilter = True then), nicht im Vergleich mit nil.
/// - Grenzen: MaxRoutines Rümpfe und TimeLimitMs je Lauf; danach Truncated, ebenso sobald Cancelled True liefert (die
///   Anfrage ist abgebrochen). Zeit und Abbruch gelten vor jedem Rumpf, vor jedem Aufruf, vor jedem Zugriff, der
///   aufzulösen ist (gleiche Namen je Rumpf einmal), und vor jeder Suche nach Umsetzungen, die je Methode nur einmal
///   läuft. Bleibt unterhalb von Depth eine Routine ungelesen, die auch kein kürzerer Weg erreicht: DepthReached. Was
///   je Rumpf gefunden wurde, hält TEffectCache je Routine, Dateiinhalt und Indexstand.</remarks>
unit Atlas.Common.Semantics.EffectAnalysis;

interface

uses
  System.SysUtils,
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
    /// <summary>Zeitgrenze oder Abbruch mitten im Rumpf: Was danach kommt, fehlt. Kommt nicht in den Zwischenspeicher.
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
    /// <summary>Ist die Anfrage abgebrochen? Der Lauf endet dann wie an der Zeitgrenze; nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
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
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Diagnostics,
  Atlas.Common.Index.ImplementationSites,
  Atlas.Common.Pascal.PropertyAccessors,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.ExpectedTypes,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Pascal.StepCalls,
  Atlas.Common.Pascal.SystemIntrinsics,
  Atlas.Common.Semantics.TypeKinds,
  Atlas.Text.Arrays,
  Atlas.Text.Names;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cPointerKinds = [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_];
  /// <summary>Aufgerufene Ausdrücke ohne eigenen Namen (FProcs[0](), FZeiger^(), Hole()()): immer ein Zeiger.
  /// </summary>
  cPointerNodes = [TSyntaxKind.IndexAccess, TSyntaxKind.Dereference, TSyntaxKind.Call];
  /// <summary>Knoten, unter denen kein Code der untersuchten Routine steht: eigene Rümpfe und Typangaben.</summary>
  cSkippedNodes = [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod, TSyntaxKind.TypeReference,
    TSyntaxKind.GenericArgs, TSyntaxKind.ArrayType, TSyntaxKind.SetType, TSyntaxKind.PointerType,
    TSyntaxKind.ProcedureType, TSyntaxKind.RecordType, TSyntaxKind.EnumType, TSyntaxKind.SubrangeType,
    TSyntaxKind.ClassOfType, TSyntaxKind.FileType];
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
    /// <summary>Abbruch aus TEffectSource; nil = nie.</summary>
    FCancelled: TFunc<Boolean>;
    /// <summary>Umsetzungen je Methode (TRoutineBodies.RoutineKey): Die Suche geht über alle Nachfahren.</summary>
    FTargets: TDictionary<string, TEffectTargets>;
    /// <summary>„THANDLEOBJECT.WAITFOR“, „TIDCUSTOMHTTP.*“: Methoden von Vorfahren der Klassen aus der Tabelle.
    /// </summary>
    FInherited: TDictionary<string, Boolean>;
    /// <summary>Typname und ob er ein Ereignis- oder Prozedurtyp ist.</summary>
    FProcedural: TDictionary<string, Boolean>;
    procedure FillInherited;
  public
    constructor Create(const ASource: TEffectSource);
    destructor Destroy; override;
    /// <summary>Ist die Zeit des Laufs abgelaufen oder die Anfrage abgebrochen?</summary>
    function IsTimeUp: Boolean;
    /// <summary>Schon gesuchte Umsetzungen je Methode.</summary>
    property Targets: TDictionary<string, TEffectTargets> read FTargets;
    /// <summary>Kann eine Klasse der Tabelle die Methode ADeclarer.AName geerbt haben? Erspart sonst je Aufruf der
    /// Bibliothek, den Typ des Empfängers zu bestimmen.</summary>
    function MayBeInherited(const ADeclarer, AName: string): Boolean;
    /// <summary>Ist ATypeName ein Ereignis- oder Prozedurtyp?</summary>
    function IsProcedural(const ATypeName: string): Boolean;
  end;

constructor TEffectLookup.Create(const ASource: TEffectSource);
begin
  inherited Create;
  FIndex := ASource.Index;
  FTimeLimitMs := ASource.TimeLimitMs;
  FCancelled := ASource.Cancelled;
  FClock := ASource.Clock;
  if not Assigned(FClock) then
  begin
    FClock := StopwatchClock();
  end;
  FTargets := TDictionary<string, TEffectTargets>.Create;
  FProcedural := TDictionary<string, Boolean>.Create;
  FInherited := nil;
end;

destructor TEffectLookup.Destroy;
begin
  FInherited.Free;
  FProcedural.Free;
  FTargets.Free;
  inherited Destroy;
end;

function TEffectLookup.IsTimeUp: Boolean;
begin
  Result := (Assigned(FCancelled) and FCancelled()) or (FClock() > FTimeLimitMs);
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

function TEffectLookup.IsProcedural(const ATypeName: string): Boolean;
begin
  if ATypeName = '' then
  begin
    Exit(False);
  end;
  if not FProcedural.TryGetValue(ATypeName, Result) then
  begin
    Result := TResolvedTypeKinds.IsProceduralName(ATypeName, FIndex);
    FProcedural.Add(ATypeName, Result);
  end;
end;

type
{$SCOPEDENUMS ON}
  /// <summary>Wozu ein Name dasteht: als Wert, vor einem Punkt, links von :=, als Feld bzw. Liste links von :=
  /// (Items[0] := …), hinter @ oder als Typ hinter is und as.</summary>
  TAccessUse = (Value, Receiver, Target, IndexTarget, Address, TypeName);

  /// <summary>Was an der Stelle eines Werts erwartet wird: unbekannt, ein Ereignis- bzw. Prozedurtyp oder etwas
  /// anderes.</summary>
  TExpectedValue = (Unknown, Procedural, Plain);
{$SCOPEDENUMS OFF}

  /// <summary>Durchgang durch einen Rumpf.</summary>
  TEffectScan = record
    /// <summary>Gehört dem Lauf.</summary>
    Lookup: TEffectLookup;
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    FileName: string;
    /// <summary>Die untersuchte Routine: Name für „inherited;“ ohne Namen, Klasse für Aufrufe ohne Empfänger.</summary>
    Own: TResolvedSymbol;
    /// <summary>Schon ausgewertete Zugriffe (AccessKey) und Eigenschaften: Dieselbe Stelle ändert nichts mehr. Gehört
    /// dem Aufrufer.</summary>
    Done: TDictionary<string, Boolean>;
    /// <summary>Namen, die nur in einem Teil des Rumpfs gelten (var im Rumpf, on E: …). Gehört dem Aufrufer.</summary>
    Scoped: TDictionary<string, Boolean>;
    /// <summary>So viele with-Anweisungen umgeben die Stelle: Derselbe Name meint dort etwas anderes.</summary>
    WithDepth: Integer;
    Facts: TEffectRoutineFacts;
    procedure CollectScoped(ABlock: TSyntaxNode);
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
    procedure AddRoutine(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol);
    procedure AddCall(ACallee: TSyntaxNode);
    function ExpectedValue(ANode: TSyntaxNode): TExpectedValue;
    function IsRoutineValue(ANode: TSyntaxNode; const ARoutine: TResolvedSymbol): Boolean;
    function IsPointerCall(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
    function FindAccessor(const AProperty: TResolvedSymbol; AWrite: Boolean; out AAccessor: TResolvedSymbol): Boolean;
    procedure AddProperty(ANode: TSyntaxNode; const AProperty: TResolvedSymbol; AWrite: Boolean);
    procedure AddData(ANode: TSyntaxNode; const AData: TResolvedSymbol);
    function IsOpenElement(ABase: TSyntaxNode): Boolean;
    procedure AddIndexed(ANode: TSyntaxNode);
    procedure AddUnknown(ANode: TSyntaxNode);
    function AccessKey(ANode: TSyntaxNode): string;
    function Examine(ANode: TSyntaxNode): Boolean;
    procedure AddAccess(ANode: TSyntaxNode);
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

/// <summary>Ist ANode der Name vor den Typargumenten (Foo in Foo&lt;T&gt;)? Dann steht der Knoten darüber für ihn.
/// </summary>
function IsGenericName(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.MemberAccess) and (ANode.Parent[0] = ANode) and
    (ANode.Parent.FindChild(TSyntaxKind.GenericArgs) <> nil);
end;

/// <summary>Steht ANode links von :=?</summary>
function IsAssigned(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.AssignStatement) and (ANode.Parent[0] = ANode);
end;

/// <summary>Wozu der Name ANode dasteht.</summary>
function UseOf(ANode: TSyntaxNode): TAccessUse;
var
  mParent: TSyntaxNode;
begin
  Result := TAccessUse.Value;
  mParent := ANode.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  if mParent[0] <> ANode then
  begin
    if (mParent.Kind = TSyntaxKind.BinaryExpr) and MatchText(mParent.Name, ['is', 'is not', 'as']) then
    begin
      Result := TAccessUse.TypeName;
    end;
    Exit;
  end;
  case mParent.Kind of
    TSyntaxKind.AssignStatement:
      Result := TAccessUse.Target;
    TSyntaxKind.MemberAccess:
      Result := TAccessUse.Receiver;
    TSyntaxKind.AddressOf:
      Result := TAccessUse.Address;
    TSyntaxKind.IndexAccess:
      if IsAssigned(mParent) then
      begin
        Result := TAccessUse.IndexTarget;
      end;
  else
    // Übrige Arten: ein Wert.
  end;
end;

/// <summary>Kette ohne Klammern und Typargumente wie im Quelltext („FKunde.Name“, „inherited Caption“); '' bei anderen
/// Ausdrücken.</summary>
function ChainText(ANode: TSyntaxNode): string;
begin
  Result := '';
  if (ANode.Kind = TSyntaxKind.Identifier) or ((ANode.Kind = TSyntaxKind.InheritedExpr) and (ANode.ChildCount = 0)) then
  begin
    Result := ANode.Name;
    if ANode.Kind = TSyntaxKind.InheritedExpr then
    begin
      Result := 'inherited ' + Result;
    end;
  end
  else if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) then
  begin
    Result := ChainText(ANode[0]);
    if Result <> '' then
    begin
      Result := Result + '.' + ANode.Name;
    end;
  end;
end;

/// <summary>Steht ANode, auch als Empfänger oder mit Index, links von := und heißt wie eine umgebende Routine? Dann
/// ist es deren Ergebnis, kein Aufruf.</summary>
function IsResultTarget(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := ANode;
  while (mNode.Parent <> nil) and (mNode.Parent[0] = mNode) and (mNode.Parent.Kind in [TSyntaxKind.MemberAccess,
    TSyntaxKind.IndexAccess, TSyntaxKind.Dereference]) do
  begin
    mNode := mNode.Parent;
  end;
  Result := False;
  if (ANode.Kind <> TSyntaxKind.Identifier) or not IsAssigned(mNode) then
  begin
    Exit;
  end;
  while (mNode <> nil) and not Result do
  begin
    Result := (mNode.Kind = TSyntaxKind.RoutineDecl) and SameText(TTextNames.LastPart(mNode.Name), ANode.Name);
    mNode := mNode.Parent;
  end;
end;

/// <summary>Trägt die Namen ein, die nur in einem Teil von ABlock gelten.</summary>
procedure TEffectScan.CollectScoped(ABlock: TSyntaxNode);
var
  mNames: TDictionary<string, Boolean>;
begin
  mNames := Scoped;
  ABlock.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mName: string;
    begin
      Result := not (ANode.Kind in cSkippedNodes);
      if ANode.Kind in [TSyntaxKind.InlineVar, TSyntaxKind.InlineConst, TSyntaxKind.ForStatement,
        TSyntaxKind.ForInStatement, TSyntaxKind.ExceptionHandler] then
      begin
        for mName in ANode.Name.Split([',']) do
        begin
          mNames.AddOrSetValue(UpperCase(mName), True);
        end;
      end;
    end);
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
var
  mWith: Integer;
begin
  if ANode.Kind in cSkippedNodes then
  begin
    Exit;
  end;
  mWith := Ord(ANode.Kind = TSyntaxKind.WithStatement);
  Inc(WithDepth, mWith);
  case ANode.Kind of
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
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.InheritedExpr, TSyntaxKind.IndexAccess:
      AddAccess(ANode);
    TSyntaxKind.AsmBlock:
      Inc(Facts.Unresolved);
  else
    // Übrige Arten: nur absteigen.
  end;
  Visit(ANode);
  Dec(WithDepth, mWith);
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
    mName := Own.Name;
  end;
  Result := Resolver.ResolveChain(Tree, FileName, TArray<string>.Create(mName), ACallee.StartOffset, True);
end;

/// <summary>Das Symbol, das ein Name ohne Klammern meint: bei Überladungen die ohne Pflichtparameter, sonst das erste;
/// leer ohne Fund.</summary>
function WithoutArguments(const AFound: TArray<TResolvedSymbol>): TResolvedSymbol;
var
  mSymbol: TResolvedSymbol;
begin
  for mSymbol in AFound do
  begin
    if (mSymbol.SymbolKind in cRoutineKinds) and (mSymbol.MinArgs = 0) then
    begin
      Exit(mSymbol);
    end;
  end;
  Result := TResolvedSymbol.Empty;
  if Length(AFound) > 0 then
  begin
    Result := AFound[0];
  end;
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
    AResolved := WithoutArguments(Resolver.ResolveAll(Tree, FileName, mPosition));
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
    Exit(TTextNames.BareTypeName(Own.Container));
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

/// <summary>Gehört AName zur Sprache selbst (Length, Exit, Integer)? Solche Namen stehen in keinem Index und bewirken
/// nichts.</summary>
function IsBuiltinName(const AName: string): Boolean;
begin
  Result := TSystemIntrinsics.IsKnown(AName) or TResolverText.IsBuiltinTypeName(AName);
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
  else if (mReceiver <> nil) or not IsBuiltinName(ACallee.Name) then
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

/// <summary>Verfolgt die aufgerufene Routine AResolved bzw. ordnet sie als Aufruf der Bibliothek ein.</summary>
procedure TEffectScan.AddRoutine(ACallee: TSyntaxNode; const AResolved: TResolvedSymbol);
var
  mKind: TEffectKind;
  mDisplay: string;
begin
  mDisplay := DisplayOf(AResolved.Container, AResolved.Name);
  if not IsLibrary(AResolved) then
  begin
    AddFollowed(ACallee, AResolved, mDisplay);
  end
  else if KindOf(ACallee, AResolved, mKind) then
  begin
    AddDirect(mKind, mDisplay, ACallee);
  end;
end;

procedure TEffectScan.AddCall(ACallee: TSyntaxNode);
var
  mResolved: TResolvedSymbol;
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
  // Ein erzeugter Rumpf kann aus Tausenden Aufrufen bestehen; jedes Auflösen kostet.
  if Lookup.IsTimeUp then
  begin
    Facts.Cut := True;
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
  if mResolved.SymbolKind in cRoutineKinds then
  begin
    AddRoutine(ACallee, mResolved);
  end
  else if mResolved.SymbolKind in cPointerKinds then
  begin
    // Variable, Feld oder Property als Aufruf, auch ohne Klammern: Methodenzeiger bzw. prozeduraler Typ.
    Inc(Facts.Pointers);
    AddData(ACallee, mResolved);
  end;
end;

/// <summary>Was an der Stelle des Werts ANode erwartet wird: links von :=, im Parameter eines Aufrufs bzw. in der
/// Angabe einer Variablen im Rumpf. In einem Ausdruck darum herum (Vergleich, Bedingung, vor einem Punkt) ist es nie
/// die Routine selbst.</summary>
function TEffectScan.ExpectedValue(ANode: TSyntaxNode): TExpectedValue;
const
  // Eingebaute Routinen, die einen Wert brauchen und nie den Zeiger selbst (anders SizeOf, Assigned, Finalize).
  cValueRoutines: array[0..12] of string = ('Abs', 'Chr', 'Concat', 'Copy', 'Length', 'Odd', 'Ord', 'Pred', 'Round',
    'Succ', 'Trunc', 'Write', 'Writeln');
var
  mNode, mParent: TSyntaxNode;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
  mTypeName: string;
begin
  mNode := TSyntaxNodes.OuterParens(ANode);
  mParent := mNode.Parent;
  mTypeName := '';
  case mParent.Kind of
    TSyntaxKind.AssignStatement:
      if Resolver.NodeType(Tree, FileName, mParent[0], mSymbol, mType, mTypeFound) then
      begin
        mTypeName := mSymbol.TypeName;
      end;
    TSyntaxKind.Call:
      begin
        mTypeName := TExpectedTypes.At(Resolver, Tree, FileName, mNode.StartPos);
        if (mTypeName = '') and MatchText(mParent[0].Name, cValueRoutines) then
        begin
          Exit(TExpectedValue.Plain);
        end;
        if (mTypeName = '') and SameText(mParent[0].Name, 'Exit') then
        begin
          mTypeName := Own.TypeName;
        end;
      end;
    TSyntaxKind.InlineVar, TSyntaxKind.InlineConst:
      begin
        if mParent[0].Kind = TSyntaxKind.ProcedureType then
        begin
          Exit(TExpectedValue.Procedural);
        end;
        if mParent[0].Kind = TSyntaxKind.TypeReference then
        begin
          mTypeName := mParent[0].Name;
        end;
      end;
    // In Mengen und Array-Literalen steht der erwartete Typ weiter außen.
    TSyntaxKind.SetConstructor, TSyntaxKind.IfExpr:
      ;
  else
    Exit(TExpectedValue.Plain);
  end;
  Result := TExpectedValue.Unknown;
  if Lookup.IsProcedural(mTypeName) then
  begin
    Result := TExpectedValue.Procedural;
  end
  else if mTypeName <> '' then
  begin
    Result := TExpectedValue.Plain;
  end;
end;

/// <summary>Steht der Name ANode der Routine ARoutine für sie selbst oder für das Ergebnis der eigenen Funktion, statt
/// sie aufzurufen?</summary>
function TEffectScan.IsRoutineValue(ANode: TSyntaxNode; const ARoutine: TResolvedSymbol): Boolean;
begin
  if (UseOf(ANode) = TAccessUse.Address) or IsResultTarget(ANode) then
  begin
    Exit(True);
  end;
  if ARoutine.SymbolKind = TIndexSymbolKind.Constructor_ then
  begin
    Exit(False);
  end;
  // Ohne Klammern läuft im Ausdruck nur eine Funktion, die keine Argumente verlangt. Der Name der eigenen Funktion ist
  // ihr Ergebnis (SetLength(Liste, 3) in Liste).
  Result := (ARoutine.TypeName = '') or (ARoutine.MinArgs > 0) or
    ((ANode.Kind = TSyntaxKind.Identifier) and SameText(ARoutine.Name, Own.Name) and
    SameText(ARoutine.Container, Own.Container) and TTextArrays.SameTexts(ARoutine.ParamTypes, Own.ParamTypes)) or
    (ExpectedValue(ANode) = TExpectedValue.Procedural);
end;

/// <summary>Steht ANode in einem Vergleich mit nil? Der fragt den Zeiger und ruft nichts auf.</summary>
function IsComparedWithNil(ANode: TSyntaxNode): Boolean;
var
  mParent, mOther: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := (mParent.Kind = TSyntaxKind.BinaryExpr) and MatchText(mParent.Name, ['=', '<>']);
  if Result then
  begin
    mOther := mParent[0];
    if mOther = ANode then
    begin
      mOther := mParent[mParent.ChildCount - 1];
    end;
    Result := SameText(TSyntaxNodes.Unparen(mOther).Name, 'nil');
  end;
end;

/// <summary>Ruft der Wert ANode von ASymbol eine Routine auf, weil ihr Ergebnis gebraucht wird und nicht der Zeiger
/// (if FFilter then)? Ist unbekannt, was die Stelle erwartet, gilt der Zeiger als weitergereicht.</summary>
function TEffectScan.IsPointerCall(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := TSyntaxNodes.OuterParens(ANode);
  if (mNode.Parent <> nil) and (UseOf(mNode) in [TAccessUse.Value, TAccessUse.Receiver]) and
    not IsComparedWithNil(mNode) and Lookup.IsProcedural(ASymbol.TypeName) then
  begin
    Result := ExpectedValue(ANode) = TExpectedValue.Plain;
  end;
end;

/// <summary>Feld oder Methode AName mit den Parametern der Eigenschaft AProperty in deren Typ, laut ihrer Unit AUnit;
/// ohne passende Überladung die erste.</summary>
function OwnAccessor(const AUnit: TUnitIndex; const AProperty: TResolvedSymbol; const AName: string; AWrite: Boolean;
  out AAccessor: TResolvedSymbol): Boolean;
var
  mPosition: Integer;
  mSymbol: TIndexSymbol;
  mParams: TArray<string>;
begin
  AAccessor := TResolvedSymbol.Empty;
  mParams := Copy(AProperty.ParamTypes);
  if AWrite then
  begin
    mParams := mParams + [AProperty.TypeName];
  end;
  Result := False;
  for mPosition in AUnit.SymbolsNamed(AName) do
  begin
    mSymbol := AUnit.Symbols[mPosition];
    if SameText(mSymbol.Container, AProperty.Container) and
      (not Result or TTextArrays.SameTexts(mSymbol.ParamTypes, mParams)) then
    begin
      AAccessor := TResolvedSymbol.FromIndex(AUnit, mSymbol);
      Result := True;
      if TTextArrays.SameTexts(mSymbol.ParamTypes, mParams) then
      begin
        Exit;
      end;
    end;
  end;
end;

/// <summary>Feld oder Methode hinter read bzw. write von AProperty, auch aus einem Vorfahren; bei read FPunkt.X das
/// Feld FPunkt.</summary>
function TEffectScan.FindAccessor(const AProperty: TResolvedSymbol; AWrite: Boolean; out AAccessor: TResolvedSymbol):
  Boolean;
const
  cKeywords: array[Boolean] of string = ('read', 'write');
var
  mName: string;
  mUnit: TUnitIndex;
  mOwner: TResolvedSymbol;
begin
  AAccessor := TResolvedSymbol.Empty;
  mName := TPropertyAccessors.Accessor(AProperty.Signature, cKeywords[AWrite]);
  if Pos('.', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('.', mName) - 1);
  end;
  Result := (mName <> '') and Resolver.DeclaringUnit(AProperty, mUnit) and
    (OwnAccessor(mUnit, AProperty, mName, AWrite, AAccessor) or
    (Resolver.ResolveTypeFrom(mUnit, AProperty.Container, mOwner) and
    Resolver.DeclaredMember(mOwner, mName, AAccessor)));
end;

/// <summary>Lesen bzw. Schreiben der Eigenschaft AProperty: Zugriff auf die VCL oder Aufruf ihres Getters bzw. Setters.
/// </summary>
procedure TEffectScan.AddProperty(ANode: TSyntaxNode; const AProperty: TResolvedSymbol; AWrite: Boolean);
var
  mKey: string;
  mAccessor: TResolvedSymbol;
begin
  mKey := TRoutineBodies.RoutineKey(AProperty) + '|' + BoolToStr(AWrite, True);
  if Done.ContainsKey(mKey) then
  begin
    Exit;
  end;
  Done.Add(mKey, True);
  if TKnownEffects.IsUiUnit(AProperty.UnitName) then
  begin
    AddDirect(TEffectKind.Vcl, DisplayOf(AProperty.Container, AProperty.Name), ANode);
  end
  else if not IsLibrary(AProperty) then
  begin
    if not FindAccessor(AProperty, AWrite, mAccessor) then
    begin
      Inc(Facts.Unresolved);
    end
    else if TKnownEffects.IsUiUnit(mAccessor.UnitName) then
    begin
      AddDirect(TEffectKind.Vcl, DisplayOf(AProperty.Container, AProperty.Name), ANode);
    end
    else if mAccessor.SymbolKind in cRoutineKinds then
    begin
      AddRoutine(ANode, mAccessor);
    end;
  end;
end;

/// <summary>Zugriff auf die Eigenschaft, Variable bzw. das Feld AData; Typen, Konstanten und lokale Namen bewirken
/// nichts.</summary>
procedure TEffectScan.AddData(ANode: TSyntaxNode; const AData: TResolvedSymbol);
var
  mUse: TAccessUse;
begin
  if AData.SymbolKind = TIndexSymbolKind.Property_ then
  begin
    mUse := UseOf(ANode);
    AddProperty(ANode, AData, (mUse = TAccessUse.Target) or ((mUse = TAccessUse.IndexTarget) and (AData.MaxArgs > 0)));
  end
  else if (AData.SymbolKind in cPointerKinds) and (AData.Kind = TResolvedKind.Symbol) and
    TKnownEffects.IsUiUnit(AData.UnitName) then
  begin
    AddDirect(TEffectKind.Vcl, DisplayOf(AData.Container, AData.Name), ANode);
  end;
end;

/// <summary>Könnte ABase[…] eine Default-Eigenschaft sein, die der Index nicht kennt? Nicht bei Arrays, Zeigern und
/// Strings. Ist schon ABase unbekannt, zählt es selbst.</summary>
function TEffectScan.IsOpenElement(ABase: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  if not Resolver.NodeType(Tree, FileName, ABase, mSymbol, mType, mTypeFound) then
  begin
    Exit(False);
  end;
  if mTypeFound then
  begin
    Result := mType.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType];
  end
  else if mSymbol.TypeName = '' then
  begin
    // Ohne Typnamen stehen anonyme Arrays (FZahlen: array of Integer); offen ist nur ein Typ, der erst aus dem
    // Anfangswert folgt.
    Result := mSymbol.Initializer <> nil;
  end
  else
  begin
    Result := not StartsText('array', mSymbol.TypeName) and not StartsText('^', mSymbol.TypeName) and
      not TResolverText.IsBuiltinTypeName(mSymbol.TypeName);
  end;
end;

/// <summary>Zugriff mit Index: die Default-Eigenschaft (Liste[0]); eine benannte (Liste.Items[0]) zählt an ihrem Namen.
/// </summary>
procedure TEffectScan.AddIndexed(ANode: TSyntaxNode);
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  if Resolver.NodeType(Tree, FileName, ANode, mSymbol, mType, mTypeFound) then
  begin
    if (mSymbol.SymbolKind = TIndexSymbolKind.Property_) and (mSymbol.MaxArgs > 0) then
    begin
      AddProperty(ANode, mSymbol, IsAssigned(ANode));
    end;
  end
  else if IsOpenElement(ANode[0]) then
  begin
    Inc(Facts.Unresolved);
  end;
end;

/// <summary>Name ohne Auflösung: offen, außer an Stellen, an denen er nichts bewirkt oder schon anders zählt.</summary>
procedure TEffectScan.AddUnknown(ANode: TSyntaxNode);
begin
  case UseOf(ANode) of
    // Vor einem Punkt entscheidet das Mitglied: Kennt der Index es, ist der Name ein Teil eines Unit-Namens.
    TAccessUse.Receiver, TAccessUse.Address, TAccessUse.TypeName:
      Exit;
  else
    // Übrige Verwendungen: offen.
  end;
  if ANode.Kind = TSyntaxKind.MemberAccess then
  begin
    AddUnresolved(ANode);
  end
  else if not IsBuiltinName(ANode.Name) then
  begin
    Inc(Facts.Unresolved);
  end;
end;

/// <summary>Schlüssel für Done: die Kette samt ihrer Verwendung; '', wenn derselbe Text anderswo im Rumpf etwas anderes
/// meinen kann.</summary>
function TEffectScan.AccessKey(ANode: TSyntaxNode): string;
var
  mUse: TAccessUse;
begin
  mUse := UseOf(ANode);
  if ANode.Kind = TSyntaxKind.IndexAccess then
  begin
    Result := ChainText(ANode[0]);
  end
  else
  begin
    Result := ChainText(ANode);
  end;
  if (Result = '') or (WithDepth > 0) then
  begin
    Exit('');
  end;
  Result := UpperCase(Result);
  if Scoped.ContainsKey(Result.Split(['.'])[0]) then
  begin
    Exit('');
  end;
  Result := Result + '|' + IntToStr(Ord(ANode.Kind = TSyntaxKind.IndexAccess)) + IntToStr(Ord(mUse));
end;

/// <summary>Wertet den Zugriff ANode aus; False, wenn dieselbe Kette an einer anderen Stelle etwas bewirken kann, weil
/// sie hier eine Routine nur nennt.</summary>
function TEffectScan.Examine(ANode: TSyntaxNode): Boolean;
var
  mResolved: TResolvedSymbol;
begin
  Result := True;
  if ANode.Kind = TSyntaxKind.IndexAccess then
  begin
    AddIndexed(ANode);
    Exit;
  end;
  if not Resolve(ANode, mResolved) then
  begin
    if mResolved.Kind = TResolvedKind.None then
    begin
      AddUnknown(ANode);
    end;
    Exit;
  end;
  if mResolved.SymbolKind in cRoutineKinds then
  begin
    Result := not IsRoutineValue(ANode, mResolved);
    if Result then
    begin
      AddRoutine(ANode, mResolved);
    end;
    Exit;
  end;
  AddData(ANode, mResolved);
  if mResolved.SymbolKind in cPointerKinds then
  begin
    // Als Zeiger weitergereicht, kann er anderswo aufgerufen werden.
    Result := not Lookup.IsProcedural(mResolved.TypeName);
    Inc(Facts.Pointers, Ord(IsPointerCall(ANode, mResolved)));
  end;
end;

/// <summary>Name, Mitglied oder Element, das nicht als Aufgerufenes in einem Aufruf steht: Zugriff auf Daten oder
/// Aufruf ohne Klammern.</summary>
procedure TEffectScan.AddAccess(ANode: TSyntaxNode);
var
  mKey: string;
begin
  if IsGenericName(ANode) or (IsCallee(ANode) and (ANode.Kind <> TSyntaxKind.IndexAccess)) then
  begin
    Exit;
  end;
  mKey := AccessKey(ANode);
  if (mKey <> '') and Done.ContainsKey(mKey) then
  begin
    Exit;
  end;
  if Lookup.IsTimeUp then
  begin
    Facts.Cut := True;
    Exit;
  end;
  if Examine(ANode) and (mKey <> '') then
  begin
    Done.AddOrSetValue(mKey, True);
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
    /// <summary>Bäume, die der Resolver bis zum Ende des Laufs festhält: Sonst stellte er je Name die Symbole der
    /// ganzen Unit neu zusammen.</summary>
    FPinned: TDictionary<TSyntaxTree, Boolean>;
    procedure Pin(ATree: TSyntaxTree; const AFileName: string);
    procedure ScanBody(ABlock: TSyntaxNode; var AScan: TEffectScan);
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
  FPinned := TDictionary<TSyntaxTree, Boolean>.Create;
end;

destructor TEffectRun.Destroy;
var
  mPin: Integer;
begin
  // Vor den Bäumen in FBodies.
  for mPin := 1 to FPinned.Count do
  begin
    FSource.Resolver.UnpinTree;
  end;
  FPinned.Free;
  FPossible.Free;
  FCertain.Free;
  FCutOff.Free;
  FVisited.Free;
  FLookup.Free;
  FBodies.Free;
  inherited Destroy;
end;

procedure TEffectRun.Pin(ATree: TSyntaxTree; const AFileName: string);
begin
  if not FPinned.ContainsKey(ATree) then
  begin
    FSource.Resolver.PinTree(ATree, AFileName);
    FPinned.Add(ATree, True);
  end;
end;

/// <summary>Durchläuft ABlock mit AScan; die Merker gelten nur für diesen Rumpf.</summary>
procedure TEffectRun.ScanBody(ABlock: TSyntaxNode; var AScan: TEffectScan);
begin
  AScan.Done := TDictionary<string, Boolean>.Create;
  AScan.Scoped := TDictionary<string, Boolean>.Create;
  try
    AScan.CollectScoped(ABlock);
    AScan.Visit(ABlock);
  finally
    AScan.Scoped.Free;
    AScan.Done.Free;
  end;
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
  Pin(mTree, ASymbol.FileName);
  mScan := Default(TEffectScan);
  mScan.Lookup := FLookup;
  mScan.Resolver := FSource.Resolver;
  mScan.Index := FSource.Index;
  mScan.Tree := mTree;
  mScan.FileName := ASymbol.FileName;
  mScan.Own := ASymbol;
  mScan.Facts.Found := True;
  ScanBody(mBlock, mScan);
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
    // Ohne lesbaren Rumpf (external, asm, Datei fehlt) ist offen, was die Routine tut.
    Inc(FResult.Unresolved);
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
