/// <summary>Bestimmt aus dem Syntaxbaum einer Unit die Seiten jeder Verzweigung (if, case, while, repeat) mit ihren
/// Zielzeilen für die Zweigabdeckung.</summary>
/// <remarks>
/// Zweigziele für die Zweigabdeckung (#2617): Wo beginnt jede Seite einer Verzweigung? Aus dem Syntaxbaum einer
/// Unit bestimmt Collect für if, case, while und repeat je Verzweigung den Kopf (die Zeile mit dem Schlüsselwort)
/// und die Ziele ihrer Seiten, jeweils die erste Anweisung der Seite:
///   - if: dann-Zweig und else-Zweig. Ohne else steht die Anweisung hinter dem if für „sonst“, aber nur, wenn
///     der dann-Zweig immer endet (Exit, Break, Continue, Halt, Abort, raise): Nur dann beweist ein Durchlauf
///     dieser Anweisung, dass die Bedingung einmal falsch war. Sonst läuft sie in beiden Fällen und bleibt weg.
///   - case: je Zweig die erste Anweisung, dazu der else-Zweig. „Kein Zweig getroffen“ lässt sich ohne else nicht
///     an einer Zeile ablesen und fehlt.
///   - while: der Rumpf. Das Ende der Schleife läuft in jedem Fall und fehlt.
///   - repeat: der Rumpf, der immer mindestens einmal läuft; kein Ziel ist eindeutig (Exclusive = False).
/// Aus einem Zeilenbericht lässt sich eine Seite nur ablesen, wenn ihre Zeile nur Code dieser Seite enthält.
/// Exclusive sagt das: Die Zeile ist nicht die des Kopfes, keine andere Seite derselben Verzweigung beginnt dort,
/// und alle Anweisungen, die in der Zeile beginnen, liegen innerhalb der Seite. Steht ein Ziel mit seiner
/// Verzweigung in einer Zeile (if A then Exit;), bleibt es unausgewertet, statt falsch zu melden.
/// Zeilen und Zeichen zählen ab 0 wie im Syntaxbaum. Der Baum enthält auch Anweisungen in {$IFDEF}-Zweigen, die
/// nicht übersetzt werden; deren Zeilen haben im Bericht keinen Code und bleiben dadurch ohne Marke.</remarks>
unit Lsp.Internals.Branches;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Verzweigung.</summary>
  TBranchKind = (IfStatement, CaseStatement, WhileLoop, RepeatLoop);
  /// <summary>Seite einer Verzweigung: dann, sonst, ein case-Zweig, else eines case, Rumpf einer Schleife.</summary>
  TBranchSide = (ThenPart, ElsePart, CasePart, CaseElsePart, BodyPart);
{$SCOPEDENUMS OFF}

  /// <summary>Erste Anweisung einer Seite.</summary>
  TBranchTarget = record
    Side: TBranchSide;
    /// <summary>Zeile der ersten Anweisung der Seite, ab 0.</summary>
    Line: Integer;
    /// <summary>Die Seite „sonst“ eines if ohne else: die Anweisung dahinter (nur wenn der dann-Zweig endet).
    /// </summary>
    Implicit: Boolean;
    /// <summary>Die Zeile enthält nur Code dieser Seite: Ein Zeilenbericht sagt, ob die Seite lief.</summary>
    Exclusive: Boolean;
  end;

  /// <summary>Eine Verzweigung mit den Zielen ihrer Seiten.</summary>
  TBranchPoint = record
    Kind: TBranchKind;
    /// <summary>Zeile und Zeichen des Schlüsselworts, ab 0.</summary>
    Line: Integer;
    Character: Integer;
    Targets: TArray<TBranchTarget>;
  end;

  TBranches = class
  public
    /// <summary>Alle Verzweigungen von ATree in der Reihenfolge des Quelltexts, auch in lokalen Routinen und
    /// anonymen Methoden; jede Stelle einmal.</summary>
    class function Collect(ATree: TSyntaxTree): TArray<TBranchPoint>; static;
    /// <summary>"if", "case", "while" oder "repeat".</summary>
    class function KindName(AKind: TBranchKind): string; static;
    /// <summary>"then", "else", "case", "caseElse" oder "body".</summary>
    class function SideName(ASide: TBranchSide): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.SyntaxNodes;

