/// <summary>Regel message-method-invalid: message-Methode falsch deklariert.</summary>
/// <remarks>
/// Regel message-method-invalid aus Rules.Internals.Builtin.TypeDeclarations (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypeDeclarations.MessageMethodInvalid;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.General;

const
  cMessageMethodInvalidRuleId = 'message-method-invalid';

type
  TMessageMethodInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Derived,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.TypeDeclarations.Scan,
  Rules.Internals.Builtin.TypeDeclarations.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypeDeclarations.Shared,
  Atlas.Common.Semantics.ConstantValues,
  Atlas.Common.Severity.Contract;

const
  cDefaultMessageParameter = '(var Msg: TMessage)';

type
  /// <summary>Eine message-Methode einer Klasse.</summary>
  TMessageMethod = record
    ClassName: string;
    Header: TSyntaxNode;
    Directive: TSyntaxNode;
    /// <summary>Token des Ausdrucks hinter "message"; First > Last ohne Ausdruck.</summary>
    First: Integer;
    Last: Integer;
  end;

/// <summary>Direktive message am Kopf AHeader (die letzte), nil ohne.</summary>
function MessageDirective(AHeader: TSyntaxNode): TSyntaxNode;
var
  mInner: Integer;
begin
  Result := nil;
  for mInner := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mInner].Kind = TSyntaxKind.Directive) and (AHeader[mInner].Name = 'message') then
    begin
      Result := AHeader[mInner];
    end;
  end;
end;

{ TMessageMethodInvalidRule }
function TMessageMethodInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cMessageMethodInvalidRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.MessageTitle].Text);
end;

type
  /// <summary>Ein Lauf von TMessageMethodInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TMessageMethodInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FMethods: TList<TMessageMethod>;
    FPaths: TArray<string>;
    FFileName: string;
    function FirstToken(ANode: TSyntaxNode): Integer;
    procedure AddMethod(AHeader, ADirective: TSyntaxNode; const AClassName: string);
    procedure CollectClass(AClass: TSyntaxNode; const AClassName: string);
    procedure Collect(ARoot: TSyntaxNode; const AOwner: string);
    function NameRange(AHeader: TSyntaxNode): TTextRange;
    function ExpressionText(const AMethod: TMessageMethod): string;
    function MethodName(AHeader: TSyntaxNode): string;
    function SingleParameter(AHeader: TSyntaxNode; out AParam: TSyntaxNode): Boolean;
    function ParameterEdits(AHeader: TSyntaxNode; out AEdits: TArray<TTextEdit>): Boolean;
    function SignatureFix(const AMethod: TMessageMethod): TArray<TRuleFix>;
    procedure CheckParameters(const AMethod: TMessageMethod);
    function PathOf(const AMethod: TMessageMethod): string;
    function EarlierHandler(const AKeys: TArray<string>; const AKnown: TArray<Boolean>; AIndex: Integer): Integer;
    procedure CheckNumber(AValues: TConstantValues; AIndex: Integer; var AKeys: TArray<string>;
      var AKnown: TArray<Boolean>);
    procedure CheckNumbers;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TMessageMethodInvalidScan }
constructor TMessageMethodInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TMessageMethodInvalidScan.FirstToken(ANode: TSyntaxNode): Integer;
begin
  Result := TokenFrom(FTokens, ANode.StartOffset);
end;

procedure TMessageMethodInvalidScan.AddMethod(AHeader, ADirective: TSyntaxNode; const AClassName: string);
var
  mStop: Integer;
  mMethod: TMessageMethod;
begin
  mMethod := Default(TMessageMethod);
  mMethod.ClassName := AClassName;
  mMethod.Header := AHeader;
  mMethod.Directive := ADirective;
  mStop := TokenFrom(FTokens, ADirective.EndOffset);
  mMethod.First := NextCode(FTokens, FirstToken(ADirective) + 1);
  if mMethod.First > mStop then
  begin
    mMethod.First := mStop;
  end;
  mMethod.Last := mStop - 1;
  while (mMethod.Last >= mMethod.First) and IsTrivia(FTokens[mMethod.Last]) do
  begin
    Dec(mMethod.Last);
  end;
  FMethods.Add(mMethod);
