unit Editing.Inlining.Method.Rewrite;

// „Methode einbetten“ (#103, Teil A): Umformung – Namen umbenennen, Argumente einsetzen, Rumpf und
// Deklarationen an den Aufruf schreiben (#3096: aus Editing.Inlining.Method gelöst).

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Inlining.Types,
  Editing.Inlining.Method.Checks;

type
  /// <summary>Umformung von „Methode einbetten“.</summary>
  TMethodInlinerRewrite = class(TMethodInlinerChecks)
  public
    function RewriteIssue: string;
    procedure CollectTaken;
    procedure CollectOwnIdentifiers(AList: TList<TSyntaxNode>);
    function LocalIndexOf(ANode: TSyntaxNode): Integer;
    function ConstantIndex(const AName: string): Integer;
    function ForeignNamesIssue: string;
    function ForeignNameIssue(ANode: TSyntaxNode): string;
    procedure NoteParameterWrite(ANode: TSyntaxNode; AIndex: Integer);
    function OutsideNameIssue(ANode: TSyntaxNode): string;
    function MeaningIssue(ANode: TSyntaxNode; const AFound: TInlineMeaning): string;
    function MemberIssue(ANode: TSyntaxNode; const AFound, AAtCall: TInlineMeaning): string;
    function Visible(const AMeaning: TInlineMeaning): Boolean;
    procedure NoteMutations;
    function SameType(ATypeNode: TSyntaxNode): Boolean;
    function TypesIssue: string;
    procedure RenameLocals;
    procedure RenameDeclarations;
    procedure RenameInDeclaration(AIndex: Integer);
    procedure ReplaceToken(AIndex: Integer; const AText: string);
    function ArgumentsIssue: string;
    procedure CollectArgumentNames;
    function ArgumentIssue(AIndex: Integer): string;
    function ArgumentOf(AIndex: Integer; out AArgument: TSyntaxNode; out AText: string): string;
    function DefaultValueIssue(AIndex: Integer): string;
    function ParameterOccurrences(const AName: string): TArray<TSyntaxNode>;
    function ReferenceArgumentIssue(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
      const AOccurrences: TArray<TSyntaxNode>): string;
    function CanSubstitute(AIndex: Integer; AArgument: TSyntaxNode; const AOccurrences: TArray<TSyntaxNode>): Boolean;
    procedure UsageOf(const AOccurrences: TArray<TSyntaxNode>; out AWritten, AInLoop: Boolean);
    function IsStable(AIndex: Integer; AArgument: TSyntaxNode): Boolean;
    function UsesUnstableName(AArgument: TSyntaxNode): Boolean;
    function IsUnstableName(ANode: TSyntaxNode): Boolean;
    procedure Substitute(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
      const AOccurrences: TArray<TSyntaxNode>);
    function HelperVariableIssue(AIndex: Integer; const AText: string; const AOccurrences: TArray<TSyntaxNode>): string;
    procedure RenameResult;
    procedure SortReplacements;
    procedure DeclareLocals;
    procedure DeclareVariable(const AName, AType: string);
    procedure AddBody;
    procedure AddStatement(ANode: TSyntaxNode);
    procedure AddGuard(AIndex: Integer);
    function GuardWithValue(const ACondition: string; const ARest: TArray<string>): string;
    function PositiveCondition(const ACondition: string): string;
    function BlockOf(const ALines: TArray<string>): string;
    procedure AddCallEdits;
    function StatementText(const AIndent: string): string;
    procedure AddExpressionEdits(const AIndent: string);
    procedure AddSectionEdits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Editing.Inlining.Syntax,
  Editing.Inlining.Method.State;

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

{ TMethodInlinerRewrite: Umformung }

function TMethodInlinerRewrite.RewriteIssue: string;
begin
  LineBreak := TTextLines.LineBreakOf(Caller.Text);
  IndentUnit := TRoutineBody.IndentUnit(Options.Style);
  Edits := nil;
  CollectTaken;
  Mutates := False;
  Result := ForeignNamesIssue;
  if Result = '' then
  begin
    NoteMutations;
    Result := TypesIssue;
  end;
  if Result = '' then
  begin
    RenameLocals;
    Result := ArgumentsIssue;
  end;
  if Result = '' then
  begin
    RenameResult;
    SortReplacements;
    DeclareLocals;
    AddBody;
    AddCallEdits;
    AddSectionEdits;
  end;
