/// <summary>Regeln implements-clause-invalid und interface-declaration-invalid.</summary>
/// <remarks>
/// Regeln implements-clause-invalid und interface-declaration-invalid aus Rules.Internals.Builtin.TypeDeclarations (#3096);
/// angemeldet werden sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypeDeclarations.Interfaces;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.General;

const
  cInterfaceDeclarationInvalidRuleId = 'interface-declaration-invalid';
  cImplementsClauseInvalidRuleId = 'implements-clause-invalid';

type
  TInterfaceDeclarationInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;
  TImplementsClauseInvalidRule = class(TInterfacedObject, IRule)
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
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.TypeDeclarations.Scan,
  Rules.Internals.Builtin.TypeDeclarations.Texts,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypeDeclarations.Shared;

const
  // Direktiven, die an Methoden eines Interfaces nicht erlaubt sind (E2210).
  cInterfaceForbiddenDirectives: array[0..5] of string = ('virtual', 'dynamic', 'abstract', 'override', 'message',
    'reintroduce');
  // Typen, die sicher kein Interface sind (E2205); Aliase können auf ein Interface zeigen.
  cNonInterfaceKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.EnumType];

{ TInterfaceDeclarationInvalidRule }
function TInterfaceDeclarationInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cInterfaceDeclarationInvalidRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.InterfaceTitle].Text);
end;

type
  /// <summary>Ein Lauf von TInterfaceDeclarationInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TInterfaceDeclarationInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScan: TDeclarationScan;
    function NotAnInterface(ANode: TSyntaxNode; out AKind: string): Boolean;
    procedure ReportNotInterface(ANode: TSyntaxNode);
    procedure CheckClassList(AClass: TSyntaxNode);
    procedure CheckPropertyClauses(AProperty: TSyntaxNode);
    function WithoutType(AProperty: TSyntaxNode): Boolean;
    procedure CheckInheritedMembers(AType: TSyntaxNode; const AName: string);
    procedure ReportVarSection(ASection: TSyntaxNode);
    procedure ReportForbiddenDirectives(AHeader: TSyntaxNode);
    procedure CheckInterfaceMember(AChild: TSyntaxNode);
    procedure CheckInterface(AType: TSyntaxNode; const AName: string);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TInterfaceDeclarationInvalidScan }
constructor TInterfaceDeclarationInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Löst ANode (TypeReference) sicher zu einer Klasse, einem Record oder einer Aufzählung auf?</summary>
function TInterfaceDeclarationInvalidScan.NotAnInterface(ANode: TSyntaxNode; out AKind: string): Boolean;
var
  mResolved: TResolvedSymbol;
begin
  AKind := '';
  Result := (ANode.Name <> '') and FScan.Resolver.ResolveTypeFrom(FScan.OwnUnit, ANode.Name, mResolved) and
    mResolved.Found and not mResolved.Builtin and (mResolved.SymbolKind in cNonInterfaceKinds);
  if not Result then
  begin
    Exit;
  end;
  case mResolved.SymbolKind of
    TIndexSymbolKind.RecordType:
      AKind := cTexts[TTypeDeclarationsText.RecordKind].Text;
    TIndexSymbolKind.EnumType:
      AKind := cTexts[TTypeDeclarationsText.EnumKind].Text;
  else
    AKind := cTexts[TTypeDeclarationsText.ClassKind].Text;
  end;
end;

procedure TInterfaceDeclarationInvalidScan.ReportNotInterface(ANode: TSyntaxNode);
var
  mKind: string;
begin
  if FScan.Unconditional(ANode) and NotAnInterface(ANode, mKind) then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
      cTexts[TTypeDeclarationsText.NotInterface].Fmt([ANode.Name, mKind]), TRuleConfidence.High);
  end;
end;

procedure TInterfaceDeclarationInvalidScan.CheckClassList(AClass: TSyntaxNode);
var
  mIndex, mEarlier, mPosition: Integer;
  mReferences: TArray<TSyntaxNode>;
begin
  mReferences := nil;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    if AClass[mIndex].Kind = TSyntaxKind.TypeReference then
    begin
      mReferences := mReferences + [AClass[mIndex]];
    end
    else
    begin
      Break;
    end;
  end;
  for mPosition := 1 to High(mReferences) do
  begin
    ReportNotInterface(mReferences[mPosition]);
    for mEarlier := 0 to mPosition - 1 do
    begin
      if (FScan.TypeKey(mReferences[mEarlier]) = FScan.TypeKey(mReferences[mPosition])) and
        FScan.Unconditional(mReferences[mPosition]) then
      begin
        FReport.Add(TTextRange.Create(mReferences[mPosition].StartPos, mReferences[mPosition].EndPos),
          cTexts[TTypeDeclarationsText.AlreadyListed].Fmt([mReferences[mPosition].Name]),
          TRuleConfidence.High);
        Break;
      end;
    end;
  end;
