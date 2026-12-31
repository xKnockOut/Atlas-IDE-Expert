/// <summary>„Methode einbetten“: fremde und verdeckte Namen prüfen, lokale Namen und Result umbenennen.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Namen – fremde und verdeckte Namen prüfen, lokale Namen und Result
/// umbenennen (#3096: aus Editing.Internals.Inlining.Method.Rewrite gelöst).</remarks>
unit Editing.Internals.Inlining.Method.Names;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.Inlining.Types,
  Editing.Internals.Inlining.Method.Checks;

type
  /// <summary>Namen von „Methode einbetten“: fremde Namen prüfen, lokale Namen umbenennen.</summary>
  TMethodInlinerNames = class(TMethodInlinerChecks)
  protected
    /// <summary>Sammelt die Namen, die in der aufrufenden Routine und ihren äußeren Routinen schon vergeben
    /// sind.</summary>
    procedure CollectTaken;
    procedure CollectOwnIdentifiers(AList: TList<TSyntaxNode>);
    function LocalIndexOf(ANode: TSyntaxNode): Integer;
    /// <summary>Index der lokalen Konstante AName; -1 ohne.</summary>
    function ConstantIndex(const AName: string): Integer;
    function ForeignNamesIssue: string;
    /// <summary>Grund, wenn der Name ANode an der Aufrufstelle etwas anderes bedeutet oder nicht sichtbar ist; ''
    /// sonst.</summary>
    function ForeignNameIssue(ANode: TSyntaxNode): string;
    /// <summary>Vermerkt, dass der var- bzw. out-Parameter mit dem Index AIndex an ANode geschrieben wird.</summary>
    procedure NoteParameterWrite(ANode: TSyntaxNode; AIndex: Integer);
    function OutsideNameIssue(ANode: TSyntaxNode): string;
    /// <summary>Grund, wenn ANode an der Aufrufstelle anders aufgelöst wird als in der Methode (AFound); ''
    /// sonst.</summary>
    function MeaningIssue(ANode: TSyntaxNode; const AFound: TInlineMeaning): string;
    /// <summary>Grund, wenn das Mitglied ANode über den Empfänger nicht sichtbar wäre oder verdeckt würde; ''
    /// sonst.</summary>
    function MemberIssue(ANode: TSyntaxNode; const AFound, AAtCall: TInlineMeaning): string;
    /// <summary>True, wenn das Mitglied an der Aufrufstelle sichtbar ist; private nur in der eigenen Klasse.</summary>
    function Visible(const AMeaning: TInlineMeaning): Boolean;
    procedure NoteMutations;
    function SameType(ATypeNode: TSyntaxNode): Boolean;
    function TypesIssue: string;
    procedure RenameLocals;
    procedure RenameDeclarations;
    /// <summary>Benennt die lokale Deklaration mit dem Index AIndex um.</summary>
    procedure RenameInDeclaration(AIndex: Integer);
    /// <summary>Ersetzt das Token AIndex des Methodentexts durch AText.</summary>
    procedure ReplaceToken(AIndex: Integer; const AText: string);
    procedure RenameResult;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Editing.Internals.Inlining.Syntax,
  Editing.Internals.Inlining.Method.State;

/// <summary>Bedeutet der Typname ATypeNode (TypeReference) am Aufruf (AOffset in ACaller) etwas anderes als in
/// der Methode?</summary>
function DiffersAtCall(ATypeNode: TSyntaxNode; const ALookup: TInlineLookup; const ACallee, ACaller: TInlineSource;
  AOffset: Integer): Boolean;
var
  mName: string;
  mInCallee, mInCaller: TInlineMeaning;
begin
  mName := ATypeNode.Name;
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  Result := False;
  mInCallee := TInlineSyntax.Meaning(ALookup, ACallee, mName.Split(['.']), ATypeNode.StartOffset);
  if mInCallee.Found then
  begin
    mInCaller := TInlineSyntax.Meaning(ALookup, ACaller, mName.Split(['.']), AOffset);
    Result := not mInCaller.Found or (mInCaller.Key <> mInCallee.Key);
  end;
end;

/// <summary>Erster Typname in ATypeNode (samt ATypeNode), der am Aufruf etwas anderes bedeutet; nil ohne.</summary>
function ForeignType(ATypeNode: TSyntaxNode; const ALookup: TInlineLookup; const ACallee, ACaller: TInlineSource;
  AOffset: Integer): TSyntaxNode;
