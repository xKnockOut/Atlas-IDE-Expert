/// <summary>Regel generic-inference-failed: Typargumente lassen sich nicht ableiten.</summary>
/// <remarks>
/// Regel generic-inference-failed aus Rules.Internals.Builtin.Generics (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Generics.GenericInferenceFailed;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Index.Contract,
  Rules.Internals.Builtin.Calls;

const
  cGenericInferenceFailedRuleId = 'generic-inference-failed';

type
  TGenericInferenceFailedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Eigene Typparameter der Routine AName im Kopf AHeader ("class function TA.Neu&lt;T&gt;: T"
    /// ergibt T, "procedure TListe&lt;T&gt;.Add(A: T)" nichts); leer ohne.</summary>
    class function OwnTypeParams(const AHeader, AName: string): TArray<string>; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.Signatures,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Generics.GenericConstraintViolated,
  Rules.Internals.Builtin.Generics.Shared,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree;

{$SCOPEDENUMS ON}

type
  TValueFamily = (Unknown, Number, Text, Logical);

{$SCOPEDENUMS OFF}

const
  cNumberTypeNames: array[0..24] of string = ('Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt', 'LongWord',
    'Int64', 'UInt64', 'Byte', 'Word', 'NativeInt', 'NativeUInt', 'Int8', 'Int16', 'Int32', 'UInt8', 'UInt16',
    'UInt32', 'Single', 'Double', 'Extended', 'Real', 'Currency', 'Comp', 'Real48');
  cTextTypeNames: array[0..9] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString', 'RawByteString',
    'ShortString', 'UTF8String', 'Char', 'WideChar', 'AnsiChar');
  cLogicalTypeNames: array[0..3] of string = ('Boolean', 'ByteBool', 'WordBool', 'LongBool');
  cFamilyNames: array[TValueFamily] of TGenericsText = (TGenericsText.UnknownFamily, TGenericsText.Number,
    TGenericsText.StringFamily, TGenericsText.LogicalFamily);
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Routine];

{ TGenericInferenceFailedRule }
function TGenericInferenceFailedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cGenericInferenceFailedRuleId, TRuleSeverity.Error,
    cTexts[TGenericsText.InferTitle].Text);
end;

