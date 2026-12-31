/// <summary>Weg zum Befund einer Datenflussregel über den Kontrollflussgraphen.</summary>
/// <remarks>
/// Weg zum Befund einer Datenflussregel (#2574): Die Regeln folgen dem Kontrollflussgraphen schon, merken sich
/// aber nur den Fund. TFlowPathTrace hält je Knoten den Vorgänger, über den ihn die Breitensuche zuerst erreicht
/// (das ist der kürzeste Weg), TFlowPathSteps macht aus der Kette der Knoten die Schritte des Befunds: jede
/// Bedingung mit ihrem Wert, jede Schleife mit ihrer Zahl an Durchläufen. Anfang (Freigabe, Deklaration) und
/// Ende (Zugriff) liefert die Regel selbst.
/// </remarks>
unit Rules.Internals.Builtin.Flow.Paths;

interface

uses
  Atlas.Common.Semantics.ControlFlow,
  Atlas.Common.Findings.Contract;

type
  /// <summary>Frage an einen Knoten des Kontrollflussgraphen.</summary>
  TFlowNodeTest = reference to function(ANode: TFlowNode): Boolean;

  /// <summary>Vorgänger je Knoten einer Breitensuche; Wurzel ist der Knoten, von dem die Suche ausgeht.</summary>
  TFlowPathTrace = class
  strict private
    FParents: TArray<TFlowNode>;
    FRoot: TFlowNode;
  public
    /// <summary>Beginnt eine Suche ab ARoot im Graphen mit ACount Knoten.</summary>
    procedure Start(ARoot: TFlowNode; ACount: Integer);
    /// <summary>Hängt die noch nicht besuchten Nachfolger von ANode an AQueue (QueueSuccessors) und merkt ANode als
    /// ihren Vorgänger, wenn sie noch keinen haben.</summary>
    procedure QueueSuccessors(ANode: TFlowNode; const AVisited: TArray<Boolean>; var AQueue: TArray<TFlowNode>);
    /// <summary>Knoten von der Wurzel bis ATarget, beide eingeschlossen; nil, wenn ATarget nicht erreicht wurde.
    /// Ist ATarget die Wurzel selbst, führt der Weg über eine Schleife zu ihr zurück.</summary>
    function ChainTo(ATarget: TFlowNode): TArray<TFlowNode>;
  end;

  /// <summary>Schritte aus einer Kette von Knoten.</summary>
  TFlowPathSteps = class abstract
  public
    /// <summary>Schritte für die Bedingungen und Schleifen zwischen dem ersten und dem letzten Knoten von AChain;
    /// beide Enden zählen nicht (sie beschreibt die Regel).</summary>
    class function Between(const AChain: TArray<TFlowNode>): TArray<TRuleStep>; static;
    /// <summary>Kürzester Weg vom Anfang der Routine zu ATarget (ohne Wege, die nur über eine Ausnahme führen);
    /// mit AUnassigned zusätzlich nur über Knoten, die AUnassigned weder zuweisen noch unsicher verändern (die
    /// Wege, die possibly-uninitialized meint). nil ohne Weg.</summary>
    class function ChainFromEntry(AGraph: TControlFlowGraph; ATarget: TFlowNode; const AUnassigned: string = ''):
      TArray<TFlowNode>; static;
    /// <summary>Kürzester Weg von AFrom zu ATarget, beide eingeschlossen (ohne Wege, die nur über eine Ausnahme
    /// führen); nil ohne Weg.</summary>
    class function ChainBetween(AGraph: TControlFlowGraph; AFrom, ATarget: TFlowNode): TArray<TFlowNode>; static;
    /// <summary>Kürzester Weg zu ATarget von dem nächsten Knoten davor, auf den AOrigin zutrifft, oder vom Anfang der
    /// Routine, beide eingeschlossen (ohne Wege, die nur über eine Ausnahme führen). Über Knoten, auf die AAvoid
    /// zutrifft, führt er nicht. nil ohne Weg.</summary>
    class function ChainFromOrigin(AGraph: TControlFlowGraph; ATarget: TFlowNode; const AOrigin,
      AAvoid: TFlowNodeTest): TArray<TFlowNode>; static;
    /// <summary>Der Weg vom Anfang der Routine zu ATarget als Schritte: AFirst, die Bedingungen und Schleifen, ALast
    /// (#2574, #3670); AUnassigned wie bei ChainFromEntry. nil ohne Weg.</summary>
    class function FromEntry(AGraph: TControlFlowGraph; ATarget: TFlowNode; const AUnassigned: string;
      const AFirst, ALast: TRuleStep): TArray<TRuleStep>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.ControlFlow.Statements,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Related;

