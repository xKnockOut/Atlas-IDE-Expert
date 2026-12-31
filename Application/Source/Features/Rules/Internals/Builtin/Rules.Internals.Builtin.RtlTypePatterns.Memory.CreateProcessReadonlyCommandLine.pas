/// <summary>Regel createprocess-readonly-commandline: CreateProcess mit einer Kommandozeile, die nicht beschreibbar
/// ist.</summary>
/// <remarks>
/// CreateProcess(W) bzw. CreateProcessAsUser(W) mit PChar(…) als Befehlszeile, die auf schreibgeschützten Speicher
/// zeigen kann (#955): Literal oder Konstante, Verkettung aus genau einem Literal und einem Wert (ist er leer, bleibt
/// das Literal), eine Variable mit einer solchen letzten Zuweisung ohne UniqueString danach, ein String-Parameter
/// (mittlere Konfidenz). CreateProcessW schreibt in den Puffer. Korrektur: lokale Kopie mit UniqueString bzw.
/// UniqueString(Variable) vor der Anweisung.
/// Gehört zu Rules.Internals.Builtin.RtlTypePatterns; angemeldet wird sie dort in RegisterRtlTypePatternRules.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory.CreateProcessReadonlyCommandLine;

interface

uses
  Rules.Contract;

type
  TCreateProcessReadonlyCommandLineRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Stelle der Befehlszeile (ab 0) bei CreateProcess, CreateProcessW, CreateProcessAsUser(W); -1 sonst.
    /// </summary>
    class function CommandLineIndex(const AName: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  TCommandLineKind = (None, Constant, Concatenation, Variable, Parameter);

{$SCOPEDENUMS OFF}

{ TCreateProcessReadonlyCommandLineRule }
function TCreateProcessReadonlyCommandLineRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('createprocess-readonly-commandline', TRuleSeverity.Error,
    cTexts[TRtlTypePatternsMemoryText.CreateProcessTitle].Text);
end;

type
  /// <summary>Ein Lauf von TCreateProcessReadonlyCommandLineRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TCreateProcessReadonlyCommandLineScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTypes: TDeclaredTypes;
    FLocal: TUnitIndex;
    FLineBreak: string;
    function Text(ANode: TSyntaxNode): string;
    function IsStringLiteral(ANode: TSyntaxNode): Boolean;
    function IsUnicodeString(const AType: string): Boolean;
    function IsConstant(ANode: TSyntaxNode): Boolean;
    function IsReadonly(ANode: TSyntaxNode): Boolean;
    procedure Operands(ANode: TSyntaxNode; var AList: TArray<TSyntaxNode>);
    function IsLiteralConcatenation(ANode: TSyntaxNode): Boolean;
    function Classify(ANode: TSyntaxNode): TCommandLineKind;
    function FindParameter(ARoutine: TSyntaxNode; const AName: string): TSyntaxNode;
    procedure Assignments(ANode: TSyntaxNode; const AName: string; AOffset: Integer; var ALast: TSyntaxNode;
      var AUnique: Integer);
    function ClassifyIdentifier(ARoutine, ANode: TSyntaxNode; AOffset: Integer): TCommandLineKind;
    function StatementOf(ANode: TSyntaxNode): TSyntaxNode;
    function Fixes(ARoutine, AValue: TSyntaxNode; AKind: TCommandLineKind): TArray<TRuleFix>;
    procedure CheckCall(ACall: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TCreateProcessReadonlyCommandLineScan }
constructor TCreateProcessReadonlyCommandLineScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TCreateProcessReadonlyCommandLineScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

function TCreateProcessReadonlyCommandLineScan.IsStringLiteral(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Literal) and (ANode.Name <> '') and CharInSet(ANode.Name[1], ['''', '#']);
end;

function TCreateProcessReadonlyCommandLineScan.IsUnicodeString(const AType: string): Boolean;
begin
  Result := MatchText(Trim(AType), ['string', 'UnicodeString', 'System.string', 'System.UnicodeString']);
end;

// Konstante (auch typisierte) aus Datei oder Index; eine gleichnamige Variable der Datei verdeckt sie.
function TCreateProcessReadonlyCommandLineScan.IsConstant(ANode: TSyntaxNode): Boolean;
var
  mSymbol: TIndexSymbol;
  mLocation: TSymbolLocation;
begin
  for mSymbol in FLocal.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Constant) and SameText(mSymbol.Name, ANode.Name) then
    begin
      Exit(True);
    end;
  end;
  if FTypes.DeclaredType(ANode.Name, ANode.StartPos) <> '' then
  begin
    Exit(False);
  end;
  if FContext.Index <> nil then
  begin
    for mLocation in FContext.Index.FindSymbols(ANode.Name) do
    begin
      if mLocation.Symbol.Kind = TIndexSymbolKind.Constant then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

// Literal oder Konstante: zeigt auf schreibgeschützten Speicher (Referenzzähler -1).
function TCreateProcessReadonlyCommandLineScan.IsReadonly(ANode: TSyntaxNode): Boolean;
begin
  while (ANode.Kind = TSyntaxKind.ParenExpr) and (ANode.ChildCount = 1) do
  begin
    ANode := ANode[0];
  end;
  Result := IsStringLiteral(ANode) or ((ANode.Kind = TSyntaxKind.Identifier) and IsConstant(ANode));
end;

procedure TCreateProcessReadonlyCommandLineScan.Operands(ANode: TSyntaxNode; var AList: TArray<TSyntaxNode>);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): die Glieder der Verkettung von links nach rechts.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.Name = '+') and (mNode.ChildCount = 2) then
      begin
        mPending.Push(mNode[1]);
        mPending.Push(mNode[0]);
      end
      else
      begin
        AList := AList + [mNode];
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// 'notepad.exe ' + Datei: Ist Datei leer, liefert die Verkettung das Literal selbst zurück.
function TCreateProcessReadonlyCommandLineScan.IsLiteralConcatenation(ANode: TSyntaxNode): Boolean;
var
  mList: TArray<TSyntaxNode>;
begin
  mList := nil;
  Operands(ANode, mList);
  Result := (Length(mList) = 2) and (IsReadonly(mList[0]) <> IsReadonly(mList[1]));
end;

function TCreateProcessReadonlyCommandLineScan.Classify(ANode: TSyntaxNode): TCommandLineKind;
begin
  if IsReadonly(ANode) then
  begin
    Result := TCommandLineKind.Constant;
  end
  else if (ANode.Kind = TSyntaxKind.BinaryExpr) and IsLiteralConcatenation(ANode) then
  begin
    Result := TCommandLineKind.Concatenation;
  end
  else
  begin
    Result := TCommandLineKind.None;
  end;
end;

// Parameter AName der Routine (Name, Modifizierer)?
function TCreateProcessReadonlyCommandLineScan.FindParameter(ARoutine: TSyntaxNode; const AName: string): TSyntaxNode;
var
  mHeader, mParams: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  mParams := mHeader.FindChild(TSyntaxKind.Parameters);
  if mParams = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParams.ChildCount - 1 do
  begin
    for mName in SplitString(mParams[mIndex].Name, ',') do
    begin
      if SameText(Trim(mName), AName) then
      begin
        Exit(mParams[mIndex]);
      end;
    end;
  end;
end;

// Letzte Zuweisung an AName vor AOffset in ANode (Baumreihenfolge) und UniqueString(AName) danach.
procedure TCreateProcessReadonlyCommandLineScan.Assignments(ANode: TSyntaxNode; const AName: string; AOffset: Integer;
  var ALast: TSyntaxNode;
  var AUnique: Integer);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Baumreihenfolge wie die frühere Rekursion (die letzte Zuweisung
  // zählt).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.StartOffset >= AOffset then
      begin
        Continue;
      end;
      if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount = 2) and
        (mNode[0].Kind = TSyntaxKind.Identifier) and SameText(mNode[0].Name, AName) then
      begin
        ALast := mNode;
      end;
      if (mNode.Kind = TSyntaxKind.Call) and SameText(mNode.Name, 'UniqueString') and (mNode.ChildCount = 2) and
        (mNode[1].Kind = TSyntaxKind.Identifier) and SameText(mNode[1].Name, AName) then
      begin
        AUnique := mNode.StartOffset;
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

function TCreateProcessReadonlyCommandLineScan.ClassifyIdentifier(ARoutine, ANode: TSyntaxNode;
  AOffset: Integer): TCommandLineKind;
var
  mLast: TSyntaxNode;
  mUnique: Integer;
begin
  Result := TCommandLineKind.None;
  if not IsUnicodeString(FTypes.DeclaredType(ANode.Name, ANode.StartPos)) then
  begin
    Exit;
  end;
  mLast := nil;
  mUnique := -1;
  Assignments(ARoutine, ANode.Name, AOffset, mLast, mUnique);
  if mLast <> nil then
  begin
    if (mUnique < mLast.StartOffset) and (Classify(mLast[1]) <> TCommandLineKind.None) then
    begin
      Result := TCommandLineKind.Variable;
    end;
  end
  else if (mUnique < 0) and (FindParameter(ARoutine, ANode.Name) <> nil) then
  begin
    Result := TCommandLineKind.Parameter;
  end;
end;

// Anweisung in einer Anweisungsliste, vor der die Korrektur einfügen darf; nil in Schleifenbedingungen.
function TCreateProcessReadonlyCommandLineScan.StatementOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode.Parent;
  while (Result <> nil) and not (TRoutineBody.IsStatement(Result) and TRoutineBody.InList(Result)) do
  begin
    if Result.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
      TSyntaxKind.ForInStatement, TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod] then
    begin
      Exit(nil);
    end;
    Result := Result.Parent;
  end;
  if (Result <> nil) and (Result.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement,
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) then
  begin
    Result := nil;
  end;
end;

function TCreateProcessReadonlyCommandLineScan.Fixes(ARoutine, AValue: TSyntaxNode;
  AKind: TCommandLineKind): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mName, mIndent: string;
begin
  Result := nil;
  mStatement := StatementOf(AValue);
  if mStatement = nil then
  begin
    Exit;
  end;
  if AKind = TCommandLineKind.Variable then
  begin
    Result := [TRuleFix.Create(cTexts[TRtlTypePatternsMemoryText.CallUniqueString].Fmt([AValue.Name]),
      [TRoutineBody.InsertBefore(FContext.Text, mStatement, 'UniqueString(' + AValue.Name + ');')])];
    Exit;
  end;
  mName := TRoutineBody.UniqueName(FContext.Tree.Tokens, FContext.NewNames.Local('Befehl'));
  mIndent := TTextLines.IndentOf(FContext.Text, mStatement.StartPos.Line);
  Result := [TRuleFix.Create(cTexts[TRtlTypePatternsMemoryText.CopyCommandLine].Text,
    [TRoutineBody.AddVariable(FContext.Text, ARoutine, mName, 'string', FContext.Formatting),
    TRoutineBody.InsertBefore(FContext.Text, mStatement, mName + ' := ' + Text(AValue) + ';' + FLineBreak + mIndent +
    'UniqueString(' + mName + ');'),
    TTextEdit.Create(TTextRange.Create(AValue.StartPos, AValue.EndPos), mName)])];
end;

procedure TCreateProcessReadonlyCommandLineScan.CheckCall(ACall: TSyntaxNode);
var
  mIndex: Integer;
  mArgument, mValue, mRoutine: TSyntaxNode;
  mKind: TCommandLineKind;
  mMessage: string;
  mConfidence: TRuleConfidence;
begin
  mIndex := TCreateProcessReadonlyCommandLineRule.CommandLineIndex(ACall.Name);
  if (mIndex < 0) or (ACall.ChildCount <= mIndex + 1) then
  begin
    Exit;
  end;
  mArgument := ACall[mIndex + 1];
  if (mArgument.Kind <> TSyntaxKind.Call) or not MatchText(mArgument.Name, ['PChar', 'PWideChar']) or
    (mArgument.ChildCount <> 2) then
  begin
    Exit;
  end;
  mValue := mArgument[1];
  mRoutine := TRoutineBody.RoutineAt(FContext.Tree, ACall.StartOffset);
  mKind := Classify(mValue);
  if (mKind = TCommandLineKind.None) and (mValue.Kind = TSyntaxKind.Identifier) and (mRoutine <> nil) then
  begin
    mKind := ClassifyIdentifier(mRoutine, mValue, ACall.StartOffset);
  end;
  mConfidence := TRuleConfidence.High;
  case mKind of
    TCommandLineKind.Constant:
      mMessage := cTexts[TRtlTypePatternsMemoryText.ConstantCommandLine].Fmt([ACall.Name]);
    TCommandLineKind.Concatenation:
      mMessage := cTexts[TRtlTypePatternsMemoryText.ConcatCommandLine].Fmt([ACall.Name]);
    TCommandLineKind.Variable:
      mMessage := cTexts[TRtlTypePatternsMemoryText.MayBeConstant].Fmt([ACall.Name, mValue.Name]);
    TCommandLineKind.Parameter:
      begin
        mMessage := cTexts[TRtlTypePatternsMemoryText.ParamConstant].Fmt([ACall.Name, mValue.Name]);
        mConfidence := TRuleConfidence.Medium;
      end;
  else
    Exit;
  end;
  if mRoutine = nil then
  begin
    FReport.Add(TTextRange.Create(mValue.StartPos, mValue.EndPos), mMessage, mConfidence);
  end
  else
  begin
    FReport.Add(TTextRange.Create(mValue.StartPos, mValue.EndPos), mMessage, mConfidence,
      Fixes(mRoutine, mValue, mKind));
  end;
end;

procedure TCreateProcessReadonlyCommandLineScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.Call then
      begin
        CheckCall(mNode);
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

procedure TCreateProcessReadonlyCommandLineScan.Run;
var
  mCache: IRuleDerivedCache;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not ContainsText(FContext.Text, 'CreateProcess') then
  begin
    Exit;
  end;
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  mCache := TRuleDerived.Open(FContext);
  FLocal := TRuleDerived.UnitIndex(mCache, FContext);
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  try
    Visit(FContext.Tree.Root);
  finally
    FTypes.Free;
  end;
end;

procedure TCreateProcessReadonlyCommandLineRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCreateProcessReadonlyCommandLineScan;
begin
  mScan := TCreateProcessReadonlyCommandLineScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TCreateProcessReadonlyCommandLineRule.CommandLineIndex(const AName: string): Integer;
begin
  // CreateProcessA kopiert die Befehlszeile selbst in einen Puffer; nur die Unicode-Fassung schreibt hinein.
  if MatchText(AName, ['CreateProcess', 'CreateProcessW']) then
  begin
    Result := 1;
  end
  else if MatchText(AName, ['CreateProcessAsUser', 'CreateProcessAsUserW']) then
  begin
    Result := 2;
  end
  else
  begin
    Result := -1;
  end;
end;

end.