end;

/// <summary>Merkt die message-Methoden der Klasse AClass mit dem Namen AClassName.</summary>
procedure TMessageMethodInvalidScan.CollectClass(AClass: TSyntaxNode; const AClassName: string);
var
  mIndex: Integer;
  mDirective: TSyntaxNode;
begin
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    if AClass[mIndex].Kind <> TSyntaxKind.RoutineHeader then
    begin
      Continue;
    end;
    mDirective := MessageDirective(AClass[mIndex]);
    if mDirective <> nil then
    begin
      AddMethod(AClass[mIndex], mDirective, AClassName);
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TMessageMethodInvalidScan.Collect(ARoot: TSyntaxNode; const AOwner: string);
var
  mPending: TStack<TSyntaxNode>;
  mPendingOwner: TStack<string>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  mPending := TStack<TSyntaxNode>.Create;
  mPendingOwner := TStack<string>.Create;
  try
    mPending.Push(ARoot);
    mPendingOwner.Push(AOwner);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mName := NestedTypeName(mPendingOwner.Pop, mNode);
      if mNode.Kind = TSyntaxKind.ClassType then
      begin
        CollectClass(mNode, mName);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].Kind in cDeclarationKinds then
        begin
          mPending.Push(mNode[mIndex]);
          mPendingOwner.Push(mName);
        end;
      end;
    end;
  finally
    mPendingOwner.Free;
    mPending.Free;
  end;
end;

/// <summary>Name der Methode im Kopf (Token hinter procedure/function).</summary>
function TMessageMethodInvalidScan.NameRange(AHeader: TSyntaxNode): TTextRange;
var
  mIndex, mStop: Integer;
begin
  Result := TTextRange.Create(AHeader.StartPos, AHeader.EndPos);
  mStop := TokenFrom(FTokens, AHeader.EndOffset);
  for mIndex := FirstToken(AHeader) to mStop - 1 do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Identifier then
    begin
      Exit(TTextRange.Create(FTokens[mIndex].StartPos, FTokens[mIndex].EndPos));
    end;
  end;
end;

function TMessageMethodInvalidScan.ExpressionText(const AMethod: TMessageMethod): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AMethod.First to AMethod.Last do
  begin
    if not IsTrivia(FTokens[mIndex]) then
    begin
      if (Result <> '') and (FTokens[mIndex - 1].Offset + Length(FTokens[mIndex -
        1].Text) <> FTokens[mIndex].Offset) then
      begin
        Result := Result + ' ';
      end;
      Result := Result + FTokens[mIndex].Text;
    end;
  end;
end;

function TMessageMethodInvalidScan.MethodName(AHeader: TSyntaxNode): string;
var
  mDot: Integer;
begin
  Result := AHeader.Name;
  mDot := LastDelimiter('.', Result);
  if mDot > 0 then
  begin
    Result := Copy(Result, mDot + 1, MaxInt);
  end;
end;

/// <summary>Einziger Parameter ohne var: nur den Modifizierer ändern.</summary>
function TMessageMethodInvalidScan.SingleParameter(AHeader: TSyntaxNode; out AParam: TSyntaxNode): Boolean;
var
  mParams: TSyntaxNode;
begin
  AParam := nil;
  mParams := AHeader.FindChild(TSyntaxKind.Parameters);
  Result := (mParams <> nil) and (mParams.ChildCount = 1) and (Pos(',', mParams[0].Name) = 0) and
    (mParams[0].FindChild(TSyntaxKind.Attribute) = nil);
  if Result then
  begin
    AParam := mParams[0];
  end;
end;

function TMessageMethodInvalidScan.ParameterEdits(AHeader: TSyntaxNode; out AEdits: TArray<TTextEdit>): Boolean;
var
  mParam, mParams: TSyntaxNode;
  mIndex: Integer;
  mPosition: TTextPosition;