end;

/// <summary>Klauseln stored, nodefault und default mit Wert vor dem ersten Semikolon der Property.</summary>
procedure TInterfaceDeclarationInvalidScan.CheckPropertyClauses(AProperty: TSyntaxNode);
var
  mIndex: Integer;
  mWord: string;
begin
  for mIndex in FScan.ClauseWords(AProperty) do
  begin
    mWord := LowerCase(FScan.Tokens[mIndex].Text);
    if (mWord = 'stored') or (mWord = 'nodefault') or
      ((mWord = 'default') and (FScan.ClauseArgument(AProperty, mIndex) < FScan.ClauseEnd(AProperty))) then
    begin
      FReport.Add(FScan.TokenRange(mIndex), cTexts[TTypeDeclarationsText.ClauseNotAllowed].Fmt(
        [mWord]), TRuleConfidence.High);
    end;
  end;
end;

/// <summary>Property ohne eigenen Typ (property Name; bzw. property Name read …), die eine geerbte
/// Property nur neu aufführt. Interfaces erlauben das nicht (E2206); eine Neudeklaration mit Typ ist eine
/// neue Property und übersetzt (#1328).</summary>
function TInterfaceDeclarationInvalidScan.WithoutType(AProperty: TSyntaxNode): Boolean;
var
  mIndex, mStop: Integer;
begin
  mStop := FScan.StopToken(AProperty);
  mIndex := FScan.PropertyNameToken(AProperty);
  Result := mIndex < mStop;
  if Result then
  begin
    mIndex := NextCode(FScan.Tokens, mIndex + 1, mStop);
    Result := (mIndex >= mStop) or not MatchText(FScan.Tokens[mIndex].Text, [':', '[']);
  end;
end;

// Geerbte Accessoren (property X read GetX mit GetX aus dem Vorfahr-Interface) übersetzt dcc, generisch wie
// nicht generisch (DUnitX IList<T>; ID1, ID2, ID3, #1328): Deshalb gibt es keine Prüfung auf
// E2370.
procedure TInterfaceDeclarationInvalidScan.CheckInheritedMembers(AType: TSyntaxNode; const AName: string);
var
  mOwn, mAncestor, mMember: TResolvedSymbol;
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  if not FScan.Resolver.ResolveTypeFrom(FScan.OwnUnit, AName, mOwn) or not mOwn.Found or
    (mOwn.SymbolKind <> TIndexSymbolKind.InterfaceType) or not FScan.Resolver.AncestorOf(mOwn, mAncestor) then
  begin
    Exit;
  end;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if (mChild.Kind <> TSyntaxKind.PropertyDecl) or not FScan.Unconditional(mChild) then
    begin
      Continue;
    end;
    if WithoutType(mChild) and FScan.Resolver.DeclaredMember(mAncestor, mChild.Name, mMember) and
      (mMember.SymbolKind = TIndexSymbolKind.Property_) then
    begin
      FReport.Add(FScan.PropertyRange(mChild), cTexts[TTypeDeclarationsText.PropertyRedeclared].Fmt([mChild.Name,
        mMember.Container]), TRuleConfidence.High);
    end;
  end;
end;

procedure TInterfaceDeclarationInvalidScan.ReportVarSection(ASection: TSyntaxNode);
var
  mInner: Integer;
begin
  for mInner := 0 to ASection.ChildCount - 1 do
  begin
    if ASection[mInner].Kind = TSyntaxKind.VarDecl then
    begin
      FReport.Add(FScan.FirstRange(ASection[mInner]), cTexts[TTypeDeclarationsText.NoFields].Text,
        TRuleConfidence.High);
    end;
  end;
end;

procedure TInterfaceDeclarationInvalidScan.ReportForbiddenDirectives(AHeader: TSyntaxNode);
var
  mInner: Integer;
begin
  for mInner := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mInner].Kind = TSyntaxKind.Directive) and
      MatchText(AHeader[mInner].Name, cInterfaceForbiddenDirectives) then
    begin
      FReport.Add(FScan.FirstRange(AHeader[mInner]),
        cTexts[TTypeDeclarationsText.DirectiveNotAllowed].Fmt([AHeader[mInner].Name]), TRuleConfidence.High);
    end;
  end;
