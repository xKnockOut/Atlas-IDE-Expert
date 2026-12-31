/// <summary>Kontrollflussgraph je Routine als gemeinsamer Dienst der flussbasierten Prüfregeln und Umbauten.</summary>
/// <remarks>
/// Kontrollflussgraph je Routine als gemeinsamer Dienst für flussbasierte
/// Prüfregeln (unerreichbarer Code, nicht gesetztes Result, nicht
/// initialisierte Variablen, Speicherlecks, ungenutzte Variablen) und für
/// Umbauten wie Einbetten.
///
/// Jede Anweisung ist ein Knoten. Bedingungen von if, case und Schleifen
/// sind eigene Knoten der Art Condition. Berücksichtigt werden
/// try/finally/except, Exit, Break, Continue, raise, Abort, Halt und goto,
/// dazu Aufrufe von Routinen mit der Direktive noreturn (wie Abort), wenn der
/// Aufrufer sie nennt (TFlowNoReturnLookup), und Exception.RaiseOuterException
/// bzw. ThrowOuterException, die wie raise immer auslösen (#3919).
/// Innerhalb eines try kann jede Anweisung eine Ausnahme auslösen; außerhalb
/// führen nur raise und Abort zum Knoten RaiseExit.
///
/// Ein finally-Block wird je Ausgang einmal modelliert: für das normale Ende
/// des try-Teils und für jedes Sprungziel (Exit, Break, Continue, Ausnahme)
/// eine eigene Kopie, deren Ende nur zu diesem Ziel führt. Mit einer Kopie
/// für alle liefe der Weg einer Ausnahme nach dem finally normal weiter, und
/// result-not-set meldete jede Funktion, die Result im try-Teil setzt (#647).
///
/// Zuweisungen: einfache Zuweisungen an einen Bezeichner, Schleifenvariablen,
/// Inline-Variablen mit Startwert und Exit(Wert) für Result.
///
/// Unsichere Änderungen (#143): Übergibt eine Anweisung eine Variable an einen
/// var- oder out-Parameter oder an eine Routine mit unbekannter Signatur
/// (TryGetValue(K, Result), SetLength(Result, N), FillChar(Result, …)), nimmt
/// sie ihre Adresse (@Result, Addr(Result)), weist sie einem Teil zu
/// (Result.Feld := …, Result[I] := …), ruft eine Methode auf ihr auf, nutzt sie
/// in with oder erwähnt sie in einer anonymen Methode, "berührt" der Knoten die
/// Variable: Sie kann danach gesetzt sein oder nicht. Abfragen über Wege durch
/// einen solchen Knoten antworten Unknown statt No oder Yes. Die Signatur
/// liefert ein TFlowSignatureLookup (Pascal.FlowSignatures); ohne Angabe gelten die Routinen derselben
/// Datei und die Standardroutinen, Aufrufe über Objekte (Obj.Methode) sind
/// unbekannt. Bei bekannter Signatur mit Wertparameter (ohne Modifizierer oder
/// const) bleibt die Aussage unverändert.
///
/// Enthält die Routine asm oder Syntaxfehler, ist der Graph unvollständig;
/// die Abfragen liefern dann Unknown statt einer Vermutung.</remarks>
unit Atlas.Common.Semantics.ControlFlow;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures;