end;

/// <summary>Namen der umgebenden Routine (samt äußeren Routinen) sind vergeben.</summary>
procedure TMethodInlinerRewrite.CollectTaken;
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
procedure TMethodInlinerRewrite.CollectOwnIdentifiers(AList: TList<TSyntaxNode>);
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
function TMethodInlinerRewrite.LocalIndexOf(ANode: TSyntaxNode): Integer;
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

function TMethodInlinerRewrite.ConstantIndex(const AName: string): Integer;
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
function TMethodInlinerRewrite.ForeignNamesIssue: string;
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

function TMethodInlinerRewrite.ForeignNameIssue(ANode: TSyntaxNode): string;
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

procedure TMethodInlinerRewrite.NoteParameterWrite(ANode: TSyntaxNode; AIndex: Integer);
begin
  if (Locals[AIndex].Kind = TLocalKind.Parameter) and
    (Locals[AIndex].Decl.Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam]) and
    (TRoutineLocals.AccessOf(ANode, CalleeFlow) <> TLocalAccess.Read) then
  begin
    Mutates := True;
  end;
end;

/// <summary>Name außerhalb der Methode: Self, Mitglied oder Name der Unit.</summary>
function TMethodInlinerRewrite.OutsideNameIssue(ANode: TSyntaxNode): string;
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

function TMethodInlinerRewrite.MeaningIssue(ANode: TSyntaxNode; const AFound: TInlineMeaning): string;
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

function TMethodInlinerRewrite.MemberIssue(ANode: TSyntaxNode; const AFound, AAtCall: TInlineMeaning): string;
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

function TMethodInlinerRewrite.Visible(const AMeaning: TInlineMeaning): Boolean;
begin
  // Private Mitglieder nur in der eigenen Klasse, auch wenn Delphi sie in der ganzen Unit zuließe.
  case AMeaning.Visibility of
    TInlineVisibility.StrictPrivate, TInlineVisibility.StrictProtected, TInlineVisibility.Private:
      Result := SameText(CallerClass, AMeaning.Container) and SameText(Caller.FileName, Callee.FileName);
    TInlineVisibility.Protected:
      Result := SameText(Caller.FileName, Callee.FileName);
  else
    Result := True;
  end;
end;

/// <summary>Aufrufe mit Seiteneffekten und Zuweisungen an mehr als einen Namen ändern Speicher.</summary>
procedure TMethodInlinerRewrite.NoteMutations;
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
function TMethodInlinerRewrite.SameType(ATypeNode: TSyntaxNode): Boolean;
begin
  Result := (ATypeNode = nil) or not Assigned(Options.Lookup) or
    (ForeignType(ATypeNode, Options.Lookup, Callee, Caller, Call.NameOffset) = nil);
end;

/// <summary>Typen der neuen Deklarationen.</summary>
function TMethodInlinerRewrite.TypesIssue: string;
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
procedure TMethodInlinerRewrite.RenameLocals;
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
procedure TMethodInlinerRewrite.RenameDeclarations;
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

procedure TMethodInlinerRewrite.RenameInDeclaration(AIndex: Integer);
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

procedure TMethodInlinerRewrite.ReplaceToken(AIndex: Integer; const AText: string);
begin
  Replace(CalleeTokens[AIndex].Offset, CalleeTokens[AIndex].Offset + Length(CalleeTokens[AIndex].Text), AText);
end;

/// <summary>Parameter: Argument direkt, sonst Hilfsvariable.</summary>
function TMethodInlinerRewrite.ArgumentsIssue: string;
var
  mIndex: Integer;
begin
  Lines := nil;
  VarEntries := nil;
  ConstEntries := nil;
  SetLength(ParameterText, Length(Parameters));
  CollectArgumentNames;
  Result := '';
  mIndex := 0;
  while (Result = '') and (mIndex <= High(Parameters)) do
  begin
    Result := ArgumentIssue(mIndex);
    Inc(mIndex);
  end;
end;

procedure TMethodInlinerRewrite.CollectArgumentNames;
var
  mIndex: Integer;
