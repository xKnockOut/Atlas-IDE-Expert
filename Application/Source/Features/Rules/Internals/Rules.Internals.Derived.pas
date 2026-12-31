/// <summary>Ableitungscache einer Prüfung: Index, Routinen, Signaturen, Graphen und Token je Lauf einmal
/// berechnet.</summary>
/// <remarks>
/// Ableitungscache einer Prüfung: Index der Datei, Routinen,
/// Signaturen, Kontrollflussgraphen, Code-Token und Zeilentabelle werden je
/// Lauf einmal berechnet und von allen Regeln geteilt. Die Engine legt den
/// Cache an; ruft jemand Check direkt auf, liefert Open einen eigenen, der mit
/// der Interface-Variablen der Regel endet.
/// </remarks>
unit Rules.Internals.Derived;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.ControlFlow,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Semantics.NameResolver,
  Rules.Contract;

type
  /// <summary>Cache eines Laufs; besitzt die abgelegten Objekte.</summary>
  TRuleDerivedCache = class(TInterfacedObject, IRuleDerivedCache)
  private
    FValues: TObjectDictionary<string, TObject>;
  public
    /// <summary>Leerer Cache; er besitzt die abgelegten Objekte.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function TryGet(const AKey: string; out AValue: TObject): Boolean;
    /// <inheritdoc/>
    procedure Put(const AKey: string; AValue: TObject);
    /// <inheritdoc/>
    procedure Clear;
  end;

  /// <summary>Hülle für Werte ohne eigenes Objekt (Records, Arrays, Methodenreferenzen, Interfaces).</summary>
  TRuleDerivedValue<T> = class
  public
    Value: T;
    /// <summary>Hülle um den Wert AValue.</summary>
    constructor Create(const AValue: T);
  end;

  /// <summary>Prüft eine Routine (RoutineDecl mit Rumpf).</summary>
  TRuleRoutineVisit = reference to procedure(ARoutine: TSyntaxNode);

  /// <summary>Typisierte Zugriffe auf den Ableitungscache.</summary>
  TRuleDerived = class
  public
    /// <summary>Cache des Laufs, sonst ein neuer nur für den Aufrufer. Ergebnis in einer lokalen
    /// Interface-Variablen halten, solange abgeleitete Objekte benutzt werden.</summary>
    class function Open(const AContext: TRuleContext): IRuleDerivedCache; static;
    /// <summary>Objekt unter AKey; beim ersten Zugriff aus AFactory. Der Cache besitzt es.</summary>
    class function Get<T: class>(const ACache: IRuleDerivedCache; const AKey: string;
      const AFactory: TFunc<T>): T; static;
    /// <summary>TIndexExtractor.Extract(Tree, '') einmal je Lauf; leer ohne Baum.</summary>
    class function UnitIndex(const ACache: IRuleDerivedCache; const AContext: TRuleContext): TUnitIndex; static;
    /// <summary>Namensauflöser für alle Regeln des Laufs: Seine Antworten zu Units, Vorfahren und Helfern
    /// gelten für die ganze Datei, statt dass jede Regel sie neu sucht. Gehört dem Cache, nie freigeben.
    /// PinTree/UnpinTree paarweise wie bei einem eigenen; NameFilter nach Gebrauch zurücksetzen. Wer
    /// gleichzeitig einen zweiten Resolver braucht (ResolveNameFrom setzt den Zustand zurück), legt den
    /// zweiten selbst an.</summary>
    class function Resolver(const ACache: IRuleDerivedCache; const AContext: TRuleContext): TNameResolver; static;
    /// <summary>Für Regeln, die den Resolver erst bei Bedarf holen: Ist AResolver nil, Cache des Laufs nach ACache
    /// (hält ihn, solange AResolver benutzt wird), Resolver nach AResolver und dessen PinTree auf den Baum von
    /// AContext unter AFileName. Sonst nichts. UnpinTree bleibt Sache des Aufrufers.</summary>
    class procedure EnsurePinnedResolver(var ACache: IRuleDerivedCache; var AResolver: TNameResolver;
      const AContext: TRuleContext; const AFileName: string); static;
    /// <summary>Alle RoutineDecl mit Rumpf, auch lokale, in Baumreihenfolge.</summary>
    class function Routines(const ACache: IRuleDerivedCache; const AContext: TRuleContext): TArray<TSyntaxNode>; static;
    /// <summary>AVisit für jede Routine aus Routines, in Baumreihenfolge.</summary>
    class procedure EachRoutine(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      const AVisit: TRuleRoutineVisit); static;
    /// <summary>TFlowSignatures.FromTree der Datei; nil ohne Baum.</summary>
    class function FlowSignatures(const ACache: IRuleDerivedCache;
      const AContext: TRuleContext): TFlowSignatureLookup; static;
    /// <summary>Kontrollflussgraph der Routine mit FlowSignatures; Aufrufe von noreturn-Routinen beenden den Weg
    /// wie Abort (NoReturnLookup). Gehört dem Cache, nie freigeben.</summary>
    class function Graph(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      ARoutine: TSyntaxNode): TControlFlowGraph; static;
    /// <summary>Wie Graph, beendet den Weg aber auch bei Routinen der Datei, die nach ihrem Rumpf immer mit raise
    /// enden (RaisingRoutines). Nur für Regeln, die einen Weg hinter so einem Aufruf melden: Der Compiler kennt ihn
    /// nicht als Ende (W1035), und eine Anweisung dahinter ist seinetwegen da, nicht unerreichbar.</summary>
    class function RaisingGraph(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      ARoutine: TSyntaxNode): TControlFlowGraph; static;
    /// <summary>TFlowSignatures.RaisingRoutines der Datei (Kurznamen, klein); nil ohne Baum.</summary>
    class function RaisingRoutines(const ACache: IRuleDerivedCache;
      const AContext: TRuleContext): TArray<string>; static;
    /// <summary>Ist der Graph von ARoutine vollständig? Legt AGraph beim ersten Aufruf über Graph an.</summary>
    class function GraphComplete(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      ARoutine: TSyntaxNode; var AGraph: TControlFlowGraph): Boolean; static;
    /// <summary>Kennt die Datei oder der Index die Routine AName (Kurzname) nur als noreturn? Eine Deklaration in
    /// der Datei entscheidet allein; sonst müssen alle Symbole dieses Namens im Index noreturn tragen. Antworten
    /// werden je Datei gemerkt.</summary>
    class function NoReturnLookup(const ACache: IRuleDerivedCache;
      const AContext: TRuleContext): TFlowNoReturnLookup; static;
    /// <summary>Token ohne Kommentare und Direktiven.</summary>
    class function CodeTokens(const ACache: IRuleDerivedCache;
      const AContext: TRuleContext): TArray<TPascalToken>; static;
    /// <summary>CodeTokens ohne die Token in inaktiven Zweigen (AContext.InactiveRanges): read {$IFDEF BCB}GetObj
    /// {$ELSE}GetObject{$ENDIF} liest dann nur GetObject.</summary>
    class function ActiveCodeTokens(const ACache: IRuleDerivedCache;
      const AContext: TRuleContext): TArray<TPascalToken>; static;
    /// <summary>Zeile/Zeichen zu einem Offset ab 0 über die Zeilentabelle von TTextDocument
    /// (binäre Suche; CR, LF und CRLF sind Zeilenenden).</summary>
    class function PositionAt(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      AOffset: Integer): TTextPosition; static;
    /// <summary>Bereich [AStart, AEnd) als Zeilen/Zeichen.</summary>
    class function OffsetRange(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
      AStart, AEnd: Integer): TTextRange; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.TextDocument,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.UnitNames,
  Rules.Internals.Trees;

