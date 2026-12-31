/// <summary>Gemeinsame Teile der Regeln zu Bedingungen und Schleifen.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Conditions (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Conditions.Shared;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConditionsText = (ConstantTitle, AlwaysTrue, AlwaysFalse, RemoveCondition, RemoveDeadBranch, InfiniteTitle, NoExit,
    JumpToHead, UnchangedTitle, AndWord, NeverChangedOne, NeverChangedMany, RedundantTitle, RemoveStatement,
    RedundantExit, RedundantContinue, OnceTitle, OfSubject, FirstElement, ExactlyOnce, AtMostOnce, AJump, BelongsInIf);

const
  cTexts: array[TConditionsText] of TAtlasText = (
    (De: 'Bedingung ist immer gleich'; En: 'Condition is always the same'),
    (De: 'Die Bedingung ist immer wahr (%s).'; En: 'The condition is always true (%s).'),
    (De: 'Die Bedingung ist immer falsch (%s).'; En: 'The condition is always false (%s).'),
    (De: 'Bedingung entfernen'; En: 'Remove condition'),
    (De: 'Toten Zweig entfernen'; En: 'Remove dead branch'),
    (De: 'Schleife ohne Ausgang'; En: 'Loop without exit'),
    (De: 'Die Schleife hat keinen Ausgang (kein Break, Exit oder raise).';
     En: 'The loop has no exit (no Break, Exit or raise).'),
    (De: 'Zum Schleifenkopf springen'; En: 'Jump to the loop head'),
    (De: 'Schleifenbedingung ändert sich im Rumpf nie'; En: 'Loop condition never changes in the body'),
    (De: ' und '; En: ' and '),
    (De: ' wird im Rumpf nie verändert; die Schleife endet nicht.';
     En: ' is never changed in the body; the loop does not end.'),
    (De: ' werden im Rumpf nie verändert; die Schleife endet nicht.';
     En: ' are never changed in the body; the loop does not end.'),
    (De: 'Überflüssiges Exit oder Continue'; En: 'Redundant Exit or Continue'),
    (De: 'Anweisung entfernen'; En: 'Remove statement'),
    (De: 'Exit am Ende der Routine ist überflüssig.'; En: 'Exit at the end of the routine is redundant.'),
    (De: 'Continue am Ende des Schleifenrumpfs ist überflüssig.';
     En: 'Continue at the end of the loop body is redundant.'),
    (De: 'Schleife läuft höchstens einmal'; En: 'Loop runs at most once'),
    (De: ' von %s'; En: ' of %s'),
    (De: 'Jeder Durchlauf endet mit %s: Die Schleife prüft nur das erste Element%s.';
     En: 'Every iteration ends with %s: the loop checks only the first element%s.'),
    (De: 'Jeder Durchlauf endet mit %s: Die Schleife läuft genau einmal.';
     En: 'Every iteration ends with %s: the loop runs exactly once.'),
    (De: 'Jeder Durchlauf endet mit %s: Die Schleife läuft höchstens einmal.';
     En: 'Every iteration ends with %s: the loop runs at most once.'),
    (De: 'einem Sprung'; En: 'a jump'),
    (De: ' Gehört %s in den if-Zweig?'; En: ' Does %s belong in the if branch?'));

{$SCOPEDENUMS OFF}

/// <summary>Bereich des Knotens ANode.</summary>
function NodeRange(ANode: TSyntaxNode): TTextRange;

/// <summary>Bereich, der eine ganze Anweisung entfernt: mit folgendem Semikolon und, wenn sie allein auf ihren
/// Zeilen steht, mit den Zeilen.</summary>
function StatementRemoval(const AText: string; ANode: TSyntaxNode): TTextRange;

/// <summary>Enthält der Teilbaum einen Knoten der Art AKind?</summary>
function Contains(ANode: TSyntaxNode; AKind: TSyntaxKind): Boolean;