end;

procedure TInterfaceDeclarationInvalidScan.CheckInterfaceMember(AChild: TSyntaxNode);
begin
  case AChild.Kind of
    TSyntaxKind.Field:
      FReport.Add(FScan.FirstRange(AChild), cTexts[TTypeDeclarationsText.NoFields].Text, TRuleConfidence.High);
    TSyntaxKind.VarSection:
      ReportVarSection(AChild);
    TSyntaxKind.Visibility:
      FReport.Add(TTextRange.Create(AChild.StartPos, AChild.EndPos),
        cTexts[TTypeDeclarationsText.DirectiveNotAllowed].Fmt([AChild.Name]), TRuleConfidence.High);
    TSyntaxKind.RoutineHeader:
      ReportForbiddenDirectives(AChild);
    TSyntaxKind.PropertyDecl:
      CheckPropertyClauses(AChild);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TInterfaceDeclarationInvalidScan.CheckInterface(AType: TSyntaxNode; const AName: string);
var
  mIndex: Integer;
begin
  // dispinterface prüft dispinterface-invalid.
  if FScan.DispKeyword(AType) >= 0 then
  begin
    Exit;
  end;
  if (AType.ChildCount > 0) and (AType[0].Kind = TSyntaxKind.TypeReference) then
  begin
    ReportNotInterface(AType[0]);
  end;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    if FScan.Unconditional(AType[mIndex]) then
    begin
      CheckInterfaceMember(AType[mIndex]);
    end;
  end;
  CheckInheritedMembers(AType, AName);
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TInterfaceDeclarationInvalidScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mBody: TSyntaxNode;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.TypeDecl then
      begin
        mBody := mNode.FindChild(TSyntaxKind.InterfaceType);
        if mBody <> nil then
        begin
          CheckInterface(mBody, mNode.Name);
        end;
        mBody := mNode.FindChild(TSyntaxKind.ClassType);
        if mBody <> nil then
        begin
          CheckClassList(mBody);
        end;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].Kind in cDeclarationKinds then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TInterfaceDeclarationInvalidScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FScan := TDeclarationScan.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FScan.Free;
  end;
end;

procedure TInterfaceDeclarationInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TInterfaceDeclarationInvalidScan;
begin
  mScan := TInterfaceDeclarationInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

{ TImplementsClauseInvalidRule }
function TImplementsClauseInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cImplementsClauseInvalidRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.ImplementsTitle].Text);
end;

type
  /// <summary>Ein Lauf von TImplementsClauseInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TImplementsClauseInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScan: TDeclarationScan;
    function Word(AIndex: Integer): string;
    procedure CheckType(AProperty: TSyntaxNode);
    procedure CheckGetter(AType: TSyntaxNode; AGetter: Integer);
    function ImplementsWord(const AWords: TArray<Integer>; out AHasRead: Boolean): Integer;
    procedure CheckClauses(AType, AProperty: TSyntaxNode; const AWords: TArray<Integer>);
    function EndsInterface(APosition, AStop: Integer; var ADepth: Integer): Boolean;
    procedure AddInterface(AFirst, AStop: Integer; const AOwner: string; var AKeys, AOwners: TArray<string>);
    procedure CollectInterfaces(AProperty: TSyntaxNode; AImplements: Integer; var AKeys, AOwners: TArray<string>);
    procedure CheckProperty(AType, AProperty: TSyntaxNode; var AKeys, AOwners: TArray<string>);
    procedure CheckResolution(AHeader: TSyntaxNode; const AKeys, AOwners: TArray<string>);
    procedure CheckClass(AType: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TImplementsClauseInvalidScan }
constructor TImplementsClauseInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TImplementsClauseInvalidScan.Word(AIndex: Integer): string;
begin
  Result := LowerCase(FScan.Tokens[AIndex].Text);
end;

procedure TImplementsClauseInvalidScan.CheckType(AProperty: TSyntaxNode);
var
  mReference: TSyntaxNode;
  mResolved: TResolvedSymbol;
begin
  mReference := AProperty.FindChild(TSyntaxKind.TypeReference);
  if (mReference = nil) or (mReference.Name = '') then
  begin
    Exit;
  end;
  // Eingebaute Typen (Integer, string …) stehen nicht im Index; ein eigener gleichnamiger Typ geht vor.
  if not FScan.Resolver.ResolveTypeFrom(FScan.OwnUnit, mReference.Name, mResolved) or not mResolved.Found then
  begin
    mResolved.Builtin := TResolverText.IsBuiltinTypeName(mReference.Name);
    if not mResolved.Builtin then
    begin
      Exit;
    end;
  end;
  if mResolved.Builtin or (mResolved.SymbolKind in [TIndexSymbolKind.RecordType, TIndexSymbolKind.EnumType]) then
  begin
    FReport.Add(TTextRange.Create(mReference.StartPos, mReference.EndPos),
      cTexts[TTypeDeclarationsText.ImplementsType].Fmt([mReference.Name]),
      TRuleConfidence.High);
  end;