const
  cKeyUnitIndex = 'rules.unitIndex';
  cKeyRoutines = 'rules.routines';
  cKeyFlowSignatures = 'rules.flowSignatures';
  cKeyGraph = 'rules.graph:';
  cKeyNoReturn = 'rules.noReturn';
  cKeyRaising = 'rules.raising';
  cKeyRaisingGraph = 'rules.raisingGraph:';
  cKeyCodeTokens = 'rules.codeTokens';
  cKeyActiveCodeTokens = 'rules.activeCodeTokens';
  cKeyLines = 'rules.lines';
  cKeyResolver = 'rules.resolver';

{ TRuleDerivedCache }

constructor TRuleDerivedCache.Create;
begin
  inherited Create;
  FValues := TObjectDictionary<string, TObject>.Create([doOwnsValues]);
end;

destructor TRuleDerivedCache.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

function TRuleDerivedCache.TryGet(const AKey: string; out AValue: TObject): Boolean;
begin
  Result := FValues.TryGetValue(AKey, AValue);
end;

procedure TRuleDerivedCache.Put(const AKey: string; AValue: TObject);
begin
  // doOwnsValues gibt einen ersetzten Wert frei.
  FValues.AddOrSetValue(AKey, AValue);
end;

procedure TRuleDerivedCache.Clear;
begin
  FValues.Clear;
