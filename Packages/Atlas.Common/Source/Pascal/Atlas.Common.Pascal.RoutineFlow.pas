/// <summary>Verlauf der Routine bis zum Cursor: angelegte, zugewiesene, freigegebene und verwendete Namen.</summary>
/// <remarks>
/// Verlauf der Routine bis zum Cursor (#3248): welche Namen im Rumpf vorher angelegt (X := TKlasse.Create),
/// zugewiesen, freigegeben (X.Free, FreeAndNil(X), X := nil) oder nur verwendet wurden, und ob das sicher bis zum
/// Cursor gilt (nicht nur in einem if-Zweig, einer Schleife oder einem except, die vor dem Cursor enden). Dazu die
/// Prüfung "if X = nil then X := |" und die Konstruktoren einer Klasse.
///
/// Ohne Namensauflösung: Die Ereignisse tragen Name und Offset; ob zwei Namen dieselbe Deklaration meinen,
/// entscheidet der Aufrufer mit dem Resolver (lokal verdeckt global, äußere Routinen).</remarks>
unit Atlas.Common.Pascal.RoutineFlow;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Wirkung eines Namens: nur verwendet, zugewiesen, mit Konstruktor angelegt, freigegeben.</summary>
  TFlowKind = (Use, Assign, Create, Release);

  TFlowEvent = record
    /// <summary>Einfacher Name, auch hinter "Self.".</summary>
    Name: string;
    /// <summary>Offset des Namens im Dokument, für die Namensauflösung.</summary>
    Offset: Integer;
    Kind: TFlowKind;
    /// <summary>Bei Create: der angelegte Typ ("TStringList"); '' sonst.</summary>
    CreatedType: string;
    /// <summary>Gilt sicher bis zur Stelle der Abfrage: steht in keinem Zweig (then/else, case, Schleife, except),
    /// der vorher endet.</summary>
    Definite: Boolean;
  end;

  TRoutineFlow = class
  public
    /// <summary>Rumpf (begin … end) der innersten Routine oder anonymen Methode, die AOffset im Rumpf enthält;
    /// nil sonst.</summary>
    class function BodyAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode; static;
    /// <summary>Ereignisse in ABody vor AUntil in Textreihenfolge, ohne verschachtelte anonyme Methoden, die AUntil
    /// nicht enthalten.</summary>
    class function Events(ATree: TSyntaxTree; ABody: TSyntaxNode; AUntil: Integer): TArray<TFlowEvent>; static;
    /// <summary>"if X = nil then X := |", "if not Assigned(X) then begin X := |" u. ä. an APosition: der
    /// geprüfte und zugewiesene Name (ohne "Self.") und der Offset seines Vorkommens links vom ":=".</summary>
    class function NilGuardAt(ATree: TSyntaxTree; const APosition: TTextPosition; out AName: string;
      out AOffset: Integer): Boolean; static;
    /// <summary>Äußerste Routine (Methode), deren Rumpf AOffset enthält; nil sonst.</summary>
    class function MethodAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode; static;
    /// <summary>Schlüsselwort der Routine in Kleinbuchstaben (procedure, function, constructor, destructor), ohne
    /// "class"; '' ohne.</summary>
    class function RoutineWord(ATree: TSyntaxTree; ARoutine: TSyntaxNode): string; static;
    /// <summary>Klasse vor dem letzten Punkt im Namen der Routine ("TKunde" bei TKunde.Create); ''.</summary>
    class function ClassOf(ARoutine: TSyntaxNode): string; static;
    /// <summary>Rümpfe der Konstruktoren der Klasse AClassName in ATree.</summary>
    class function ConstructorBodies(ATree: TSyntaxTree; const AClassName: string): TArray<TSyntaxNode>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TokenCursor;