end;

procedure TImplementsClauseInvalidScan.CheckGetter(AType: TSyntaxNode; AGetter: Integer);
var
  mHeader: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  mHeader := UniqueMethodHeader(AType, FScan.Tokens[AGetter].Text);
  if mHeader = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mHeader.ChildCount - 1 do
  begin
    if mHeader[mIndex].Kind <> TSyntaxKind.Directive then
    begin
      Continue;
    end;
    mName := mHeader[mIndex].Name;
    if MatchText(mName, cForeignConventions) then
    begin
      FReport.Add(FScan.TokenRange(AGetter),
        cTexts[TTypeDeclarationsText.GetterRegister].Fmt([FScan.Tokens[AGetter].Text, mName]), TRuleConfidence.High);
    end
    else if (mName = 'dynamic') or (mName = 'message') then
    begin
      FReport.Add(FScan.TokenRange(AGetter), cTexts[TTypeDeclarationsText.GetterNot].Fmt([FScan.Tokens[AGetter].Text,
        mName]), TRuleConfidence.High);
    end;
  end;
end;

/// <summary>Token des Worts implements unter den Klauselwörtern AWords, -1 ohne; AHasRead bei read.</summary>
function TImplementsClauseInvalidScan.ImplementsWord(const AWords: TArray<Integer>; out AHasRead: Boolean): Integer;
var
  mClause: Integer;
begin
  Result := -1;
  AHasRead := False;
  for mClause in AWords do
  begin
    if Word(mClause) = 'implements' then
    begin
      Result := mClause;
    end
    else if Word(mClause) = 'read' then
    begin
      AHasRead := True;
    end;
  end;
end;

// index neben implements (E2260) und Getter hinter read.
procedure TImplementsClauseInvalidScan.CheckClauses(AType, AProperty: TSyntaxNode; const AWords: TArray<Integer>);
var
  mClause, mArgument: Integer;
begin
  for mClause in AWords do
  begin
    mArgument := FScan.ClauseArgument(AProperty, mClause);
    if Word(mClause) = 'index' then
    begin
      FReport.Add(FScan.TokenRange(mClause), cTexts[TTypeDeclarationsText.ImplementsIndex].Text,
        TRuleConfidence.High);
    end
    else if (Word(mClause) = 'read') and (mArgument < FScan.ClauseEnd(AProperty)) and
      (FScan.Tokens[mArgument].Kind = TPascalTokenKind.Identifier) then
    begin
      CheckGetter(AType, mArgument);
    end;
  end;
end;

/// <summary>Endet an APosition ein Interface hinter implements (Komma auf Ebene 0 oder Ende AStop)?</summary>
function TImplementsClauseInvalidScan.EndsInterface(APosition, AStop: Integer; var ADepth: Integer): Boolean;
begin
  if APosition >= AStop then
  begin
    Exit(True);
  end;
  if FScan.Tokens[APosition].IsSymbol('<') then
  begin
    Inc(ADepth);
  end
  else if FScan.Tokens[APosition].IsSymbol('>') then
  begin
    Dec(ADepth);
  end;
  Result := (ADepth = 0) and FScan.Tokens[APosition].IsSymbol(',');
end;

/// <summary>Merkt das Interface zwischen AFirst und AStop als von AOwner umgesetzt; doppelt: E2257.</summary>
procedure TImplementsClauseInvalidScan.AddInterface(AFirst, AStop: Integer; const AOwner: string; var AKeys,
  AOwners: TArray<string>);
var
  mKey: string;
  mClause: Integer;
begin
  mKey := FScan.TypeKey(AFirst, AStop);
  for mClause := 0 to High(AKeys) do
  begin
    if AKeys[mClause] = mKey then
    begin
      FReport.Add(TTextRange.Create(FScan.Tokens[AFirst].StartPos, FScan.Tokens[AStop - 1].EndPos),
        cTexts[TTypeDeclarationsText.AlreadyImplemented].Fmt([CodeText(FScan.Tokens, AFirst, AStop),
        AOwners[mClause]]), TRuleConfidence.High);
      Exit;
    end;
  end;
  AKeys := AKeys + [mKey];
  AOwners := AOwners + [AOwner];