begin
  ArgumentNames := nil;
  for mIndex := 0 to High(Parameters) do
  begin
    if (Parameters[mIndex].Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam]) and
      (mIndex <= High(Call.Arguments)) and TInlineSyntax.IsSimpleChain(Call.Arguments[mIndex]) then
    begin
      ArgumentNames := ArgumentNames + [TInlineSyntax.ChainNames(Call.Arguments[mIndex])[0]];
    end;
  end;
end;

function TMethodInlinerRewrite.ArgumentIssue(AIndex: Integer): string;
var
  mArgument: TSyntaxNode;
  mText: string;
  mOccurrences: TArray<TSyntaxNode>;
begin
  Result := ArgumentOf(AIndex, mArgument, mText);
  if Result <> '' then
  begin
    Exit;
  end;
  mOccurrences := ParameterOccurrences(Parameters[AIndex].Name);
  if Parameters[AIndex].Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam] then
  begin
    Result := ReferenceArgumentIssue(AIndex, mArgument, mText, mOccurrences);
  end
  else if CanSubstitute(AIndex, mArgument, mOccurrences) then
  begin
    Substitute(AIndex, mArgument, mText, mOccurrences);
  end
  else
  begin
    Result := HelperVariableIssue(AIndex, mText, mOccurrences);
  end;
end;

/// <summary>Argument am Aufruf oder Vorgabewert des Parameters AIndex mit seinem Text.</summary>
function TMethodInlinerRewrite.ArgumentOf(AIndex: Integer; out AArgument: TSyntaxNode; out AText: string): string;
begin
  Result := '';
  if AIndex <= High(Call.Arguments) then
  begin
    AArgument := Call.Arguments[AIndex];
    AText := TTextLines.NormalizeLineBreaks(TRoutineBody.TextOf(Caller.Text, AArgument), LineBreak);
  end
  else
  begin
    AArgument := Parameters[AIndex].DefaultValue;
    AText := TRoutineBody.TextOf(Callee.Text, AArgument);
    Result := DefaultValueIssue(AIndex);
  end;
end;

/// <summary>Vorgabewert: seine Namen müssen am Aufruf dasselbe bedeuten.</summary>
function TMethodInlinerRewrite.DefaultValueIssue(AIndex: Integer): string;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mFound, mAtCall: TInlineMeaning;
begin
  Result := '';
  if not Assigned(Options.Lookup) then
  begin
    Exit;
  end;
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(Parameters[AIndex].DefaultValue, TSyntaxKind.Identifier, mNodes);
    for mNode in mNodes do
    begin
      mFound := TInlineSyntax.Meaning(Options.Lookup, Callee, [mNode.Name], mNode.StartOffset);
      mAtCall := TInlineSyntax.Meaning(Options.Lookup, Caller, [mNode.Name], Call.NameOffset);
      if (Result = '') and (not mFound.Found or not mAtCall.Found or (mFound.Key <> mAtCall.Key)) then
      begin
        Result := cTexts[TInliningMethodText.TheDefaultValueOfMeans].Fmt([Parameters[AIndex].Name]);
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

/// <summary>Stellen im Rumpf, an denen der Parameter AName steht.</summary>
function TMethodInlinerRewrite.ParameterOccurrences(const AName: string): TArray<TSyntaxNode>;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mLocal: Integer;
begin
  Result := nil;
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.Identifier, mNodes);
    for mNode in mNodes do
    begin
      mLocal := TRoutineLocals.IndexOf(Locals, mNode.Name, mNode.StartOffset);
      if SameText(mNode.Name, AName) and (mLocal >= 0) and (Locals[mLocal].Kind = TLocalKind.Parameter) then
      begin
        Result := Result + [mNode];
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

/// <summary>var- und out-Parameter: Das Argument muss eine einfache Variable sein und ersetzt den Namen.</summary>
function TMethodInlinerRewrite.ReferenceArgumentIssue(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
  const AOccurrences: TArray<TSyntaxNode>): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  if (AIndex > High(Call.Arguments)) or not TRoutineBody.IsVariableChain(AArgument) or
    TRoutineLocals.HasKind(AArgument, TSyntaxKind.Call) then
  begin
    Exit(cTexts[TInliningMethodText.TheArgumentForIsNot].Fmt([Parameters[AIndex].Name]));
  end;
  ParameterText[AIndex] := AText;
  for mNode in AOccurrences do
  begin
    Replace(mNode.StartOffset, mNode.EndOffset, AText);
  end;