{$SCOPEDENUMS ON}

type
  /// <summary>Beschriftungen der Schritte in beiden Sprachen (#1458).</summary>
  TFlowPathText = (ConditionTrue, ConditionFalse, CaseBranch, CaseNone, LoopSkipped, LoopEntered, LoopAgain,
    LoopLeft);

const
  cTexts: array[TFlowPathText] of TAtlasText = (
    (De: 'Bedingung wahr'; En: 'Condition true'),
    (De: 'Bedingung falsch'; En: 'Condition false'),
    (De: 'case-Zweig gewählt'; En: 'case branch taken'),
    (De: 'kein case-Zweig passt'; En: 'no case branch matches'),
    (De: 'Schleife 0× durchlaufen'; En: 'loop runs 0 times'),
    (De: 'Schleife wird durchlaufen'; En: 'loop is entered'),
    (De: 'nächster Durchlauf'; En: 'next iteration'),
    (De: 'Schleife wird verlassen'; En: 'loop is left'));

{$SCOPEDENUMS OFF}

{ TFlowPathTrace }

procedure TFlowPathTrace.Start(ARoot: TFlowNode; ACount: Integer);
begin
  FRoot := ARoot;
  FParents := nil;
  SetLength(FParents, ACount);
end;

procedure TFlowPathTrace.QueueSuccessors(ANode: TFlowNode; const AVisited: TArray<Boolean>;
  var AQueue: TArray<TFlowNode>);
var
  mFirst, mIndex: Integer;
begin
  mFirst := Length(AQueue);
  Rules.Internals.Builtin.Flow.Shared.QueueSuccessors(ANode, AVisited, AQueue);
  for mIndex := mFirst to High(AQueue) do
  begin
    if FParents[AQueue[mIndex].Index] = nil then
    begin
      FParents[AQueue[mIndex].Index] := ANode;
    end;
  end;
end;

function TFlowPathTrace.ChainTo(ATarget: TFlowNode): TArray<TFlowNode>;
var
  mNode: TFlowNode;
  mReversed: TArray<TFlowNode>;
  mIndex: Integer;
begin
  Result := nil;
  mReversed := [ATarget];
  mNode := ATarget;
  // Die Wurzel hat nur dann einen Vorgänger, wenn eine Schleife zu ihr zurückführt (Free in einer Schleife).
  repeat
    mNode := FParents[mNode.Index];
    if mNode = nil then
    begin
      Exit;
    end;
    mReversed := mReversed + [mNode];
  until (mNode = FRoot) or (Length(mReversed) > Length(FParents));
  if mNode <> FRoot then
  begin
    Exit;
  end;
  SetLength(Result, Length(mReversed));
  for mIndex := 0 to High(mReversed) do
  begin
    Result[High(mReversed) - mIndex] := mReversed[mIndex];
  end;
end;

{ TFlowPathSteps }

/// <summary>Liegt AInner ganz in AOuter (und ist nicht AOuter selbst)?</summary>
function Within(AInner, AOuter: TSyntaxNode): Boolean;
begin
  Result := (AInner <> nil) and (AOuter <> nil) and (AInner <> AOuter) and (AInner.StartOffset >= AOuter.StartOffset) and
    (AInner.EndOffset <= AOuter.EndOffset);
end;

