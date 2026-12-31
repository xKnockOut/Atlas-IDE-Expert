/// <summary>Regel use-after-free: Objekt nach Free weiter benutzt.</summary>
/// <remarks>
/// Regel use-after-free aus Rules.Internals.Builtin.Flow (#269): Nach X.Free, X.Destroy, X.DisposeOf,
/// FreeAndNil(X) oder Dispose(X) liest ein Weg des Kontrollflusses X wieder. Eine Zuweisung an X, die Übergabe als
/// Argument und @X beenden den Weg; Assigned(X) und Vergleiche mit nil trennen ihn. Bei einem Feld der Klasse
/// beendet auch der Aufruf einer eigenen Methode den Weg, ebenso inherited: Sie kann das Feld neu belegen. Ebenso
/// beenden ihn eine Zuweisung an eine Variable, die mit absolute auf X liegt (oder X auf ihr), und der Aufruf einer
/// lokalen Routine: Sie kann die Variablen der umgebenden Routine neu setzen. Im Rumpf eines with kann X ein Mitglied
/// des with-Objekts sein: dort keine Meldung (außer Self.X). Ein Feld, das eine Schleife bis zu seiner Änderung
/// freigibt (while Assigned(FErster) do FErster.Free), setzt der Destruktor neu. Führen mehrere Wege von
/// Freigaben zum selben Zugriff, trägt der Befund jede Freigabe als weitere Stelle (#2569, höchstens fünf) und
/// den kürzesten Weg von einer Freigabe zum Zugriff als Schritte (#2574).
/// </remarks>
unit Rules.Internals.Builtin.Flow.UseAfterFree;

interface

uses
  Rules.Contract;

type
  TUseAfterFreeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

const
  cUseAfterFreeRuleId = 'use-after-free';

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.ControlFlow,
  Rules.Internals.Derived,
  Rules.Internals.Builtin.Flow.Shared,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Related,
  Rules.Internals.Builtin.Flow.Paths,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TFlowUseAfterFreeText = (FreedAndNil, Freed, JumpToFree, Title, FreedIn, FreedAndNilIn, StepFreed,
    StepFreedAndNil, StepAccess, StepAccessNil);

