/// <summary>Welche Namen eine Anweisung des Kontrollflusses liest, möglicherweise liest oder unsicher ändert.</summary>
/// <remarks>
/// Welche Namen eine Anweisung des Kontrollflusses (Semantics.ControlFlow) liest, möglicherweise liest oder
/// unsicher ändert ("berührt", #143): var- und out-Argumente, Adressen, Teilzuweisungen, Methoden auf einer
/// Variablen, with und Erwähnungen in anonymen Methoden. Der Graph legt das Ergebnis an jedem Knoten ab.</remarks>
unit Atlas.Common.Semantics.ControlFlow.Access;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures;

type
  /// <summary>Namen, die eine Anweisung liest, möglicherweise liest und berührt.</summary>
  TFlowAccess = record
    Reads: TArray<string>;
    MaybeReads: TArray<string>;
    Touches: TArray<string>;
  end;

  TFlowAccesses = class abstract
  public
    /// <summary>Zugriffe der Anweisung oder Bedingung AStatement (nil = keine). AIsStatement: Knoten der Art
    /// Statement (sonst Bedingung); APassedOn: var- und out-Parameter der Routine für inherited;.</summary>
    class function Analyze(AStatement: TSyntaxNode; AIsStatement: Boolean; const ALookup: TFlowSignatureLookup;
      const APassedOn: TArray<string>): TFlowAccess; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Semantics.ControlFlow.Statements,
  Atlas.Text.Arrays;

/// <summary>Bezeichner, an dem eine Kette wie X.Feld, X[I] oder X^ hängt; sonst ''.</summary>
function RootName(ANode: TSyntaxNode): string;
begin
  while (ANode <> nil) and (ANode.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference]) and (ANode.ChildCount > 0) do
  begin
    ANode := ANode.Children[0];
  end;
  if (ANode <> nil) and (ANode.Kind = TSyntaxKind.Identifier) then
  begin
    Result := ANode.Name;
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Enthält die Kette bis zum Bezeichner ein ^? Dann ändert sie nicht die Variable selbst.</summary>
function ThroughPointer(ANode: TSyntaxNode): Boolean;
begin
  while (ANode <> nil) and (ANode.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference]) and (ANode.ChildCount > 0) do
  begin
    if ANode.Kind = TSyntaxKind.Dereference then
    begin
      Exit(True);
    end;
    ANode := ANode.Children[0];
  end;
  Result := False;
end;

type
  /// <summary>Schritt in TFlowAnalyzer: Namen in Node lesen oder, bei Node = nil, Name berühren.</summary>
  TAnalyzeStep = record
    Node: TSyntaxNode;
    ChainParts: Boolean;
    Name: string;
    MaybeRead: Boolean;
  end;

function VisitStep(ANode: TSyntaxNode; AChainParts: Boolean): TAnalyzeStep;
begin
  Result := Default(TAnalyzeStep);
  Result.Node := ANode;
  Result.ChainParts := AChainParts;
end;

function TouchStep(const AName: string; AMaybeRead: Boolean): TAnalyzeStep;
begin
  Result := Default(TAnalyzeStep);
  Result.Name := AName;
  Result.MaybeRead := AMaybeRead;
end;

type
  /// <summary>Liest, berührt und übergibt Namen in der Anweisung eines Knotens (TFlowAccesses.Analyze).</summary>
  TFlowAnalyzer = class
  private
    FStatement: TSyntaxNode;
    FIsStatement: Boolean;
    FAccess: TFlowAccess;
    FLookup: TFlowSignatureLookup;
    FPassedOn: TArray<string>;
    FPending: TStack<TAnalyzeStep>;
    FSteps: TList<TAnalyzeStep>;
    procedure Touch(const AName: string; AMaybeRead: Boolean);
    /// <summary>Jede Erwähnung in einer anonymen Methode: Sie kann die Variable später ändern.</summary>
    procedure Captured(AExpression: TSyntaxNode);
    procedure AddArgument(ACall: TSyntaxNode; AIndex: Integer);
    procedure AddChildren(AExpression: TSyntaxNode; AFirst: Integer);
    /// <summary>Kette wie X[I].Feld: die Teile außer dem Bezeichner am Anfang (die Indizes werden gelesen).</summary>
    procedure AddChainParts(AExpression: TSyntaxNode);
    procedure AddAddressOf(AExpression: TSyntaxNode);
    procedure AddCall(AExpression: TSyntaxNode);
    /// <summary>inherited; ohne Namen und Argumente übergibt alle Parameter der Routine: var und out kann der
    /// Vorfahr setzen.</summary>
    procedure AddInherited(AExpression: TSyntaxNode);
    procedure AddNode(AExpression: TSyntaxNode);
    /// <summary>Liest die Namen in ARoot; mit AChainParts nur die Teile einer Kette.</summary>
    procedure Visit(ARoot: TSyntaxNode; AChainParts: Boolean);
    /// <summary>Ziel einer Zuweisung: X := … setzt X (Defines); X.Feld := … und X[I] := … ändern nur einen Teil.
    /// </summary>
    procedure VisitTarget(ATarget: TSyntaxNode);
  public
    constructor Create(AStatement: TSyntaxNode; AIsStatement: Boolean; const ALookup: TFlowSignatureLookup;
      const APassedOn: TArray<string>);
    destructor Destroy; override;
    procedure Run;
    property Access: TFlowAccess read FAccess;
  end;