end;

/// <summary>Darf das Argument direkt für den Parameter stehen?</summary>
function TMethodInlinerRewrite.CanSubstitute(AIndex: Integer; AArgument: TSyntaxNode;
  const AOccurrences: TArray<TSyntaxNode>): Boolean;
var
  mWritten, mInLoop, mSimple: Boolean;
begin
  UsageOf(AOccurrences, mWritten, mInLoop);
  if Parameters[AIndex].Modifier in [TParameterModifier.ConstParam, TParameterModifier.ConstRefParam] then
  begin
    mWritten := False;
  end;
  mSimple := AArgument.Kind in [TSyntaxKind.Identifier, TSyntaxKind.Literal, TSyntaxKind.MemberAccess,
    TSyntaxKind.ParenExpr];
  Result := not mWritten and IsStable(AIndex, AArgument) and (mSimple or
    ((Length(AOccurrences) <= 1) and not mInLoop));
end;

procedure TMethodInlinerRewrite.UsageOf(const AOccurrences: TArray<TSyntaxNode>; out AWritten, AInLoop: Boolean);
var
  mNode: TSyntaxNode;
begin
  AWritten := False;
  AInLoop := False;
  for mNode in AOccurrences do
  begin
    if TRoutineLocals.AccessOf(mNode, CalleeFlow) <> TLocalAccess.Read then
    begin
      AWritten := True;
    end;
    if TInlineSyntax.InLoopWithout(mNode, CalleeBody, CalleeBody) then
    begin
      AInLoop := True;
    end;
  end;
end;

/// <summary>Stabil: Das Argument ändert sich während des Rumpfs nicht.</summary>
function TMethodInlinerRewrite.IsStable(AIndex: Integer; AArgument: TSyntaxNode): Boolean;
var
  mPure: Boolean;
begin
  if AIndex <= High(Call.Arguments) then
  begin
    mPure := not TInlineSyntax.HasSideEffects(AArgument, Caller, Options.Lookup);
  end
  else
  begin
    mPure := not TInlineSyntax.HasSideEffects(AArgument, Callee, Options.Lookup);
  end;
  Result := mPure and ((AArgument.Kind = TSyntaxKind.Literal) or not Mutates);
  if mPure and not Result and (AIndex <= High(Call.Arguments)) then
  begin
    Result := not UsesUnstableName(AArgument) and not TRoutineLocals.HasKind(AArgument, TSyntaxKind.Dereference) and
      not TRoutineLocals.HasKind(AArgument, TSyntaxKind.MemberAccess) and
      not TRoutineLocals.HasKind(AArgument, TSyntaxKind.IndexAccess);
  end;
end;

function TMethodInlinerRewrite.UsesUnstableName(AArgument: TSyntaxNode): Boolean;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := False;
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(AArgument, TSyntaxKind.Identifier, mNodes);
    for mNode in mNodes do
    begin
      if IsUnstableName(mNode) then
      begin
        Result := True;
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

/// <summary>Name, den der Rumpf ändern kann: kein lokaler Name am Aufruf und keine Konstante, oder Argument eines
/// var- bzw. out-Parameters.</summary>
function TMethodInlinerRewrite.IsUnstableName(ANode: TSyntaxNode): Boolean;
begin
  Result := (not TInlineSyntax.IsCallee(ANode) and (TRoutineLocals.IndexOf(CallerLocals, ANode.Name,
    ANode.StartOffset) < 0) and not MatchText(ANode.Name, cConstantNames)) or
    (IndexText(ANode.Name, ArgumentNames) >= 0);
end;

procedure TMethodInlinerRewrite.Substitute(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
  const AOccurrences: TArray<TSyntaxNode>);
var
  mNode: TSyntaxNode;
begin
  ParameterText[AIndex] := AText;
  for mNode in AOccurrences do
  begin
    Replace(mNode.StartOffset, mNode.EndOffset, TInlineSyntax.Parenthesized(AText, AArgument, mNode));
  end;
end;