var
  mLookup: TInlineLookup;
  mCallee, mCaller: TInlineSource;
  mOffset: Integer;
begin
  // Search statt Rekursion; die Kopien fängt die anonyme Methode ein.
  mLookup := ALookup;
  mCallee := ACallee;
  mCaller := ACaller;
  mOffset := AOffset;
  Result := ATypeNode.Search(
    function(ACandidate: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ACandidate.Kind = TSyntaxKind.TypeReference) and DiffersAtCall(ACandidate, mLookup, mCallee, mCaller,
        mOffset) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
end;

/// <summary>Beendet das Token die Namen einer Inline-Deklaration bzw. eines for var?</summary>
function EndsDeclNames(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol(':') or AToken.IsSymbol(':=') or AToken.IsSymbol('=') or AToken.IsKeyword('in');
end;

{ TMethodInlinerNames }

procedure TMethodInlinerNames.CollectTaken;
var
  mOuter: TSyntaxNode;
  mIndex: Integer;
begin
  mOuter := CallerRoutine;
  while (mOuter.Parent <> nil) and (mOuter.Parent.Kind = TSyntaxKind.RoutineDecl) do
  begin
    mOuter := mOuter.Parent;
  end;
  for mIndex := TRoutineBody.TokenAt(CallerTokens, mOuter.StartOffset) to High(CallerTokens) do
  begin
    if CallerTokens[mIndex].Offset >= mOuter.EndOffset then
    begin
      Break;
    end;
    if CallerTokens[mIndex].Kind = TPascalTokenKind.Identifier then
    begin
      Taken.AddOrSetValue(LowerCase(CallerTokens[mIndex].Text), True);
    end;
  end;
end;

/// <summary>Bezeichner der Methode außer im Kopf.</summary>
procedure TMethodInlinerNames.CollectOwnIdentifiers(AList: TList<TSyntaxNode>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to Routine.ChildCount - 1 do
  begin
    if Routine[mIndex].Kind <> TSyntaxKind.RoutineHeader then
    begin
      TRoutineLocals.CollectKind(Routine[mIndex], TSyntaxKind.Identifier, AList);
    end;
  end;
end;

/// <summary>Lokaler Name der Methode für ANode; im var- und const-Abschnitt gelten auch ihre Konstanten.</summary>
function TMethodInlinerNames.LocalIndexOf(ANode: TSyntaxNode): Integer;
var
  mConstant: Integer;
begin
  Result := TRoutineLocals.IndexOf(Locals, ANode.Name, ANode.StartOffset);
  if (Result < 0) and (ANode.StartOffset < CalleeBody.StartOffset) then
  begin
    mConstant := ConstantIndex(ANode.Name);
    if mConstant >= 0 then
    begin
      Result := mConstant;
    end;
  end;
end;

function TMethodInlinerNames.ConstantIndex(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Locals) do
  begin
    if (Locals[mIndex].Kind = TLocalKind.Constant) and SameText(Locals[mIndex].Name, AName) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Fremde Namen der Methode: gleiche Bedeutung am Aufruf, Mitglieder mit Empfänger.</summary>
function TMethodInlinerNames.ForeignNamesIssue: string;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := '';
  mNodes := TList<TSyntaxNode>.Create;
  try
    CollectOwnIdentifiers(mNodes);
    for mNode in mNodes do
    begin
      if Result = '' then
      begin
        Result := ForeignNameIssue(mNode);
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

function TMethodInlinerNames.ForeignNameIssue(ANode: TSyntaxNode): string;
var
  mLocal: Integer;
begin
  Result := '';
  if SameText(ANode.Name, 'Exit') and TInlineSyntax.IsCallee(ANode) then
  begin
    Exit;
  end;
  mLocal := LocalIndexOf(ANode);
  if mLocal >= 0 then
  begin
    NoteParameterWrite(ANode, mLocal);
  end
  else if not (IsFunction and SameText(ANode.Name, 'Result')) then
  begin
    Result := OutsideNameIssue(ANode);
  end;
end;

procedure TMethodInlinerNames.NoteParameterWrite(ANode: TSyntaxNode; AIndex: Integer);
begin
  if (Locals[AIndex].Kind = TLocalKind.Parameter) and
    (Locals[AIndex].Decl.Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam]) and
    (TRoutineLocals.AccessOf(ANode, CalleeFlow) <> TLocalAccess.Read) then
  begin
    Mutates := True;
  end;
end;

/// <summary>Name außerhalb der Methode: Self, Mitglied oder Name der Unit.</summary>
function TMethodInlinerNames.OutsideNameIssue(ANode: TSyntaxNode): string;
var
  mFound: TInlineMeaning;
begin
  Result := '';
  if SameText(ANode.Name, 'Self') then
  begin
    if ReceiverText <> '' then
    begin
      Replace(ANode.StartOffset, ANode.EndOffset, ReceiverText);
    end;
    Exit;
  end;
  if (ANode.Parent.Kind = TSyntaxKind.AssignStatement) and (ANode.Parent[0] = ANode) then
  begin
    Mutates := True;
  end;
  Taken.AddOrSetValue(LowerCase(ANode.Name), True);
  if not Assigned(Options.Lookup) then
  begin
    Exit;
  end;
  mFound := TInlineSyntax.Meaning(Options.Lookup, Callee, [ANode.Name], ANode.StartOffset);
  if not mFound.Found then
  begin
    Exit(ANode.Name + cTexts[TInliningMethodText.Unknown].Text);
  end;
  if mFound.IsRoutine then
  begin
    Mutates := True;
  end;
  Result := MeaningIssue(ANode, mFound);
end;

function TMethodInlinerNames.MeaningIssue(ANode: TSyntaxNode; const AFound: TInlineMeaning): string;
var
  mAtCall: TInlineMeaning;
begin
  Result := '';
  mAtCall := TInlineSyntax.Meaning(Options.Lookup, Caller, [ANode.Name], Call.NameOffset);
  if AFound.IsMember and IsMethod then
  begin
    Result := MemberIssue(ANode, AFound, mAtCall);
  end
  else if not mAtCall.Found or (mAtCall.Key <> AFound.Key) then
  begin
    Result := ANode.Name + cTexts[TInliningMethodText.MeansSomethingDifferentAtThe].Text;
  end;
end;

function TMethodInlinerNames.MemberIssue(ANode: TSyntaxNode; const AFound, AAtCall: TInlineMeaning): string;
begin
  Result := '';
  if ReceiverText <> '' then
  begin
    if not Visible(AFound) then
    begin
      Result := ANode.Name + cTexts[TInliningMethodText.IsNotVisibleAtThe].Text;
    end
    else
    begin
      Replace(ANode.StartOffset, ANode.EndOffset, ReceiverText + '.' + ANode.Name);
    end;
  end
  else if AAtCall.Key <> AFound.Key then
  begin
    Replace(ANode.StartOffset, ANode.EndOffset, 'Self.' + ANode.Name);
  end;
end;

function TMethodInlinerNames.Visible(const AMeaning: TInlineMeaning): Boolean;
begin
  // Private Mitglieder nur in der eigenen Klasse, auch wenn Delphi sie in der ganzen Unit zuließe.
  case AMeaning.Visibility of
    TInlineVisibility.StrictPrivate, TInlineVisibility.StrictProtected, TInlineVisibility.Private:
      Result := SameText(CallerClass, AMeaning.Container) and TPathKeys.Same(Caller.FileName, Callee.FileName);
    TInlineVisibility.Protected:
      Result := TPathKeys.Same(Caller.FileName, Callee.FileName);
  else
    Result := True;
  end;
end;

/// <summary>Aufrufe mit Seiteneffekten und Zuweisungen an mehr als einen Namen ändern Speicher.</summary>
procedure TMethodInlinerNames.NoteMutations;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.Call, mNodes);
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.CallStatement, mNodes);
    for mNode in mNodes do
    begin
      if not SameText(mNode.Name, 'Exit') and ((mNode.Kind = TSyntaxKind.CallStatement) or
        not TInlineSyntax.CallIsPure(mNode, Callee, Options.Lookup)) then
      begin
        Mutates := True;
      end;
    end;
    mNodes.Clear;
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.AssignStatement, mNodes);
    for mNode in mNodes do
    begin
      if mNode[0].Kind <> TSyntaxKind.Identifier then
      begin
        Mutates := True;
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