const
  cTexts: array[TFlowUseAfterFreeText] of TAtlasText = (
    (De: '%s wurde in Zeile %d mit FreeAndNil freigegeben und ist hier nil.';
     En: '%s was freed with FreeAndNil in line %d and is nil here.'),
    (De: '%s wurde in Zeile %d freigegeben und wird hier wieder gelesen.';
     En: '%s was freed in line %d and is read here again.'),
    (De: 'Zur Freigabe in Zeile %d springen'; En: 'Jump to the free in line %d'),
    (De: 'Objekt nach Free weiter benutzt'; En: 'Object still used after Free'),
    (De: 'freigegeben in %s'; En: 'freed in %s'),
    (De: 'mit FreeAndNil freigegeben in %s'; En: 'freed with FreeAndNil in %s'),
    (De: '%s freigegeben'; En: '%s freed'),
    (De: '%s mit FreeAndNil freigegeben'; En: '%s freed with FreeAndNil'),
    (De: 'Zugriff auf %s nach Free'; En: 'access to %s after Free'),
    (De: 'Zugriff auf %s, das nil ist'; En: 'access to %s, which is nil'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Zugriff nach Freigabe mit allen Freigaben, von denen ein Weg zu ihm führt (#2569). Meldung,
  /// Konfidenz und Korrektur stammen von der ersten Freigabe in Quelltextreihenfolge, die ihn erreicht.</summary>
  TUseHit = record
    Access: TSyntaxNode;
    Confidence: TRuleConfidence;
    Message: string;
    Fixes: TArray<TRuleFix>;
    Path: string;
    ToNil: Boolean;
    Frees: TArray<TSyntaxNode>;
    /// <summary>Kürzeste Kette von Knoten von einer Freigabe zum Zugriff (#2574).</summary>
    Chain: TArray<TFlowNode>;
  end;

  /// <summary>Prüfung einer Unit für use-after-free; hält den Graphen der Routine, die Freigabe und den Stand des
  /// gerade untersuchten Knotens.</summary>
  TUseAfterFreeCheck = class
  strict private
    FReport: IRuleReport;
    FFileName: string;
    FRoutineName: string;
    FGraph: TControlFlowGraph;
    FHits: TArray<TUseHit>;
    FTrace: TFlowPathTrace;
    FFree: TFlowNode;
    FPath: string;
    FToNil: Boolean;
    FUses: TArray<TSyntaxNode>;
    FStops: Boolean;
    FGuarded: Boolean;
    /// <summary>Felder und Methoden der Klasse der aktuellen Routine.</summary>
    FFields: TArray<string>;
    FMethods: TArray<string>;
    /// <summary>Lokale Routinen der aktuellen Routine; ihr Aufruf kann jede Variable neu belegen.</summary>
    FNested: TArray<string>;
    /// <summary>absolute-Paare der aktuellen Routine als "alias|ziel" in Kleinschreibung.</summary>
    FAbsolute: TArray<string>;
    /// <summary>Namen, die mit FPath über absolute denselben Speicher teilen.</summary>
    FPathAliases: TArray<string>;
    /// <summary>Ist FPath ein Feld der Klasse? Dann kann eine eigene Methode es neu belegen.</summary>
    FIsField: Boolean;
    function CallsOwnMethod(AStatement: TSyntaxNode; const ANames: TArray<string>;
    AWithInherited: Boolean): Boolean;
    procedure CollectMembers(ARoot, ARoutine: TSyntaxNode);
    procedure CollectLocals(ARoutine: TSyntaxNode);
    function AliasesOf(const APath: string): TArray<string>;
    function HitAt(AOffset: Integer): Integer;
    procedure AddHit(AAccess: TSyntaxNode; AConfidence: TRuleConfidence; const AMessage: string;
      const AFixes: TArray<TRuleFix>; const AChain: TArray<TFlowNode>);
    function TotalLength(const AChain: TArray<TFlowNode>): Integer;
    function FreePlaces(const AHit: TUseHit): TArray<TRuleRelated>;
    function PathOf(const AHit: TUseHit): TArray<TRuleStep>;
    procedure FlushHits;
    function VisitAccess(ANode: TSyntaxNode): Integer;
    procedure VisitArgument(const ACallee: string; AArgument: TSyntaxNode);
    procedure VisitCall(ANode: TSyntaxNode);
    function VisitAddress(ANode: TSyntaxNode): Integer;
    procedure VisitBinary(ANode: TSyntaxNode);
    function FirstChildToVisit(ANode: TSyntaxNode): Integer;
    procedure Visit(ARoot: TSyntaxNode);
    procedure Inspect(ASyntax: TSyntaxNode);
    function StopsAt(ANode: TFlowNode): Boolean;
    procedure ReportAccess(ANode: TFlowNode; AAccess: TSyntaxNode);
    function WalksOn(ANode: TFlowNode): Boolean;
    procedure Follow(AFree: TFlowNode; const APath: string; AToNil: Boolean);
    procedure CheckGraph;
  public
    constructor Create(const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run(const AContext: TRuleContext);
  end;

{ TUseAfterFreeCheck }

constructor TUseAfterFreeCheck.Create(const AReport: IRuleReport);
begin
  inherited Create;
  FReport := AReport;
  FTrace := TFlowPathTrace.Create;
end;

destructor TUseAfterFreeCheck.Destroy;
begin
  FTrace.Free;
  inherited Destroy;
end;

/// <summary>Ruft AStatement eine Methode der eigenen Klasse oder geerbt auf (Reset; Self.Reset(1); inherited Reset)?
/// Sie kann ein Feld neu belegen (FList.Free; Reset; FList.Add(…)). ANames sind die Namen
/// der Methoden bzw. lokalen Routinen; inherited zählt nur mit AWithInherited.</summary>
function TUseAfterFreeCheck.CallsOwnMethod(AStatement: TSyntaxNode; const ANames: TArray<string>;
  AWithInherited: Boolean): Boolean;
var
  mTarget: TSyntaxNode;
  mName: string;
begin
  Result := False;
  if (AStatement = nil) or (AStatement.Kind <> TSyntaxKind.CallStatement) then
  begin
    Exit;
  end;
  mName := AStatement.Name;
  if AStatement.ChildCount > 0 then
  begin
    mTarget := AStatement[0];
    if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
    begin
      mTarget := mTarget[0];
    end;
    // inherited Laden; ruft die Methode des Vorfahren für Self auf (ACBr: FreeAndNil(FListe); inherited
    // CarregaAliquotas; FListe.Add(…)).
    if mTarget.Kind = TSyntaxKind.InheritedExpr then
    begin
      Exit(AWithInherited);
    end;
    // Name oder Self.Name.
    mName := FreedPath(mTarget);
  end;
  Result := (mName <> '') and MatchText(mName, ANames);
end;

/// <summary>Lokale Routinen und absolute-Paare (Y: T absolute X) der Routine ARoutine.</summary>
procedure TUseAfterFreeCheck.CollectLocals(ARoutine: TSyntaxNode);
var
  mSection, mDecl: TSyntaxNode;
  mIndex, mInner: Integer;
  mTarget, mName: string;
begin
  FNested := nil;
  FAbsolute := nil;
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    mSection := ARoutine[mIndex];
    if mSection.Kind = TSyntaxKind.RoutineDecl then
    begin
      FNested := FNested + [ShortName(mSection.Name)];
    end
    else if mSection.Kind = TSyntaxKind.VarSection then
    begin
      for mInner := 0 to mSection.ChildCount - 1 do
      begin
        mDecl := mSection[mInner];
        // Y: T absolute X: das zweite Kind ist das Ziel.
        if (mDecl.Kind <> TSyntaxKind.VarDecl) or not mDecl.IsAbsolute or (mDecl.ChildCount < 2) then
        begin
          Continue;
        end;
        mTarget := FreedPath(mDecl[1]);
        if mTarget = '' then
        begin
          Continue;
        end;
        for mName in mDecl.Name.Split([',']) do
        begin
          FAbsolute := FAbsolute + [LowerCase(Trim(mName) + '|' + mTarget)];
        end;
      end;
    end;
  end;
end;

/// <summary>Namen, die über absolute mit APath denselben Speicher teilen (beide Richtungen, eine Stufe).
/// </summary>
function TUseAfterFreeCheck.AliasesOf(const APath: string): TArray<string>;
var
  mPair: string;
  mParts: TArray<string>;
begin
  Result := nil;
  for mPair in FAbsolute do
  begin
    mParts := mPair.Split(['|']);
    if SameText(mParts[0], APath) then
    begin
      Result := Result + [mParts[1]];
    end
    else if SameText(mParts[1], APath) then
    begin
      Result := Result + [mParts[0]];
    end;
  end;
end;

procedure TUseAfterFreeCheck.CollectMembers(ARoot, ARoutine: TSyntaxNode);
var
  mClass, mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
  mIndex: Integer;
begin
  FFields := nil;
  FMethods := nil;
  if ClassOf(ARoutine) = '' then
  begin
    Exit;
  end;
  mClass := FindClassType(ARoot, DeclaredClassName(ClassOf(ARoutine)));
  FFields := ClassFields(mClass);
  if mClass = nil then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(mClass);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl] then
      begin
        FMethods := FMethods + [ShortName(mNode.Name)];
        Continue;
      end;
      for mIndex := 0 to mNode.ChildCount - 1 do
      begin
        if mNode[mIndex].Kind <> TSyntaxKind.TypeSection then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Index des Zugriffs bei AOffset in FHits; -1, wenn er noch nicht gefunden ist.</summary>
function TUseAfterFreeCheck.HitAt(AOffset: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FHits) do
  begin
    if FHits[mIndex].Access.StartOffset = AOffset then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Knoten des Wegs vom Anfang der Routine über AChain (von der Freigabe zum Zugriff); ein Anfang ohne Weg
/// zählt wie die ganze Routine.</summary>
function TUseAfterFreeCheck.TotalLength(const AChain: TArray<TFlowNode>): Integer;
var
  mEntry: TArray<TFlowNode>;
begin
  mEntry := TFlowPathSteps.ChainFromEntry(FGraph, AChain[0]);
  Result := Length(AChain);
  if mEntry = nil then
  begin
    Inc(Result, FGraph.Nodes.Count);
  end
  else
  begin
    Inc(Result, Length(mEntry) - 1);
  end;
end;

/// <summary>Fügt AFree nach der Stelle im Quelltext sortiert in AFrees ein.</summary>
procedure InsertFree(var AFrees: TArray<TSyntaxNode>; AFree: TSyntaxNode);
var
  mAt: Integer;
begin
  mAt := Length(AFrees);
  while (mAt > 0) and (AFrees[mAt - 1].StartOffset > AFree.StartOffset) do
  begin
    Dec(mAt);
  end;
  Insert(AFree, AFrees, mAt);
end;

/// <summary>Nimmt den Zugriff AAccess auf; ein weiterer Weg von derselben Art (gleicher Name, gleiches FreeAndNil)
/// mit anderer Freigabe ergänzt nur diese. Gemeldet wird erst FlushHits, wenn alle Freigaben der Routine
/// verfolgt sind.</summary>
procedure TUseAfterFreeCheck.AddHit(AAccess: TSyntaxNode; AConfidence: TRuleConfidence; const AMessage: string;
  const AFixes: TArray<TRuleFix>; const AChain: TArray<TFlowNode>);
var
  mIndex, mFree: Integer;
  mHit: TUseHit;
begin
  mIndex := HitAt(AAccess.StartOffset);
  if mIndex < 0 then
  begin
    mHit := Default(TUseHit);
    mHit.Access := AAccess;
    mHit.Confidence := AConfidence;
    mHit.Message := AMessage;
    mHit.Fixes := AFixes;
    mHit.Path := FPath;
    mHit.ToNil := FToNil;
    mHit.Frees := [FFree.Syntax];
    mHit.Chain := AChain;
    FHits := FHits + [mHit];
    Exit;
  end;
  if not SameText(FHits[mIndex].Path, FPath) or (FHits[mIndex].ToNil <> FToNil) then
  begin
    Exit;
  end;
  // Führen mehrere Wege zum Zugriff, zeigt der Befund den kürzesten vom Anfang der Routine an (#2574).
  if (AChain <> nil) and ((FHits[mIndex].Chain = nil) or (TotalLength(AChain) < TotalLength(FHits[mIndex].Chain))) then
  begin
    FHits[mIndex].Chain := AChain;
  end;
  for mFree := 0 to High(FHits[mIndex].Frees) do
  begin
    if FHits[mIndex].Frees[mFree] = FFree.Syntax then
    begin
      Exit;
    end;
  end;
  InsertFree(FHits[mIndex].Frees, FFree.Syntax);
end;

/// <summary>Die Freigaben des Treffers als weitere Stellen, in Quelltextreihenfolge.</summary>
function TUseAfterFreeCheck.FreePlaces(const AHit: TUseHit): TArray<TRuleRelated>;
var
  mFree: TSyntaxNode;
  mTexts: TFlowUseAfterFreeText;
begin
  Result := nil;
  mTexts := TFlowUseAfterFreeText.FreedIn;
  if AHit.ToNil then
  begin
    mTexts := TFlowUseAfterFreeText.FreedAndNilIn;
  end;
  for mFree in AHit.Frees do
  begin
    Result := Result + [TRuleRelatedPlaces.Place(FFileName, NodeRange(mFree), cTexts[mTexts].Fmt([FRoutineName]))];
  end;
end;

/// <summary>Der Weg zum Zugriff als Schritte: die Bedingungen und Schleifen bis zur Freigabe, die Freigabe, die
/// Bedingungen und Schleifen dazwischen, der Zugriff (#2574); nil ohne Weg.</summary>
function TUseAfterFreeCheck.PathOf(const AHit: TUseHit): TArray<TRuleStep>;
var
  mFreed, mAccess: TFlowUseAfterFreeText;
begin
  Result := nil;
  if Length(AHit.Chain) < 2 then
  begin
    Exit;
  end;
  mFreed := TFlowUseAfterFreeText.StepFreed;
  mAccess := TFlowUseAfterFreeText.StepAccess;
  if AHit.ToNil then
  begin
    mFreed := TFlowUseAfterFreeText.StepFreedAndNil;
    mAccess := TFlowUseAfterFreeText.StepAccessNil;
  end;
  // Erst der Weg vom Anfang der Routine zur Freigabe (welcher Zweig führt dorthin), dann der zum Zugriff.
  Result := TFlowPathSteps.Between(TFlowPathSteps.ChainFromEntry(FGraph, AHit.Chain[0]));
  Result := Result + [TRuleRelatedPlaces.Step('', NodeRange(AHit.Chain[0].Syntax), TRuleStepKind.Freeing,
    cTexts[mFreed].Fmt([AHit.Path]))];
  Result := Result + TFlowPathSteps.Between(AHit.Chain);
  Result := Result + [TRuleRelatedPlaces.Step('', NodeRange(AHit.Access), TRuleStepKind.Access,
    cTexts[mAccess].Fmt([AHit.Path]))];
end;

/// <summary>Meldet die gesammelten Zugriffe der Routine in der Reihenfolge, in der sie gefunden wurden.</summary>
procedure TUseAfterFreeCheck.FlushHits;
var
  mHit: TUseHit;
begin
  for mHit in FHits do
  begin
    TRuleRelatedPlaces.Add(FReport, NodeRange(mHit.Access), mHit.Message, mHit.Confidence, mHit.Fixes,
      FreePlaces(mHit), PathOf(mHit));
  end;
  FHits := nil;
end;

/// <summary>X.…, X[…], X^: ein Zugriff; danach nicht mehr in X selbst absteigen.</summary>
function TUseAfterFreeCheck.VisitAccess(ANode: TSyntaxNode): Integer;
begin
  Result := 0;
  if (ANode.ChildCount > 0) and SameText(FreedPath(ANode[0]), FPath) then
  begin
    // Nach FreeAndNil ist ein weiteres Free harmlos.
    if not (FToNil and (ANode.Kind = TSyntaxKind.MemberAccess) and SameText(ANode.Name, 'Free')) then
    begin
      FUses := FUses + [ANode[0]];
    end;
    Result := 1;
  end;
end;

procedure TUseAfterFreeCheck.VisitArgument(const ACallee: string; AArgument: TSyntaxNode);
begin
  if MatchText(ACallee, ['Assigned', 'FreeAndNil']) and not FToNil then
  begin
    // Nach Free: Assigned(X) ist immer True, FreeAndNil(X) gibt doppelt frei.
    FUses := FUses + [AArgument];
  end
  else if SameText(ACallee, 'Assigned') then
  begin
    FGuarded := True;
  end
  else
  begin
    // Übergabe: die Routine kann X neu setzen oder nur vergleichen (List.Remove(X)).
    FStops := True;
  end;
end;

procedure TUseAfterFreeCheck.VisitCall(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mCallee: string;
begin
  mCallee := '';
  if (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.Identifier) then
  begin
    mCallee := ANode[0].Name;
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if SameText(FreedPath(ANode[mIndex]), FPath) then
    begin
      VisitArgument(mCallee, ANode[mIndex]);
    end;
  end;
end;

/// <summary>@X beendet den Weg; die Kinder bleiben aus.</summary>
function TUseAfterFreeCheck.VisitAddress(ANode: TSyntaxNode): Integer;
begin
  Result := 0;
  if (ANode.ChildCount > 0) and SameText(FreedPath(ANode[0]), FPath) then
  begin
    FStops := True;
    Result := ANode.ChildCount;
  end;
end;

/// <summary>X = nil, X &lt;&gt; nil: eine Abfrage, die den Weg trennt.</summary>
procedure TUseAfterFreeCheck.VisitBinary(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    FGuarded := FGuarded or SameText(FreedPath(ANode[mIndex]), FPath);
  end;
end;

/// <summary>Wertet ANode aus; Ergebnis: ab diesem Kind weiter absteigen (ChildCount: gar nicht).</summary>
function TUseAfterFreeCheck.FirstChildToVisit(ANode: TSyntaxNode): Integer;
begin
  case ANode.Kind of
    TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl:
      Result := ANode.ChildCount;
    TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess, TSyntaxKind.Dereference:
      Result := VisitAccess(ANode);
    TSyntaxKind.Call:
      begin
        VisitCall(ANode);
        Result := 0;
      end;
    TSyntaxKind.AddressOf:
      Result := VisitAddress(ANode);
    TSyntaxKind.BinaryExpr:
      begin
        VisitBinary(ANode);
        Result := 0;
      end;
  else
    // Alle anderen Knoten: sämtliche Kinder besuchen.
    Result := 0;
  end;
end;

procedure TUseAfterFreeCheck.Visit(ARoot: TSyntaxNode);
var
  mIndex, mFirst: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mFirst := FirstChildToVisit(mNode);
      for mIndex := mNode.ChildCount - 1 downto mFirst do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Zugriffe auf FPath im eigenen Teil der Anweisung bzw. Bedingung ASyntax.</summary>
procedure TUseAfterFreeCheck.Inspect(ASyntax: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mAllChildren: Boolean;
begin
  mAllChildren := ASyntax.Kind in [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement,
    TSyntaxKind.RaiseStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst];
  for mIndex := 0 to ASyntax.ChildCount - 1 do
  begin
    mChild := ASyntax[mIndex];
    if not mAllChildren and (mChild.Kind in cFlowStatementKinds) then
    begin
      Continue;
    end;
    if (mIndex = 0) and (ASyntax.Kind = TSyntaxKind.AssignStatement) and SameText(FreedPath(mChild), FPath) then
    begin
      FStops := True;
    end
    else if (ASyntax.Kind = TSyntaxKind.WithStatement) and SameText(FreedPath(mChild), FPath) then
    begin
      FUses := FUses + [mChild];
    end
    else
    begin
      Visit(mChild);
    end;
  end;
end;

/// <summary>Weist ANode FPath neu zu? for und for … in tun das in jedem Durchlauf mit der Schleifenvariablen.
/// </summary>
function TUseAfterFreeCheck.StopsAt(ANode: TFlowNode): Boolean;
begin
  Result := SameText(ANode.Defines, FPath) or (ANode.Defines <> '') and MatchText(ANode.Defines, FPathAliases);
  if not Result and (ANode.Kind = TFlowNodeKind.Condition) then
  begin
    Result := (ANode.Syntax.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and
      SameText(ANode.Syntax.Name, FPath);
  end;
end;

procedure TUseAfterFreeCheck.ReportAccess(ANode: TFlowNode; AAccess: TSyntaxNode);
var
  mConfidence: TRuleConfidence;
  mFreeLine: Integer;
  mMessage: string;
begin
  // Im selben Block nacheinander: der Zugriff folgt sicher auf die Freigabe.
  mConfidence := TRuleConfidence.Medium;
  if (ANode.Syntax.Parent = FFree.Syntax.Parent) and (ANode.Syntax.StartOffset > FFree.Syntax.StartOffset) then
  begin
    mConfidence := TRuleConfidence.High;
  end;
  mFreeLine := FFree.Syntax.StartPos.Line + 1;
  if FToNil then
  begin
    mMessage := cTexts[TFlowUseAfterFreeText.FreedAndNil].Fmt([FPath, mFreeLine]);
  end
  else
  begin
    mMessage := cTexts[TFlowUseAfterFreeText.Freed].Fmt([FPath, mFreeLine]);
  end;
  AddHit(AAccess, mConfidence, mMessage,
    [TRuleFix.Jump(cTexts[TFlowUseAfterFreeText.JumpToFree].Fmt([mFreeLine]), FFree.Syntax.StartPos)],
    FTrace.ChainTo(ANode));
end;

/// <summary>Steht AAccess im Rumpf eines with (nicht in dessen Ausdruck)? Dort kann der Name ein Mitglied des
/// with-Objekts sein (ACBr: NFSe.Free; … with Liste.New do NFSe.Numero := …).</summary>
function InWithBody(AAccess: TSyntaxNode): Boolean;
var
  mChild, mParent: TSyntaxNode;
begin
  Result := False;
  mChild := AAccess;
  mParent := AAccess.Parent;
  while (mParent <> nil) and not IsRoutineBody(mParent) and (mParent.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    if (mParent.Kind = TSyntaxKind.WithStatement) and (mParent.ChildCount > 0) and
      (mParent[mParent.ChildCount - 1] = mChild) then
    begin
      Exit(True);
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

/// <summary>Meldet die Zugriffe in ANode; True, wenn der Weg hinter ANode weitergeht.</summary>
function TUseAfterFreeCheck.WalksOn(ANode: TFlowNode): Boolean;
var
  mAccess: TSyntaxNode;
begin
  FStops := StopsAt(ANode);
  FGuarded := False;
  FUses := nil;
  if (ANode.Syntax <> nil) and not FStops then
  begin
    Inspect(ANode.Syntax);
  end;
  FStops := FStops or FIsField and CallsOwnMethod(ANode.Syntax, FMethods, True) or
    CallsOwnMethod(ANode.Syntax, FNested, False);
  Result := False;
  if not (FGuarded and FToNil) then
  begin
    for mAccess in FUses do
    begin
      if StartsText('Self.', FPath) or not InWithBody(mAccess) then
      begin
        ReportAccess(ANode, mAccess);
      end;
    end;
    Result := not (FStops or FGuarded);
  end;
end;

/// <summary>Ist APath (Name oder Self.Name) einer der Namen AMembers?</summary>
function IsMember(const APath: string; const AMembers: TArray<string>): Boolean;
begin
  Result := MatchText(APath, AMembers) or StartsText('Self.', APath) and
    MatchText(Copy(APath, Length('Self.') + 1, MaxInt), AMembers);
end;

procedure TUseAfterFreeCheck.Follow(AFree: TFlowNode; const APath: string; AToNil: Boolean);
var
  mVisited: TArray<Boolean>;
  mQueue: TArray<TFlowNode>;
  mHead: Integer;
  mCurrent: TFlowNode;
begin
  FFree := AFree;
  FPath := APath;
  FToNil := AToNil;
  FPathAliases := AliasesOf(APath);
  FIsField := IsMember(APath, FFields);
  SetLength(mVisited, FGraph.Nodes.Count);
  mQueue := nil;
  FTrace.Start(AFree, FGraph.Nodes.Count);
  FTrace.QueueSuccessors(AFree, mVisited, mQueue);
  mHead := 0;
  while mHead < Length(mQueue) do
  begin
    mCurrent := mQueue[mHead];
    Inc(mHead);
    if not mVisited[mCurrent.Index] then
    begin
      mVisited[mCurrent.Index] := True;
      if WalksOn(mCurrent) then
      begin
        FTrace.QueueSuccessors(mCurrent, mVisited, mQueue);
      end;
    end;
  end;
  FUses := nil;
end;

/// <summary>Gibt es unter ARoot einen Knoten mit dem Pfad APath (AAssigned: als Ziel einer Zuweisung)?</summary>
function HasPath(ARoot: TSyntaxNode; const APath: string; AAssigned: Boolean): Boolean;
begin
  Result := ARoot.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if AAssigned and (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
        SameText(FreedPath(ANode[0]), APath) then
      begin
        Result := TSyntaxSearchStep.Found;
      end
      else if not AAssigned and SameText(FreedPath(ANode), APath) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Steht AFree in einer while- oder repeat-Schleife, deren Bedingung APath liest, ohne dass die Schleife
/// APath zuweist? Dann ändert die Freigabe selbst APath (der Destruktor hängt das Objekt aus der Liste des
/// Besitzers: while Assigned(FErster) do FErster.Free), sonst endete die Schleife nie.</summary>
function LoopWaitsForFree(AFree: TSyntaxNode; const APath: string): Boolean;
var
  mLoop: TSyntaxNode;
  mCondition: TSyntaxNode;
begin
  Result := False;
  mLoop := AFree.Parent;
  while (mLoop <> nil) and not IsRoutineBody(mLoop) and (mLoop.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    mCondition := nil;
    if (mLoop.Kind = TSyntaxKind.WhileStatement) and (mLoop.ChildCount = 2) then
    begin
      mCondition := mLoop[0];
    end
    else if (mLoop.Kind = TSyntaxKind.RepeatStatement) and (mLoop.ChildCount > 0) then
    begin
      mCondition := mLoop[mLoop.ChildCount - 1];
    end;
    if (mCondition <> nil) and HasPath(mCondition, APath, False) then
    begin
      Exit(not HasPath(mLoop, APath, True));
    end;
    mLoop := mLoop.Parent;
  end;
end;

procedure TUseAfterFreeCheck.CheckGraph;
var
  mNode: TFlowNode;
  mPath: string;
  mToNil: Boolean;
begin
  for mNode in FGraph.Nodes do
  begin
    // Pop.Free mit einer Funktion Pop der eigenen Klasse gibt bei jedem Aufruf ein anderes Objekt frei.
    // Ein Feld oder Mitglied eines anderen Objekts kann der Destruktor neu setzen; eine lokale Variable nicht.
    if (mNode.Kind = TFlowNodeKind.Statement) and FreedBy(mNode.Syntax, mPath, mToNil) and
      not IsMember(mPath, FMethods) and not ((IsMember(mPath, FFields) or (Pos('.', mPath) > 0)) and
      LoopWaitsForFree(mNode.Syntax, mPath)) then
    begin
      Follow(mNode, mPath, mToNil);
    end;
  end;
end;

procedure TUseAfterFreeCheck.Run(const AContext: TRuleContext);
var
  mCache: IRuleDerivedCache;
  mRoutine: TSyntaxNode;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  FFileName := AContext.FileName;
  mCache := TRuleDerived.Open(AContext);
  for mRoutine in TRuleDerived.Routines(mCache, AContext) do
  begin
    FGraph := TRuleDerived.RaisingGraph(mCache, AContext, mRoutine);
    if FGraph.Complete then
    begin
      CollectMembers(AContext.Tree.Root, mRoutine);
      CollectLocals(mRoutine);
      FRoutineName := ShortName(mRoutine.Name);
      CheckGraph;
      FlushHits;
    end;
  end;
end;

{ TUseAfterFreeRule }

function TUseAfterFreeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUseAfterFreeRuleId, TRuleSeverity.Error, cTexts[TFlowUseAfterFreeText.Title].Text);
end;

procedure TUseAfterFreeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TUseAfterFreeCheck;
begin
  mCheck := TUseAfterFreeCheck.Create(AReport);
  try
    mCheck.Run(AContext);
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Flow.UseAfterFree', cTexts);

end.