function TMethodInlinerRewrite.HelperVariableIssue(AIndex: Integer; const AText: string;
  const AOccurrences: TArray<TSyntaxNode>): string;
var
  mParameter: TParameterInfo;
  mNode: TSyntaxNode;
begin
  mParameter := Parameters[AIndex];
  if mParameter.TypeText = '' then
  begin
    Exit(cTexts[TInliningMethodText.UntypedParameter].Text + mParameter.Name);
  end;
  if not SameType(mParameter.TypeNode) then
  begin
    Exit(cTexts[TInliningMethodText.TheTypeOfMeansSomething].Fmt([mParameter.Name]));
  end;
  Result := '';
  ParameterText[AIndex] := Unique(mParameter.Name);
  for mNode in AOccurrences do
  begin
    Replace(mNode.StartOffset, mNode.EndOffset, ParameterText[AIndex]);
  end;
  if Options.InlineVar then
  begin
    Lines := Lines + ['var ' + ParameterText[AIndex] + ': ' + mParameter.TypeText + ' := ' + AText];
  end
  else
  begin
    VarEntries := VarEntries + [ParameterText[AIndex] + ': ' + mParameter.TypeText + ';'];
    Lines := Lines + [ParameterText[AIndex] + ' := ' + AText];
  end;
end;

/// <summary>Ergebnis: Ohne einfache Form trägt eine Variable NameResult das Ergebnis.</summary>
procedure TMethodInlinerRewrite.RenameResult;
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

procedure TMethodInlinerRewrite.SortReplacements;
begin
  Replacements.Sort(TComparer<TReplacement>.Construct(
    function(const A, B: TReplacement): Integer
    begin
      Result := A.Start - B.Start;
      if Result = 0 then
      begin
        Result := A.Finish - B.Finish;
      end;
    end));
end;

/// <summary>Lokale Variablen und Konstanten der Methode, dazu die Ergebnisvariable.</summary>
procedure TMethodInlinerRewrite.DeclareLocals;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Locals) do
  begin
    case Locals[mIndex].Kind of
      TLocalKind.Variable:
        DeclareVariable(NewNames[mIndex], RenderNode(Locals[mIndex].Decl[0]));
      TLocalKind.Constant:
        ConstEntries := ConstEntries + [RenderNode(Locals[mIndex].Decl)];
    end;
  end;
  if ResultName <> '' then
  begin
    DeclareVariable(ResultName, ResultType);
  end;
end;

procedure TMethodInlinerRewrite.DeclareVariable(const AName, AType: string);
begin
  if Options.InlineVar then
  begin
    Lines := Lines + ['var ' + AName + ': ' + AType];
  end
  else
  begin
    VarEntries := VarEntries + [AName + ': ' + AType + ';'];
  end;
end;

/// <summary>Anweisungen des Rumpfs; ab dem "if … then Exit" ein if mit dem Rest.</summary>
procedure TMethodInlinerRewrite.AddBody;
var
  mIndex: Integer;
begin
  if SimpleExpression <> nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Statements) do
  begin
    if (ExitMode = TExitMode.GuardExit) and (mIndex = GuardIndex) then
    begin
      AddGuard(mIndex);
      Break;
    end;
    AddStatement(Statements[mIndex]);
  end;
end;

procedure TMethodInlinerRewrite.AddStatement(ANode: TSyntaxNode);
begin
  if (ExitMode <> TExitMode.LastExit) or (ANode <> ExitStatement) then
  begin
    Lines := Lines + [Normalized(ANode)];
  end
  else if (ExitValue <> nil) and (ResultName <> '') then
  begin
    Lines := Lines + [ResultName + ' := ' + RenderNode(ExitValue)];
  end;
end;

procedure TMethodInlinerRewrite.AddGuard(AIndex: Integer);
var
  mRest: TArray<string>;
  mInner: Integer;
  mCondition: string;