end;

type
  /// <summary>Gemerkte noreturn-Antworten einer Datei; gehört dem Cache.</summary>
  TNoReturnMemo = class
  public
    Own: TDictionary<string, Boolean>;
    Known: TDictionary<string, Boolean>;
    Index: ISymbolIndex;
    constructor Create;
    destructor Destroy; override;
    function Answer(const AName: string): Boolean;
  end;

{ TNoReturnMemo }

constructor TNoReturnMemo.Create;
begin
  inherited Create;
  Own := TDictionary<string, Boolean>.Create;
  Known := TDictionary<string, Boolean>.Create;
end;

destructor TNoReturnMemo.Destroy;
begin
  Known.Free;
  Own.Free;
  inherited Destroy;
end;

function TNoReturnMemo.Answer(const AName: string): Boolean;
var
  mKey: string;
begin
  mKey := LowerCase(AName);
  if Own.TryGetValue(mKey, Result) or Known.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  // System.SysUtils.Abort löst immer EAbort aus, auch ohne noreturn an der Deklaration (vor Delphi 13); nur eine
  // Routine der Datei gleichen Namens (oben) verdeckt es.
  if mKey = 'abort' then
  begin
    Exit(True);
  end;

  Result := (Index <> nil) and
    Index.HasSymbol(mKey,
      function(const ASymbol: TIndexSymbol): Boolean
      begin
        Result := ASymbol.HasDirective('noreturn');
      end) and
    not Index.HasSymbol(mKey,
      function(const ASymbol: TIndexSymbol): Boolean
      begin
        Result := not ASymbol.HasDirective('noreturn');
      end);
  Known.Add(mKey, Result);
end;

{ TRuleDerivedValue<T> }

constructor TRuleDerivedValue<T>.Create(const AValue: T);
begin
  inherited Create;
  Value := AValue;
end;

{ TRuleDerived }

class function TRuleDerived.Open(const AContext: TRuleContext): IRuleDerivedCache;
begin
  Result := AContext.Derived;
  if Result = nil then
  begin
    Result := TRuleDerivedCache.Create;
  end;
end;

class function TRuleDerived.Get<T>(const ACache: IRuleDerivedCache; const AKey: string;
  const AFactory: TFunc<T>): T;
var
  mValue: TObject;
begin
  if ACache.TryGet(AKey, mValue) then
  begin
    Exit(T(mValue));
  end;
  Result := AFactory();
  ACache.Put(AKey, Result);
end;

class function TRuleDerived.UnitIndex(const ACache: IRuleDerivedCache; const AContext: TRuleContext): TUnitIndex;
var
  mValue: TObject;
  mIndex: TUnitIndex;
begin
  if ACache.TryGet(cKeyUnitIndex, mValue) then
  begin
    Exit(TRuleDerivedValue<TUnitIndex>(mValue).Value);
  end;
  mIndex := Default(TUnitIndex);
  if AContext.Tree <> nil then
  begin
    mIndex := TIndexExtractor.Extract(AContext.Tree, '');
    // Namenstabelle (wird erst beim ersten SymbolsNamed gebaut): Ohne sie sucht jede Regel je Name linear über
    // alle Symbole der Datei, je Methode also quadratisch.
    TUnitNames.Prepare(mIndex);
  end;
  ACache.Put(cKeyUnitIndex, TRuleDerivedValue<TUnitIndex>.Create(mIndex));
  Result := mIndex;
end;

class function TRuleDerived.Resolver(const ACache: IRuleDerivedCache; const AContext: TRuleContext): TNameResolver;
var
  mValue: TObject;
begin
  if ACache.TryGet(cKeyResolver, mValue) then
  begin
    Exit(TNameResolver(mValue));
  end;
  Result := TNameResolver.Create(AContext.Index, AContext.EnsureUnit, AContext.TreeUnits);
  Result.Namespaces := AContext.Namespaces;
  ACache.Put(cKeyResolver, Result);
end;

class procedure TRuleDerived.EnsurePinnedResolver(var ACache: IRuleDerivedCache; var AResolver: TNameResolver;
  const AContext: TRuleContext; const AFileName: string);
begin
  if AResolver = nil then
  begin
    ACache := Open(AContext);
    AResolver := Resolver(ACache, AContext);
    AResolver.PinTree(AContext.Tree, AFileName);
  end;