/// <summary>Steht AName bei AIndex in AHeader als eigenes Wort, dem (nach Leerzeichen) &lt; folgt? Dann dessen
/// Stelle, sonst 0.</summary>
function AngleAfterName(const AHeader, AName: string; AIndex: Integer): Integer;
begin
  Result := 0;
  if not SameText(Copy(AHeader, AIndex, Length(AName)), AName) or ((AIndex > 1) and
    CharInSet(AHeader[AIndex - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_', '&'])) then
  begin
    Exit;
  end;
  Result := AIndex + Length(AName);
  while (Result <= Length(AHeader)) and CharInSet(AHeader[Result], [' ', #9, #10, #13]) do
  begin
    Inc(Result);
  end;
  if (Result > Length(AHeader)) or (AHeader[Result] <> '<') then
  begin
    Result := 0;
  end;
end;

class function TGenericInferenceFailedRule.OwnTypeParams(const AHeader, AName: string): TArray<string>;
var
  mParams: TArray<TGenericParam>;
  mParam: TGenericParam;
  mIndex, mFound, mAfter, mDepth: Integer;
begin
  Result := nil;
  if AName = '' then
  begin
    Exit;
  end;
  // Letztes Vorkommen von AName vor der Parameterliste, dem (nach Leerzeichen) "<" folgt.
  mFound := 0;
  mDepth := 0;
  mIndex := 1;
  while mIndex <= Length(AHeader) - Length(AName) + 1 do
  begin
    if (mDepth = 0) and CharInSet(AHeader[mIndex], ['(', ':', ';']) then
    begin
      Break;
    end;
    if AHeader[mIndex] = '<' then
    begin
      Inc(mDepth);
    end
    else if AHeader[mIndex] = '>' then
    begin
      Dec(mDepth);
    end
    else if mDepth = 0 then
    begin
      mAfter := AngleAfterName(AHeader, AName, mIndex);
      if mAfter > 0 then
      begin
        mFound := mAfter;
      end;
    end;
    Inc(mIndex);
  end;
  if mFound = 0 then
  begin
    Exit;
  end;
  mParams := TGenericConstraintViolatedRule.ParseParams(Copy(AHeader, mFound, MaxInt));
  for mParam in mParams do
  begin
    Result := Result + [mParam.Name];
  end;
end;

/// <summary>Kommt das Wort AWord als Bezeichner in AText vor?</summary>
function HasIdentifier(const AText, AWord: string): Boolean;
var
  mStart, mIndex: Integer;
begin
  Result := False;
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    if CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '_']) then
    begin
      mStart := mIndex;
      while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      begin
        Inc(mIndex);
      end;
      if SameText(Copy(AText, mStart, mIndex - mStart), AWord) then
      begin
        Exit(True);
      end;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Kopf mit "overload" oder "varargs" hinter der Parameterliste?</summary>
function HasOverloadWord(const ATail: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in ATail.Replace(';', ' ').Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty) do
  begin
    if SameText(mWord, 'overload') or SameText(mWord, 'varargs') then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Art des eingebauten Typs AName; Unknown bei anderen.</summary>
function BuiltinFamily(const AName: string): TValueFamily;
begin
  Result := TValueFamily.Unknown;
  if MatchText(AName, cNumberTypeNames) then
  begin
    Result := TValueFamily.Number;
  end
  else if MatchText(AName, cTextTypeNames) then
  begin
    Result := TValueFamily.Text;
  end
  else if MatchText(AName, cLogicalTypeNames) then
  begin
    Result := TValueFamily.Logical;
  end;
end;

type
  /// <summary>Ein Lauf von TGenericInferenceFailedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TGenericInferenceFailedScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FResolver: TNameResolver;
    FFileName: string;
    FGenericNames: TDictionary<string, Boolean>;
    function MayBeGeneric(const AName: string): Boolean;
    procedure CollectGenericNames(ARoot: TSyntaxNode);
    function Routines(ACallee: TSyntaxNode; out ACandidates: TArray<TResolvedSymbol>): Boolean;
    function NotInferable(const AHeader, AName: string): TArray<string>;
    procedure CheckExplicitArguments(ACallee: TSyntaxNode);
    function LiteralFamily(const AText: string): TValueFamily;
    function TypedFamily(ANode: TSyntaxNode): TValueFamily;
    function FamilyOf(ANode: TSyntaxNode): TValueFamily;
    function MixedArgument(const AParam: string; const AList: TArray<TSignatureParameter>;
      const AArguments: TArray<TSyntaxNode>; out AFirst: TValueFamily): Integer;
    procedure CheckArgumentTypes(ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
    function IsPlainCallee(ANode: TSyntaxNode): Boolean;
    function PlainTarget(ATarget: TSyntaxNode): Boolean;
    procedure CheckCall(ACall: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TGenericInferenceFailedScan }
constructor TGenericInferenceFailedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Kann AName eine generische Routine sein (Kopf mit Typparametern in der Datei oder im Index)?</summary>
function TGenericInferenceFailedScan.MayBeGeneric(const AName: string): Boolean;
begin
  if FGenericNames.TryGetValue(LowerCase(AName), Result) then
  begin
    Exit;
  end;
  Result := (FContext.Index <> nil) and FContext.Index.HasSymbol(AName,
    function(const ASymbol: TIndexSymbol): Boolean
    begin
      Result := (ASymbol.TypeParams <> '') and (ASymbol.Kind in cRoutineKinds);
    end);
  FGenericNames.Add(LowerCase(AName), Result);
end;

procedure TGenericInferenceFailedScan.CollectGenericNames(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mName: string;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineHeader) and (mNode.FindChild(TSyntaxKind.GenericParams) <> nil) then
      begin
        mName := mNode.Name;
        if LastDelimiter('.', mName) > 0 then
        begin
          mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
        end;
        FGenericNames.AddOrSetValue(LowerCase(mName), True);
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

/// <summary>Generische Routinen hinter ACallee mit Kopf; False, wenn nicht jede Kandidatin sicher eine
/// Routine mit Quelltext ist.</summary>
function TGenericInferenceFailedScan.Routines(ACallee: TSyntaxNode; out ACandidates: TArray<TResolvedSymbol>): Boolean;
var
  mCandidate: TResolvedSymbol;
begin
  Result := False;
  ACandidates := FResolver.CallCandidates(FContext.Tree, FFileName, ACallee);
  if (Length(ACandidates) = 0) or FResolver.MayBeHiddenMember(FContext.Tree, FFileName, ACallee, ACandidates[0]) then
  begin
    Exit;
  end;
  for mCandidate in ACandidates do
  begin
    if mCandidate.IsType or mCandidate.Builtin or not (mCandidate.SymbolKind in cRoutineKinds) or
      (mCandidate.Condition <> '') or (mCandidate.Signature = '') then
    begin
      Exit;
    end;
  end;
  // Überladungen derselben Datei, die der Resolver nicht mitliefert.
  if (Length(ACandidates) = 1) and (Length(ACandidates[0].Overloads) > 0) then
  begin
    Exit;
  end;
  Result := True;
end;

/// <summary>Typparameter von AHeader, die in keinem Parametertyp vorkommen.</summary>
function TGenericInferenceFailedScan.NotInferable(const AHeader, AName: string): TArray<string>;
var
  mParameters, mTail, mParam: string;
  mList: TArray<TSignatureParameter>;
  mItem: TSignatureParameter;
  mUsed: Boolean;
begin
  Result := nil;
  if not TArgumentCountMismatchRule.SplitHeader(AHeader, mParameters, mTail) then
  begin
    Exit;
  end;
  mList := TPascalSignatures.ParseParameters(mParameters);
  for mParam in TGenericInferenceFailedRule.OwnTypeParams(AHeader, AName) do
  begin
    mUsed := False;
    for mItem in mList do
    begin
      if HasIdentifier(mItem.TypeName, mParam) then
      begin
        mUsed := True;
      end;
    end;
    if not mUsed then
    begin
      Result := Result + [mParam];
    end;
  end;
end;

// Typparameter, der sich aus keinem Argument ableiten lässt: E2531.
procedure TGenericInferenceFailedScan.CheckExplicitArguments(ACallee: TSyntaxNode);
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mMissing, mFirst: TArray<string>;
  mParameters, mTail: string;
begin
  if not Routines(ACallee, mCandidates) then
  begin
    Exit;
  end;
  mFirst := nil;
  for mCandidate in mCandidates do
  begin
    if not TArgumentCountMismatchRule.SplitHeader(mCandidate.Signature, mParameters, mTail) or
      ((Length(mCandidates) = 1) and HasOverloadWord(mTail)) then
    begin
      Exit;
    end;
    mMissing := NotInferable(mCandidate.Signature, mCandidate.Name);
    if mMissing = nil then
    begin
      Exit;
    end;
    if mFirst = nil then
    begin
      mFirst := mMissing;
    end;
  end;
  FReport.Add(TTextRange.Create(ACallee.StartPos, ACallee.EndPos), cTexts[TGenericsText.ExplicitTypeArgs].Fmt(
    [ACallee.Name, ACallee.Name, string.Join(', ', mFirst)]), TRuleConfidence.High, nil);
end;

function TGenericInferenceFailedScan.LiteralFamily(const AText: string): TValueFamily;
begin
  Result := TValueFamily.Unknown;
  if AText = '' then
  begin
    Exit;
  end;
  if CharInSet(AText[1], ['''', '#']) then
  begin
    Result := TValueFamily.Text;
  end
  else if CharInSet(AText[1], ['0'..'9', '$', '%']) then
  begin
    Result := TValueFamily.Number;
  end;
end;

// Art eines Bezeichners, Mitglieds, Aufrufs oder Indexzugriffs: True und False, sonst über den Typ.
function TGenericInferenceFailedScan.TypedFamily(ANode: TSyntaxNode): TValueFamily;
var
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
begin
  Result := TValueFamily.Unknown;
  if (ANode.Kind = TSyntaxKind.Identifier) and (SameText(ANode.Name, 'True') or SameText(ANode.Name, 'False')) then
  begin
    Result := TValueFamily.Logical;
  end
  else if FResolver.NodeType(FContext.Tree, FFileName, ANode, mSymbol, mType, mFound) and mFound and
    mType.Builtin then
  begin
    Result := BuiltinFamily(mType.Name);
  end;
end;

function TGenericInferenceFailedScan.FamilyOf(ANode: TSyntaxNode): TValueFamily;
begin
  Result := TValueFamily.Unknown;
  case ANode.Kind of
    TSyntaxKind.Literal:
      Result := LiteralFamily(ANode.Name);
    TSyntaxKind.UnaryExpr, TSyntaxKind.ParenExpr:
      if ANode.ChildCount = 1 then
      begin
        Result := FamilyOf(ANode[0]);
      end;
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call, TSyntaxKind.IndexAccess:
      Result := TypedFamily(ANode);
  else
    // Übrige Ausdrücke: Typ nicht sicher bekannt.
  end;
end;

// Erstes Argument für den Typparameter AParam, dessen Art von der ersten abweicht (AFirst); -1, wenn alle
// gleich sind oder eine Art unbekannt ist.
function TGenericInferenceFailedScan.MixedArgument(const AParam: string; const AList: TArray<TSignatureParameter>;
  const AArguments: TArray<TSyntaxNode>; out AFirst: TValueFamily): Integer;
var
  mIndex: Integer;
  mFamily: TValueFamily;
  mUnknown: Boolean;
begin
  AFirst := TValueFamily.Unknown;
  Result := -1;
  mUnknown := False;
  for mIndex := 0 to Length(AArguments) - 1 do
  begin
    if (mIndex >= Length(AList)) or not SameText(Trim(AList[mIndex].TypeName), AParam) then
    begin
      Continue;
    end;
    mFamily := FamilyOf(AArguments[mIndex]);
    mUnknown := mUnknown or (mFamily = TValueFamily.Unknown);
    if (mFamily <> TValueFamily.Unknown) and (AFirst = TValueFamily.Unknown) then
    begin
      AFirst := mFamily;
    end
    else if (mFamily <> TValueFamily.Unknown) and (mFamily <> AFirst) and (Result < 0) then
    begin
      Result := mIndex;
    end;
  end;
  if mUnknown then
  begin
    Result := -1;
  end;
end;

// Argumente verschiedener Art für denselben Typparameter: E2532.
procedure TGenericInferenceFailedScan.CheckArgumentTypes(ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
var
  mCandidates: TArray<TResolvedSymbol>;
  mParameters, mTail, mParam: string;
  mList: TArray<TSignatureParameter>;
  mSeen: Integer;
  mFirst: TValueFamily;
begin
  if not Routines(ACallee, mCandidates) or (Length(mCandidates) <> 1) or
    not TArgumentCountMismatchRule.SplitHeader(mCandidates[0].Signature, mParameters, mTail) or
    HasOverloadWord(mTail) then
  begin
    Exit;
  end;
  mList := TPascalSignatures.ParseParameters(mParameters);
  for mParam in TGenericInferenceFailedRule.OwnTypeParams(mCandidates[0].Signature, mCandidates[0].Name) do
  begin
    mSeen := MixedArgument(mParam, mList, AArguments, mFirst);
    if mSeen < 0 then
    begin
      Continue;
    end;
    FReport.Add(TTextRange.Create(AArguments[mSeen].StartPos, AArguments[mSeen].EndPos),
      cTexts[TGenericsText.MixedKinds].Fmt([mParam, ACallee.Name, cTexts[cFamilyNames[mFirst]].Text,
      cTexts[cFamilyNames[FamilyOf(AArguments[mSeen])]].Text, ACallee.Name]), TRuleConfidence.High, nil);
  end;
end;

function TGenericInferenceFailedScan.IsPlainCallee(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    (ANode.FindChild(TSyntaxKind.GenericArgs) = nil) and MayBeGeneric(ANode.Name);
end;

/// <summary>Ist das Ziel der Zuweisung ein Wert bekannten, nicht prozeduralen Typs?</summary>
function TGenericInferenceFailedScan.PlainTarget(ATarget: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
begin
  Result := FResolver.NodeType(FContext.Tree, FFileName, ATarget, mSymbol, mType, mFound) and mFound and
    (mType.Builtin or (mType.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
    TIndexSymbolKind.RecordType, TIndexSymbolKind.EnumType]));
end;

// Aufruf ohne ausdrückliche Typargumente: beide Prüfungen.
procedure TGenericInferenceFailedScan.CheckCall(ACall: TSyntaxNode);
var
  mIndex: Integer;
  mArguments: TArray<TSyntaxNode>;
begin
  mArguments := nil;
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    if ACall[mIndex].Kind = TSyntaxKind.GenericArgs then
    begin
      Exit;
    end;
    mArguments := mArguments + [ACall[mIndex]];
  end;
  CheckExplicitArguments(ACall[0]);
  CheckArgumentTypes(ACall[0], mArguments);
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TGenericInferenceFailedScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) and IsPlainCallee(mNode[0]) then
      begin
        CheckCall(mNode);
      end
      // Neu; als Anweisung ohne Klammern.
      else if (mNode.Kind = TSyntaxKind.CallStatement) and (mNode.ChildCount = 1) and IsPlainCallee(mNode[0]) then
      begin
        CheckExplicitArguments(mNode[0]);
      end
      // X := TKlasse.Neu; ohne Klammern.
      else if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount = 2) and
        IsPlainCallee(mNode[1]) and PlainTarget(mNode[0]) then
      begin
        CheckExplicitArguments(mNode[1]);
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

procedure TGenericInferenceFailedScan.Run;
var
  mCache: IRuleDerivedCache;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FGenericNames := TDictionary<string, Boolean>.Create;
  try
    CollectGenericNames(FContext.Tree.Root);
    if (FGenericNames.Count = 0) and (FContext.Index = nil) then
    begin
      Exit;
    end;
    // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
    mCache := TRuleDerived.Open(FContext);
    FResolver := TRuleDerived.Resolver(mCache, FContext);
    FResolver.PinTree(FContext.Tree, FFileName);
    try
      Visit(FContext.Tree.Root);
    finally
      FResolver.UnpinTree;
    end;
  finally
    FGenericNames.Free;
  end;
end;

procedure TGenericInferenceFailedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TGenericInferenceFailedScan;
begin
  mScan := TGenericInferenceFailedScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