begin
  mRest := nil;
  for mInner := AIndex + 1 to High(Statements) do
  begin
    mRest := mRest + [Normalized(Statements[mInner])];
  end;
  mCondition := RenderNode(Guard[0]);
  if (ExitValue <> nil) and (ResultName <> '') then
  begin
    Lines := Lines + [GuardWithValue(mCondition, mRest)];
  end
  else if mRest <> nil then
  begin
    Lines := Lines + ['if ' + PositiveCondition(mCondition) + ' then' + LineBreak + BlockOf(mRest)];
  end
  else if TInlineSyntax.HasSideEffects(Guard[0], Callee, Options.Lookup) then
  begin
    Lines := Lines + ['if ' + mCondition + ' then' + LineBreak + 'begin' + LineBreak + 'end'];
  end;
end;

function TMethodInlinerRewrite.GuardWithValue(const ACondition: string; const ARest: TArray<string>): string;
begin
  Result := 'if ' + ACondition + ' then' + LineBreak + IndentUnit + ResultName + ' := ' + RenderNode(ExitValue);
  if ARest <> nil then
  begin
    Result := Result + LineBreak + 'else' + LineBreak + BlockOf(ARest);
  end;
end;

/// <summary>Bedingung, unter der der Rest läuft: die verneinte Bedingung des Exit.</summary>
function TMethodInlinerRewrite.PositiveCondition(const ACondition: string): string;
begin
  if (Guard[0].Kind = TSyntaxKind.UnaryExpr) and SameText(Guard[0].Name, 'not') then
  begin
    Result := RenderNode(Guard[0][0]);
  end
  else
  begin
    Result := TInlineSyntax.Negated(ACondition, Guard[0]);
  end;
end;

function TMethodInlinerRewrite.BlockOf(const ALines: TArray<string>): string;
begin
  Result := 'begin' + LineBreak + TInlineSyntax.JoinStatements(ALines, IndentUnit, LineBreak, True) + ';' +
    LineBreak + 'end';
end;

/// <summary>Bearbeitungen am Aufruf.</summary>
procedure TMethodInlinerRewrite.AddCallEdits;
var
  mIndent: string;
begin
  mIndent := TTextLines.IndentOf(Caller.Text, Host.StartPos.Line);
  if Call.Statement <> nil then
  begin
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Host.StartPos, Host.EndPos), StatementText(mIndent))];
  end
  else
  begin
    AddExpressionEdits(mIndent);
  end;
end;

function TMethodInlinerRewrite.StatementText(const AIndent: string): string;
begin
  if Lines = nil then
  begin
    Result := '';
  end
  else if TRoutineBody.InList(Host) then
  begin
    Result := TInlineSyntax.JoinStatements(Lines, AIndent, LineBreak, False);
  end
  else
  begin
    Result := 'begin' + LineBreak + TInlineSyntax.JoinStatements(Lines, AIndent + IndentUnit, LineBreak, True) +
      ';' + LineBreak + AIndent + 'end';
  end;
end;

procedure TMethodInlinerRewrite.AddExpressionEdits(const AIndent: string);
var
  mReplacement, mText: string;
begin
  mReplacement := ResultName;
  if SimpleExpression <> nil then
  begin
    mReplacement := TInlineSyntax.Parenthesized(RenderNode(SimpleExpression), SimpleExpression, Call.Node);
  end;
  mText := '';
  if Lines <> nil then
  begin
    mText := TInlineSyntax.JoinStatements(Lines, AIndent, LineBreak, False) + ';' + LineBreak + AIndent;
  end;
  if Call.Node.StartOffset = Host.StartOffset then
  begin
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Call.Node.StartPos, Call.Node.EndPos),
      mText + mReplacement)];
  end
  else
  begin
    if mText <> '' then
    begin
      Edits := Edits + [TTextEdit.Create(TTextRange.Create(Host.StartPos, Host.StartPos), mText)];
    end;
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Call.Node.StartPos, Call.Node.EndPos), mReplacement)];
  end;
end;

procedure TMethodInlinerRewrite.AddSectionEdits;
var
  mChange: TTextEdit;
begin
  if VarEntries <> nil then
  begin
    mChange := TInlineSyntax.SectionEdit(Caller.Text, CallerRoutine, False, VarEntries, Options.Style);
    Edits := Edits + [mChange];
  end;
  if ConstEntries <> nil then
  begin
    mChange := TInlineSyntax.SectionEdit(Caller.Text, CallerRoutine, True, ConstEntries, Options.Style);
    Edits := Edits + [mChange];
  end;
end;

end.