end;

class function TRuleDerived.Routines(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TArray<TSyntaxNode>;
var
  mValue: TObject;
  mFound: TList<TSyntaxNode>;
begin
  if ACache.TryGet(cKeyRoutines, mValue) then
  begin
    Exit(TRuleDerivedValue<TArray<TSyntaxNode>>(mValue).Value);
  end;
  Result := nil;
  if AContext.Tree <> nil then
  begin
    mFound := TList<TSyntaxNode>.Create;
    try
      AContext.Tree.Root.Walk(
        function(ANode: TSyntaxNode): Boolean
        begin
          if (ANode.Kind = TSyntaxKind.RoutineDecl) and (ANode.FindChild(TSyntaxKind.Block) <> nil) then
          begin
            mFound.Add(ANode);
          end;
          Result := True;
        end);
      Result := mFound.ToArray;
    finally
      mFound.Free;
    end;
  end;
  ACache.Put(cKeyRoutines, TRuleDerivedValue<TArray<TSyntaxNode>>.Create(Result));
end;

class procedure TRuleDerived.EachRoutine(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  const AVisit: TRuleRoutineVisit);
var
  mRoutine: TSyntaxNode;
begin
  for mRoutine in Routines(ACache, AContext) do
  begin
    AVisit(mRoutine);
  end;
end;

class function TRuleDerived.FlowSignatures(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TFlowSignatureLookup;
var
  mValue: TObject;
begin
  if ACache.TryGet(cKeyFlowSignatures, mValue) then
  begin
    Exit(TRuleDerivedValue<TFlowSignatureLookup>(mValue).Value);
  end;
  Result := nil;
  if AContext.Tree <> nil then
  begin
    Result := TFlowSignatures.FromTree(AContext.Tree.Root);
  end;
  ACache.Put(cKeyFlowSignatures, TRuleDerivedValue<TFlowSignatureLookup>.Create(Result));
end;

class function TRuleDerived.Graph(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  ARoutine: TSyntaxNode): TControlFlowGraph;
var
  mKey: string;
  mValue: TObject;
  mLookup: TFlowSignatureLookup;
begin
  mKey := cKeyGraph + IntToStr(ARoutine.StartOffset);
  if ACache.TryGet(mKey, mValue) then
  begin
    Exit(TControlFlowGraph(mValue));
  end;
  mLookup := FlowSignatures(ACache, AContext);
  Result := TControlFlowGraph.Build(ARoutine, mLookup, NoReturnLookup(ACache, AContext));
  ACache.Put(mKey, Result);
end;

class function TRuleDerived.RaisingRoutines(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TArray<string>;
var
  mValue: TObject;
begin
  if ACache.TryGet(cKeyRaising, mValue) then
  begin
    Exit(TRuleDerivedValue<TArray<string>>(mValue).Value);
  end;
  Result := nil;
  if AContext.Tree <> nil then
  begin
    Result := TFlowSignatures.RaisingRoutines(AContext.Tree.Root);
  end;
  ACache.Put(cKeyRaising, TRuleDerivedValue<TArray<string>>.Create(Result));
end;

/// <summary>ALookup, dazu die Routinen ANames.</summary>
function WithRaising(const ALookup: TFlowNoReturnLookup; const ANames: TArray<string>): TFlowNoReturnLookup;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := MatchText(AName, ANames) or ALookup(AName);
    end;
end;

class function TRuleDerived.RaisingGraph(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  ARoutine: TSyntaxNode): TControlFlowGraph;
var
  mKey: string;
  mValue: TObject;
  mNames: TArray<string>;
begin
  mNames := RaisingRoutines(ACache, AContext);
  if mNames = nil then
  begin
    Exit(Graph(ACache, AContext, ARoutine));
  end;
  mKey := cKeyRaisingGraph + IntToStr(ARoutine.StartOffset);
  if ACache.TryGet(mKey, mValue) then
  begin
    Exit(TControlFlowGraph(mValue));
  end;
  Result := TControlFlowGraph.Build(ARoutine, FlowSignatures(ACache, AContext),
    WithRaising(NoReturnLookup(ACache, AContext), mNames));
  ACache.Put(mKey, Result);
end;

class function TRuleDerived.GraphComplete(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  ARoutine: TSyntaxNode; var AGraph: TControlFlowGraph): Boolean;
begin
  if AGraph = nil then
  begin
    AGraph := Graph(ACache, AContext, ARoutine);
  end;
  Result := AGraph.Complete;
end;

class function TRuleDerived.NoReturnLookup(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TFlowNoReturnLookup;
var
  mValue: TObject;
  mMemo: TNoReturnMemo;
  mVerdict: TPair<string, Boolean>;
  mOld: Boolean;
begin
  if ACache.TryGet(cKeyNoReturn, mValue) then
  begin
    mMemo := TNoReturnMemo(mValue);
  end
  else
  begin
    mMemo := TNoReturnMemo.Create;
    mMemo.Index := AContext.Index;
    if AContext.Tree <> nil then
    begin
      // Eine Routine der Datei entscheidet allein; noreturn steht nur an der Deklaration, der Kopf der
      // Implementierung darf es weglassen.
      for mVerdict in TFlowSignatures.NoReturnVerdicts(AContext.Tree.Root) do
      begin
        if not mMemo.Own.TryGetValue(mVerdict.Key, mOld) or (mVerdict.Value and not mOld) then
        begin
          mMemo.Own.AddOrSetValue(mVerdict.Key, mVerdict.Value);
        end;
      end;
    end;
    ACache.Put(cKeyNoReturn, mMemo);
  end;
  Result :=
    function(const AName: string): Boolean
    begin
      Result := mMemo.Answer(AName);
    end;
end;

class function TRuleDerived.CodeTokens(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TArray<TPascalToken>;
var
  mValue: TObject;
  mTokens: TArray<TPascalToken>;
  mToken: TPascalToken;
  mCount: Integer;
begin
  if ACache.TryGet(cKeyCodeTokens, mValue) then
  begin
    Exit(TRuleDerivedValue<TArray<TPascalToken>>(mValue).Value);
  end;
  Result := nil;
  if AContext.Tree <> nil then
  begin
    mTokens := AContext.Tree.Tokens;
    SetLength(Result, Length(mTokens));
    mCount := 0;
    for mToken in mTokens do
    begin
      if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
      begin
        Result[mCount] := mToken;
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  end;
  ACache.Put(cKeyCodeTokens, TRuleDerivedValue<TArray<TPascalToken>>.Create(Result));
end;

function PosBefore(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or ((A.Line = B.Line) and (A.Character < B.Character));
end;

/// <summary>Liegt APos in einem der Bereiche ARanges?</summary>
function InAnyRange(const APos: TTextPosition; const ARanges: TArray<TTextRange>): Boolean;
var
  mRange: TTextRange;
begin
  for mRange in ARanges do
  begin
    if not PosBefore(APos, mRange.StartPos) and PosBefore(APos, mRange.EndPos) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TRuleDerived.ActiveCodeTokens(const ACache: IRuleDerivedCache;
  const AContext: TRuleContext): TArray<TPascalToken>;
var
  mValue: TObject;
  mToken: TPascalToken;
  mCount: Integer;
begin
  if ACache.TryGet(cKeyActiveCodeTokens, mValue) then
  begin
    Exit(TRuleDerivedValue<TArray<TPascalToken>>(mValue).Value);
  end;
  Result := CodeTokens(ACache, AContext);
  if AContext.InactiveRanges <> nil then
  begin
    Result := Copy(Result);
    mCount := 0;
    for mToken in Result do
    begin
      if not InAnyRange(mToken.StartPos, AContext.InactiveRanges) then
      begin
        Result[mCount] := mToken;
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  end;
  ACache.Put(cKeyActiveCodeTokens, TRuleDerivedValue<TArray<TPascalToken>>.Create(Result));
end;

class function TRuleDerived.PositionAt(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  AOffset: Integer): TTextPosition;
var
  mValue: TObject;
  mLines: ITextDocument;
begin
  if ACache.TryGet(cKeyLines, mValue) then
  begin
    mLines := TRuleDerivedValue<ITextDocument>(mValue).Value;
  end
  else
  begin
    mLines := TTextDocument.Create('', 'objectpascal', 0, AContext.Text);
    ACache.Put(cKeyLines, TRuleDerivedValue<ITextDocument>.Create(mLines));
  end;
  Result := mLines.PositionAt(AOffset);
end;

class function TRuleDerived.OffsetRange(const ACache: IRuleDerivedCache; const AContext: TRuleContext;
  AStart, AEnd: Integer): TTextRange;
begin
  Result := TTextRange.Create(PositionAt(ACache, AContext, AStart), PositionAt(ACache, AContext, AEnd));
end;

end.