/// <summary>Rumpf einer for-, for-in- oder while-Schleife; bei repeat (die Anweisungen sind direkte Kinder) und
/// bei anderen Knoten nil.</summary>
function LoopBody(ALoop: TSyntaxNode): TSyntaxNode;

/// <summary>Ist ANode eine for-, for-in-, while- oder repeat-Schleife?</summary>
function IsLoop(ANode: TSyntaxNode): Boolean;

/// <summary>Verlässt auch AOther die Schleife? Merkt verschiedene Sprünge in AMixed.</summary>
function BothLeave(const AFirst, AOther: string; AOtherMixed: Boolean; var AMixed: Boolean): string;

/// <summary>Enthält ANode ein Continue dieser Schleife (nicht in inneren Schleifen und anonymen Methoden),
/// ein goto oder eine Marke? Dann gibt es einen Weg zum nächsten Durchlauf.</summary>
function MayContinue(ANode: TSyntaxNode): Boolean;

/// <summary>Beginnt die Direktive ADirective einen bedingten Teil, einen anderen Zweig oder sein Ende?</summary>
function IsConditionalDirective(const ADirective: string): Boolean;

/// <summary>Anweisungen des Rumpfs als Folge (Block, einzelne Anweisung bzw. die Anweisungen von repeat).
/// </summary>
function LoopStatements(ALoop: TSyntaxNode): TArray<TSyntaxNode>;

/// <summary>for-in, das nur das erste Element holt: Keine Bedingung im Rumpf (if, case, Schleife) liest die
/// Schleifenvariable, der Sprung hängt also nicht vom Element ab.</summary>
function ReadsFirstElement(ALoop: TSyntaxNode): Boolean;

/// <summary>Routinen im Baum unter ARoot in Vorordnung.</summary>
function RoutineDecls(ARoot: TSyntaxNode): TArray<TSyntaxNode>;

/// <summary>Schlüsselwort der Schleife für den Meldungsbereich.</summary>
function KeywordRange(ALoop: TSyntaxNode): TTextRange;

/// <summary>Meldung für die Schleife ALoop, die der Sprung AJump schon im ersten Durchlauf verlässt.</summary>
function LoopOnceMessage(const AText: string; ALoop: TSyntaxNode; const AJump: string): string;

/// <summary>Ruft ANode (Name, Name(…), Self.Name(…)) eine Methode des eigenen Objekts? Bei X.Name(…) gehört die
/// Methode einem anderen Objekt, womöglich einer anderen Klasse mit einer gleichnamigen Methode.</summary>
function OwnReceiver(ANode: TSyntaxNode): Boolean;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.Conditions.Values,
  Rules.Internals.Builtin.Conditions.Jumps,
  System.Generics.Collections;

function NodeRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

/// <summary>Bereich, der eine ganze Anweisung entfernt: mit folgendem Semikolon und, wenn sie allein auf ihren
/// Zeilen steht, mit den Zeilen.</summary>
function StatementRemoval(const AText: string; ANode: TSyntaxNode): TTextRange;
var
  mLines: TLineTable;
  mFirst, mLast, mProbe: Integer;