type
  TFlowNodeKind = (Entry, Exit, RaiseExit, Statement, Condition, Join);

  TFlowAnswer = (No, Yes, Unknown);

  TFlowNode = class
  private
    FIndex: Integer;
    FKind: TFlowNodeKind;
    FSyntax: TSyntaxNode;
    FDefines: string;
    FReads: TArray<string>;
    FMaybeReads: TArray<string>;
    FTouches: TArray<string>;
    FSuccessors: TList<TFlowNode>;
    FPredecessors: TList<TFlowNode>;
    FMayRaise: Boolean;
    FRaiseEntry: Boolean;
  public
    /// <summary>Knoten Nummer AIndex der Art AKind zur Anweisung ASyntax (nil bei Entry, Exit, RaiseExit und Join); der
    /// Syntaxbaum gehört dem Aufrufer.</summary>
    constructor Create(AIndex: Integer; AKind: TFlowNodeKind; ASyntax: TSyntaxNode);
    destructor Destroy; override;
    /// <summary>Nummer des Knotens im Graphen (Position in Nodes).</summary>
    property Index: Integer read FIndex;
    /// <summary>Art des Knotens: Anfang, Ende, Ausgang über Ausnahme, Anweisung, Bedingung oder
    /// Zusammenführung.</summary>
    property Kind: TFlowNodeKind read FKind;
    /// <summary>Anweisung oder Bedingung; nil bei Entry, Exit, RaiseExit und Join.</summary>
    property Syntax: TSyntaxNode read FSyntax;
    /// <summary>Name der Variablen, der dieser Knoten einen Wert zuweist; sonst ''.</summary>
    property Defines: string read FDefines;
    /// <summary>Liest der Knoten AName sicher (ohne Groß-/Kleinschreibung)?</summary>
    function ReadsName(const AName: string): Boolean;
    /// <summary>Liest der Knoten AName möglicherweise (etwa als var-Argument oder über eine Adresse)?</summary>
    function MaybeReadsName(const AName: string): Boolean;
    /// <summary>Ändert der Knoten AName unsicher (var- und out-Argumente, Adressen, Teilzuweisungen, with, anonyme
    /// Methoden)?</summary>
    function TouchesName(const AName: string): Boolean;
    /// <summary>Anweisung in einem try: Sie kann eine Ausnahme auslösen, bevor sie wirkt (#915).</summary>
    property MayRaise: Boolean read FMayRaise;
    /// <summary>Führt die Kante zu ANext nur über eine mögliche Ausnahme dieser Anweisung (nicht über raise)?
    /// Regeln, die einem Wert folgen, können solche Wege auslassen (use-after-free, #915).</summary>
    function IsImplicitRaiseEdge(ANext: TFlowNode): Boolean;
    /// <summary>Nachfolger im Graphen; die Liste gehört dem Knoten, die Knoten dem Graphen.</summary>
    property Successors: TList<TFlowNode> read FSuccessors;
    /// <summary>Vorgänger im Graphen; die Liste gehört dem Knoten, die Knoten dem Graphen.</summary>
    property Predecessors: TList<TFlowNode> read FPredecessors;
  end;

  TReachingDefinitions = record
    /// <summary>Zuweisungen, die den Knoten ohne erneute Zuweisung erreichen.</summary>
    Definitions: TArray<TFlowNode>;
    /// <summary>Ein Weg vom Anfang der Routine kommt ohne Zuweisung und ohne unsichere Änderung an.</summary>
    FromEntry: Boolean;
    /// <summary>Ein Weg vom Anfang kommt ohne Zuweisung, aber über eine unsichere Änderung an.</summary>
    MaybeFromEntry: Boolean;
    /// <summary>Knoten mit unsicherer Änderung auf den Wegen zurück (#143).</summary>
    Uncertain: TArray<TFlowNode>;
  end;

  TControlFlowGraph = class
  private
    FNodes: TObjectList<TFlowNode>;
    FEntry: TFlowNode;
    FExit: TFlowNode;
    FRaiseExit: TFlowNode;
    FComplete: Boolean;
    FFallThrough: TArray<TFlowNode>;
    FDominators: TArray<TArray<Boolean>>;
    /// <summary>Berechnet einmal die Dominatoren aller Knoten; unerreichbare Vorgänger zählen nicht.</summary>
    procedure ComputeDominators;
    /// <summary>Ein Durchgang über alle Knoten; True, wenn sich etwas geändert hat.</summary>
    function UpdateDominators(const AReachable: TArray<Boolean>): Boolean;
    /// <summary>Ist eine andere Kopie der Anweisung von ANode (finally je Ausgang) erreichbar?</summary>
    function HasReachableCopy(ANode: TFlowNode): Boolean;
    /// <summary>Ist ANode die Bedingung eines repeat, dessen Rumpf erreichbar ist? Springt der Rumpf immer (Break,
    /// raise), ist nur until unerreichbar; das meldet loop-runs-at-most-once, nicht unreachable-code.</summary>
    function IsConditionOfReachedRepeat(ANode: TFlowNode): Boolean;
  public
    /// <summary>Leerer, vollständiger Graph; Build füllt ihn.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Baut den Graphen für eine Routine (RoutineDecl, AnonymousMethod)
    /// oder einen Anweisungsblock. Der Syntaxbaum muss länger leben als der Graph.
    /// ALookup nennt die Übergabeart von Argumenten; nil = TFlowSignatures.FromTree
    /// mit der Wurzel des Baums.</summary>
    class function Build(ARoutine: TSyntaxNode; const ALookup: TFlowSignatureLookup): TControlFlowGraph;
      overload; static;
    /// <summary>Wie oben; ANoReturn nennt Routinen, die nie normal zurückkehren: Ein Aufruf beendet den Weg wie
    /// Abort. nil = keine.</summary>
    class function Build(ARoutine: TSyntaxNode; const ALookup: TFlowSignatureLookup;
      const ANoReturn: TFlowNoReturnLookup): TControlFlowGraph; overload; static;
    /// <summary>Wie oben mit ALookup = nil.</summary>
    class function Build(ARoutine: TSyntaxNode): TControlFlowGraph; overload; static;
    /// <summary>Erster Knoten zur Anweisung ASyntax (bei Schleifen der Start); nil ohne.</summary>
    function NodeOf(ASyntax: TSyntaxNode): TFlowNode;
    /// <summary>Flussknoten der Anweisung um ASyntax: NodeOf von ASyntax oder des nächsten Vorfahren mit Knoten;
    /// nil ohne.</summary>
    function EnclosingNodeOf(ASyntax: TSyntaxNode): TFlowNode;
    /// <summary>Ist ANode vom Anfang aus erreichbar? Unknown statt No, wenn der Graph unvollständig ist.</summary>
    function IsReachable(ANode: TFlowNode): TFlowAnswer;
    /// <summary>Wird A auf jedem Weg vom Anfang zu B durchlaufen?</summary>
    function Dominates(A, B: TFlowNode): TFlowAnswer;
    /// <summary>Anweisungen, die vom Anfang aus nicht erreichbar sind.</summary>
    function UnreachableStatements: TArray<TFlowNode>;
    /// <summary>Zuweisungen an AName, die ANode ohne erneute Zuweisung erreichen, und ob ein Weg vom Anfang ohne (oder
    /// nur mit unsicherer) Zuweisung ankommt.</summary>
    function ReachingDefinitions(ANode: TFlowNode; const AName: string): TReachingDefinitions;
    /// <summary>Kann die Routine normal enden, ohne dass AName (z. B. Result) gesetzt wurde?
    /// Unknown, wenn das nur über eine unsichere Änderung möglich ist.</summary>
    function MayEndWithout(const AName: string): TFlowAnswer;
    /// <summary>Wird AName irgendwo gelesen, bevor ihm auf jedem Weg ein Wert zugewiesen wurde?</summary>
    function MayReadBeforeWrite(const AName: string): TFlowAnswer; overload;
    /// <summary>Kann AName beim Erreichen von ANode noch ohne Zuweisung sein?</summary>
    function MayReadBeforeWrite(ANode: TFlowNode; const AName: string): TFlowAnswer; overload;
    /// <summary>Alle Knoten, nach Index; gehören dem Graphen.</summary>
    property Nodes: TObjectList<TFlowNode> read FNodes;
    /// <summary>Anfangsknoten der Routine.</summary>
    property Entry: TFlowNode read FEntry;
    /// <summary>Endknoten für das normale Ende und Exit.</summary>
    property ExitNode: TFlowNode read FExit;
    /// <summary>Endknoten für das Verlassen über eine Ausnahme.</summary>
    property RaiseExit: TFlowNode read FRaiseExit;
    /// <summary>False bei asm oder Syntaxfehlern in der Routine.</summary>
    property Complete: Boolean read FComplete;
    /// <summary>Letzte Knoten der Wege, die am Ende des Rumpfs herausfallen (ohne Exit, Halt oder raise); sie
    /// führen direkt zu ExitNode. Leer, wenn jeder Weg vorher springt (#698).</summary>
    property FallThrough: TArray<TFlowNode> read FFallThrough;
  end;

implementation

uses
  Atlas.Common.Semantics.ControlFlow.Statements,
  Atlas.Common.Semantics.ControlFlow.Access,
  System.StrUtils;

