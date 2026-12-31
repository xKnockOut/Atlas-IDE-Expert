/// <summary>Regel pchar-of-temporary: PChar auf einen temporären String.</summary>
/// <remarks>
/// PChar(S + '.bak'), PChar(IntToStr(N)) … in einer Variablen, einem Feld oder Result gemerkt bzw. an PostMessage
/// übergeben (#923): Der temporäre String ist nach der Anweisung weg.
/// Gehört zu Rules.Internals.Builtin.RtlTypePatterns; angemeldet wird sie dort in RegisterRtlTypePatternRules.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory.PCharOfTemporary;

interface

uses
  Rules.Contract;

type
  TPCharOfTemporaryRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.RtlTypePatterns.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared,
  Atlas.Common.Severity.Contract;

const
  cPCharCasts: array[0..2] of string = ('PChar', 'PWideChar', 'PAnsiChar');
  // Umwandlungen, durch die die Regel hindurchsieht: LPARAM(PChar(…)).
  cPassThroughCasts: array[0..9] of string = ('LPARAM', 'WPARAM', 'NativeInt', 'NativeUInt', 'Pointer', 'Integer',
    'Cardinal', 'Int64', 'UInt64', 'IntPtr');
  cStringCasts: array[0..4] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString', 'RawByteString');
  // Weitere String-Typen als Ergebnis eines Aufrufs (nach Aliasen).
  cOtherStrings: array[0..2] of string = ('UTF8String', 'ShortString', 'Variant');
  // Eingebaute Funktionen mit Zahlenergebnis: SizeOf(…) in PAnsiChar(NativeUInt(P) + SizeOf(T)) ist kein String.
  cNumberIntrinsics: array[0..9] of string = ('SizeOf', 'Length', 'High', 'Low', 'Ord', 'Succ', 'Pred', 'Round',
    'Trunc', 'Abs');
  // Asynchrone Nachrichten: der Empfänger liest den Zeiger erst nach der Anweisung.
  cAsyncMessages: array[0..3] of string = ('PostMessage', 'PostThreadMessage', 'SendNotifyMessage',
    'SendMessageCallback');

{ TPCharOfTemporaryRule }
function TPCharOfTemporaryRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('pchar-of-temporary', TRuleSeverity.Warning,
    cTexts[TRtlTypePatternsMemoryText.PCharTitle].Text);
end;

/// <summary>Umwandlung in einen Zeigertyp wie PByte(…) oder PInteger(…) (P und ein Großbuchstabe)?</summary>
function IsPointerCast(const AName: string): Boolean;
begin
  Result := (Length(AName) > 1) and (AName[1] = 'P') and CharInSet(AName[2], ['A'..'Z']) and (Pos('.', AName) = 0);
end;

