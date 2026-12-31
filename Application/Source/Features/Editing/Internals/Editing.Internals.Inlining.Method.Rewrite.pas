/// <summary>„Methode einbetten“: Umformung von Ablauf, Deklarationen, Rumpf und Aufrufstelle.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Umformung – Ablauf, Deklarationen, Rumpf und Änderungen am Aufruf;
/// Namen in Editing.Internals.Inlining.Method.Names, Argumente in Editing.Internals.Inlining.Method.Arguments
/// (#3096).</remarks>
unit Editing.Internals.Inlining.Method.Rewrite;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.Inlining.Method.Arguments;

type
  /// <summary>Umformung von „Methode einbetten“.</summary>
  TMethodInlinerRewrite = class(TMethodInlinerArguments)
  public
    /// <summary>Formt den Rumpf um und erzeugt die Edits; Grund, wenn es nicht geht, sonst ''.</summary>
    function RewriteIssue: string;
  protected
    /// <summary>Sortiert die Ersetzungen nach Anfang (bei Gleichstand nach Ende).</summary>
    procedure SortReplacements;
    procedure DeclareLocals;
    /// <summary>Deklariert AName vom Typ AType als Inline-Variable oder im var-Abschnitt der aufrufenden
    /// Routine.</summary>
    procedure DeclareVariable(const AName, AType: string);
    procedure AddBody;
    /// <summary>Übernimmt die Anweisung ANode; das letzte Exit wird zur Zuweisung an Result.</summary>
    procedure AddStatement(ANode: TSyntaxNode);
    /// <summary>Formt das Exit an Statements[AIndex] in ein if um, das den Rest umschließt.</summary>
    procedure AddGuard(AIndex: Integer);
    /// <summary>if mit ACondition, das Result setzt, sonst den Rest ARest ausführt.</summary>
    function GuardWithValue(const ACondition: string; const ARest: TArray<string>): string;
    function PositiveCondition(const ACondition: string): string;
    /// <summary>begin-end-Block mit den Zeilen ALines.</summary>
    function BlockOf(const ALines: TArray<string>): string;
    procedure AddCallEdits;
    /// <summary>Anweisungen des Rumpfs mit AIndent eingerückt; als Block, wenn die Stelle nur eine Anweisung erlaubt;
    /// '' ohne.</summary>
    function StatementText(const AIndent: string): string;
    /// <summary>Edits für einen Aufruf in einem Ausdruck: Anweisungen davor, Ausdruck bzw. Result-Name an der
    /// Stelle.</summary>
    procedure AddExpressionEdits(const AIndent: string);
    /// <summary>Edits für neue var- und const-Einträge der aufrufenden Routine.</summary>
    procedure AddSectionEdits;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  Atlas.Common.Documents.Contract,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.RoutineBody,
  Editing.Internals.Inlining.Syntax,
  Editing.Internals.Inlining.Method.State;

{ TMethodInlinerRewrite }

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