/// <summary>Erster Knoten der Kette ab AFrom (in Richtung ADirection) mit einer Anweisung; nil ohne.</summary>
function SyntaxAround(const AChain: TArray<TFlowNode>; AFrom, ADirection: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := AFrom;
  while (mIndex >= 0) and (mIndex <= High(AChain)) and (Result = nil) do
  begin
    Result := AChain[mIndex].Syntax;
    Inc(mIndex, ADirection);
  end;
end;

/// <summary>Die Anweisungen von AIf: erst der then-, dann der else-Zweig.</summary>
function BranchesOf(AIf: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AIf.ChildCount - 1 do
  begin
    if TFlowStatements.IsStatement(AIf[mIndex].Kind) then
    begin
      Result := Result + [AIf[mIndex]];
    end;
  end;
end;

/// <summary>Bereich, an dem die Marke einer Bedingung steht: Kopf der Anweisung, bei repeat die until-Bedingung.
/// </summary>
function ConditionRange(ASyntax: TSyntaxNode): TTextRange;
begin
  if (ASyntax.Kind = TSyntaxKind.RepeatStatement) and (ASyntax.ChildCount > 0) then
  begin
    Result := NodeRange(ASyntax[ASyntax.ChildCount - 1]);
  end
  else
  begin
    Result := HeadRange(ASyntax);
  end;
end;

/// <summary>Beschriftung von if: Wert der Bedingung, bestimmt am Zweig, in den der Weg als Nächstes geht.</summary>
function IfText(ASyntax, ANext: TSyntaxNode): TFlowPathText;
var
  mBranches: TArray<TSyntaxNode>;
begin
  mBranches := BranchesOf(ASyntax);
  Result := TFlowPathText.ConditionFalse;
  if (Length(mBranches) > 0) and ((ANext = mBranches[0]) or Within(ANext, mBranches[0])) then
  begin
    Result := TFlowPathText.ConditionTrue;
  end;
end;

/// <summary>Beschriftung einer Schleifenprüfung: Läuft der Weg in den Rumpf (ANext darin), und kam er aus dem
/// Rumpf (APrevious darin) oder von außen?</summary>
function LoopText(ASyntax, APrevious, ANext: TSyntaxNode): TFlowPathText;
var
  mInto, mFrom: Boolean;
begin
  mInto := Within(ANext, ASyntax);
  mFrom := Within(APrevious, ASyntax);
  if mInto and mFrom then
  begin
    Result := TFlowPathText.LoopAgain;
  end
  else if mInto then
  begin
    Result := TFlowPathText.LoopEntered;
  end
  else if mFrom then
  begin
    Result := TFlowPathText.LoopLeft;
  end
  else
  begin
    Result := TFlowPathText.LoopSkipped;
  end;
end;

/// <summary>Beschriftung von case: Läuft der Weg in einen Zweig (ANext darin) oder daran vorbei?</summary>
function CaseText(ASyntax, ANext: TSyntaxNode): TFlowPathText;
begin
  Result := TFlowPathText.CaseNone;
  if Within(ANext, ASyntax) then
  begin
    Result := TFlowPathText.CaseBranch;
  end;
end;

class function TFlowPathSteps.Between(const AChain: TArray<TFlowNode>): TArray<TRuleStep>;
var
  mIndex: Integer;
  mNode: TFlowNode;
  mNext, mPrevious: TSyntaxNode;
  mText: TFlowPathText;
  mKind: TRuleStepKind;
begin
  Result := nil;
  for mIndex := 1 to High(AChain) - 1 do
  begin
    mNode := AChain[mIndex];
    if (mNode.Kind <> TFlowNodeKind.Condition) or (mNode.Syntax = nil) then
    begin
      Continue;
    end;
    mNext := SyntaxAround(AChain, mIndex + 1, 1);
    mPrevious := SyntaxAround(AChain, mIndex - 1, -1);
    mKind := TRuleStepKind.Condition;
    case mNode.Syntax.Kind of
      TSyntaxKind.IfStatement:
        mText := IfText(mNode.Syntax, mNext);
      TSyntaxKind.CaseStatement:
        mText := CaseText(mNode.Syntax, mNext);
      TSyntaxKind.WhileStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement,
        TSyntaxKind.RepeatStatement:
        begin
          mText := LoopText(mNode.Syntax, mPrevious, mNext);
          mKind := TRuleStepKind.Loop;
        end;
    else
      Continue;
    end;
    Result := Result + [TRuleRelatedPlaces.Step('', ConditionRange(mNode.Syntax), mKind, cTexts[mText].Text)];
  end;
end;

/// <summary>Führt die Kante von ANode zu ANext weiter? Ohne AName nie über eine Ausnahme (ohne raise). Mit AName
/// beendet eine Zuweisung den Weg und eine unsichere Änderung ebenso; nur die Kante über eine Ausnahme der
/// Zuweisung bleibt (der Wert wurde nie gespeichert, wie in ReachingDefinitions).</summary>
function WalksOnEdge(ANode: TFlowNode; const AName: string; ANext: TFlowNode): Boolean;
begin
  if AName = '' then
  begin
    Exit(not ANode.IsImplicitRaiseEdge(ANext));
  end;
  if SameText(ANode.Defines, AName) then
  begin
    Exit(ANode.IsImplicitRaiseEdge(ANext));
  end;
  Result := not ANode.TouchesName(AName);
end;

/// <summary>Kürzester Weg von AFrom zu ATarget (Breitensuche), AName wie bei WalksOnEdge; nil ohne Weg.</summary>
function ShortestChain(AGraph: TControlFlowGraph; AFrom, ATarget: TFlowNode; const AName: string):
  TArray<TFlowNode>;
var
  mParents: TArray<TFlowNode>;
  mQueue: TArray<TFlowNode>;
  mHead: Integer;
  mCurrent, mNext: TFlowNode;
  mReversed: TArray<TFlowNode>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(mParents, AGraph.Nodes.Count);
  mParents[AFrom.Index] := AFrom;
  mQueue := [AFrom];
  mHead := 0;
  while (mHead < Length(mQueue)) and (mParents[ATarget.Index] = nil) do
  begin
    mCurrent := mQueue[mHead];
    Inc(mHead);
    for mNext in mCurrent.Successors do
    begin
      if (mParents[mNext.Index] = nil) and WalksOnEdge(mCurrent, AName, mNext) then
      begin
        mParents[mNext.Index] := mCurrent;
        mQueue := mQueue + [mNext];
      end;
    end;
  end;
  if mParents[ATarget.Index] = nil then
  begin
    Exit;
  end;
  mReversed := [ATarget];
  mCurrent := ATarget;
  while (mCurrent <> AFrom) and (Length(mReversed) <= Length(mParents)) do
  begin
    mCurrent := mParents[mCurrent.Index];
    mReversed := mReversed + [mCurrent];
  end;
  SetLength(Result, Length(mReversed));
  for mIndex := 0 to High(mReversed) do
  begin
    Result[High(mReversed) - mIndex] := mReversed[mIndex];
  end;
end;

class function TFlowPathSteps.ChainFromEntry(AGraph: TControlFlowGraph; ATarget: TFlowNode;
  const AUnassigned: string): TArray<TFlowNode>;
begin
  Result := ShortestChain(AGraph, AGraph.Entry, ATarget, AUnassigned);
end;

class function TFlowPathSteps.ChainBetween(AGraph: TControlFlowGraph; AFrom, ATarget: TFlowNode): TArray<TFlowNode>;
begin
  Result := ShortestChain(AGraph, AFrom, ATarget, '');
end;

class function TFlowPathSteps.ChainFromOrigin(AGraph: TControlFlowGraph; ATarget: TFlowNode; const AOrigin,
  AAvoid: TFlowNodeTest): TArray<TFlowNode>;
var
  mNexts: TArray<TFlowNode>;
  mQueue: TArray<TFlowNode>;
  mHead: Integer;
  mCurrent, mBefore: TFlowNode;
begin
  Result := nil;
  // Breitensuche rückwärts: mNexts hält je Knoten den nächsten auf dem Weg zu ATarget.
  SetLength(mNexts, AGraph.Nodes.Count);
  mNexts[ATarget.Index] := ATarget;
  mQueue := [ATarget];
  mHead := 0;
  while mHead < Length(mQueue) do
  begin
    mCurrent := mQueue[mHead];
    Inc(mHead);
    if (mCurrent = AGraph.Entry) or ((mCurrent <> ATarget) and AOrigin(mCurrent)) then
    begin
      Result := [mCurrent];
      while mCurrent <> ATarget do
      begin
        mCurrent := mNexts[mCurrent.Index];
        Result := Result + [mCurrent];
      end;
      Exit;
    end;
    for mBefore in mCurrent.Predecessors do
    begin
      if (mNexts[mBefore.Index] = nil) and WalksOnEdge(mBefore, '', mCurrent) and not AAvoid(mBefore) then
      begin
        mNexts[mBefore.Index] := mCurrent;
        mQueue := mQueue + [mBefore];
      end;
    end;
  end;
end;

class function TFlowPathSteps.FromEntry(AGraph: TControlFlowGraph; ATarget: TFlowNode; const AUnassigned: string;
  const AFirst, ALast: TRuleStep): TArray<TRuleStep>;
var
  mChain: TArray<TFlowNode>;
begin
  Result := nil;
  mChain := ChainFromEntry(AGraph, ATarget, AUnassigned);
  if mChain <> nil then
  begin
    Result := [AFirst] + Between(mChain) + [ALast];
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Flow.Paths', cTexts);

end.