/// <summary>Bedeutet der Typ am Aufruf dasselbe wie in der Methode?</summary>
function TMethodInlinerNames.SameType(ATypeNode: TSyntaxNode): Boolean;
begin
  Result := (ATypeNode = nil) or not Assigned(Options.Lookup) or
    (ForeignType(ATypeNode, Options.Lookup, Callee, Caller, Call.NameOffset) = nil);
end;

/// <summary>Typen der neuen Deklarationen.</summary>
function TMethodInlinerNames.TypesIssue: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(Locals) do
  begin
    if (Result = '') and (Locals[mIndex].Kind <> TLocalKind.Parameter) and not SameType(Locals[mIndex].Decl) then
    begin
      Result := cTexts[TInliningMethodText.ATypeMeansSomethingDifferent].Text;
    end;
  end;
  if (Result = '') and not SameType(ReturnType) then
  begin
    Result := cTexts[TInliningMethodText.TheResultTypeMeansSomething].Text;
  end;
end;

/// <summary>Lokale Namen der Methode: eindeutig gegen die Routine am Aufruf.</summary>
procedure TMethodInlinerNames.RenameLocals;
var
  mIndex, mLocal: Integer;
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  SetLength(NewNames, Length(Locals));
  for mIndex := 0 to High(Locals) do
  begin
    if Locals[mIndex].Kind <> TLocalKind.Parameter then
    begin
      NewNames[mIndex] := Unique(Locals[mIndex].Name);
    end;
  end;
  mNodes := TList<TSyntaxNode>.Create;
  try
    CollectOwnIdentifiers(mNodes);
    for mNode in mNodes do
    begin
      mLocal := LocalIndexOf(mNode);
      if (mLocal >= 0) and (Locals[mLocal].Kind <> TLocalKind.Parameter) then
      begin
        Replace(mNode.StartOffset, mNode.EndOffset, NewNames[mLocal]);
      end;
    end;
  finally
    mNodes.Free;
  end;
  RenameDeclarations;