/// <summary>Rumpf von ANode bei Routine oder anonymer Methode; nil sonst.</summary>
function BodyOfNode(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if ANode.Kind = TSyntaxKind.RoutineDecl then
  begin
    Result := TRoutineBody.BodyOf(ANode);
  end
  else if ANode.Kind = TSyntaxKind.AnonymousMethod then
  begin
    Result := ANode.FindChild(TSyntaxKind.Block);
  end;
end;

function Contains(ANode: TSyntaxNode; AOffset: Integer): Boolean;
begin
  Result := (ANode <> nil) and (ANode.StartOffset <= AOffset) and (AOffset <= ANode.EndOffset);
end;

class function TRoutineFlow.BodyAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
var
  mNode, mBody: TSyntaxNode;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mNode := TSyntaxNodes.ChildAt(ATree.Root, AOffset);
  while mNode <> nil do
  begin
    mBody := BodyOfNode(mNode);
    if Contains(mBody, AOffset) then
    begin
      Result := mBody;
    end;
    mNode := TSyntaxNodes.ChildAt(mNode, AOffset);
  end;
end;

class function TRoutineFlow.MethodAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mNode := TSyntaxNodes.ChildAt(ATree.Root, AOffset);
  while (mNode <> nil) and (Result = nil) do
  begin
    if (mNode.Kind = TSyntaxKind.RoutineDecl) and Contains(TRoutineBody.BodyOf(mNode), AOffset) then
    begin
      Result := mNode;
    end;
    mNode := TSyntaxNodes.ChildAt(mNode, AOffset);
  end;
end;

class function TRoutineFlow.RoutineWord(ATree: TSyntaxTree; ARoutine: TSyntaxNode): string;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := '';
  if (ATree = nil) or (ARoutine = nil) then
  begin
    Exit;
  end;
  mTokens := ATree.Tokens;
  mIndex := NextCode(mTokens, TokenFrom(mTokens, ARoutine.StartOffset));
  if (mIndex <= High(mTokens)) and mTokens[mIndex].IsKeyword('class') then
  begin
    mIndex := NextCodeAfter(mTokens, mIndex);
  end;
  if mIndex <= High(mTokens) then
  begin
    Result := LowerCase(mTokens[mIndex].Text);
  end;
end;

class function TRoutineFlow.ClassOf(ARoutine: TSyntaxNode): string;
var
  mDot: Integer;
begin
  Result := '';
  if ARoutine = nil then
  begin
    Exit;
  end;
  mDot := LastDelimiter('.', ARoutine.Name);
  if mDot > 0 then
  begin
    Result := Copy(ARoutine.Name, 1, mDot - 1);
  end;
end;

class function TRoutineFlow.ConstructorBodies(ATree: TSyntaxTree; const AClassName: string): TArray<TSyntaxNode>;
var
  mRoutine, mBody: TSyntaxNode;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) or (AClassName = '') then
  begin
    Exit;
  end;
  for mRoutine in TSyntaxNodes.OfKind(ATree.Root, TSyntaxKind.RoutineDecl) do
  begin
    mBody := TRoutineBody.BodyOf(mRoutine);
    if (mBody <> nil) and SameText(ClassOf(mRoutine), AClassName) and
      (RoutineWord(ATree, mRoutine) = 'constructor') then
    begin
      Result := Result + [mBody];
    end;
  end;
end;

/// <summary>Ist AChild unter AParent ein Zweig, der nicht immer läuft (then/else, case-Zweig, Schleifenrumpf,
/// except)?</summary>
function IsBranch(AParent, AChild: TSyntaxNode): Boolean;
begin
  case AParent.Kind of
    TSyntaxKind.IfStatement:
      // Das erste Kind ist die Bedingung.
      Result := (AParent.ChildCount > 0) and (AParent[0] <> AChild);
    TSyntaxKind.WhileStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement:
      Result := TSyntaxNodes.IndexOf(AParent, AChild) = AParent.ChildCount - 1;
    TSyntaxKind.CaseStatement:
      Result := AChild.Kind in [TSyntaxKind.CaseItem, TSyntaxKind.CaseElse];
    TSyntaxKind.TryStatement:
      Result := AChild.Kind = TSyntaxKind.ExceptBlock;
    TSyntaxKind.ExceptBlock:
      Result := True;
  else
    Result := False;
  end;
end;

/// <summary>Gilt das Vorkommen an AOffset sicher bis AUntil? Nein, wenn es in einem Zweig unter ABody steht, der
/// vor AUntil endet.</summary>
function IsDefinite(ATree: TSyntaxTree; ABody: TSyntaxNode; AOffset, AUntil: Integer): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := True;
  mNode := ATree.InnermostAt(AOffset);
  while (mNode <> nil) and (mNode <> ABody) and (mNode.Parent <> nil) do
  begin
    if IsBranch(mNode.Parent, mNode) and (mNode.EndOffset <= AUntil) then
    begin
      Exit(False);
    end;
    mNode := mNode.Parent;
  end;
