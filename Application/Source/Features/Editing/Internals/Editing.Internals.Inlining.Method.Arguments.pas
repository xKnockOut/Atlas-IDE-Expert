/// <summary>„Methode einbetten“: Argumente prüfen, einsetzen oder über Hilfsvariablen übergeben.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Argumente – prüfen, einsetzen oder über Hilfsvariablen übergeben
/// (#3096: aus Editing.Internals.Inlining.Method.Rewrite gelöst).</remarks>
unit Editing.Internals.Inlining.Method.Arguments;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.Inlining.Method.Names;

type
  /// <summary>Argumente von „Methode einbetten“: prüfen und für die Parameter einsetzen.</summary>
  TMethodInlinerArguments = class(TMethodInlinerNames)
  protected
    /// <summary>Prüft und setzt alle Argumente ein; Grund oder ''.</summary>
    function ArgumentsIssue: string;
    /// <summary>Merkt sich die ersten Namen der Argumente, die als einfache Kette an var- oder out-Parameter
    /// gehen.</summary>
    procedure CollectArgumentNames;
    /// <summary>Prüft das Argument zum Parameter AIndex und setzt es direkt oder über eine Hilfsvariable ein; Grund
    /// oder ''.</summary>
    function ArgumentIssue(AIndex: Integer): string;
    function ArgumentOf(AIndex: Integer; out AArgument: TSyntaxNode; out AText: string): string;
    function DefaultValueIssue(AIndex: Integer): string;
    function ParameterOccurrences(const AName: string): TArray<TSyntaxNode>;
    function ReferenceArgumentIssue(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
      const AOccurrences: TArray<TSyntaxNode>): string;
    function CanSubstitute(AIndex: Integer; AArgument: TSyntaxNode; const AOccurrences: TArray<TSyntaxNode>): Boolean;
    /// <summary>Ob der Parameter an AOccurrences geschrieben (AWritten) oder in einer Schleife benutzt (AInLoop)
    /// wird.</summary>
    procedure UsageOf(const AOccurrences: TArray<TSyntaxNode>; out AWritten, AInLoop: Boolean);
    function IsStable(AIndex: Integer; AArgument: TSyntaxNode): Boolean;
    /// <summary>True, wenn AArgument einen Namen enthält, dessen Wert sich im eingebetteten Rumpf ändern
    /// kann.</summary>
    function UsesUnstableName(AArgument: TSyntaxNode): Boolean;
    function IsUnstableName(ANode: TSyntaxNode): Boolean;
    /// <summary>Ersetzt die Vorkommen des Parameters AIndex durch AText (geklammert, wo nötig).</summary>
    procedure Substitute(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
      const AOccurrences: TArray<TSyntaxNode>);
    /// <summary>Übergibt das Argument AText über eine Hilfsvariable mit freiem Namen; Grund, wenn der Parameter
    /// untypisiert ist oder sein Typ an der Aufrufstelle etwas anderes bedeutet.</summary>
    function HelperVariableIssue(AIndex: Integer; const AText: string; const AOccurrences: TArray<TSyntaxNode>): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Editing.Internals.Inlining.Syntax,
  Editing.Internals.Inlining.Types,
  Editing.Internals.Inlining.Method.State;

{ TMethodInlinerArguments }

function TMethodInlinerArguments.ArgumentsIssue: string;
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

procedure TMethodInlinerArguments.CollectArgumentNames;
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

function TMethodInlinerArguments.ArgumentIssue(AIndex: Integer): string;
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
function TMethodInlinerArguments.ArgumentOf(AIndex: Integer; out AArgument: TSyntaxNode; out AText: string): string;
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
function TMethodInlinerArguments.DefaultValueIssue(AIndex: Integer): string;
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
function TMethodInlinerArguments.ParameterOccurrences(const AName: string): TArray<TSyntaxNode>;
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
function TMethodInlinerArguments.ReferenceArgumentIssue(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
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
function TMethodInlinerArguments.CanSubstitute(AIndex: Integer; AArgument: TSyntaxNode;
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

procedure TMethodInlinerArguments.UsageOf(const AOccurrences: TArray<TSyntaxNode>; out AWritten, AInLoop: Boolean);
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
function TMethodInlinerArguments.IsStable(AIndex: Integer; AArgument: TSyntaxNode): Boolean;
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

function TMethodInlinerArguments.UsesUnstableName(AArgument: TSyntaxNode): Boolean;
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
function TMethodInlinerArguments.IsUnstableName(ANode: TSyntaxNode): Boolean;
begin
  Result := (not TInlineSyntax.IsCallee(ANode) and (TRoutineLocals.IndexOf(CallerLocals, ANode.Name,
    ANode.StartOffset) < 0) and not MatchText(ANode.Name, cConstantNames)) or
    (IndexText(ANode.Name, ArgumentNames) >= 0);
end;

procedure TMethodInlinerArguments.Substitute(AIndex: Integer; AArgument: TSyntaxNode; const AText: string;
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

function TMethodInlinerArguments.HelperVariableIssue(AIndex: Integer; const AText: string;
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
end.