const
  cStatementKinds = [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.IfStatement,
    TSyntaxKind.CaseStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement, TSyntaxKind.WithStatement, TSyntaxKind.TryStatement, TSyntaxKind.RaiseStatement,
    TSyntaxKind.GotoStatement, TSyntaxKind.LabeledStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst,
    TSyntaxKind.AsmBlock];
  /// <summary>Knoten, in deren Kindern Anweisungen nacheinander stehen.</summary>
  cListKinds = [TSyntaxKind.Block, TSyntaxKind.RepeatStatement, TSyntaxKind.CaseElse, TSyntaxKind.TryStatement,
    TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock, TSyntaxKind.ExceptionHandler];
  /// <summary>Aufrufe, hinter denen nichts mehr läuft (der Ablauf springt oder bricht ab).</summary>
  cJumpNames: array[0..5] of string = ('exit', 'break', 'continue', 'halt', 'abort', 'runerror');
  /// <summary>Units der Sprünge, wie sie vor dem Namen stehen dürfen; die längste zuerst.</summary>
  cJumpUnits: array[0..2] of string = ('System.SysUtils.', 'SysUtils.', 'System.');

type
  TBranchCollector = class
  private
    FStarts: TObjectDictionary<Integer, TList<TSyntaxNode>>;
    FSeen: TDictionary<string, Boolean>;
    FPoints: TList<TBranchPoint>;
    procedure IndexStarts(ARoot: TSyntaxNode);
    /// <summary>Knoten, deren Zeilen der erste Code einer Anweisung ist (nil: die Anweisung hat keinen).</summary>
    function FirstCode(ANode: TSyntaxNode): TSyntaxNode;
    function OnlyInside(ALine: Integer; ABranch: TSyntaxNode): Boolean;
    function NextStatement(ANode: TSyntaxNode): TSyntaxNode;
    /// <summary>Ziel der Seite ASide für die Anweisung ABranch (nil = Seite ohne Code: kein Ziel).</summary>
    function Target(ASide: TBranchSide; ABranch: TSyntaxNode; AImplicit: Boolean;
      out ATarget: TBranchTarget): Boolean;
    procedure Seal(var APoint: TBranchPoint; const ABranches: TArray<TSyntaxNode>);
    procedure Add(ANode: TSyntaxNode; AKind: TBranchKind; const ASides: TArray<TBranchTarget>;
      const ABranches: TArray<TSyntaxNode>);
    procedure FromIf(ANode: TSyntaxNode);
    procedure FromCase(ANode: TSyntaxNode);
    procedure FromLoop(ANode: TSyntaxNode);
  public
    constructor Create;
    destructor Destroy; override;
    function Run(ATree: TSyntaxTree): TArray<TBranchPoint>;
  end;