begin
  mLines := TLineTable.Build(AText);
  mFirst := ANode.StartOffset;
  mLast := ANode.EndOffset;
  mProbe := mLast;
  while (mProbe < Length(AText)) and CharInSet(AText[mProbe + 1], [' ', #9]) do
  begin
    Inc(mProbe);
  end;
  if (mProbe < Length(AText)) and (AText[mProbe + 1] = ';') then
  begin
    mLast := mProbe + 1;
  end;
  mProbe := mLast;
  while (mProbe < Length(AText)) and CharInSet(AText[mProbe + 1], [' ', #9]) do
  begin
    Inc(mProbe);
  end;
  if ((mProbe = Length(AText)) or CharInSet(AText[mProbe + 1], [#13, #10])) and
    (Trim(Copy(AText, mLines.LineStart(ANode.StartPos.Line) + 1, mFirst -
      mLines.LineStart(ANode.StartPos.Line))) = '') then
  begin
    mFirst := mLines.LineStart(ANode.StartPos.Line);
    mLast := mLines.LineStart(mLines.PositionAt(mProbe).Line + 1);
    if mLast <= mProbe then
    begin
      mLast := mProbe;
    end;
  end;
  Result := TTextRange.Create(mLines.PositionAt(mFirst), mLines.PositionAt(mLast));
end;

/// <summary>Enthält der Teilbaum einen Knoten der Art AKind?</summary>
function Contains(ANode: TSyntaxNode; AKind: TSyntaxKind): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = AKind then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Rumpf einer for-, for-in- oder while-Schleife; bei repeat (die Anweisungen sind direkte Kinder) und
/// bei anderen Knoten nil.</summary>
function LoopBody(ALoop: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (ALoop.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement]) and
    (ALoop.ChildCount > 0) then
  begin
    Result := ALoop[ALoop.ChildCount - 1];
  end;
end;

function IsLoop(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement];
end;

/// <summary>Verlässt auch AOther die Schleife? Merkt verschiedene Sprünge in AMixed.</summary>
function BothLeave(const AFirst, AOther: string; AOtherMixed: Boolean; var AMixed: Boolean): string;
begin
  Result := '';
  if (AFirst <> '') and (AOther <> '') then
  begin
    AMixed := AMixed or AOtherMixed or not SameText(AFirst, AOther);
    Result := AFirst;
  end;
end;

/// <summary>Enthält ANode ein Continue dieser Schleife (nicht in inneren Schleifen und anonymen Methoden),
/// ein goto oder eine Marke? Dann gibt es einen Weg zum nächsten Durchlauf.</summary>
function MayContinue(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while (mPending.Count > 0) and not Result do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.AnonymousMethod) or (mNode <> ANode) and IsLoop(mNode) then
      begin
        Result := mNode.Kind in [TSyntaxKind.GotoStatement, TSyntaxKind.LabeledStatement];
        Continue;
      end;
      Result := (mNode.Kind in [TSyntaxKind.GotoStatement, TSyntaxKind.LabeledStatement]) or
        (mNode.Kind = TSyntaxKind.CallStatement) and (mNode.ChildCount > 0) and
        SameText(JumpName(mNode[0]), 'Continue');
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Beginnt die Direktive ADirective einen bedingten Teil, einen anderen Zweig oder sein Ende?</summary>
function IsConditionalDirective(const ADirective: string): Boolean;
var
  mText, mPrefix: string;
begin
  Result := False;
  mText := UpperCase(Copy(ADirective, 1, 8));
  for mPrefix in TArray<string>.Create('{$IF', '{$ELSE', '{$END', '(*$IF', '(*$ELSE', '(*$END') do
  begin
    Result := Result or StartsStr(mPrefix, mText);
  end;
end;

/// <summary>Anweisungen des Rumpfs als Folge (Block, einzelne Anweisung bzw. die Anweisungen von repeat).
/// </summary>
function LoopStatements(ALoop: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
  mBody: TSyntaxNode;
begin
  Result := nil;
  mBody := nil;
  if ALoop.Kind = TSyntaxKind.RepeatStatement then
  begin
    for mIndex := 0 to ALoop.ChildCount - 2 do
    begin
      Result := Result + [ALoop[mIndex]];
    end;
  end
  else
  begin
    mBody := LoopBody(ALoop);
  end;
  if (mBody <> nil) and (mBody.Kind = TSyntaxKind.Block) then
  begin
    for mIndex := 0 to mBody.ChildCount - 1 do
    begin
      Result := Result + [mBody[mIndex]];
    end;
  end
  else if mBody <> nil then
  begin
    Result := [mBody];
  end;
end;

/// <summary>Kommt im Teilbaum ARoot der Bezeichner AName vor?</summary>
function MentionsName(ARoot: TSyntaxNode; const AName: string): Boolean;
var
  mAt: Integer;
  mInner: TSyntaxNode;
  mStack: TStack<TSyntaxNode>;
begin
  Result := False;
  mStack := TStack<TSyntaxNode>.Create;
  try
    mStack.Push(ARoot);
    while (mStack.Count > 0) and not Result do
    begin
      mInner := mStack.Pop;
      Result := (mInner.Kind = TSyntaxKind.Identifier) and SameText(mInner.Name, AName);
      for mAt := 0 to mInner.ChildCount - 1 do
      begin
        mStack.Push(mInner[mAt]);
      end;
    end;
  finally
    mStack.Free;
  end;
end;

/// <summary>Bedingung von if, case, while, repeat und Bedingungsausdruck; nil bei anderen Knoten.</summary>
function BranchCondition(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  case ANode.Kind of
    TSyntaxKind.IfStatement, TSyntaxKind.CaseStatement, TSyntaxKind.WhileStatement, TSyntaxKind.IfExpr:
      Result := ANode[0];
    TSyntaxKind.RepeatStatement:
      Result := ANode[ANode.ChildCount - 1];
  else
    // Übrige Arten: nichts zu tun.
  end;
end;

/// <summary>for-in, das nur das erste Element holt: Keine Bedingung im Rumpf (if, case, Schleife) liest die
/// Schleifenvariable, der Sprung hängt also nicht vom Element ab.</summary>
function ReadsFirstElement(ALoop: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode, mCondition: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  Result := (ALoop.Kind = TSyntaxKind.ForInStatement) and (ALoop.Name <> '');
  if not Result then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(LoopBody(ALoop));
    while (mPending.Count > 0) and Result do
    begin
      mNode := mPending.Pop;
      mCondition := BranchCondition(mNode);
      Result := (mCondition = nil) or not MentionsName(mCondition, ALoop.Name);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Routinen im Baum unter ARoot in Vorordnung.</summary>
function RoutineDecls(ARoot: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        Result := Result + [mNode];
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Schlüsselwort der Schleife für den Meldungsbereich.</summary>
function KeywordRange(ALoop: TSyntaxNode): TTextRange;
var
  mLength: Integer;
begin
  mLength := 3;
  if ALoop.Kind = TSyntaxKind.WhileStatement then
  begin
    mLength := 5;
  end
  else if ALoop.Kind = TSyntaxKind.RepeatStatement then
  begin
    mLength := 6;
  end;
  Result := TTextRange.Create(ALoop.StartPos, TTextPosition.Create(ALoop.StartPos.Line,
    ALoop.StartPos.Character + mLength));
end;

function LoopOnceMessage(const AText: string; ALoop: TSyntaxNode; const AJump: string): string;
var
  mSubject: string;
begin
  case ALoop.Kind of
    TSyntaxKind.ForInStatement:
      begin
        mSubject := '';
        if ALoop.ChildCount > 1 then
        begin
          mSubject := cTexts[TConditionsText.OfSubject].Fmt([NodeText(AText, ALoop[ALoop.ChildCount - 2])]);
        end;
        Result := cTexts[TConditionsText.FirstElement].Fmt([AJump, mSubject]);
      end;
    TSyntaxKind.RepeatStatement:
      Result := cTexts[TConditionsText.ExactlyOnce].Fmt([AJump]);
  else
    Result := cTexts[TConditionsText.AtMostOnce].Fmt([AJump]);
  end;
end;

/// <summary>Ruft ANode (Name, Name(…), Self.Name(…)) eine Methode des eigenen Objekts? Bei X.Name(…) gehört die
/// Methode einem anderen Objekt, womöglich einer anderen Klasse mit einer gleichnamigen Methode.</summary>
function OwnReceiver(ANode: TSyntaxNode): Boolean;
begin
  if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) then
  begin
    ANode := ANode[0];
  end;
  Result := (ANode.Kind = TSyntaxKind.Identifier) or (ANode.Kind = TSyntaxKind.MemberAccess) and
    (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Self');
end;

end.
