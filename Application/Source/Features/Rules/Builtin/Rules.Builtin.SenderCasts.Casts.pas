/// <summary>Umwandlungen des Sender-Parameters eines Ereignis-Handlers für die Regel sender-cast-mismatch.</summary>
/// <remarks>
/// Umwandlungen des Sender-Parameters eines Ereignis-Handlers für die Regel sender-cast-mismatch (#3401): Sender as T
/// und T(Sender) mit einem bekannten Klassentyp T. Eine Umwandlung gilt als geprüft, wenn davor oder darum eine
/// Bedingung den Sender nennt (if Sender is T, Sender = Komponente, if not (Sender is T) then Exit, while, case,
/// Assert); die Regel schweigt dann. Ein Aufruf Foo(Sender) mit einem Namen, der keine bekannte Klasse ist, ist keine
/// Umwandlung.
/// </remarks>
unit Rules.Builtin.SenderCasts.Casts;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry;

type
  TSenderCast = record
    /// <summary>Der as-Ausdruck bzw. der Aufruf T(Sender).</summary>
    Node: TSyntaxNode;
    /// <summary>Anweisung, in der die Umwandlung steht; nil ohne.</summary>
    Statement: TSyntaxNode;
    /// <summary>Zieltyp wie im Quelltext.</summary>
    TypeName: string;
    /// <summary>Vorfahrenkette des Zieltyps, klein geschrieben, der Typ selbst zuerst.</summary>
    Chain: TArray<string>;
    /// <summary>T(Sender) statt Sender as T.</summary>
    Hard: Boolean;
  end;

  TSenderCasts = class
  private
    FText: string;
    FAncestry: TAncestry;
    FParam: string;
    /// <summary>Quelltext des Typs ANode ohne Leerraum an den Rändern.</summary>
    function TypeText(ANode: TSyntaxNode): string;
    /// <summary>Ist ANode (auch in Klammern) der Sender-Parameter?</summary>
    function IsParam(ANode: TSyntaxNode): Boolean;
    /// <summary>Ist ANode eine Umwandlung "Sender as T" oder "T(Sender)"? ACast trägt dann Typ und Stelle.</summary>
    function CastOf(ANode: TSyntaxNode; out ACast: TSenderCast): Boolean;
    /// <summary>Umwandlungen des Senders in ARoutine ohne verschachtelte und anonyme Routinen.</summary>
    function CastsIn(ARoutine: TSyntaxNode): TArray<TSenderCast>;
    /// <summary>Bedingung einer Anweisung oder eines Ausdrucks, die den Sender prüfen kann; nil bei anderen
    /// Knoten.</summary>
    function ConditionOf(ANode: TSyntaxNode): TSyntaxNode;
    /// <summary>Steht AUse als Operand einer der Umwandlungen ACasts (auch in Klammern)?</summary>
    function IsOperandOf(AUse: TSyntaxNode; const ACasts: TArray<TSenderCast>): Boolean;
    /// <summary>Nennt die Bedingung ACondition den Sender anders als als Operand einer Umwandlung (is, Vergleich,
    /// Aufruf)?</summary>
    function ChecksSender(ACondition: TSyntaxNode; const ACasts: TArray<TSenderCast>): Boolean;
    /// <summary>Anfänge (Offsets) der Anweisungen in ARoutine, deren Bedingung den Sender prüft.</summary>
    function GuardStarts(ARoutine: TSyntaxNode; const ACasts: TArray<TSenderCast>): TArray<Integer>;
  public
    /// <summary>AText ist der Quelltext der Syntaxbäume, die Klassen kennt AAncestry (Unit und Index).</summary>
    constructor Create(const AText: string; AAncestry: TAncestry);
    /// <summary>Name des ersten Parameters von ARoutine, wenn er vom Typ TObject ist; '' sonst.</summary>
    class function SenderParam(ARoutine: TSyntaxNode): string; static;
    /// <summary>Umwandlungen des Parameters AParam in ARoutine ohne vorherige Prüfung, nach Stelle geordnet.
    /// Verschachtelte Routinen und anonyme Methoden zählen nicht (dort kann AParam ein anderer sein).</summary>
    function Unguarded(ARoutine: TSyntaxNode; const AParam: string): TArray<TSenderCast>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Builtin.VclClasses;

constructor TSenderCasts.Create(const AText: string; AAncestry: TAncestry);
begin
  inherited Create;
  FText := AText;
  FAncestry := AAncestry;
end;

class function TSenderCasts.SenderParam(ARoutine: TSyntaxNode): string;
var
  mHeader, mParams, mFirst: TSyntaxNode;
begin
  Result := '';
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  mParams := nil;
  if mHeader <> nil then
  begin
    mParams := mHeader.FindChild(TSyntaxKind.Parameters);
  end;
  if (mParams = nil) or (mParams.ChildCount = 0) then
  begin
    Exit;
  end;
  mFirst := mParams[0];
  if (mFirst.Kind = TSyntaxKind.Parameter) and (mFirst.ChildCount > 0) and
    (mFirst[0].Kind = TSyntaxKind.TypeReference) and SameText(mFirst[0].Name, 'TObject') then
  begin
    Result := Trim(Copy(mFirst.Name, 1, Pos(',', mFirst.Name + ',') - 1));
  end;