end;

/// <summary>Anonyme Methoden unter ABody, die AUntil nicht enthalten: deren Rumpf gehört nicht zum Verlauf.
/// </summary>
function NestedMethods(ABody: TSyntaxNode; AUntil: Integer): TArray<TSyntaxNode>;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in TSyntaxNodes.OfKind(ABody, TSyntaxKind.AnonymousMethod) do
  begin
    if not Contains(mNode, AUntil) then
    begin
      Result := Result + [mNode];
    end;
  end;
end;

function InAny(const ANodes: TArray<TSyntaxNode>; AOffset: Integer): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in ANodes do
  begin
    if (mNode.StartOffset <= AOffset) and (AOffset < mNode.EndOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Hinter Typargumenten "&lt;…&gt;" ab AIndex (dort steht "&lt;"): der Index danach.</summary>
function SkipTypeArgs(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := AIndex;
  mDepth := 0;
  repeat
    if ATokens[Result].IsSymbol('<') then
    begin
      Inc(mDepth);
    end
    else if ATokens[Result].IsSymbol('>') then
    begin
      Dec(mDepth);
    end;
    Result := NextCodeAfter(ATokens, Result);
  until (mDepth = 0) or (Result > High(ATokens)) or ATokens[Result].IsSymbol(';');
end;

/// <summary>"TKlasse.Create…" bzw. "Unit.TKlasse&lt;T&gt;.Create…" ab AIndex: Text vor ".Create" und AEnd am
/// Konstruktornamen; '' sonst.</summary>
function CreatedTypeAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; out AEnd: Integer): string;
var
  mIndex, mNext: Integer;
begin
  Result := '';
  AEnd := AIndex;
  mIndex := AIndex;
  if (mIndex > High(ATokens)) or (ATokens[mIndex].Kind <> TPascalTokenKind.Identifier) then
  begin
    Exit;
  end;
  while mIndex <= High(ATokens) do
  begin
    mNext := NextCodeAfter(ATokens, mIndex);
    if (mNext <= High(ATokens)) and ATokens[mNext].IsSymbol('<') then
    begin
      mNext := SkipTypeArgs(ATokens, mNext);
    end;
    if (mNext > High(ATokens)) or not ATokens[mNext].IsSymbol('.') then
    begin
      Exit;
    end;
    mIndex := NextCodeAfter(ATokens, mNext);
    if (mIndex > High(ATokens)) or (ATokens[mIndex].Kind <> TPascalTokenKind.Identifier) then
    begin
      Exit;
    end;
    if StartsText('Create', ATokens[mIndex].Text) then
    begin
      Result := Trim(CodeText(ATokens, AIndex, mNext));
      AEnd := mIndex;
      Exit;
    end;
  end;
end;

/// <summary>Ist der Name an AIndex das ganze Argument von FreeAndNil: FreeAndNil(X) oder FreeAndNil(Self.X)? Bei
/// FreeAndNil(X.Y) wird X nur gelesen.</summary>
function IsFreeAndNilArgument(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mNext, mPrevious: Integer;
begin
  mNext := NextCodeAfter(ATokens, AIndex);
  mPrevious := PreviousCode(ATokens, AIndex);
  if (mPrevious >= 0) and ATokens[mPrevious].IsSymbol('.') then
  begin
    mPrevious := PreviousCode(ATokens, mPrevious);
    if (mPrevious < 0) or not SameText(ATokens[mPrevious].Text, 'Self') then
    begin
      Exit(False);
    end;
    mPrevious := PreviousCode(ATokens, mPrevious);
  end;
  Result := (mPrevious >= 0) and ATokens[mPrevious].IsSymbol('(') and (mNext <= High(ATokens)) and
    ATokens[mNext].IsSymbol(')');
  if Result then
  begin
    mPrevious := PreviousCode(ATokens, mPrevious);
    Result := (mPrevious >= 0) and SameText(ATokens[mPrevious].Text, 'FreeAndNil');
  end;
end;

/// <summary>Wirkung des Namens an AIndex: angelegt, zugewiesen, freigegeben oder nur verwendet. Beim Anlegen ist
/// ASkip der Index des Konstruktornamens (der Typ davor ist kein Ereignis), sonst AIndex.</summary>
function KindAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; out ACreated: string;
  out ASkip: Integer): TFlowKind;
var
  mNext, mAfter, mEnd: Integer;
begin
  ACreated := '';
  ASkip := AIndex;
  Result := TFlowKind.Use;
  if IsFreeAndNilArgument(ATokens, AIndex) then
  begin
    Exit(TFlowKind.Release);
  end;
  mNext := NextCodeAfter(ATokens, AIndex);
  mAfter := NextCodeAfter(ATokens, mNext);
  if mAfter > High(ATokens) then
  begin
    Exit;
  end;
  if ATokens[mNext].IsSymbol(':=') then
  begin
    ACreated := CreatedTypeAt(ATokens, mAfter, mEnd);
    if ATokens[mAfter].IsKeyword('nil') then
    begin
      Result := TFlowKind.Release;
    end
    else if ACreated <> '' then
    begin
      Result := TFlowKind.Create;
      ASkip := mEnd;
    end
    else
    begin
      Result := TFlowKind.Assign;
    end;
  end
  else if ATokens[mNext].IsSymbol('.') and MatchText(ATokens[mAfter].Text, ['Free', 'DisposeOf', 'Destroy']) then
  begin
    Result := TFlowKind.Release;
  end;
end;

/// <summary>Name an AIndex für den Verlauf: kein Mitglied eines anderen Objekts (außer hinter "Self."), nicht
/// Self selbst und kein Aufruf "Name(" (FreeAndNil, Assigned, Typumwandlungen).</summary>
function IsFlowName(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mPrevious, mNext: Integer;
begin
  Result := (ATokens[AIndex].Kind = TPascalTokenKind.Identifier) and not SameText(ATokens[AIndex].Text, 'Self');
  if not Result then
  begin
    Exit;
  end;
  mNext := NextCodeAfter(ATokens, AIndex);
  Result := (mNext > High(ATokens)) or not ATokens[mNext].IsSymbol('(');
  if not Result then
  begin
    Exit;
  end;
  mPrevious := PreviousCode(ATokens, AIndex);
  if (mPrevious >= 0) and ATokens[mPrevious].IsSymbol('.') then
  begin
    mPrevious := PreviousCode(ATokens, mPrevious);
    Result := (mPrevious >= 0) and SameText(ATokens[mPrevious].Text, 'Self');
  end;
end;

class function TRoutineFlow.Events(ATree: TSyntaxTree; ABody: TSyntaxNode; AUntil: Integer): TArray<TFlowEvent>;
var
  mTokens: TArray<TPascalToken>;
  mNested: TArray<TSyntaxNode>;
  mIndex, mSkip: Integer;
  mEvent: TFlowEvent;
begin
  Result := nil;
  if (ATree = nil) or (ABody = nil) then
  begin
    Exit;
  end;
  mTokens := ATree.Tokens;
  mNested := NestedMethods(ABody, AUntil);
  mIndex := TokenFrom(mTokens, ABody.StartOffset);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < AUntil) and
    (mTokens[mIndex].Offset < ABody.EndOffset) do
  begin
    if IsFlowName(mTokens, mIndex) and not InAny(mNested, mTokens[mIndex].Offset) then
    begin
      mEvent := Default(TFlowEvent);
      mEvent.Name := mTokens[mIndex].Text;
      mEvent.Offset := mTokens[mIndex].Offset;
      mEvent.Kind := KindAt(mTokens, mIndex, mEvent.CreatedType, mSkip);
      mEvent.Definite := IsDefinite(ATree, ABody, mEvent.Offset, AUntil);
      Result := Result + [mEvent];
      mIndex := mSkip;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Bedingung zwischen AFrom und ATo (ohne beide) als Text ohne Leerraum und Kommentare, klein.</summary>
function ConditionText(const ATokens: TArray<TPascalToken>; AFrom, ATo: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AFrom + 1 to ATo - 1 do
  begin
    if IsCode(ATokens[mIndex]) then
    begin
      Result := Result + LowerCase(ATokens[mIndex].Text);
    end;
  end;
  // Äußere Klammern "(X = nil)".
  while StartsStr('(', Result) and EndsStr(')', Result) and
    (MatchingParen(Result, 1) = Length(Result)) do
  begin
    Result := Copy(Result, 2, Length(Result) - 2);
  end;
end;

/// <summary>Prüft ACondition, ob AName nil ist?</summary>
function ChecksNil(const ACondition, AName: string): Boolean;
var
  mName: string;
begin
  mName := LowerCase(AName);
  Result := MatchStr(ACondition, [mName + '=nil', 'nil=' + mName, 'notassigned(' + mName + ')',
    'assigned(' + mName + ')=false', 'false=assigned(' + mName + ')', 'not(assigned(' + mName + '))']);
end;

/// <summary>Index des "if" zur Bedingung vor dem "then" an AThen; -1 ohne.</summary>
function IfBefore(const ATokens: TArray<TPascalToken>; AThen: Integer): Integer;
var
  mDepth: Integer;
begin
  Result := PreviousCode(ATokens, AThen);
  mDepth := 0;
  while Result >= 0 do
  begin
    mDepth := mDepth - BracketDelta(ATokens[Result]);
    if (mDepth = 0) and ATokens[Result].IsKeyword('if') then
    begin
      Exit;
    end;
    if (mDepth = 0) and (ATokens[Result].IsSymbol(';') or
      IsKeywordIn(ATokens[Result], ['then', 'do', 'else', 'begin', 'end', 'try', 'finally', 'except'])) then
    begin
      Exit(-1);
    end;
    Result := PreviousCode(ATokens, Result);
  end;
end;

/// <summary>"Name := |" an APosition (das getippte Wort übersprungen): Index des Namens links vom ":="; -1 ohne.
/// </summary>
function AssignedNameBefore(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := PreviousCode(ATokens, TokenBeforePosition(ATokens, APosition) + 1);
  if (mIndex >= 0) and (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    (TTextPosition.Compare(APosition, ATokens[mIndex].EndPos) <= 0) then
  begin
    mIndex := PreviousCode(ATokens, mIndex);
  end;
  if (mIndex >= 0) and ATokens[mIndex].IsSymbol(':=') then
  begin
    mIndex := PreviousCode(ATokens, mIndex);
    if (mIndex >= 0) and (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and IsFlowName(ATokens, mIndex) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>"then" bzw. "then begin" vor der Kette, die an AName endet ("Self.FList"); -1 ohne.</summary>
function ThenBefore(const ATokens: TArray<TPascalToken>; AName: Integer): Integer;
begin
  Result := PreviousCode(ATokens, AName);
  if (Result >= 0) and ATokens[Result].IsSymbol('.') then
  begin
    Result := PreviousCode(ATokens, PreviousCode(ATokens, Result));
  end;
  if (Result >= 0) and ATokens[Result].IsKeyword('begin') then
  begin
    Result := PreviousCode(ATokens, Result);
  end;
  if (Result >= 0) and not ATokens[Result].IsKeyword('then') then
  begin
    Result := -1;
  end;
end;

class function TRoutineFlow.NilGuardAt(ATree: TSyntaxTree; const APosition: TTextPosition; out AName: string;
  out AOffset: Integer): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mName, mThen, mIf: Integer;
  mCondition: string;
begin
  AName := '';
  AOffset := -1;
  Result := False;
  mName := -1;
  mIf := -1;
  mThen := -1;
  if ATree <> nil then
  begin
    mTokens := ATree.Tokens;
    mName := AssignedNameBefore(mTokens, APosition);
  end;
  if mName >= 0 then
  begin
    mThen := ThenBefore(mTokens, mName);
  end;
  if mThen >= 0 then
  begin
    mIf := IfBefore(mTokens, mThen);
  end;
  if mIf < 0 then
  begin
    Exit;
  end;
  mCondition := ConditionText(mTokens, mIf, mThen);
  Result := ChecksNil(mCondition, mTokens[mName].Text) or ChecksNil(mCondition, 'self.' + mTokens[mName].Text);
  if Result then
  begin
    AName := mTokens[mName].Text;
    AOffset := mTokens[mName].Offset;
  end;
end;

end.