begin
  AEdits := nil;
  Result := True;
  if SingleParameter(AHeader, mParam) then
  begin
    mIndex := FirstToken(mParam);
    if mParam.Modifier = TParameterModifier.None then
    begin
      AEdits := [TTextEdit.Create(TTextRange.Create(FTokens[mIndex].StartPos, FTokens[mIndex].StartPos), 'var ')];
    end
    else
    begin
      AEdits := [TTextEdit.Create(TTextRange.Create(FTokens[mIndex].StartPos, FTokens[mIndex].EndPos), 'var')];
    end;
    Exit;
  end;
  mParams := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParams <> nil then
  begin
    AEdits := [TTextEdit.Create(TTextRange.Create(mParams.StartPos, mParams.EndPos), cDefaultMessageParameter)];
  end
  else
  begin
    // Ohne Klammern: direkt hinter dem Namen einfügen.
    mPosition := NameRange(AHeader).EndPos;
    AEdits := [TTextEdit.Create(TTextRange.Create(mPosition, mPosition), cDefaultMessageParameter)];
  end;
end;

function TMessageMethodInvalidScan.SignatureFix(const AMethod: TMessageMethod): TArray<TRuleFix>;
var
  mEdits, mBodyEdits: TArray<TTextEdit>;
  mDecl, mHeader: TSyntaxNode;
  mParam: TSyntaxNode;
begin
  Result := nil;
  if not ParameterEdits(AMethod.Header, mEdits) then
  begin
    Exit;
  end;
  mDecl := MethodBody(FContext.Tree, AMethod.ClassName, MethodName(AMethod.Header));
  if mDecl <> nil then
  begin
    mHeader := mDecl.FindChild(TSyntaxKind.RoutineHeader);
    // Rumpf ohne Parameterliste darf so bleiben; sonst gleich anpassen.
    if (mHeader <> nil) and (mHeader.FindChild(TSyntaxKind.Parameters) <> nil) then
    begin
      if SingleParameter(AMethod.Header, mParam) <> SingleParameter(mHeader, mParam) then
      begin
        Exit;
      end;
      if ParameterEdits(mHeader, mBodyEdits) then
      begin
        mEdits := mEdits + mBodyEdits;
      end;
    end;
  end;
  if SingleParameter(AMethod.Header, mParam) then
  begin
    Result := [TRuleFix.Create(cTexts[TTypeDeclarationsText.PassAsVar].Fmt([mParam.Name]), mEdits)];
  end
  else
  begin
    Result := [TRuleFix.Create(cTexts[TTypeDeclarationsText.InsertSignature].Fmt([cDefaultMessageParameter]),
      mEdits)];
  end;
end;

procedure TMessageMethodInvalidScan.CheckParameters(const AMethod: TMessageMethod);
var
  mParams: TSyntaxNode;
  mKeyword: string;
  mIndex: Integer;
begin
  // Nur Prozeduren: message an Funktionen ist ein anderer Fall.
  mIndex := NextCode(FTokens, FirstToken(AMethod.Header));
  if (mIndex < Length(FTokens)) and FTokens[mIndex].IsKeyword('class') then
  begin
    Exit;
  end;
  if mIndex >= Length(FTokens) then
  begin
    Exit;
  end;
  mKeyword := LowerCase(FTokens[mIndex].Text);
  if mKeyword <> 'procedure' then
  begin
    Exit;
  end;
  mParams := AMethod.Header.FindChild(TSyntaxKind.Parameters);
  if (mParams <> nil) and (mParams.ChildCount = 1) and (Pos(',', mParams[0].Name) = 0) and
    (mParams[0].Modifier = TParameterModifier.VarParam) then
  begin
    Exit;
  end;
  FReport.Add(NameRange(AMethod.Header), cTexts[TTypeDeclarationsText.MessageParam].Fmt([MethodName(AMethod.Header)]),
    TRuleConfidence.High, SignatureFix(AMethod));
end;

function TMessageMethodInvalidScan.PathOf(const AMethod: TMessageMethod): string;
begin
  Result := TConditionalBranches.PathAt(FPaths, FirstToken(AMethod.Header));
end;