function IsStatement(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind in cStatementKinds;
end;

/// <summary>Liegt ANode in ABranch oder ist es selbst?</summary>
function Inside(ANode, ABranch: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := ANode;
  while mNode <> nil do
  begin
    if mNode = ABranch then
    begin
      Result := True;
      Exit;
    end;
    mNode := mNode.Parent;
  end;
end;

/// <summary>Beendet der Aufruf ANode (CallStatement) den Zweig: Exit, Exit(1), System.Halt? Eine Methode gleichen
/// Namens (Worker.Abort) tut es nicht.</summary>
function IsJumpCall(ANode: TSyntaxNode): Boolean;
var
  mTarget: TSyntaxNode;
  mName, mUnit: string;
begin
  Result := False;
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mTarget := ANode[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    mTarget := mTarget[0];
  end;
  mName := TSyntaxNodes.DottedName(mTarget);
  for mUnit in cJumpUnits do
  begin
    if StartsText(mUnit, mName) then
    begin
      mName := Copy(mName, Length(mUnit) + 1, MaxInt);
      Break;
    end;
  end;
  Result := MatchText(mName, cJumpNames);
end;

/// <summary>Endet die Anweisung immer mit einem Sprung (Exit, Break, Continue, Halt, Abort, raise)?</summary>
function EndsInJump(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  case ANode.Kind of
    TSyntaxKind.RaiseStatement:
      Result := True;
    TSyntaxKind.CallStatement:
      Result := IsJumpCall(ANode);
    TSyntaxKind.Block:
      begin
        // Die letzte Anweisung entscheidet; leere Anweisungen zählen nicht.
        for mIndex := ANode.ChildCount - 1 downto 0 do
        begin
          if ANode[mIndex].Kind <> TSyntaxKind.EmptyStatement then
          begin
            Result := EndsInJump(ANode[mIndex]);
            Break;
          end;
        end;
      end;
  end;
end;

{ TBranchCollector }

constructor TBranchCollector.Create;
begin
  inherited Create;
  FStarts := TObjectDictionary<Integer, TList<TSyntaxNode>>.Create([doOwnsValues]);
  FSeen := TDictionary<string, Boolean>.Create;
  FPoints := TList<TBranchPoint>.Create;
end;

destructor TBranchCollector.Destroy;
begin
  FPoints.Free;
  FSeen.Free;
  FStarts.Free;
  inherited Destroy;
end;

procedure TBranchCollector.IndexStarts(ARoot: TSyntaxNode);
begin
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mList: TList<TSyntaxNode>;
    begin
      Result := True;
      if not IsStatement(ANode) then
      begin
        Exit;
      end;
      mList := nil;
      if not FStarts.TryGetValue(ANode.StartPos.Line, mList) then
      begin
        mList := TList<TSyntaxNode>.Create;
        FStarts.Add(ANode.StartPos.Line, mList);
      end;
      mList.Add(ANode);
    end);
end;

function TBranchCollector.FirstCode(ANode: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  if ANode = nil then
  begin
    Exit;
  end;
  if IsStatement(ANode) and (ANode.Kind <> TSyntaxKind.TryStatement) then
  begin
    Result := ANode;
    Exit;
  end;
  // Block und try: Der Kopf hat keinen Code, die erste Anweisung darin schon.
  if ANode.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement] then
  begin
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      Result := FirstCode(ANode[mIndex]);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

function TBranchCollector.OnlyInside(ALine: Integer; ABranch: TSyntaxNode): Boolean;
var
  mList: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := True;
  mList := nil;
  if not FStarts.TryGetValue(ALine, mList) then
  begin
    Exit;
  end;
  for mNode in mList do
  begin
    if not Inside(mNode, ABranch) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

function TBranchCollector.NextStatement(ANode: TSyntaxNode): TSyntaxNode;
var
  mParent: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mParent := ANode.Parent;
  if (mParent = nil) or not (mParent.Kind in cListKinds) then
  begin
    Exit;
  end;
  mIndex := 0;
  while (mIndex < mParent.ChildCount) and (mParent[mIndex] <> ANode) do
  begin
    Inc(mIndex);
  end;
  Inc(mIndex);
  while mIndex < mParent.ChildCount do
  begin
    if mParent[mIndex].Kind <> TSyntaxKind.EmptyStatement then
    begin
      if IsStatement(mParent[mIndex]) or (mParent[mIndex].Kind = TSyntaxKind.Block) then
      begin
        Result := mParent[mIndex];
      end;
      Exit;
    end;
    Inc(mIndex);
  end;
end;

function TBranchCollector.Target(ASide: TBranchSide; ABranch: TSyntaxNode; AImplicit: Boolean;
  out ATarget: TBranchTarget): Boolean;
var
  mCode: TSyntaxNode;
begin
  ATarget := Default(TBranchTarget);
  mCode := FirstCode(ABranch);
  Result := mCode <> nil;
  if Result then
  begin
    ATarget.Side := ASide;
    ATarget.Line := mCode.StartPos.Line;
    ATarget.Implicit := AImplicit;
  end;
end;

procedure TBranchCollector.Seal(var APoint: TBranchPoint; const ABranches: TArray<TSyntaxNode>);
var
  mIndex, mOther: Integer;
  mUnique: Boolean;
begin
  for mIndex := 0 to High(APoint.Targets) do
  begin
    mUnique := APoint.Targets[mIndex].Line <> APoint.Line;
    for mOther := 0 to High(APoint.Targets) do
    begin
      if (mOther <> mIndex) and (APoint.Targets[mOther].Line = APoint.Targets[mIndex].Line) then
      begin
        mUnique := False;
      end;
    end;
    APoint.Targets[mIndex].Exclusive := mUnique and (APoint.Kind <> TBranchKind.RepeatLoop) and
      OnlyInside(APoint.Targets[mIndex].Line, ABranches[mIndex]);
  end;
end;

procedure TBranchCollector.Add(ANode: TSyntaxNode; AKind: TBranchKind; const ASides: TArray<TBranchTarget>;
  const ABranches: TArray<TSyntaxNode>);
var
  mPoint: TBranchPoint;
  mKey: string;
begin
  mKey := Format('%d:%d', [ANode.StartPos.Line, ANode.StartPos.Character]);
  if FSeen.ContainsKey(mKey) then
  begin
    Exit;
  end;
  FSeen.Add(mKey, True);
  mPoint := Default(TBranchPoint);
  mPoint.Kind := AKind;
  mPoint.Line := ANode.StartPos.Line;
  mPoint.Character := ANode.StartPos.Character;
  mPoint.Targets := ASides;
  Seal(mPoint, ABranches);
  FPoints.Add(mPoint);
end;

procedure TBranchCollector.FromIf(ANode: TSyntaxNode);
var
  mSides: TArray<TBranchTarget>;
  mBranches: TArray<TSyntaxNode>;
  mTarget: TBranchTarget;
  mNext: TSyntaxNode;

  procedure Take(ASide: TBranchSide; ABranch: TSyntaxNode; AImplicit: Boolean);
  begin
    if Target(ASide, ABranch, AImplicit, mTarget) then
    begin
      mSides := mSides + [mTarget];
      mBranches := mBranches + [ABranch];
    end;
  end;

begin
  mSides := nil;
  mBranches := nil;
  // Kinder: Bedingung, dann-Zweig, optional else-Zweig.
  if ANode.ChildCount < 2 then
  begin
    Exit;
  end;
  Take(TBranchSide.ThenPart, ANode[1], False);
  if ANode.ChildCount > 2 then
  begin
    Take(TBranchSide.ElsePart, ANode[2], False);
  end
  else if EndsInJump(ANode[1]) then
  begin
    mNext := NextStatement(ANode);
    if mNext <> nil then
    begin
      Take(TBranchSide.ElsePart, mNext, True);
    end;
  end;
  Add(ANode, TBranchKind.IfStatement, mSides, mBranches);
end;

procedure TBranchCollector.FromCase(ANode: TSyntaxNode);
var
  mSides: TArray<TBranchTarget>;
  mBranches: TArray<TSyntaxNode>;
  mTarget: TBranchTarget;
  mIndex, mFirst: Integer;
  mItem: TSyntaxNode;
begin
  mSides := nil;
  mBranches := nil;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mItem := ANode[mIndex];
    if (mItem.Kind = TSyntaxKind.CaseItem) and (mItem.ChildCount > 0) and
      Target(TBranchSide.CasePart, mItem[mItem.ChildCount - 1], False, mTarget) then
    begin
      mSides := mSides + [mTarget];
      mBranches := mBranches + [mItem[mItem.ChildCount - 1]];
    end
    else if mItem.Kind = TSyntaxKind.CaseElse then
    begin
      mFirst := 0;
      while (mFirst < mItem.ChildCount) and (FirstCode(mItem[mFirst]) = nil) do
      begin
        Inc(mFirst);
      end;
      if (mFirst < mItem.ChildCount) and Target(TBranchSide.CaseElsePart, mItem[mFirst], False, mTarget) then
      begin
        mSides := mSides + [mTarget];
        mBranches := mBranches + [mItem[mFirst]];
      end;
    end;
  end;
  Add(ANode, TBranchKind.CaseStatement, mSides, mBranches);
end;

procedure TBranchCollector.FromLoop(ANode: TSyntaxNode);
var
  mSides: TArray<TBranchTarget>;
  mBranches: TArray<TSyntaxNode>;
  mTarget: TBranchTarget;
  mIndex: Integer;
begin
  mSides := nil;
  mBranches := nil;
  if ANode.Kind = TSyntaxKind.WhileStatement then
  begin
    // Kinder: Bedingung, Rumpf.
    if (ANode.ChildCount > 1) and Target(TBranchSide.BodyPart, ANode[1], False, mTarget) then
    begin
      mSides := [mTarget];
      mBranches := [ANode[1]];
    end;
    Add(ANode, TBranchKind.WhileLoop, mSides, mBranches);
    Exit;
  end;
  // repeat: Anweisungen, zuletzt die Bedingung.
  for mIndex := 0 to ANode.ChildCount - 2 do
  begin
    if Target(TBranchSide.BodyPart, ANode[mIndex], False, mTarget) then
    begin
      mSides := [mTarget];
      mBranches := [ANode[mIndex]];
      Break;
    end;
  end;
  Add(ANode, TBranchKind.RepeatLoop, mSides, mBranches);
end;

function TBranchCollector.Run(ATree: TSyntaxTree): TArray<TBranchPoint>;
var
  mNodes: TArray<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  IndexStarts(ATree.Root);
  mNodes := TSyntaxNode.PreOrder(ATree.Root);
  for mNode in mNodes do
  begin
    case mNode.Kind of
      TSyntaxKind.IfStatement:
        FromIf(mNode);
      TSyntaxKind.CaseStatement:
        FromCase(mNode);
      TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement:
        FromLoop(mNode);
    end;
  end;
  Result := FPoints.ToArray;
  TArray.Sort<TBranchPoint>(Result, TComparer<TBranchPoint>.Construct(
    function(const ALeft, ARight: TBranchPoint): Integer
    begin
      Result := ALeft.Line - ARight.Line;
      if Result = 0 then
      begin
        Result := ALeft.Character - ARight.Character;
      end;
    end));
end;

{ TBranches }

class function TBranches.Collect(ATree: TSyntaxTree): TArray<TBranchPoint>;
var
  mCollector: TBranchCollector;
begin
  mCollector := TBranchCollector.Create;
  try
    Result := mCollector.Run(ATree);
  finally
    mCollector.Free;
  end;
end;

class function TBranches.KindName(AKind: TBranchKind): string;
begin
  case AKind of
    TBranchKind.IfStatement:
      Result := 'if';
    TBranchKind.CaseStatement:
      Result := 'case';
    TBranchKind.WhileLoop:
      Result := 'while';
  else
    Result := 'repeat';
  end;
end;

class function TBranches.SideName(ASide: TBranchSide): string;
begin
  case ASide of
    TBranchSide.ThenPart:
      Result := 'then';
    TBranchSide.ElsePart:
      Result := 'else';
    TBranchSide.CasePart:
      Result := 'case';
    TBranchSide.CaseElsePart:
      Result := 'caseElse';
  else
    Result := 'body';
  end;
end;

end.