end;

function TSenderCasts.TypeText(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

function TSenderCasts.IsParam(ANode: TSyntaxNode): Boolean;
begin
  ANode := TSyntaxNodes.Unparen(ANode);
  Result := (ANode <> nil) and (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, FParam);
end;

function TSenderCasts.CastOf(ANode: TSyntaxNode; out ACast: TSenderCast): Boolean;
var
  mType: TSyntaxNode;
begin
  ACast := Default(TSenderCast);
  mType := nil;
  if (ANode.Kind = TSyntaxKind.BinaryExpr) and SameText(ANode.Name, 'as') and (ANode.ChildCount = 2) and
    IsParam(ANode[0]) then
  begin
    mType := ANode[1];
  end
  else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and IsParam(ANode[1]) then
  begin
    mType := ANode[0];
    ACast.Hard := True;
  end;
  Result := (mType <> nil) and (mType.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    (mType.FindChild(TSyntaxKind.GenericArgs) = nil);
  if Result then
  begin
    ACast.Node := ANode;
    ACast.TypeName := TypeText(mType);
    ACast.Chain := TVclClasses.ChainOf(FAncestry, ACast.TypeName);
    Result := Length(ACast.Chain) > 0;
  end;
  if Result then
  begin
    ACast.Statement := ANode;
    while (ACast.Statement <> nil) and not TRoutineBody.IsStatement(ACast.Statement) do
    begin
      ACast.Statement := ACast.Statement.Parent;
    end;
  end;
end;

function TSenderCasts.CastsIn(ARoutine: TSyntaxNode): TArray<TSenderCast>;
var
  mFound: TArray<TSenderCast>;
begin
  mFound := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mCast: TSenderCast;
    begin
      Result := (ANode = ARoutine) or not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
      if Result and CastOf(ANode, mCast) then
      begin
        mFound := mFound + [mCast];
      end;
    end);
  Result := mFound;
end;

// Bedingung einer Anweisung oder eines Ausdrucks, die den Sender prüfen kann; nil bei anderen Knoten.
function TSenderCasts.ConditionOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (ANode.Kind in [TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement, TSyntaxKind.CaseStatement,
    TSyntaxKind.IfExpr]) and (ANode.ChildCount > 0) then
  begin
    Result := ANode[0];
  end
  else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
    (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Assert') then
  begin
    Result := ANode;
  end;
end;

// Steht AUse als Operand einer der Umwandlungen ACasts (auch in Klammern)?
function TSenderCasts.IsOperandOf(AUse: TSyntaxNode; const ACasts: TArray<TSenderCast>): Boolean;
var
  mParent: TSyntaxNode;
  mCast: TSenderCast;
begin
  mParent := AUse.Parent;
  while (mParent <> nil) and (mParent.Kind = TSyntaxKind.ParenExpr) do
  begin
    mParent := mParent.Parent;
  end;
  for mCast in ACasts do
  begin
    if mCast.Node = mParent then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Nennt die Bedingung den Sender anders als als Operand einer Umwandlung (is, Vergleich, Aufruf)?
function TSenderCasts.ChecksSender(ACondition: TSyntaxNode; const ACasts: TArray<TSenderCast>): Boolean;
var
  mUse: TSyntaxNode;
begin
  for mUse in TSyntaxNode.IdentifierUsesOutsideNested(ACondition, FParam) do
  begin
    if not IsOperandOf(mUse, ACasts) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Anfänge (Offsets) der Anweisungen, deren Bedingung den Sender prüft.
function TSenderCasts.GuardStarts(ARoutine: TSyntaxNode; const ACasts: TArray<TSenderCast>): TArray<Integer>;
var
  mStarts: TArray<Integer>;
begin
  mStarts := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mCondition: TSyntaxNode;
    begin
      Result := (ANode = ARoutine) or not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
      mCondition := nil;
      if Result then
      begin
        mCondition := ConditionOf(ANode);
      end;
      if (mCondition <> nil) and ChecksSender(mCondition, ACasts) then
      begin
        mStarts := mStarts + [ANode.StartOffset];
      end;
    end);
  Result := mStarts;
end;

function TSenderCasts.Unguarded(ARoutine: TSyntaxNode; const AParam: string): TArray<TSenderCast>;
var
  mCasts: TArray<TSenderCast>;
  mStarts: TArray<Integer>;
  mCast: TSenderCast;
  mStart: Integer;
  mGuarded: Boolean;
begin
  Result := nil;
  FParam := AParam;
  mCasts := CastsIn(ARoutine);
  if Length(mCasts) = 0 then
  begin
    Exit;
  end;
  mStarts := GuardStarts(ARoutine, mCasts);
  for mCast in mCasts do
  begin
    mGuarded := False;
    for mStart in mStarts do
    begin
      mGuarded := mGuarded or (mStart < mCast.Node.StartOffset);
    end;
    if not mGuarded then
    begin
      Result := Result + [mCast];
    end;
  end;
end;

end.