end;

// Interfaces hinter implements, durch Kommas getrennt.
procedure TImplementsClauseInvalidScan.CollectInterfaces(AProperty: TSyntaxNode; AImplements: Integer; var AKeys,
  AOwners: TArray<string>);
var
  mFirst, mDepth, mPosition, mStop: Integer;
begin
  mStop := FScan.ClauseEnd(AProperty);
  mFirst := NextCode(FScan.Tokens, AImplements + 1, mStop);
  mDepth := 0;
  for mPosition := mFirst to mStop do
  begin
    if not EndsInterface(mPosition, mStop, mDepth) then
    begin
      Continue;
    end;
    if mPosition > mFirst then
    begin
      AddInterface(mFirst, mPosition, AProperty.Name, AKeys, AOwners);
    end;
    mFirst := NextCode(FScan.Tokens, mPosition + 1, mStop);
  end;
end;

procedure TImplementsClauseInvalidScan.CheckProperty(AType, AProperty: TSyntaxNode; var AKeys, AOwners: TArray<string>);
var
  mWords: TArray<Integer>;
  mImplements: Integer;
  mHasRead: Boolean;
begin
  mWords := FScan.ClauseWords(AProperty);
  mImplements := ImplementsWord(mWords, mHasRead);
  if mImplements < 0 then
  begin
    Exit;
  end;
  if AType.Kind <> TSyntaxKind.ClassType then
  begin
    FReport.Add(FScan.TokenRange(mImplements), cTexts[TTypeDeclarationsText.ImplementsClassOnly].Text,
      TRuleConfidence.High);
    Exit;
  end;
  CheckType(AProperty);
  CheckClauses(AType, AProperty, mWords);
  if not mHasRead then
  begin
    FReport.Add(FScan.TokenRange(mImplements), cTexts[TTypeDeclarationsText.ImplementsReadable].Text,
      TRuleConfidence.High);
  end;
  CollectInterfaces(AProperty, mImplements, AKeys, AOwners);
end;

// Methodenzuordnung (procedure IFoo.Bar = Baz) für ein Interface mit implements-Property: E2264.
procedure TImplementsClauseInvalidScan.CheckResolution(AHeader: TSyntaxNode; const AKeys, AOwners: TArray<string>);
var
  mPrefix: string;
  mClause: Integer;
begin
  mPrefix := UpperCase(Copy(AHeader.Name, 1, LastDelimiter('.', AHeader.Name) - 1));
  mPrefix := Copy(mPrefix, LastDelimiter('.', mPrefix) + 1, MaxInt);
  for mClause := 0 to High(AKeys) do
  begin
    if AKeys[mClause] = mPrefix then
    begin
      FReport.Add(FScan.TokenRange(NextCode(FScan.Tokens, FScan.FirstToken(AHeader) + 1, FScan.StopToken(AHeader))),
        cTexts[TTypeDeclarationsText.MethodResolution].Fmt([Copy(AHeader.Name, 1, LastDelimiter('.',
          AHeader.Name) - 1), AOwners[mClause]]),
        TRuleConfidence.High);
      Exit;
    end;
  end;
end;

procedure TImplementsClauseInvalidScan.CheckClass(AType: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mKeys, mOwners: TArray<string>;
begin
  mKeys := nil;
  mOwners := nil;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if (mChild.Kind = TSyntaxKind.PropertyDecl) and FScan.Unconditional(mChild) then
    begin
      CheckProperty(AType, mChild, mKeys, mOwners);
    end;
  end;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if (mChild.Kind = TSyntaxKind.RoutineHeader) and (Pos('.', mChild.Name) > 0) and FScan.Unconditional(mChild) then
    begin
      CheckResolution(mChild, mKeys, mOwners);
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TImplementsClauseInvalidScan.Visit(ARoot: TSyntaxNode);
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
      if mNode.Kind in [TSyntaxKind.ClassType, TSyntaxKind.RecordType, TSyntaxKind.InterfaceType,
        TSyntaxKind.ObjectType, TSyntaxKind.HelperType] then
      begin
        CheckClass(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].Kind in cDeclarationKinds + [TSyntaxKind.RecordType, TSyntaxKind.InterfaceType,
          TSyntaxKind.ObjectType, TSyntaxKind.HelperType] then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TImplementsClauseInvalidScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FScan := TDeclarationScan.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FScan.Free;
  end;
end;

procedure TImplementsClauseInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TImplementsClauseInvalidScan;
begin
  mScan := TImplementsClauseInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