/// <summary>Ist ANode selbst ein String: String-Literal, Bezeichner mit String-Typ oder Aufruf einer Funktion (keine
/// Umwandlung nach PChar oder durch LPARAM(…) und Verwandte)?</summary>
function IsStringLeaf(ATypes: TDeclaredTypes; ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.Literal:
      Result := (ANode.Name <> '') and CharInSet(ANode.Name[1], ['''', '#']);
    TSyntaxKind.Identifier:
      Result := MatchText(ATypes.DeclaredType(ANode.Name, ANode.StartPos), cStringCasts);
    TSyntaxKind.Call:
      Result := not MatchText(ANode.Name, cPCharCasts) and not MatchText(ANode.Name, cPassThroughCasts) and
        not MatchText(ANode.Name, cNumberIntrinsics) and not IsPointerCast(ANode.Name);
  else
    Result := False;
  end;
end;

/// <summary>Legt die Bausteine von ANode (über + und Klammern) links vor rechts auf APending.</summary>
procedure PushStringParts(APending: TStack<TSyntaxNode>; ANode: TSyntaxNode);
begin
  if (ANode.Kind = TSyntaxKind.ParenExpr) and (ANode.ChildCount = 1) then
  begin
    APending.Push(ANode[0]);
  end
  else if (ANode.Kind = TSyntaxKind.BinaryExpr) and (ANode.Name = '+') and (ANode.ChildCount = 2) then
  begin
    APending.Push(ANode[1]);
    APending.Push(ANode[0]);
  end;
end;

/// <summary>Deklariert ein Element von ASection den Namen AName?</summary>
function SectionDeclares(ASection: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := 0;
  while not Result and (mIndex < ASection.ChildCount) do
  begin
    Result := (ASection[mIndex].Kind = TSyntaxKind.VarDecl) and ListsName(ASection[mIndex].Name, AName);
    Inc(mIndex);
  end;
end;

/// <summary>Deklariert ein var-Abschnitt der Routine ARoutine (nicht verschachtelt) die Variable AName?</summary>
function IsLocalVariable(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
  mSection: TSyntaxNode;
begin
  Result := False;
  mIndex := 0;
  while not Result and (ARoutine <> nil) and (mIndex < ARoutine.ChildCount) do
  begin
    mSection := ARoutine[mIndex];
    Result := (mSection.Kind = TSyntaxKind.VarSection) and SameText(mSection.Name, 'var') and
      SectionDeclares(mSection, AName);
    Inc(mIndex);
  end;
end;

type
  /// <summary>Ein Lauf von TPCharOfTemporaryRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TPCharOfTemporaryScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTypes: TDeclaredTypes;
    FTokens: TTokens;
    FLineBreak: string;
    FResolver: TNameResolver;
    FFileName: string;
    function Text(ANode: TSyntaxNode): string;
    function KnownResultType(ANode: TSyntaxNode; out ANonString: Boolean): Boolean;
    function KnownNonString(ANode: TSyntaxNode): Boolean;
    function IsStringValue(ANode: TSyntaxNode): Boolean;
    function IsConstant(ANode: TSyntaxNode): Boolean;
    function IsTemporary(ANode: TSyntaxNode): Boolean;
    function TemporaryPChar(AValue: TSyntaxNode): TSyntaxNode;
    function FreshName(ARoutine: TSyntaxNode; const ABase: string): string;
    procedure CheckAssign(AStatement, ARoutine, AParent: TSyntaxNode);
    procedure CheckAsync(ACall: TSyntaxNode);
    procedure Visit(ANode, ARoutine, AParent: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TPCharOfTemporaryScan }
constructor TPCharOfTemporaryScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TPCharOfTemporaryScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

// Ist der Typ des Aufrufs ANode samt Aliasen bekannt? Dann sagt ANonString, ob er kein String ist.
function TPCharOfTemporaryScan.KnownResultType(ANode: TSyntaxNode; out ANonString: Boolean): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  ANonString := False;
  Result := FResolver.NodeType(FContext.Tree, FFileName, ANode, mSymbol, mType, mTypeFound) and mTypeFound and
    (mType.Name <> '');
  if Result then
  begin
    ANonString := not MatchText(mType.Name, cStringCasts) and not MatchText(mType.Name, cOtherStrings);
  end;
end;

// Ein Aufruf, den der Index als Umwandlung in einen Typ ohne String (TCnNativeUInt(P)) oder als Funktion mit
// Zahlen- bzw. Zeigerergebnis kennt (LocalAlloc), liefert keinen String.
function TPCharOfTemporaryScan.KnownNonString(ANode: TSyntaxNode): Boolean;
var
  mSymbol: TResolvedSymbol;
begin
  Result := False;
  if (ANode.Kind <> TSyntaxKind.Call) or (FResolver = nil) then
  begin
    Exit;
  end;
  // Ergebnistyp samt Aliasen bekannt (HLOCAL von LocalAlloc, Image.RvaToVa: Pointer): String nur bei
  // String-Typen.
  if KnownResultType(ANode, Result) or (Pos('.', ANode.Name) > 0) then
  begin
    Exit;
  end;
  mSymbol := FResolver.Resolve(FContext.Tree, FFileName, ANode.StartPos);
  if mSymbol.Kind = TResolvedKind.None then
  begin
    Exit;
  end;
  case mSymbol.SymbolKind of
    TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType:
      Result := True;
    TIndexSymbolKind.TypeAlias, TIndexSymbolKind.Method, TIndexSymbolKind.Routine:
      Result := TDeclaredTypes.IsInt32(mSymbol.TypeName) or TDeclaredTypes.IsInt64(mSymbol.TypeName) or
        MatchText(mSymbol.TypeName, cPassThroughCasts) or MatchText(mSymbol.TypeName, ['Pointer', 'THandle']) or
        IsPointerCast(mSymbol.TypeName) or (Copy(mSymbol.TypeName, 1, 1) = '^');
  else
    Result := False;
  end;
end;

// Ist einer der Bausteine (über + und Klammern) ein String? Iterativ (tiefe Bäume sprengen den Stapel nicht): die
// Verkettung ist eine Oder-Verknüpfung, die Reihenfolge bleibt links vor rechts.
function TPCharOfTemporaryScan.IsStringValue(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      Result := IsStringLeaf(FTypes, mNode) and not KnownNonString(mNode);
      PushStringParts(mPending, mNode);
    end;
  finally
    mPending.Free;
  end;
end;

// Nur Literale: der Compiler legt den String als Konstante ab. Iterativ (tiefe Bäume sprengen den Stapel nicht):
// Und-Verknüpfung über Klammern und zweistellige Ausdrücke.
function TPCharOfTemporaryScan.IsConstant(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := True;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      case mNode.Kind of
        TSyntaxKind.Literal:
          ;
        TSyntaxKind.ParenExpr:
          if mNode.ChildCount = 1 then
          begin
            mPending.Push(mNode[0]);
          end
          else
          begin
            Exit(False);
          end;
        TSyntaxKind.BinaryExpr:
          if mNode.ChildCount = 2 then
          begin
            mPending.Push(mNode[1]);
            mPending.Push(mNode[0]);
          end
          else
          begin
            Exit(False);
          end;
      else
        Exit(False);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Temporärer String: Verkettung mit einem String oder Ergebnis eines Funktionsaufrufs.
function TPCharOfTemporaryScan.IsTemporary(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): durch String-Umwandlungen und Klammern hindurch.
  mNode := ANode;
  while True do
  begin
    if (mNode.Kind = TSyntaxKind.Call) and MatchText(mNode.Name, cStringCasts) and (mNode.ChildCount = 2) then
    begin
      mNode := mNode[1];
    end
    else if mNode.Kind = TSyntaxKind.ParenExpr then
    begin
      if mNode.ChildCount <> 1 then
      begin
        Exit(False);
      end;
      mNode := mNode[0];
    end
    else
    begin
      Break;
    end;
  end;
  Result := not IsConstant(mNode) and (((mNode.Kind = TSyntaxKind.BinaryExpr) and IsStringValue(mNode)) or
    ((mNode.Kind = TSyntaxKind.Call) and IsStringValue(mNode)));
end;

// PChar(temporär) in AValue, auch hinter LPARAM(…) und ähnlichen Umwandlungen; sonst nil.
function TPCharOfTemporaryScan.TemporaryPChar(AValue: TSyntaxNode): TSyntaxNode;
var
  mValue: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): durch die Umwandlungen hindurch.
  Result := nil;
  mValue := AValue;
  while (mValue <> nil) and (mValue.Kind = TSyntaxKind.Call) and (mValue.ChildCount = 2) do
  begin
    if MatchText(mValue.Name, cPCharCasts) and IsTemporary(mValue[1]) then
    begin
      Exit(mValue[1]);
    end;
    if not MatchText(mValue.Name, cPassThroughCasts) then
    begin
      Exit;
    end;
    mValue := mValue[1];
  end;
end;

// Neuer Name AName + 'Text', der in der Routine noch nicht vorkommt.
function TPCharOfTemporaryScan.FreshName(ARoutine: TSyntaxNode; const ABase: string): string;
var
  mNumber: Integer;

  function Used(const AName: string): Boolean;
  var
    mIndex: Integer;
  begin
    // Binär zum ersten Token der Routine statt ab Dateianfang (#1323).
    mIndex := TRoutineBody.TokenAt(FTokens, ARoutine.StartOffset);
    while (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < ARoutine.EndOffset) do
    begin
      if (FTokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(FTokens[mIndex].Text, AName) then
      begin
        Exit(True);
      end;
      Inc(mIndex);
    end;
    Result := False;
  end;

begin
  Result := ABase + 'Text';
  mNumber := 2;
  while Used(Result) do
  begin
    Result := ABase + 'Text' + IntToStr(mNumber);
    Inc(mNumber);
  end;
end;

procedure TPCharOfTemporaryScan.CheckAssign(AStatement, ARoutine, AParent: TSyntaxNode);
var
  mExpression: TSyntaxNode;
  mTarget, mName, mIndent: string;
  mFixes: TArray<TRuleFix>;
begin
  mExpression := TemporaryPChar(AStatement[1]);
  if mExpression = nil then
  begin
    Exit;
  end;
  mTarget := Trim(Text(AStatement[0]));
  mFixes := nil;
  // Lokale Variable direkt in einem Block: das Zwischenergebnis in eine Inline-Variable legen.
  if (AStatement[0].Kind = TSyntaxKind.Identifier) and (AParent <> nil) and (AParent.Kind = TSyntaxKind.Block) and
    IsLocalVariable(ARoutine, mTarget) then
  begin
    mName := FreshName(ARoutine, mTarget);
    mIndent := StringOfChar(' ', AStatement.StartPos.Character);
    mFixes := [TRuleFix.Create(cTexts[TRtlTypePatternsMemoryText.StoreIntermediate].Fmt([mName]),
      [TTextEdit.Create(TTextRange.Create(AStatement.StartPos, AStatement.StartPos),
      Format('var %s: string := %s;', [mName, Trim(Text(mExpression))]) + FLineBreak + mIndent),
      TTextEdit.Create(TTextRange.Create(mExpression.StartPos, mExpression.EndPos), mName)])];
  end;
  FReport.Add(TTextRange.Create(mExpression.StartPos, mExpression.EndPos),
    cTexts[TRtlTypePatternsMemoryText.TemporaryNow].Fmt([Trim(Text(mExpression)), mTarget]),
    TRuleConfidence.High, mFixes);
end;

procedure TPCharOfTemporaryScan.CheckAsync(ACall: TSyntaxNode);
var
  mIndex: Integer;
  mExpression: TSyntaxNode;
begin
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    mExpression := TemporaryPChar(ACall[mIndex]);
    if mExpression <> nil then
    begin
      FReport.Add(TTextRange.Create(mExpression.StartPos, mExpression.EndPos),
        cTexts[TRtlTypePatternsMemoryText.TemporaryLater].Fmt([Trim(Text(mExpression)),
        ACall.Name]), TRuleConfidence.High);
    end;
  end;
end;

procedure TPCharOfTemporaryScan.Visit(ANode, ARoutine, AParent: TSyntaxNode);
var
  mPending, mRoutineStack, mParents: TStack<TSyntaxNode>;
  mNode, mRoutine, mParent: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); parallele Stapel führen ARoutine und AParent je Knoten mit.
  mPending := TStack<TSyntaxNode>.Create;
  mRoutineStack := TStack<TSyntaxNode>.Create;
  mParents := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    mRoutineStack.Push(ARoutine);
    mParents.Push(AParent);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mRoutine := mRoutineStack.Pop;
      mParent := mParents.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        mRoutine := mNode;
      end;
      if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount = 2) then
      begin
        CheckAssign(mNode, mRoutine, mParent);
      end
      else if (mNode.Kind = TSyntaxKind.Call) and MatchText(mNode.Name, cAsyncMessages) then
      begin
        CheckAsync(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mRoutineStack.Push(mRoutine);
        mParents.Push(mNode);
      end;
    end;
  finally
    mParents.Free;
    mRoutineStack.Free;
    mPending.Free;
  end;
end;

procedure TPCharOfTemporaryScan.Run;
var
  mCache: IRuleDerivedCache;
begin
  if FContext.Tree = nil then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  FFileName := FContext.RelativePath;
  if FFileName = '' then
  begin
    FFileName := FContext.UnitName + '.pas';
  end;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache. Ohne Index nur die Namensmuster.
  FResolver := nil;
  if FContext.Index <> nil then
  begin
    mCache := TRuleDerived.Open(FContext);
    FResolver := TRuleDerived.Resolver(mCache, FContext);
    FResolver.PinTree(FContext.Tree, FFileName);
  end;
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  try
    Visit(FContext.Tree.Root, nil, nil);
  finally
    FTypes.Free;
    if FResolver <> nil then
    begin
      FResolver.UnpinTree;
    end;
  end;
end;

procedure TPCharOfTemporaryRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TPCharOfTemporaryScan;
begin
  mScan := TPCharOfTemporaryScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