{ TFlowAnalyzer }

constructor TFlowAnalyzer.Create(AStatement: TSyntaxNode; AIsStatement: Boolean;
  const ALookup: TFlowSignatureLookup; const APassedOn: TArray<string>);
begin
  inherited Create;
  FStatement := AStatement;
  FIsStatement := AIsStatement;
  FLookup := ALookup;
  FPassedOn := APassedOn;
  FPending := TStack<TAnalyzeStep>.Create;
  FSteps := TList<TAnalyzeStep>.Create;
end;

destructor TFlowAnalyzer.Destroy;
begin
  FSteps.Free;
  FPending.Free;
  inherited;
end;

procedure TFlowAnalyzer.Touch(const AName: string; AMaybeRead: Boolean);
begin
  TTextArrays.AddText(FAccess.Touches, AName);
  if AMaybeRead then
  begin
    TTextArrays.AddText(FAccess.MaybeReads, AName);
  end;
end;

procedure TFlowAnalyzer.Captured(AExpression: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ mit eigenem Stapel, Reihenfolge wie die frühere Rekursion.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AExpression);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.Identifier then
      begin
        Touch(mNode.Name, True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode.Children[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TFlowAnalyzer.AddArgument(ACall: TSyntaxNode; AIndex: Integer);
var
  mArg: TSyntaxNode;
  mRoot: string;
  mMode: TFlowArgumentMode;
begin
  mArg := ACall.Children[AIndex];
  mRoot := RootName(mArg);
  // Nur eine Variable oder ein Teil davon kann als var/out übergeben werden.
  mMode := TFlowArgumentMode.Value;
  if (mRoot <> '') and not ThroughPointer(mArg) then
  begin
    mMode := TFlowArgumentMode.Unknown;
    if Assigned(FLookup) then
    begin
      mMode := FLookup(ACall, AIndex - 1);
    end;
  end;
  case mMode of
    TFlowArgumentMode.Value:
      FSteps.Add(VisitStep(mArg, False));
    TFlowArgumentMode.Output:
      begin
        FSteps.Add(TouchStep(mRoot, False));
        FSteps.Add(VisitStep(mArg, True));
      end;
  else
    begin
      // var oder unbekannt: kann lesen und schreiben.
      FSteps.Add(TouchStep(mRoot, True));
      FSteps.Add(VisitStep(mArg, True));
    end;
  end;
end;

procedure TFlowAnalyzer.AddChildren(AExpression: TSyntaxNode; AFirst: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFirst to AExpression.ChildCount - 1 do
  begin
    FSteps.Add(VisitStep(AExpression.Children[mIndex], False));
  end;
end;

procedure TFlowAnalyzer.AddChainParts(AExpression: TSyntaxNode);
var
  mPart: TSyntaxNode;
begin
  mPart := AExpression;
  while (mPart <> nil) and (mPart.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference]) and (mPart.ChildCount > 0) do
  begin
    AddChildren(mPart, 1);
    mPart := mPart.Children[0];
  end;
end;

procedure TFlowAnalyzer.AddAddressOf(AExpression: TSyntaxNode);
var
  mRoot: string;
begin
  mRoot := '';
  if AExpression.ChildCount > 0 then
  begin
    mRoot := RootName(AExpression.Children[0]);
  end;
  if (mRoot <> '') and not ThroughPointer(AExpression.Children[0]) then
  begin
    Touch(mRoot, False);
    FSteps.Add(VisitStep(AExpression.Children[0], True));
  end
  else
  begin
    AddChildren(AExpression, 0);
  end;
end;

procedure TFlowAnalyzer.AddCall(AExpression: TSyntaxNode);
var
  mIndex: Integer;
begin
  if AExpression.ChildCount = 0 then
  begin
    Exit;
  end;
  FSteps.Add(VisitStep(AExpression.Children[0], False));
  // Methode auf einer Variablen (X.Clear, R.Init(…)) kann deren Teile ändern.
  if (AExpression.Children[0].Kind = TSyntaxKind.MemberAccess) and not ThroughPointer(AExpression.Children[0]) then
  begin
    FSteps.Add(TouchStep(RootName(AExpression.Children[0]), True));
  end;
  for mIndex := 1 to AExpression.ChildCount - 1 do
  begin
    AddArgument(AExpression, mIndex);
  end;
end;

procedure TFlowAnalyzer.AddInherited(AExpression: TSyntaxNode);
var
  mName: string;
begin
  if (AExpression.Name = '') and (AExpression.ChildCount = 0) then
  begin
    for mName in FPassedOn do
    begin
      Touch(mName, True);
    end;
  end
  else
  begin
    AddChildren(AExpression, 0);
  end;
end;

procedure TFlowAnalyzer.AddNode(AExpression: TSyntaxNode);
begin
  case AExpression.Kind of
    TSyntaxKind.Identifier:
      TTextArrays.AddText(FAccess.Reads, AExpression.Name);
    TSyntaxKind.TypeReference, TSyntaxKind.GenericArgs, TSyntaxKind.Literal:
      ;
    TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl:
      Captured(AExpression);
    TSyntaxKind.AddressOf:
      AddAddressOf(AExpression);
    TSyntaxKind.Call:
      AddCall(AExpression);
    TSyntaxKind.InheritedExpr:
      AddInherited(AExpression);
  else
    AddChildren(AExpression, 0);
  end;
end;

procedure TFlowAnalyzer.Visit(ARoot: TSyntaxNode; AChainParts: Boolean);
var
  mStep: TAnalyzeStep;
  mIndex: Integer;
begin
  // Iterativ mit eigenem Stapel: Ausdrücke wie 1 - 1 - … - 1 sind so tief wie lang. Jeder Knoten
  // legt seine Folgeschritte in FSteps ab; sie kommen rückwärts auf den Stapel, damit Lesen und Berühren in
  // derselben Reihenfolge geschehen wie in der früheren Rekursion.
  FPending.Clear;
  FPending.Push(VisitStep(ARoot, AChainParts));
  while FPending.Count > 0 do
  begin
    mStep := FPending.Pop;
    FSteps.Clear;
    if mStep.Node = nil then
    begin
      Touch(mStep.Name, mStep.MaybeRead);
    end
    else if mStep.ChainParts then
    begin
      AddChainParts(mStep.Node);
    end
    else
    begin
      AddNode(mStep.Node);
    end;
    for mIndex := FSteps.Count - 1 downto 0 do
    begin
      FPending.Push(FSteps[mIndex]);
    end;
  end;
end;

procedure TFlowAnalyzer.VisitTarget(ATarget: TSyntaxNode);
begin
  if ATarget.Kind = TSyntaxKind.Identifier then
  begin
    Exit;
  end;
  if (RootName(ATarget) <> '') and not ThroughPointer(ATarget) then
  begin
    Touch(RootName(ATarget), True);
    Visit(ATarget, True);
  end
  else
  begin
    Visit(ATarget, False);
  end;
end;

/// <summary>Teil einer Anweisung, den eigene Knoten auswerten (Anweisungen, case-Zweige, except, finally).</summary>
function IsNestedPart(AChild: TSyntaxNode): Boolean;
begin
  Result := TFlowStatements.IsStatement(AChild.Kind) or (AChild.Kind in [TSyntaxKind.CaseItem, TSyntaxKind.CaseElse,
    TSyntaxKind.ExceptBlock, TSyntaxKind.ExceptionHandler, TSyntaxKind.FinallyBlock]);
end;

/// <summary>X.Methode; ohne Klammern und with X do …: Teile von X können sich ändern.</summary>
function ChangesReceiver(AStatement, AChild: TSyntaxNode): Boolean;
begin
  Result := (AStatement.Kind in [TSyntaxKind.CallStatement, TSyntaxKind.WithStatement]) and
    (AChild.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.Identifier, TSyntaxKind.IndexAccess]) and
    ((AStatement.Kind = TSyntaxKind.WithStatement) or (AChild.Kind = TSyntaxKind.MemberAccess)) and
    not ThroughPointer(AChild);
end;

procedure TFlowAnalyzer.Run;
var
  mStatement, mChild: TSyntaxNode;
  mIndex: Integer;
  mAllChildren: Boolean;
begin
  mStatement := FStatement;
  if (mStatement = nil) or
    (mStatement.Kind in [TSyntaxKind.AsmBlock, TSyntaxKind.GotoStatement, TSyntaxKind.EmptyStatement]) then
  begin
    Exit;
  end;
  mAllChildren := FIsStatement and (mStatement.Kind in [TSyntaxKind.AssignStatement,
    TSyntaxKind.CallStatement, TSyntaxKind.RaiseStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst,
    TSyntaxKind.Error]);
  for mIndex := 0 to mStatement.ChildCount - 1 do
  begin
    mChild := mStatement.Children[mIndex];
    if not mAllChildren and IsNestedPart(mChild) then
    begin
      Continue;
    end;
    if (mIndex = 0) and (mStatement.Kind = TSyntaxKind.AssignStatement) then
    begin
      VisitTarget(mChild);
      Continue;
    end;
    Visit(mChild, False);
    if ChangesReceiver(mStatement, mChild) then
    begin
      Touch(RootName(mChild), True);
    end;
  end;
end;

{ TFlowAccesses }

class function TFlowAccesses.Analyze(AStatement: TSyntaxNode; AIsStatement: Boolean;
  const ALookup: TFlowSignatureLookup; const APassedOn: TArray<string>): TFlowAccess;
var
  mAnalyzer: TFlowAnalyzer;
begin
  mAnalyzer := TFlowAnalyzer.Create(AStatement, AIsStatement, ALookup, APassedOn);
  try
    mAnalyzer.Run;
    Result := mAnalyzer.Access;
  finally
    mAnalyzer.Free;
  end;
end;

end.