type
  /// <summary>Sprungziel, dessen Knoten erst später feststeht.</summary>
  TJumpTarget = class
  public
    Depth: Integer;
    Sources: TList<TFlowNode>;
    constructor Create(ADepth: Integer);
    destructor Destroy; override;
  end;

  TFinallyContext = class
  public
    /// <summary>Ziele der Sprünge aus dem try-Teil; Routes[I] sammelt die Quellen zu Onward[I].</summary>
    Onward: TList<TJumpTarget>;
    Routes: TObjectList<TJumpTarget>;
    constructor Create;
    destructor Destroy; override;
  end;

  TLoopContext = record
    BreakTarget: TJumpTarget;
    ContinueTarget: TJumpTarget;
  end;

  TFlowBuilder = class
  private
    FGraph: TControlFlowGraph;
    FTargets: TObjectList<TJumpTarget>;
    FFinallies: TObjectList<TFinallyContext>;
    FLoops: TList<TLoopContext>;
    FRaiseTargets: TList<TJumpTarget>;
    FExitTarget: TJumpTarget;
    FRaiseTarget: TJumpTarget;
    FLabels: TDictionary<string, TFlowNode>;
    FTryDepth: Integer;
    FLookup: TFlowSignatureLookup;
    FNoReturn: TFlowNoReturnLookup;
    /// <summary>var- und out-Parameter der Routine: inherited; ohne Namen reicht sie weiter.</summary>
    FPassedOn: TArray<string>;
    procedure Analyze(ANode: TFlowNode);
    function NewNode(AKind: TFlowNodeKind; ASyntax: TSyntaxNode): TFlowNode;
    function NewTarget: TJumpTarget;
    procedure Link(AFrom, ATo: TFlowNode);
    procedure LinkAll(const AFrom: TArray<TFlowNode>; ATo: TFlowNode);
    procedure Resolve(ATarget: TJumpTarget; ATo: TFlowNode);
    procedure Jump(AFrom: TFlowNode; ATarget: TJumpTarget);
    function LabelNode(const AName: string): TFlowNode;
    function Simple(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TFlowNode;
    function Sequence(AParent: TSyntaxNode; AFirst: Integer; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function Statement(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildIf(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildCase(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildLoop(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildRepeat(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildTry(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildCall(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    /// <summary>Kehrt die Routine AName (klein geschrieben) nie normal zurück (noreturn, Abort)?</summary>
    function IsNoReturn(const AName: string): Boolean;
    /// <summary>Setzt der Aufruf AStatement von Exit mit Argument Result (Exit(Wert))?</summary>
    class function ExitSetsResult(AStatement: TSyntaxNode): Boolean; static;
    /// <summary>with und Label: ein Knoten vor den enthaltenen Anweisungen.</summary>
    function BuildPrefixed(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    /// <summary>raise und goto: Der Weg geht nicht hinter der Anweisung weiter.</summary>
    function BuildJump(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    /// <summary>Zuweisung und Inline-Deklaration: setzt Defines.</summary>
    function BuildDefinition(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    function BuildTryFinally(AStatement, AFinallyPart: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
    /// <summary>Je Sprungziel aus dem try-Teil eine Kopie des finally-Teils, die nur dorthin weiterführt.</summary>
    procedure FinallyCopies(AContext: TFinallyContext; AFinallyPart: TSyntaxNode);
    function BuildTryExcept(AStatement, AExceptPart: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
  public
    constructor Create(AGraph: TControlFlowGraph; const ALookup: TFlowSignatureLookup;
      const ANoReturn: TFlowNoReturnLookup);
    destructor Destroy; override;
    procedure Run(ARoutine: TSyntaxNode);
  end;

/// <summary>Enthält der Teilbaum einen Fehlerknoten (auch in Ausdrücken)?</summary>
function ContainsError(ANode: TSyntaxNode): Boolean;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Ausdrücke wie 1 - 1 - … - 1 sind so tief wie lang.
  Result := ANode.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      if AVisited.Kind = TSyntaxKind.Error then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end) <> nil;
end;

function Concat(const A, B: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mNode: TFlowNode;
begin
  Result := A;
  for mNode in B do
  begin
    Result := Result + [mNode];
  end;
end;

{ TFlowNode }

constructor TFlowNode.Create(AIndex: Integer; AKind: TFlowNodeKind; ASyntax: TSyntaxNode);
begin
  inherited Create;
  FIndex := AIndex;
  FKind := AKind;
  FSyntax := ASyntax;
  FSuccessors := TList<TFlowNode>.Create;
  FPredecessors := TList<TFlowNode>.Create;
end;

destructor TFlowNode.Destroy;
begin
  FSuccessors.Free;
  FPredecessors.Free;
  inherited;
end;

function TFlowNode.ReadsName(const AName: string): Boolean;
begin
  Result := MatchText(AName, FReads);
end;

function TFlowNode.MaybeReadsName(const AName: string): Boolean;
begin
  Result := MatchText(AName, FMaybeReads);
end;

function TFlowNode.TouchesName(const AName: string): Boolean;
begin
  Result := MatchText(AName, FTouches);
end;

function TFlowNode.IsImplicitRaiseEdge(ANext: TFlowNode): Boolean;
begin
  Result := FMayRaise and (ANext <> nil) and ANext.FRaiseEntry and
    not ((FSyntax <> nil) and (FSyntax.Kind = TSyntaxKind.RaiseStatement));
end;

{ TJumpTarget }

constructor TJumpTarget.Create(ADepth: Integer);
begin
  inherited Create;
  Depth := ADepth;
  Sources := TList<TFlowNode>.Create;
end;

destructor TJumpTarget.Destroy;
begin
  Sources.Free;
  inherited;
end;

{ TFinallyContext }

constructor TFinallyContext.Create;
begin
  inherited Create;
  Onward := TList<TJumpTarget>.Create;
  Routes := TObjectList<TJumpTarget>.Create;
end;

destructor TFinallyContext.Destroy;
begin
  Routes.Free;
  Onward.Free;
  inherited;
end;

{ TFlowBuilder }

constructor TFlowBuilder.Create(AGraph: TControlFlowGraph; const ALookup: TFlowSignatureLookup;
  const ANoReturn: TFlowNoReturnLookup);
begin
  inherited Create;
  FGraph := AGraph;
  FLookup := ALookup;
  FNoReturn := ANoReturn;
  FTargets := TObjectList<TJumpTarget>.Create;
  FFinallies := TObjectList<TFinallyContext>.Create(False);
  FLoops := TList<TLoopContext>.Create;
  FRaiseTargets := TList<TJumpTarget>.Create;
  FLabels := TDictionary<string, TFlowNode>.Create;
end;

destructor TFlowBuilder.Destroy;
begin
  FLabels.Free;
  FRaiseTargets.Free;
  FLoops.Free;
  FFinallies.Free;
  FTargets.Free;
  inherited;
end;

function TFlowBuilder.NewNode(AKind: TFlowNodeKind; ASyntax: TSyntaxNode): TFlowNode;
begin
  Result := TFlowNode.Create(FGraph.FNodes.Count, AKind, ASyntax);
  FGraph.FNodes.Add(Result);
end;

function TFlowBuilder.NewTarget: TJumpTarget;
begin
  Result := TJumpTarget.Create(FFinallies.Count);
  FTargets.Add(Result);
end;

procedure TFlowBuilder.Link(AFrom, ATo: TFlowNode);
begin
  if AFrom.FSuccessors.Contains(ATo) then
  begin
    Exit;
  end;
  AFrom.FSuccessors.Add(ATo);
  ATo.FPredecessors.Add(AFrom);
end;

procedure TFlowBuilder.LinkAll(const AFrom: TArray<TFlowNode>; ATo: TFlowNode);
var
  mNode: TFlowNode;
begin
  for mNode in AFrom do
  begin
    Link(mNode, ATo);
  end;
end;

procedure TFlowBuilder.Resolve(ATarget: TJumpTarget; ATo: TFlowNode);
begin
  LinkAll(ATarget.Sources.ToArray, ATo);
end;

procedure TFlowBuilder.Jump(AFrom: TFlowNode; ATarget: TJumpTarget);
var
  mContext: TFinallyContext;
  mRoute: Integer;
begin
  // Verlässt der Sprung einen finally-Bereich, läuft er zuerst durch dessen finally.
  if FFinallies.Count > ATarget.Depth then
  begin
    mContext := FFinallies[FFinallies.Count - 1];
    mRoute := mContext.Onward.IndexOf(ATarget);
    if mRoute < 0 then
    begin
      mContext.Onward.Add(ATarget);
      mRoute := mContext.Routes.Add(TJumpTarget.Create(ATarget.Depth));
    end;
    mContext.Routes[mRoute].Sources.Add(AFrom);
  end
  else
  begin
    ATarget.Sources.Add(AFrom);
  end;
end;

function TFlowBuilder.LabelNode(const AName: string): TFlowNode;
var
  mKey: string;
begin
  mKey := LowerCase(AName);
  if not FLabels.TryGetValue(mKey, Result) then
  begin
    Result := NewNode(TFlowNodeKind.Join, nil);
    FLabels.Add(mKey, Result);
  end;
end;

function TFlowBuilder.Simple(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TFlowNode;
begin
  Result := NewNode(TFlowNodeKind.Statement, AStatement);
  LinkAll(APreds, Result);
  // Innerhalb eines try kann jede Anweisung eine Ausnahme auslösen.
  if FTryDepth > 0 then
  begin
    Result.FMayRaise := True;
    Jump(Result, FRaiseTargets.Last);
  end;
end;

function TFlowBuilder.Sequence(AParent: TSyntaxNode; AFirst: Integer;
  const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mIndex: Integer;
begin
  Result := APreds;
  for mIndex := AFirst to AParent.ChildCount - 1 do
  begin
    if TFlowStatements.IsStatement(AParent.Children[mIndex].Kind) then
    begin
      Result := Statement(AParent.Children[mIndex], Result);
    end;
  end;
end;

function TFlowBuilder.Statement(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
begin
  case AStatement.Kind of
    TSyntaxKind.Block:
      Result := Sequence(AStatement, 0, APreds);
    TSyntaxKind.IfStatement:
      Result := BuildIf(AStatement, APreds);
    TSyntaxKind.CaseStatement:
      Result := BuildCase(AStatement, APreds);
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement:
      Result := BuildLoop(AStatement, APreds);
    TSyntaxKind.RepeatStatement:
      Result := BuildRepeat(AStatement, APreds);
    TSyntaxKind.WithStatement, TSyntaxKind.LabeledStatement:
      Result := BuildPrefixed(AStatement, APreds);
    TSyntaxKind.TryStatement:
      Result := BuildTry(AStatement, APreds);
    TSyntaxKind.CallStatement:
      Result := BuildCall(AStatement, APreds);
    TSyntaxKind.RaiseStatement, TSyntaxKind.GotoStatement:
      Result := BuildJump(AStatement, APreds);
    TSyntaxKind.AssignStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst:
      Result := BuildDefinition(AStatement, APreds);
    TSyntaxKind.AsmBlock, TSyntaxKind.Error:
      begin
        FGraph.FComplete := False;
        Result := [Simple(AStatement, APreds)];
      end;
  else
    Result := [Simple(AStatement, APreds)];
  end;
end;

function TFlowBuilder.BuildIf(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mCondition: TFlowNode;
  mIndex, mBranches: Integer;
begin
  mCondition := NewNode(TFlowNodeKind.Condition, AStatement);
  LinkAll(APreds, mCondition);
  Result := nil;
  mBranches := 0;
  for mIndex := 0 to AStatement.ChildCount - 1 do
  begin
    if TFlowStatements.IsStatement(AStatement.Children[mIndex].Kind) then
    begin
      Result := Concat(Result, Statement(AStatement.Children[mIndex], [mCondition]));
      Inc(mBranches);
    end;
  end;
  if mBranches < 2 then
  begin
    Result := Concat(Result, [mCondition]);
  end;
end;

function TFlowBuilder.BuildCase(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mCondition: TFlowNode;
  mIndex: Integer;
  mHasElse: Boolean;
begin
  mCondition := NewNode(TFlowNodeKind.Condition, AStatement);
  LinkAll(APreds, mCondition);
  Result := nil;
  mHasElse := False;
  for mIndex := 0 to AStatement.ChildCount - 1 do
  begin
    if AStatement.Children[mIndex].Kind in [TSyntaxKind.CaseItem, TSyntaxKind.CaseElse] then
    begin
      mHasElse := mHasElse or (AStatement.Children[mIndex].Kind = TSyntaxKind.CaseElse);
      Result := Concat(Result, Sequence(AStatement.Children[mIndex], 0, [mCondition]));
    end;
  end;
  if not mHasElse then
  begin
    Result := Concat(Result, [mCondition]);
  end;
end;

function TFlowBuilder.BuildLoop(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mInit, mCondition: TFlowNode;
  mLoop: TLoopContext;
  mBody, mEntry: TArray<TFlowNode>;
begin
  mBody := APreds;
  // for und for-in weisen der Schleifenvariablen vor dem ersten Durchlauf zu.
  if AStatement.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement] then
  begin
    mInit := Simple(AStatement, APreds);
    mInit.FDefines := AStatement.Name;
    mBody := [mInit];
  end;
  mCondition := NewNode(TFlowNodeKind.Condition, AStatement);
  mEntry := [mCondition];
  if TFlowStatements.RunsAtLeastOnce(AStatement) then
  begin
    // Läuft die Schleife sicher einmal, geht der erste Durchlauf an der Prüfung vorbei in den Rumpf.
    mEntry := Concat(mBody, mEntry);
    mBody := nil;
  end;
  LinkAll(mBody, mCondition);
  mLoop.BreakTarget := NewTarget;
  mLoop.ContinueTarget := NewTarget;
  FLoops.Add(mLoop);
  mBody := Sequence(AStatement, 0, mEntry);
  FLoops.Delete(FLoops.Count - 1);
  LinkAll(mBody, mCondition);
  Resolve(mLoop.ContinueTarget, mCondition);
  if (AStatement.Kind = TSyntaxKind.WhileStatement) and TFlowStatements.ConstantCondition(AStatement, 'True') then
  begin
    Result := mLoop.BreakTarget.Sources.ToArray;
  end
  else
  begin
    Result := Concat([mCondition], mLoop.BreakTarget.Sources.ToArray);
  end;
end;

function TFlowBuilder.BuildRepeat(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mHead, mCondition: TFlowNode;
  mLoop: TLoopContext;
  mBody: TArray<TFlowNode>;
begin
  mHead := NewNode(TFlowNodeKind.Join, nil);
  LinkAll(APreds, mHead);
  mLoop.BreakTarget := NewTarget;
  mLoop.ContinueTarget := NewTarget;
  FLoops.Add(mLoop);
  mBody := Sequence(AStatement, 0, [mHead]);
  FLoops.Delete(FLoops.Count - 1);
  mCondition := NewNode(TFlowNodeKind.Condition, AStatement);
  LinkAll(mBody, mCondition);
  Resolve(mLoop.ContinueTarget, mCondition);
  Link(mCondition, mHead);
  if TFlowStatements.ConstantCondition(AStatement, 'False') then
  begin
    Result := mLoop.BreakTarget.Sources.ToArray;
  end
  else
  begin
    Result := Concat([mCondition], mLoop.BreakTarget.Sources.ToArray);
  end;
end;

function TFlowBuilder.BuildTry(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mExceptPart, mFinallyPart: TSyntaxNode;
begin
  mExceptPart := AStatement.FindChild(TSyntaxKind.ExceptBlock);
  mFinallyPart := AStatement.FindChild(TSyntaxKind.FinallyBlock);
  if mFinallyPart <> nil then
  begin
    Result := BuildTryFinally(AStatement, mFinallyPart, APreds);
  end
  else if mExceptPart <> nil then
  begin
    Result := BuildTryExcept(AStatement, mExceptPart, APreds);
  end
  else
  begin
    Result := Sequence(AStatement, 0, APreds);
  end;
end;

function TFlowBuilder.BuildPrefixed(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mNode: TFlowNode;
begin
  if AStatement.Kind = TSyntaxKind.LabeledStatement then
  begin
    mNode := LabelNode(AStatement.Name);
    LinkAll(APreds, mNode);
  end
  else
  begin
    mNode := Simple(AStatement, APreds);
  end;
  Result := Sequence(AStatement, 0, [mNode]);
end;

function TFlowBuilder.BuildJump(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mNode: TFlowNode;
begin
  mNode := Simple(AStatement, APreds);
  if AStatement.Kind = TSyntaxKind.RaiseStatement then
  begin
    Jump(mNode, FRaiseTargets.Last);
  end
  else
  begin
    Link(mNode, LabelNode(AStatement.Name));
  end;
  Result := nil;
end;

function TFlowBuilder.BuildDefinition(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mNode: TFlowNode;
  mIndex: Integer;
begin
  mNode := Simple(AStatement, APreds);
  if AStatement.Kind = TSyntaxKind.AssignStatement then
  begin
    if (AStatement.ChildCount > 0) and (AStatement.Children[0].Kind = TSyntaxKind.Identifier) then
    begin
      mNode.FDefines := AStatement.Children[0].Name;
    end;
  end
  else
  begin
    for mIndex := 0 to AStatement.ChildCount - 1 do
    begin
      if AStatement.Children[mIndex].Kind <> TSyntaxKind.TypeReference then
      begin
        mNode.FDefines := AStatement.Name;
      end;
    end;
  end;
  Result := [mNode];
end;

function TFlowBuilder.BuildTryFinally(AStatement, AFinallyPart: TSyntaxNode;
  const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mContext: TFinallyContext;
  mEntry: TFlowNode;
  mBody: TArray<TFlowNode>;
begin
  mContext := TFinallyContext.Create;
  FFinallies.Add(mContext);
  try
    // Ausnahmen im try-Teil verlassen den Bereich nach außen, also durch finally.
    Inc(FTryDepth);
    mBody := Sequence(AStatement, 0, APreds);
    Dec(FTryDepth);
    FFinallies.Delete(FFinallies.Count - 1);
    // Normales Ende des try-Teils: weiter hinter dem try.
    Result := nil;
    if Length(mBody) > 0 then
    begin
      mEntry := NewNode(TFlowNodeKind.Join, nil);
      LinkAll(mBody, mEntry);
      Result := Sequence(AFinallyPart, 0, [mEntry]);
    end;
    FinallyCopies(mContext, AFinallyPart);
  finally
    mContext.Free;
  end;
end;

procedure TFlowBuilder.FinallyCopies(AContext: TFinallyContext; AFinallyPart: TSyntaxNode);
var
  mEntry, mNode: TFlowNode;
  mIndex: Integer;
  mPass: Boolean;
  mOnward: TJumpTarget;
begin
  // Die Wege für Ausnahmen kommen zuletzt, damit NodeOf eine Anweisung im finally zuerst auf dem normalen Weg
  // findet.
  for mPass := False to True do
  begin
    for mIndex := 0 to AContext.Onward.Count - 1 do
    begin
      mOnward := AContext.Onward[mIndex];
      if FRaiseTargets.Contains(mOnward) <> mPass then
      begin
        Continue;
      end;
      mEntry := NewNode(TFlowNodeKind.Join, nil);
      mEntry.FRaiseEntry := mPass;
      Resolve(AContext.Routes[mIndex], mEntry);
      for mNode in Sequence(AFinallyPart, 0, [mEntry]) do
      begin
        Jump(mNode, mOnward);
      end;
    end;
  end;
end;

function TFlowBuilder.BuildTryExcept(AStatement, AExceptPart: TSyntaxNode;
  const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mHandlers: TJumpTarget;
  mHandler: TFlowNode;
  mChild: TSyntaxNode;
  mFirst, mIndex: Integer;
  mHasHandlers, mHasElse: Boolean;
begin
  mHandlers := NewTarget;
  mFirst := FGraph.FNodes.Count;
  FRaiseTargets.Add(mHandlers);
  Inc(FTryDepth);
  Result := Sequence(AStatement, 0, APreds);
  Dec(FTryDepth);
  FRaiseTargets.Delete(FRaiseTargets.Count - 1);
  if mHandlers.Sources.Count = 0 then
  begin
    // while Lies do; besteht nur aus der Bedingung: Dann kann nur sie die Ausnahme auslösen.
    for mIndex := mFirst to FGraph.FNodes.Count - 1 do
    begin
      if FGraph.FNodes[mIndex].Kind = TFlowNodeKind.Condition then
      begin
        FGraph.FNodes[mIndex].FMayRaise := True;
        Jump(FGraph.FNodes[mIndex], mHandlers);
      end;
    end;
  end;
  mHandler := NewNode(TFlowNodeKind.Join, nil);
  mHandler.FRaiseEntry := True;
  Resolve(mHandlers, mHandler);
  mHasHandlers := False;
  mHasElse := False;
  for mIndex := 0 to AExceptPart.ChildCount - 1 do
  begin
    mChild := AExceptPart.Children[mIndex];
    if mChild.Kind = TSyntaxKind.ExceptionHandler then
    begin
      mHasHandlers := True;
      Result := Concat(Result, Sequence(mChild, 0, [mHandler]));
    end
    else if TFlowStatements.IsStatement(mChild.Kind) then
    begin
      mHasElse := True;
    end;
  end;
  if mHasElse or not mHasHandlers then
  begin
    Result := Concat(Result, Sequence(AExceptPart, 0, [mHandler]));
  end
  else
  begin
    // Nicht behandelte Ausnahmen laufen weiter nach außen.
    Jump(mHandler, FRaiseTargets.Last);
  end;
end;

/// <summary>Gerufener Ausdruck der Aufrufanweisung AStatement (mit Kindern): Bezeichner oder MemberAccess.</summary>
function CallTarget(AStatement: TSyntaxNode): TSyntaxNode;
begin
  Result := AStatement.Children[0];
  if (Result.Kind = TSyntaxKind.Call) and (Result.ChildCount > 0) then
  begin
    Result := Result.Children[0];
  end;
end;

function IsPlainCall(AStatement: TSyntaxNode): Boolean;
begin
  // Ohne Kinder ist es der Name allein ("Exit;").
  Result := (AStatement.ChildCount = 0) or (CallTarget(AStatement).Kind = TSyntaxKind.Identifier);
end;

/// <summary>Exception.RaiseOuterException(…) oder ThrowOuterException(…): löst immer aus wie raise (#3919).</summary>
function IsOuterExceptionRaise(AStatement: TSyntaxNode): Boolean;
begin
  Result := (AStatement.ChildCount > 0) and
    MatchText(AStatement.Name, ['RaiseOuterException', 'ThrowOuterException']) and
    (CallTarget(AStatement).Kind = TSyntaxKind.MemberAccess);
end;

function TFlowBuilder.IsNoReturn(const AName: string): Boolean;
begin
  // noreturn-Routinen (ab Delphi 13) kehren wie Abort nie normal zurück. Mit Lookup entscheidet er auch über
  // Abort: Eine eigene Methode Abort der Datei (TTunnelLocalThread.Abort in mORMot2) löst nicht aus.
  if AName = '' then
  begin
    Exit(False);
  end;
  if Assigned(FNoReturn) then
  begin
    Exit(FNoReturn(AName));
  end;
  Result := AName = 'abort';
end;

class function TFlowBuilder.ExitSetsResult(AStatement: TSyntaxNode): Boolean;
begin
  Result := (AStatement.ChildCount > 0) and (AStatement.Children[0].Kind = TSyntaxKind.Call) and
    (AStatement.Children[0].ChildCount > 1);
end;

function TFlowBuilder.BuildCall(AStatement: TSyntaxNode; const APreds: TArray<TFlowNode>): TArray<TFlowNode>;
var
  mNode: TFlowNode;
  mName: string;
begin
  mNode := Simple(AStatement, APreds);
  // Der Parser nennt TMonitor.Exit(FLock) "Exit"; nur einfache Namen sind Exit, Break, Abort usw. (#647).
  mName := '';
  if IsPlainCall(AStatement) then
  begin
    mName := LowerCase(AStatement.Name);
  end;
  if mName = 'exit' then
  begin
    if ExitSetsResult(AStatement) then
    begin
      mNode.FDefines := 'Result';
    end;
    Jump(mNode, FExitTarget);
    Result := nil;
  end
  else if (mName = 'break') and (FLoops.Count > 0) then
  begin
    Jump(mNode, FLoops.Last.BreakTarget);
    Result := nil;
  end
  else if (mName = 'continue') and (FLoops.Count > 0) then
  begin
    Jump(mNode, FLoops.Last.ContinueTarget);
    Result := nil;
  end
  else if IsNoReturn(mName) or IsOuterExceptionRaise(AStatement) then
  begin
    Jump(mNode, FRaiseTargets.Last);
    Result := nil;
  end
  else if mName = 'halt' then
  begin
    // Halt beendet das Programm; finally-Blöcke laufen nicht.
    Link(mNode, FGraph.FExit);
    Result := nil;
  end
  else
  begin
    Result := [mNode];
  end;
end;

procedure TFlowBuilder.Analyze(ANode: TFlowNode);
var
  mAccess: TFlowAccess;
begin
  mAccess := TFlowAccesses.Analyze(ANode.Syntax, ANode.Kind = TFlowNodeKind.Statement, FLookup, FPassedOn);
  ANode.FReads := mAccess.Reads;
  ANode.FMaybeReads := mAccess.MaybeReads;
  ANode.FTouches := mAccess.Touches;
end;

/// <summary>Namen der var- und out-Parameter im Kopf von ARoutine; leer ohne Kopf.</summary>
function VarAndOutParameters(ARoutine: TSyntaxNode): TArray<string>;
var
  mHeader, mParams, mParam: TSyntaxNode;
  mName: string;
  mIndex: Integer;
begin
  Result := nil;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  mParams := mHeader.FindChild(TSyntaxKind.Parameters);
  if mParams = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParams.ChildCount - 1 do
  begin
    mParam := mParams[mIndex];
    if (mParam.Kind = TSyntaxKind.Parameter) and
      (mParam.Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam]) then
    begin
      for mName in mParam.Name.Split([',']) do
      begin
        Result := Result + [Trim(mName)];
      end;
    end;
  end;
end;

procedure TFlowBuilder.Run(ARoutine: TSyntaxNode);
var
  mBody: TSyntaxNode;
  mIndex: Integer;
  mEnds: TArray<TFlowNode>;
  mNode: TFlowNode;
begin
  FGraph.FEntry := NewNode(TFlowNodeKind.Entry, nil);
  FGraph.FExit := NewNode(TFlowNodeKind.Exit, nil);
  FGraph.FRaiseExit := NewNode(TFlowNodeKind.RaiseExit, nil);
  FExitTarget := NewTarget;
  FRaiseTarget := NewTarget;
  FRaiseTargets.Add(FRaiseTarget);
  mBody := nil;
  if ARoutine.Kind = TSyntaxKind.Block then
  begin
    mBody := ARoutine;
  end
  else
  begin
    for mIndex := ARoutine.ChildCount - 1 downto 0 do
    begin
      if ARoutine.Children[mIndex].Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock] then
      begin
        mBody := ARoutine.Children[mIndex];
        Break;
      end;
    end;
  end;
  FPassedOn := VarAndOutParameters(ARoutine);
  if mBody = nil then
  begin
    FGraph.FComplete := False;
    Link(FGraph.FEntry, FGraph.FExit);
    Exit;
  end;
  // Syntaxfehler irgendwo in der Routine, auch mitten in einem Ausdruck: keine Aussage.
  if ContainsError(mBody) then
  begin
    FGraph.FComplete := False;
  end;
  mEnds := Statement(mBody, [FGraph.FEntry]);
  FGraph.FFallThrough := mEnds;
  LinkAll(mEnds, FGraph.FExit);
  Resolve(FExitTarget, FGraph.FExit);
  Resolve(FRaiseTarget, FGraph.FRaiseExit);
  for mNode in FGraph.FNodes do
  begin
    Analyze(mNode);
  end;
end;

{ TControlFlowGraph }

constructor TControlFlowGraph.Create;
begin
  inherited Create;
  FNodes := TObjectList<TFlowNode>.Create;
  FComplete := True;
end;

destructor TControlFlowGraph.Destroy;
begin
  FNodes.Free;
  inherited;
end;

procedure TControlFlowGraph.ComputeDominators;
var
  mCount, mRow, mColumn: Integer;
  mNode: TFlowNode;
  mReachable: TArray<Boolean>;
  mChanged: Boolean;
begin
  if FDominators <> nil then
  begin
    Exit;
  end;
  mCount := FNodes.Count;
  // Unerreichbare Vorgänger (Code nach Exit) zählen nicht; sonst dominierte
  // nichts mehr den gemeinsamen Nachfolger.
  SetLength(mReachable, mCount);
  for mNode in FNodes do
  begin
    mReachable[mNode.Index] := IsReachable(mNode) = TFlowAnswer.Yes;
  end;
  SetLength(FDominators, mCount);
  for mRow := 0 to mCount - 1 do
  begin
    SetLength(FDominators[mRow], mCount);
    for mColumn := 0 to mCount - 1 do
    begin
      FDominators[mRow][mColumn] := mRow <> FEntry.Index;
    end;
  end;
  FDominators[FEntry.Index][FEntry.Index] := True;
  mChanged := True;
  while mChanged do
  begin
    mChanged := UpdateDominators(mReachable);
  end;
end;

function TControlFlowGraph.HasReachableCopy(ANode: TFlowNode): Boolean;
var
  mOther: TFlowNode;
begin
  for mOther in FNodes do
  begin
    if (mOther <> ANode) and (mOther.Syntax = ANode.Syntax) and (IsReachable(mOther) = TFlowAnswer.Yes) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TControlFlowGraph.IsConditionOfReachedRepeat(ANode: TFlowNode): Boolean;
var
  mOther: TFlowNode;
  mCurrent: TSyntaxNode;
begin
  if (ANode.Kind <> TFlowNodeKind.Condition) or (ANode.Syntax = nil) or
    (ANode.Syntax.Kind <> TSyntaxKind.RepeatStatement) then
  begin
    Exit(False);
  end;
  for mOther in FNodes do
  begin
    if (mOther = ANode) or (mOther.Syntax = nil) or (IsReachable(mOther) <> TFlowAnswer.Yes) then
    begin
      Continue;
    end;
    mCurrent := mOther.Syntax.Parent;
    while mCurrent <> nil do
    begin
      if mCurrent = ANode.Syntax then
      begin
        Exit(True);
      end;
      mCurrent := mCurrent.Parent;
    end;
  end;
  Result := False;
end;

class function TControlFlowGraph.Build(ARoutine: TSyntaxNode; const ALookup: TFlowSignatureLookup):
  TControlFlowGraph;
begin
  Result := Build(ARoutine, ALookup, nil);
end;

class function TControlFlowGraph.Build(ARoutine: TSyntaxNode; const ALookup: TFlowSignatureLookup;
  const ANoReturn: TFlowNoReturnLookup): TControlFlowGraph;
var
  mBuilder: TFlowBuilder;
  mLookup: TFlowSignatureLookup;
  mRoot: TSyntaxNode;
begin
  mLookup := ALookup;
  if not Assigned(mLookup) then
  begin
    mRoot := ARoutine;
    while mRoot.Parent <> nil do
    begin
      mRoot := mRoot.Parent;
    end;
    mLookup := TFlowSignatures.FromTree(mRoot);
  end;
  Result := TControlFlowGraph.Create;
  mBuilder := TFlowBuilder.Create(Result, mLookup, ANoReturn);
  try
    mBuilder.Run(ARoutine);
  finally
    mBuilder.Free;
  end;
end;

class function TControlFlowGraph.Build(ARoutine: TSyntaxNode): TControlFlowGraph;
begin
  Result := Build(ARoutine, nil);
end;

/// <summary>Schnitt der Spalte AColumn über alle erreichbaren Vorgänger von ANode; False ohne.</summary>
function IntersectPredecessors(ANode: TFlowNode; AColumn: Integer; const AReachable: TArray<Boolean>;
  const ADominators: TArray<TArray<Boolean>>): Boolean;
var
  mPred: TFlowNode;
  mFirst: Boolean;
begin
  Result := False;
  mFirst := True;
  for mPred in ANode.Predecessors do
  begin
    if not AReachable[mPred.Index] then
    begin
      Continue;
    end;
    if mFirst then
    begin
      Result := ADominators[mPred.Index][AColumn];
    end
    else
    begin
      Result := Result and ADominators[mPred.Index][AColumn];
    end;
    mFirst := False;
  end;
end;

function TControlFlowGraph.UpdateDominators(const AReachable: TArray<Boolean>): Boolean;
var
  mNode: TFlowNode;
  mColumn: Integer;
  mValue: Boolean;
begin
  Result := False;
  for mNode in FNodes do
  begin
    if mNode = FEntry then
    begin
      Continue;
    end;
    for mColumn := 0 to FNodes.Count - 1 do
    begin
      // Schnitt über alle Vorgänger, dazu der Knoten selbst.
      mValue := (mColumn = mNode.Index) or IntersectPredecessors(mNode, mColumn, AReachable, FDominators);
      if mValue <> FDominators[mNode.Index][mColumn] then
      begin
        FDominators[mNode.Index][mColumn] := mValue;
        Result := True;
      end;
    end;
  end;
end;

function TControlFlowGraph.NodeOf(ASyntax: TSyntaxNode): TFlowNode;
var
  mNode: TFlowNode;
begin
  // Bei Schleifen gibt es Start- und Bedingungsknoten; der erste zählt.
  for mNode in FNodes do
  begin
    if mNode.Syntax = ASyntax then
    begin
      Exit(mNode);
    end;
  end;
  Result := nil;
end;

function TControlFlowGraph.EnclosingNodeOf(ASyntax: TSyntaxNode): TFlowNode;
var
  mSyntax: TSyntaxNode;
begin
  Result := nil;
  mSyntax := ASyntax;
  while (mSyntax <> nil) and (Result = nil) do
  begin
    Result := NodeOf(mSyntax);
    mSyntax := mSyntax.Parent;
  end;
end;

function TControlFlowGraph.IsReachable(ANode: TFlowNode): TFlowAnswer;
var
  mSeen: TArray<Boolean>;
  mStack: TStack<TFlowNode>;
  mNode, mNext: TFlowNode;
begin
  SetLength(mSeen, FNodes.Count);
  mStack := TStack<TFlowNode>.Create;
  try
    mStack.Push(FEntry);
    mSeen[FEntry.Index] := True;
    while mStack.Count > 0 do
    begin
      mNode := mStack.Pop;
      if mNode = ANode then
      begin
        Exit(TFlowAnswer.Yes);
      end;
      for mNext in mNode.Successors do
      begin
        if not mSeen[mNext.Index] then
        begin
          mSeen[mNext.Index] := True;
          mStack.Push(mNext);
        end;
      end;
    end;
  finally
    mStack.Free;
  end;
  if FComplete then
  begin
    Result := TFlowAnswer.No;
  end
  else
  begin
    Result := TFlowAnswer.Unknown;
  end;
end;

function TControlFlowGraph.Dominates(A, B: TFlowNode): TFlowAnswer;
begin
  if not FComplete then
  begin
    Exit(TFlowAnswer.Unknown);
  end;
  if IsReachable(B) <> TFlowAnswer.Yes then
  begin
    Exit(TFlowAnswer.Unknown);
  end;
  ComputeDominators;
  if FDominators[B.Index][A.Index] then
  begin
    Result := TFlowAnswer.Yes;
  end
  else
  begin
    Result := TFlowAnswer.No;
  end;
end;

/// <summary>Steht die Anweisung von ANode schon in ANodes?</summary>
function ListsSyntax(const ANodes: TArray<TFlowNode>; ANode: TFlowNode): Boolean;
var
  mSeen: TFlowNode;
begin
  for mSeen in ANodes do
  begin
    if mSeen.Syntax = ANode.Syntax then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TControlFlowGraph.UnreachableStatements: TArray<TFlowNode>;
var
  mNode: TFlowNode;
begin
  Result := nil;
  if not FComplete then
  begin
    Exit;
  end;
  // Ein finally steht je Ausgang einmal im Graphen; unerreichbar ist es nur, wenn keine seiner Kopien erreichbar
  // ist. Gemeldet wird es einmal.
  for mNode in FNodes do
  begin
    if (mNode.Kind in [TFlowNodeKind.Statement, TFlowNodeKind.Condition]) and
      (IsReachable(mNode) = TFlowAnswer.No) and not HasReachableCopy(mNode) and not ListsSyntax(Result, mNode) and
      not IsConditionOfReachedRepeat(mNode) then
    begin
      Result := Result + [mNode];
    end;
  end;
end;

function TControlFlowGraph.ReachingDefinitions(ANode: TFlowNode; const AName: string): TReachingDefinitions;
var
  // Zustand je Knoten: 0 = Weg ohne, 1 = Weg mit unsicherer Änderung dahinter.
  mSeen: array[Boolean] of TArray<Boolean>;
  mStack: TStack<Integer>;
  mNode: TFlowNode;
  mItem: Integer;
  mTouched: Boolean;

  procedure Push(APred: TFlowNode; ATouched: Boolean);
  begin
    if not mSeen[ATouched][APred.Index] then
    begin
      mSeen[ATouched][APred.Index] := True;
      mStack.Push(APred.Index * 2 + Ord(ATouched));
    end;
  end;

  procedure AddUnique(var ANodes: TArray<TFlowNode>; ANew: TFlowNode);
  var
    mExisting: TFlowNode;
  begin
    for mExisting in ANodes do
    begin
      if mExisting = ANew then
      begin
        Exit;
      end;
    end;
    ANodes := ANodes + [ANew];
  end;

  // Vorgänger von ANext. Über die Ausnahmekante einer Zuweisung an AName (X := F im try) ist der Wert nie
  // gespeichert worden: Die Ausnahme fliegt beim Rechnen der rechten Seite, es gilt der Wert davor (#1109).
  procedure PushPredecessors(ANext: TFlowNode; ATouched: Boolean);
  var
    mBefore, mEarlier: TFlowNode;
  begin
    for mBefore in ANext.Predecessors do
    begin
      if mBefore.IsImplicitRaiseEdge(ANext) and SameText(mBefore.Defines, AName) then
      begin
        for mEarlier in mBefore.Predecessors do
        begin
          Push(mEarlier, ATouched);
        end;
      end
      else
      begin
        Push(mBefore, ATouched);
      end;
    end;
  end;

begin
  Result.Definitions := nil;
  Result.FromEntry := False;
  Result.MaybeFromEntry := False;
  Result.Uncertain := nil;
  SetLength(mSeen[False], FNodes.Count);
  SetLength(mSeen[True], FNodes.Count);
  mStack := TStack<Integer>.Create;
  try
    PushPredecessors(ANode, False);
    while mStack.Count > 0 do
    begin
      mItem := mStack.Pop;
      mNode := FNodes[mItem div 2];
      mTouched := Odd(mItem);
      if SameText(mNode.Defines, AName) then
      begin
        AddUnique(Result.Definitions, mNode);
        Continue;
      end;
      if mNode = FEntry then
      begin
        if mTouched then
        begin
          Result.MaybeFromEntry := True;
        end
        else
        begin
          Result.FromEntry := True;
        end;
      end;
      if mNode.TouchesName(AName) then
      begin
        AddUnique(Result.Uncertain, mNode);
        mTouched := True;
      end;
      PushPredecessors(mNode, mTouched);
    end;
  finally
    mStack.Free;
  end;
end;

/// <summary>Yes über einen sicheren Weg, Unknown nur über unsichere Änderungen, sonst No.</summary>
function AnswerOf(const ADefinitions: TReachingDefinitions): TFlowAnswer;
begin
  if ADefinitions.FromEntry then
  begin
    Result := TFlowAnswer.Yes;
  end
  else if ADefinitions.MaybeFromEntry then
  begin
    Result := TFlowAnswer.Unknown;
  end
  else
  begin
    Result := TFlowAnswer.No;
  end;
end;

function TControlFlowGraph.MayEndWithout(const AName: string): TFlowAnswer;
begin
  if not FComplete then
  begin
    Exit(TFlowAnswer.Unknown);
  end;
  Result := AnswerOf(ReachingDefinitions(FExit, AName));
end;

function TControlFlowGraph.MayReadBeforeWrite(const AName: string): TFlowAnswer;
var
  mNode: TFlowNode;
  mAnswer: TFlowAnswer;
begin
  if not FComplete then
  begin
    Exit(TFlowAnswer.Unknown);
  end;
  Result := TFlowAnswer.No;
  for mNode in FNodes do
  begin
    if (mNode.ReadsName(AName) or mNode.MaybeReadsName(AName)) and (IsReachable(mNode) = TFlowAnswer.Yes) then
    begin
      mAnswer := AnswerOf(ReachingDefinitions(mNode, AName));
      // Ein Lesen, das nur vielleicht eines ist, ergibt höchstens Unknown.
      if (mAnswer = TFlowAnswer.Yes) and mNode.ReadsName(AName) then
      begin
        Exit(TFlowAnswer.Yes);
      end;
      if mAnswer <> TFlowAnswer.No then
      begin
        Result := TFlowAnswer.Unknown;
      end;
    end;
  end;
end;

function TControlFlowGraph.MayReadBeforeWrite(ANode: TFlowNode; const AName: string): TFlowAnswer;
begin
  if not FComplete then
  begin
    Exit(TFlowAnswer.Unknown);
  end;
  Result := AnswerOf(ReachingDefinitions(ANode, AName));
end;

end.