/// <summary>Behandelt eine frühere message-Methode derselben Klasse in derselben Bedingungsvariante die
/// Nummer mit dem Schlüssel AKeys[AIndex]? Index der früheren, -1 ohne.</summary>
function TMessageMethodInvalidScan.EarlierHandler(const AKeys: TArray<string>; const AKnown: TArray<Boolean>;
  AIndex: Integer): Integer;
var
  mEarlier: Integer;
begin
  for mEarlier := 0 to AIndex - 1 do
  begin
    if AKnown[mEarlier] and SameText(FMethods[mEarlier].ClassName, FMethods[AIndex].ClassName) and
      (AKeys[mEarlier] = AKeys[AIndex]) and
      not TConditionalBranches.Exclusive(PathOf(FMethods[mEarlier]), PathOf(FMethods[AIndex])) then
    begin
      Exit(mEarlier);
    end;
  end;
  Result := -1;
end;

/// <summary>Prüft die Nummer der Methode AIndex (E2139, E2140) und merkt ihren Schlüssel.</summary>
procedure TMessageMethodInvalidScan.CheckNumber(AValues: TConstantValues; AIndex: Integer; var AKeys: TArray<string>;
  var AKnown: TArray<Boolean>);
var
  mValue: Int64;
  mMethod: TMessageMethod;
  mRange: TTextRange;
  mEarlier: Integer;
begin
  mMethod := FMethods[AIndex];
  mRange := TTextRange.Create(FTokens[mMethod.First].StartPos, FTokens[mMethod.Last].EndPos);
  if not AValues.Evaluate(mMethod.First, mMethod.Last, mValue) then
  begin
    AKeys[AIndex] := 't' + UpperCase(ExpressionText(mMethod).Replace(' ', ''));
  end
  else if mValue < 1 then
  begin
    FReport.Add(mRange, cTexts[TTypeDeclarationsText.MessageNumber].Fmt(
      [ExpressionText(mMethod), MethodName(mMethod.Header)]), TRuleConfidence.High);
    Exit;
  end
  else
  begin
    AKeys[AIndex] := 'v' + IntToStr(mValue);
  end;
  AKnown[AIndex] := True;
  mEarlier := EarlierHandler(AKeys, AKnown, AIndex);
  if mEarlier >= 0 then
  begin
    FReport.Add(mRange, cTexts[TTypeDeclarationsText.MessageHandled].Fmt([ExpressionText(mMethod),
      MethodName(FMethods[mEarlier].Header)]), TRuleConfidence.High);
  end;
end;

procedure TMessageMethodInvalidScan.CheckNumbers;
var
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mValues: TConstantValues;
  mKeys: TArray<string>;
  mKnown: TArray<Boolean>;
  mIndex: Integer;
begin
  SetLength(mKeys, FMethods.Count);
  SetLength(mKnown, FMethods.Count);
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(FContext);
  mResolver := TRuleDerived.Resolver(mCache, FContext);
  try
    mResolver.PinTree(FContext.Tree, FFileName);
    mValues := TConstantValues.Create(FContext.Tree, FFileName, FContext.Index, mResolver);
    try
      for mIndex := 0 to FMethods.Count - 1 do
      begin
        if FMethods[mIndex].First <= FMethods[mIndex].Last then
        begin
          CheckNumber(mValues, mIndex, mKeys, mKnown);
        end;
      end;
    finally
      mValues.Free;
    end;
  finally
    mResolver.UnpinTree;
  end;
end;

procedure TMessageMethodInvalidScan.Run;
var
  mMethod: TMessageMethod;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FFileName := FContext.ResolverFileName;
  FMethods := TList<TMessageMethod>.Create;
  try
    Collect(FContext.Tree.Root, '');
    if FMethods.Count = 0 then
    begin
      Exit;
    end;
    FPaths := TConditionalBranches.Paths(FTokens);
    for mMethod in FMethods do
    begin
      CheckParameters(mMethod);
    end;
    CheckNumbers;
  finally
    FMethods.Free;
  end;
end;

procedure TMessageMethodInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TMessageMethodInvalidScan;
begin
  mScan := TMessageMethodInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
