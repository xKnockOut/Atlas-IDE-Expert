unit Rules.Builtin.Lists.Facts;

// Was eine Bedingung in einem Zweig beweist (#3387): Eine Liste ist leer (X.Count = 0, Length(X) = 0, X = nil, X.IsEmpty),
// ein Schlüssel fehlt (not D.ContainsKey(K)) oder ist da (D.ContainsKey(K)), eine Suche fand nichts (X.IndexOf(Y) < 0).
// Die Beweise gelten im then-Zweig, im else-Zweig (mit der Gegenbedingung), hinter einem Zweig, der immer mit Exit,
// Break, Continue oder raise endet, im Rumpf einer while-Schleife und im rechten Operand von and und or. Sie halten, bis
// etwas die Liste ändern kann (Rules.Builtin.Lists.Shared); ein Zugriff, der zu ihnen nicht passt, geht an Breach.

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.Lists.Shared,
  Rules.TypedScope;

type
  TFactKind = (Empty, Absent, Present, NoIndex);

  /// <summary>Etwas, das eine Bedingung in einem Zweig beweist.</summary>
  TFact = record
    Kind: TFactKind;
    /// <summary>Die Liste oder das Wörterbuch X (Name oder Kette).</summary>
    Subject: TSyntaxNode;
    /// <summary>Name von X, wie ihn der Lauf verfolgt.</summary>
    Name: string;
    ListKind: TListKind;
    /// <summary>Feld oder globale Variable: der Lauf ist streng.</summary>
    IsStrict: Boolean;
    /// <summary>Der Schlüssel (Absent, Present) bzw. der Ausdruck X.IndexOf(Y) (NoIndex) als Text.</summary>
    Needle: string;
    /// <summary>Der Teil der Bedingung, der es beweist, für die Meldung (bei falschem Teil mit not (…)).</summary>
    Condition: string;
    /// <summary>Zeile der Bedingung (ab 0).</summary>
    Line: Integer;
  end;

  TNodeEvent = reference to procedure(AAccess: TSyntaxNode);

  /// <summary>Was ein Vorkommen der Liste im Beweis tut: ein Zugriff, der zum Beweis passt (Fehler), eine Abfrage, die
  /// nichts ändert, oder etwas anderes (Änderung, Weitergabe, nicht erkannt: der Lauf endet).</summary>
  TMentionRole = (Violating, Harmless, Unknown);

  /// <summary>Lauf mit einem Beweis über Schlüssel oder Suche: Nur Zugriffe, die dazu passen, werden gemeldet; jeder
  /// andere Gebrauch der Liste beendet den Lauf.</summary>
  TNeedleWalk = class(TStatementWalk)
  private
    FFact: TFact;
    FOnBreach: TNodeEvent;
    function ElementOf(AMention: TSyntaxNode; out AAccess, AIndex: TSyntaxNode): Boolean;
    function ElementRole(AAccess, AIndex: TSyntaxNode): TMentionRole;
    function IsBreachCall(const AName: string; ACall: TSyntaxNode): Boolean;
    function MethodRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
    function RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
    function Classify(ANode: TSyntaxNode; out ACovered, ABreaches: TArray<TSyntaxNode>): Boolean;
    function FreeOutside(ANode: TSyntaxNode; const ACovered: TArray<TSyntaxNode>): Boolean;
  protected
    function Simple(AStatement: TSyntaxNode): Boolean; override;
    function Expression(ANode: TSyntaxNode): Boolean; override;
  public
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree; const AFact: TFact; const AOnBreach: TNodeEvent);
  end;

  /// <summary>Grundlage der Regeln, die Beweise aus Bedingungen nutzen; die abgeleitete Klasse meldet in Breach.</summary>
  TFactRun = class(TListRun)
  private
    function SplitCompare(ABinary: TSyntaxNode; out ASubject: TSyntaxNode; out AOperator: string; out AValue: Int64;
      out AIsNil: Boolean): Boolean;
    function EmptyCountFact(ASubject: TSyntaxNode; const AOperator: string; AValue: Int64; var AFact: TFact): Boolean;
    function IndexOfFact(ASubject: TSyntaxNode; const AOperator: string; AValue: Int64; var AFact: TFact): Boolean;
    function CompareFact(ABinary: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
    function CallFact(ACall: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
    function IsEmptyFact(AMember: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
    function Complete(ANode: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
    function AtomFacts(ANode: TSyntaxNode; ATruth: Boolean): TArray<TFact>;
    function EmptyHandler(AFact: TFact): TListBreachEvent;
    function NeedleHandler(AFact: TFact): TNodeEvent;
    procedure RunFact(const AFact: TFact; AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>;
      AExpression: TSyntaxNode);
    procedure Prove(const AFacts: TArray<TFact>; AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>);
    procedure CheckIf(AIf: TSyntaxNode);
    procedure CheckWhile(AWhile: TSyntaxNode);
    procedure CheckOperand(ABinary: TSyntaxNode);
  protected
    /// <summary>Ein Zugriff AAccess, der zum Beweis AFact nicht passt (Index hinter dem Ende, fehlender Schlüssel …).
    /// </summary>
    procedure Breach(const AFact: TFact; AAccess: TSyntaxNode); virtual; abstract;
    /// <summary>Die Beweise, die ACondition liefert, wenn sie ATruth ergibt.</summary>
    function FactsOf(ACondition: TSyntaxNode; ATruth: Boolean): TArray<TFact>;
  public
    /// <summary>Prüft alle if, while und and/or der Datei.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Rules.Builtin.Comparisons,
  Rules.Trees;

const
  cElementProperties: array[0..4] of string = ('Items', 'Strings', 'Objects', 'Names', 'ValueFromIndex');
  // Abfragen, die die Liste nicht ändern.
  cQueries: array[0..4] of string = ('ContainsKey', 'TryGetValue', 'ContainsValue', 'IndexOf', 'Contains');

/// <summary>Ist ANode ohne Aufruf (zweimal ausgewertet gleich)?</summary>
function IsPure(ANode: TSyntaxNode): Boolean;
var
  mChild: Integer;
begin
  Result := not (ANode.Kind in [TSyntaxKind.Call, TSyntaxKind.AnonymousMethod, TSyntaxKind.InheritedExpr,
    TSyntaxKind.AddressOf]);
  for mChild := 0 to ANode.ChildCount - 1 do
  begin
    Result := Result and IsPure(ANode[mChild]);
  end;
end;

/// <summary>Beweist Count AOperator AValue, dass die Liste leer ist (eine Anzahl ist nie negativ)?</summary>
function ProvesEmpty(const AOperator: string; AValue: Int64): Boolean;
begin
  Result := ((AOperator = '=') and (AValue = 0)) or ((AOperator = '<') and (AValue <= 1)) or
    ((AOperator = '<=') and (AValue <= 0));
end;

/// <summary>Beweist IndexOf AOperator AValue, dass nichts gefunden wurde (-1; sonst nie unter -1)?</summary>
function ProvesNotFound(const AOperator: string; AValue: Int64): Boolean;
begin
  Result := ((AOperator = '=') and (AValue = -1)) or ((AOperator = '<') and (AValue <= 0)) or
    ((AOperator = '<=') and (AValue <= -1));
end;

function IsNilLiteral(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Literal) and SameText(ANode.Name, 'nil');
end;

{ TNeedleWalk }

constructor TNeedleWalk.Create(AScope: TTypedScope; ATree: TSyntaxTree; const AFact: TFact;
  const AOnBreach: TNodeEvent);
begin
  inherited Create(AScope, ATree, AFact.Name, AFact.IsStrict);
  FFact := AFact;
  FOnBreach := AOnBreach;
end;

/// <summary>Ist AMention die Liste in X[Index] oder X.Items[Index] (Strings, Objects …)?</summary>
function TNeedleWalk.ElementOf(AMention: TSyntaxNode; out AAccess, AIndex: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  AAccess := nil;
  AIndex := nil;
  mParent := AMention.Parent;
  if (mParent <> nil) and (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = AMention) and
    MatchText(mParent.Name, cElementProperties) then
  begin
    AMention := mParent;
    mParent := mParent.Parent;
  end;
  Result := (mParent <> nil) and (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent[0] = AMention) and
    (mParent.ChildCount = 2);
  if Result then
  begin
    AAccess := mParent;
    AIndex := mParent[1];
  end;
end;

/// <summary>Die Rolle des Zugriffs X[Index]: Ein Index, der zum Beweis passt, ist ein Fehler (Absent: D[K] gelesen;
/// NoIndex: X[X.IndexOf(Y)]); Schreiben ändert die Liste (nur bei NoIndex mit dem Index -1 trotzdem ein Fehler).</summary>
function TNeedleWalk.ElementRole(AAccess, AIndex: TSyntaxNode): TMentionRole;
var
  mWrite, mNeedle: Boolean;
begin
  mWrite := (AAccess.Parent <> nil) and (AAccess.Parent.Kind = TSyntaxKind.AssignStatement) and
    (AAccess.Parent[0] = AAccess);
  mNeedle := SameText(FScope.Text(AIndex), FFact.Needle);
  Result := TMentionRole.Harmless;
  if mWrite then
  begin
    Result := TMentionRole.Unknown;
  end;
  if mNeedle and (FFact.Kind <> TFactKind.Present) and (not mWrite or (FFact.Kind = TFactKind.NoIndex)) then
  begin
    Result := TMentionRole.Violating;
  end;
end;

/// <summary>Ist ACall (X.Add(K, V) bzw. X.Delete(I)) ein Aufruf, den der Beweis verbietet: Present: D.Add(K, …);
/// NoIndex: X.Delete(X.IndexOf(Y))?</summary>
function TNeedleWalk.IsBreachCall(const AName: string; ACall: TSyntaxNode): Boolean;
begin
  Result := ((FFact.Kind = TFactKind.Present) and SameText(AName, 'Add') and (ACall.ChildCount = 3)) or
    ((FFact.Kind = TFactKind.NoIndex) and SameText(AName, 'Delete') and (ACall.ChildCount = 2));
  Result := Result and SameText(FScope.Text(ACall[1]), FFact.Needle);
end;

/// <summary>Die Rolle von X.Name: Abfragen (Count, ContainsKey, IndexOf …) ändern nichts.</summary>
function TNeedleWalk.MethodRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
var
  mCall: TSyntaxNode;
begin
  AAccess := AMember;
  Result := TMentionRole.Unknown;
  mCall := AMember.Parent;
  if (mCall = nil) or (mCall.Kind <> TSyntaxKind.Call) or (mCall[0] <> AMember) then
  begin
    if SameText(AMember.Name, 'Count') then
    begin
      Result := TMentionRole.Harmless;
    end;
    Exit;
  end;
  AAccess := mCall;
  if MatchText(AMember.Name, cQueries) then
  begin
    Result := TMentionRole.Harmless;
  end
  else if IsBreachCall(AMember.Name, mCall) then
  begin
    Result := TMentionRole.Violating;
  end;
end;

/// <summary>Die Rolle des Vorkommens AMention; AAccess ist der Knoten des Zugriffs (Index, Aufruf, Eigenschaft).
/// </summary>
function TNeedleWalk.RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
var
  mIndex: TSyntaxNode;
begin
  AAccess := nil;
  Result := TMentionRole.Unknown;
  if ElementOf(AMention, AAccess, mIndex) then
  begin
    Result := ElementRole(AAccess, mIndex);
  end
  else if (AMention.Parent <> nil) and (AMention.Parent.Kind = TSyntaxKind.MemberAccess) and
    (AMention.Parent[0] = AMention) then
  begin
    Result := MethodRole(AMention.Parent, AAccess);
  end;
end;

/// <summary>Ordnet alle Vorkommen der Liste in ANode ein; False, wenn eins unbekannt ist. ACovered sind die Knoten der
/// Zugriffe, ABreaches davon die Fehler.</summary>
function TNeedleWalk.Classify(ANode: TSyntaxNode; out ACovered, ABreaches: TArray<TSyntaxNode>): Boolean;
var
  mMention, mAccess: TSyntaxNode;
  mRole: TMentionRole;
begin
  Result := True;
  ACovered := nil;
  ABreaches := nil;
  for mMention in Mentions(ANode) do
  begin
    mRole := RoleOf(mMention, mAccess);
    // Eine anonyme Methode läuft später, mit anderem Inhalt.
    if (mRole = TMentionRole.Unknown) or
      (TSyntaxNodes.Enclosing(mMention, [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl], ANode) <> nil) then
    begin
      Exit(False);
    end;
    ACovered := ACovered + [mAccess];
    if mRole = TMentionRole.Violating then
    begin
      ABreaches := ABreaches + [mAccess];
    end;
  end;
end;

/// <summary>Ist ANode ohne Nebenwirkung, von den erkannten Zugriffen selbst abgesehen (von ihnen zählen nur Index und
/// Argumente)?</summary>
function TNeedleWalk.FreeOutside(ANode: TSyntaxNode; const ACovered: TArray<TSyntaxNode>): Boolean;
var
  mNode: TSyntaxNode;
  mChild, mFirst: Integer;
begin
  Result := NodeIsFree(ANode);
  mFirst := Ord(ANode.Kind = TSyntaxKind.Call);
  for mNode in ACovered do
  begin
    if mNode = ANode then
    begin
      Result := True;
      mFirst := 1;
    end;
  end;
  for mChild := mFirst to ANode.ChildCount - 1 do
  begin
    Result := Result and FreeOutside(ANode[mChild], ACovered);
  end;
end;

function TNeedleWalk.Expression(ANode: TSyntaxNode): Boolean;
var
  mCovered, mBreaches: TArray<TSyntaxNode>;
  mBreach: TSyntaxNode;
begin
  Result := Classify(ANode, mCovered, mBreaches) and (not FStrict or FreeOutside(ANode, mCovered));
  if Result then
  begin
    for mBreach in mBreaches do
    begin
      FOnBreach(mBreach);
    end;
  end;
end;

function TNeedleWalk.Simple(AStatement: TSyntaxNode): Boolean;
begin
  Result := Expression(AStatement);
end;

{ TFactRun }

/// <summary>Zerlegt einen Vergleich in den Ausdruck, den Operator (der Ausdruck links) und die Konstante bzw. nil.
/// </summary>
function TFactRun.SplitCompare(ABinary: TSyntaxNode; out ASubject: TSyntaxNode; out AOperator: string;
  out AValue: Int64; out AIsNil: Boolean): Boolean;
var
  mLeft, mRight: TSyntaxNode;
begin
  mLeft := TSyntaxNodes.Unparen(ABinary[0]);
  mRight := TSyntaxNodes.Unparen(ABinary[1]);
  AOperator := ABinary.Name;
  AValue := 0;
  ASubject := mLeft;
  AIsNil := IsNilLiteral(mRight);
  Result := AIsNil or FScope.Values.EvaluateNode(mRight, AValue);
  if not Result then
  begin
    // Die Konstante steht links: die Seiten tauschen.
    ASubject := mRight;
    AOperator := MirroredComparison(AOperator);
    AIsNil := IsNilLiteral(mLeft);
    Result := AIsNil or FScope.Values.EvaluateNode(mLeft, AValue);
  end;
  Result := Result and MatchText(AOperator, ['=', '<>', '<', '<=', '>', '>=']);
end;

/// <summary>Beweis aus X.Count oder Length(X) im Vergleich mit einer Konstanten: X ist leer.</summary>
function TFactRun.EmptyCountFact(ASubject: TSyntaxNode; const AOperator: string; AValue: Int64;
  var AFact: TFact): Boolean;
begin
  Result := False;
  if (ASubject.Kind = TSyntaxKind.MemberAccess) and (ASubject.ChildCount = 1) and SameText(ASubject.Name, 'Count') then
  begin
    AFact.Subject := ASubject[0];
    Result := (KindOf(AFact.Subject) in [TListKind.Strings, TListKind.Items]) and ProvesEmpty(AOperator, AValue);
  end
  else if (ASubject.Kind = TSyntaxKind.Call) and (ASubject.ChildCount = 2) and
    (ASubject[0].Kind = TSyntaxKind.Identifier) and SameText(ASubject[0].Name, 'Length') then
  begin
    AFact.Subject := ASubject[1];
    Result := (KindOf(AFact.Subject) = TListKind.DynArray) and ProvesEmpty(AOperator, AValue);
  end;
  AFact.Kind := TFactKind.Empty;
end;

/// <summary>Beweis aus X.IndexOf(Y) im Vergleich mit einer Konstanten: nichts gefunden (-1).</summary>
function TFactRun.IndexOfFact(ASubject: TSyntaxNode; const AOperator: string; AValue: Int64;
  var AFact: TFact): Boolean;
begin
  Result := (ASubject.Kind = TSyntaxKind.Call) and (ASubject.ChildCount = 2) and
    (ASubject[0].Kind = TSyntaxKind.MemberAccess) and (ASubject[0].ChildCount = 1) and
    SameText(ASubject[0].Name, 'IndexOf') and IsPure(ASubject[1]);
  if Result then
  begin
    AFact.Kind := TFactKind.NoIndex;
    AFact.Subject := ASubject[0][0];
    AFact.Needle := FScope.Text(ASubject);
    Result := (KindOf(AFact.Subject) in [TListKind.Strings, TListKind.Items]) and ProvesNotFound(AOperator, AValue);
  end;
end;

function TFactRun.CompareFact(ABinary: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
var
  mSubject: TSyntaxNode;
  mOperator: string;
  mValue: Int64;
  mIsNil: Boolean;
begin
  Result := (ABinary.ChildCount = 2) and SplitCompare(ABinary, mSubject, mOperator, mValue, mIsNil);
  if not Result then
  begin
    Exit;
  end;
  if not ATruth then
  begin
    mOperator := NegatedComparison(mOperator);
  end;
  if mIsNil then
  begin
    // X = nil bei einem dynamischen Array: leer.
    AFact.Kind := TFactKind.Empty;
    AFact.Subject := mSubject;
    Result := (mOperator = '=') and (KindOf(mSubject) = TListKind.DynArray);
  end
  else
  begin
    Result := EmptyCountFact(mSubject, mOperator, mValue, AFact) or IndexOfFact(mSubject, mOperator, mValue, AFact);
  end;
end;

/// <summary>Beweis aus D.ContainsKey(K), D.TryGetValue(K, V) und X.IsEmpty().</summary>
function TFactRun.CallFact(ACall: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
var
  mCallee: TSyntaxNode;
begin
  Result := False;
  mCallee := ACall[0];
  if (mCallee.Kind <> TSyntaxKind.MemberAccess) or (mCallee.ChildCount <> 1) then
  begin
    Exit;
  end;
  AFact.Subject := mCallee[0];
  if MatchText(mCallee.Name, ['ContainsKey', 'TryGetValue']) and (ACall.ChildCount >= 2) and IsPure(ACall[1]) then
  begin
    AFact.Needle := FScope.Text(ACall[1]);
    AFact.Kind := TFactKind.Absent;
    if ATruth then
    begin
      AFact.Kind := TFactKind.Present;
    end;
    Result := KindOf(AFact.Subject) = TListKind.Dictionary;
  end
  else if SameText(mCallee.Name, 'IsEmpty') and (ACall.ChildCount = 1) then
  begin
    Result := IsEmptyFact(mCallee, ATruth, AFact);
  end;
end;

/// <summary>Beweis aus X.IsEmpty (wahr): X ist leer.</summary>
function TFactRun.IsEmptyFact(AMember: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
begin
  AFact.Kind := TFactKind.Empty;
  AFact.Subject := AMember[0];
  Result := ATruth and (AMember.ChildCount = 1) and SameText(AMember.Name, 'IsEmpty') and
    (KindOf(AFact.Subject) in [TListKind.Strings, TListKind.Items]);
end;

/// <summary>Ergänzt AFact um Name, Art, Strenge, Text und Zeile; False, wenn X keine verfolgbare Liste ist.</summary>
function TFactRun.Complete(ANode: TSyntaxNode; ATruth: Boolean; var AFact: TFact): Boolean;
begin
  Result := IsPlainPath(AFact.Subject) and Trackable(AFact.Subject, AFact.Name, AFact.IsStrict);
  if not Result then
  begin
    Exit;
  end;
  AFact.ListKind := KindOf(AFact.Subject);
  AFact.Condition := FScope.Text(ANode);
  if not ATruth then
  begin
    AFact.Condition := 'not (' + AFact.Condition + ')';
  end;
  AFact.Line := ANode.StartPos.Line;
end;

function TFactRun.AtomFacts(ANode: TSyntaxNode; ATruth: Boolean): TArray<TFact>;
var
  mFact: TFact;
  mFound: Boolean;
begin
  Result := nil;
  mFact := Default(TFact);
  mFound := False;
  case ANode.Kind of
    TSyntaxKind.BinaryExpr:
      mFound := CompareFact(ANode, ATruth, mFact);
    TSyntaxKind.Call:
      mFound := CallFact(ANode, ATruth, mFact);
    TSyntaxKind.MemberAccess:
      mFound := IsEmptyFact(ANode, ATruth, mFact);
  end;
  if mFound and Complete(ANode, ATruth, mFact) then
  begin
    Result := [mFact];
  end;
end;

function TFactRun.FactsOf(ACondition: TSyntaxNode; ATruth: Boolean): TArray<TFact>;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  mNode := TSyntaxNodes.Unparen(ACondition);
  if (mNode.Kind = TSyntaxKind.UnaryExpr) and (mNode.ChildCount = 1) and SameText(mNode.Name, 'not') then
  begin
    Result := FactsOf(mNode[0], not ATruth);
  end
  else if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.ChildCount = 2) and MatchText(mNode.Name, ['and', 'or']) then
  begin
    // and wahr und or falsch: beide Operanden stehen fest; sonst weiß man nichts.
    if ATruth = SameText(mNode.Name, 'and') then
    begin
      Result := FactsOf(mNode[0], ATruth) + FactsOf(mNode[1], ATruth);
    end;
  end
  else
  begin
    Result := AtomFacts(mNode, ATruth);
  end;
end;

/// <summary>Eigene Routine: Die Methodenreferenz fängt nur Self und den Beweis ein.</summary>
function TFactRun.EmptyHandler(AFact: TFact): TListBreachEvent;
begin
  Result :=
    procedure(const ABreach: TListBreach)
    begin
      Breach(AFact, ABreach.Access.Node);
    end;
end;

function TFactRun.NeedleHandler(AFact: TFact): TNodeEvent;
begin
  Result :=
    procedure(AAccess: TSyntaxNode)
    begin
      Breach(AFact, AAccess);
    end;
end;

procedure TFactRun.RunFact(const AFact: TFact; AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>;
  AExpression: TSyntaxNode);
var
  mCount: TCountWalk;
  mNeedle: TNeedleWalk;
  mKnown: TKnownCount;
begin
  if AFact.Kind = TFactKind.Empty then
  begin
    mKnown := Default(TKnownCount);
    mKnown.FromLine := AFact.Line;
    mKnown.ToLine := AFact.Line;
    mCount := TCountWalk.Create(FScope, FContext.Tree, AFact.Name, AFact.IsStrict, AFact.ListKind, mKnown,
      EmptyHandler(AFact));
    try
      if AExpression <> nil then
      begin
        mCount.RunExpression(AOrigin, AExpression);
      end
      else
      begin
        mCount.Run(AOrigin, AStatements);
      end;
    finally
      mCount.Free;
    end;
    Exit;
  end;
  mNeedle := TNeedleWalk.Create(FScope, FContext.Tree, AFact, NeedleHandler(AFact));
  try
    if AExpression <> nil then
    begin
      mNeedle.RunExpression(AOrigin, AExpression);
    end
    else
    begin
      mNeedle.Run(AOrigin, AStatements);
    end;
  finally
    mNeedle.Free;
  end;
end;

procedure TFactRun.Prove(const AFacts: TArray<TFact>; AOrigin: TSyntaxNode; const AStatements: TArray<TSyntaxNode>);
var
  mFact: TFact;
begin
  for mFact in AFacts do
  begin
    RunFact(mFact, AOrigin, AStatements, nil);
  end;
end;

procedure TFactRun.CheckIf(AIf: TSyntaxNode);
var
  mThen, mElse: TSyntaxNode;
begin
  if AIf.ChildCount < 2 then
  begin
    Exit;
  end;
  mThen := AIf[1];
  mElse := nil;
  if AIf.ChildCount > 2 then
  begin
    mElse := AIf[2];
  end;
  Prove(FactsOf(AIf[0], True), AIf, [mThen]);
  if mElse <> nil then
  begin
    Prove(FactsOf(AIf[0], False), AIf, [mElse]);
  end;
  // Ein Zweig, der immer endet: Was dahinter steht, läuft nur im anderen Fall.
  if EndsInJump(mThen) then
  begin
    Prove(FactsOf(AIf[0], False), AIf, Following(AIf));
  end;
  if (mElse <> nil) and EndsInJump(mElse) then
  begin
    Prove(FactsOf(AIf[0], True), AIf, Following(AIf));
  end;
end;

procedure TFactRun.CheckWhile(AWhile: TSyntaxNode);
begin
  if AWhile.ChildCount = 2 then
  begin
    Prove(FactsOf(AWhile[0], True), AWhile, [AWhile[1]]);
  end;
end;

/// <summary>Der rechte Operand von A and B sieht A wahr, der von A or B sieht A falsch.</summary>
procedure TFactRun.CheckOperand(ABinary: TSyntaxNode);
var
  mFact: TFact;
begin
  for mFact in FactsOf(ABinary[0], SameText(ABinary.Name, 'and')) do
  begin
    RunFact(mFact, ABinary, nil, ABinary[1]);
  end;
end;

procedure TFactRun.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.BinaryExpr]) do
  begin
    case mNode.Kind of
      TSyntaxKind.IfStatement:
        CheckIf(mNode);
      TSyntaxKind.WhileStatement:
        CheckWhile(mNode);
    else
      if (mNode.ChildCount = 2) and MatchText(mNode.Name, ['and', 'or']) then
      begin
        CheckOperand(mNode);
      end;
    end;
  end;
end;

end.