end;

/// <summary>Namen in Inline-Deklarationen, for var und const-Einträgen.</summary>
procedure TMethodInlinerNames.RenameDeclarations;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Locals) do
  begin
    if Locals[mIndex].Kind in [TLocalKind.InlineVariable, TLocalKind.LoopVariable] then
    begin
      RenameInDeclaration(mIndex);
    end
    else if Locals[mIndex].Kind = TLocalKind.Constant then
    begin
      ReplaceToken(NextCode(CalleeTokens, TRoutineBody.TokenAt(CalleeTokens,
        Locals[mIndex].Decl.StartOffset)), NewNames[mIndex]);
    end;
  end;
end;

procedure TMethodInlinerNames.RenameInDeclaration(AIndex: Integer);
var
  mToken: Integer;
begin
  mToken := TRoutineBody.TokenAt(CalleeTokens, Locals[AIndex].Decl.StartOffset);
  while (mToken <= High(CalleeTokens)) and (CalleeTokens[mToken].Offset < Locals[AIndex].Decl.EndOffset) and
    not EndsDeclNames(CalleeTokens[mToken]) do
  begin
    if (CalleeTokens[mToken].Kind = TPascalTokenKind.Identifier) and
      SameText(CalleeTokens[mToken].Text, Locals[AIndex].Name) then
    begin
      ReplaceToken(mToken, NewNames[AIndex]);
    end;
    Inc(mToken);
  end;
end;

procedure TMethodInlinerNames.ReplaceToken(AIndex: Integer; const AText: string);
begin
  Replace(CalleeTokens[AIndex].Offset, CalleeTokens[AIndex].Offset + Length(CalleeTokens[AIndex].Text), AText);
end;

/// <summary>Ergebnis: Ohne einfache Form trägt eine Variable NameResult das Ergebnis.</summary>
procedure TMethodInlinerNames.RenameResult;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  ResultName := '';
  if not IsFunction or (SimpleExpression <> nil) then
  begin
    Exit;
  end;
  ResultName := Unique(ShortName + cInlineResultSuffix);
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.Identifier, mNodes);
    for mNode in mNodes do
    begin
      if SameText(mNode.Name, 'Result') then
      begin
        Replace(mNode.StartOffset, mNode.EndOffset, ResultName);
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

end.
