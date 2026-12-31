/// <summary>Regel default-property-invalid: default-Property falsch deklariert oder fehlt.</summary>
/// <remarks>
/// Regel default-property-invalid aus Rules.Internals.Builtin.Properties (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Properties.DefaultPropertyInvalid;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cDefaultPropertyInvalidRuleId = 'default-property-invalid';

type
  TDefaultPropertyInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Properties.Shapes,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Properties.Shared;

/// <summary>Property mit default-Angabe in einem Typ, aktiv?</summary>
function IsDefaultProperty(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Kind = TIndexSymbolKind.Property_) and ASymbol.IsDefault and (ASymbol.Container <> '') and
    not ASymbol.Unavailable;
end;

/// <summary>Zwei default-Properties desselben Typs mit Typ und ohne Bedingung: vergleichbar?</summary>
function Comparable(const AEarlier, ASymbol: TIndexSymbol): Boolean;
begin
  Result := SameText(AEarlier.Container, ASymbol.Container) and (ASymbol.TypeName <> '') and
    (AEarlier.TypeName <> '') and (AEarlier.Condition = '') and (ASymbol.Condition = '');
end;

/// <summary>Nennt die Signatur des Helpers AHelper einen Typ der Kette AChain?</summary>
function HelperNames(const AHelper: TIndexSymbol; const AChain: TArray<TSymbolLocation>): Boolean;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in AChain do
  begin
    if ContainsText(' ' + AHelper.Signature + ' ', ' ' + mLocation.Symbol.Name + ' ') or
      ContainsText(AHelper.Signature, ' ' + mLocation.Symbol.Name + ')') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

type
  /// <summary>Ein Lauf von default-property-invalid über eine Datei.</summary>
  TDefaultPropertyScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FTokens: TArray<TPascalToken>;
    FAncestry: TAncestry;
    FResolver: TNameResolver;
    FFileName: string;
    /// <summary>Token "default" hinter dem Semikolon der Property ASymbol; -1 ohne.</summary>
    function DefaultToken(const ASymbol: TIndexSymbol): Integer;
    function SameIndexTypes(const A, B: TIndexSymbol): Boolean;
    /// <summary>Anfang der Typdeklaration, in der ASymbol steht (die innerste mit dem Namen seines Containers);
    /// False ohne.</summary>
    function OwnerStart(const ASymbol: TIndexSymbol; out AStart: TTextPosition): Boolean;
    /// <summary>Stehen beide Properties im selben Typ? IList und IList&lt;T&gt; (JclContainerIntf) haben denselben
    /// Containernamen, sind aber zwei Typen mit je eigener default-Property.</summary>
    function SameOwner(const A, B: TIndexSymbol): Boolean;
    /// <summary>Meldet E2131, wenn ASymbol mit der früheren default-Property AEarlier kollidiert.</summary>
    function ReportsConflict(const ARange: TTextRange; const AEarlier, ASymbol: TIndexSymbol): Boolean;
    procedure CheckDeclaration(const ASymbol: TIndexSymbol; var ASeen: TArray<TIndexSymbol>);
    /// <summary>E2132 (default an einer Property ohne Index) und E2131 (zweite default-Property mit gleichen
    /// Indextypen) aus dem Index der Datei.</summary>
    procedure CheckDeclarations;
    function ChainHasDefault(const AChain: TArray<TSymbolLocation>): Boolean;
    /// <summary>Könnte ein Class-Helper der Datei die default-Property für einen Typ der Kette liefern?</summary>
    function HelperMayProvide(const AChain: TArray<TSymbolLocation>): Boolean;
    /// <summary>Hat die Klasse ATypeName (oder ein Vorfahr) eine default-Property? False ohne sichere Aussage.
    /// </summary>
    function LacksDefault(const ATypeName: string): Boolean;
    /// <summary>E2149: Obj[I] auf einer Klasse ohne default-Property.</summary>
    procedure CheckAccess(ANode: TSyntaxNode);
    procedure VisitBodies;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TDefaultPropertyScan }
constructor TDefaultPropertyScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCache := TRuleDerived.Open(AContext);
  FTokens := TRuleDerived.ActiveCodeTokens(FCache, AContext);
  FFileName := AContext.ResolverFileName;
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FCache, AContext));
end;

destructor TDefaultPropertyScan.Destroy;
begin
  FAncestry.Free;
  inherited;
end;

function TDefaultPropertyScan.DefaultToken(const ASymbol: TIndexSymbol): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FTokens) - 1 do
  begin
    if (FTokens[mIndex].StartPos.Line >= ASymbol.Range.StartPos.Line) and
      (FTokens[mIndex].StartPos.Line <= ASymbol.Range.EndPos.Line) and FTokens[mIndex].IsSymbol(';') and
      IsWord(FTokens[mIndex + 1], 'default') then
    begin
      Exit(mIndex + 1);
    end;
  end;
  Result := -1;
end;

function TDefaultPropertyScan.SameIndexTypes(const A, B: TIndexSymbol): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A.ParamTypes) = Length(B.ParamTypes);
  mIndex := 0;
  while Result and (mIndex <= High(A.ParamTypes)) do
  begin
    Result := FAncestry.SameType(A.ParamTypes[mIndex], B.ParamTypes[mIndex], nil);
    Inc(mIndex);
  end;
end;

function TDefaultPropertyScan.OwnerStart(const ASymbol: TIndexSymbol; out AStart: TTextPosition): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  Result := False;
  AStart := Default(TTextPosition);
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
      TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType]) and SameText(mSymbol.Name, ASymbol.Container) and
      mSymbol.Range.Contains(ASymbol.Range.StartPos) and (not Result or (mSymbol.Range.StartPos.Line > AStart.Line) or
      ((mSymbol.Range.StartPos.Line = AStart.Line) and (mSymbol.Range.StartPos.Character > AStart.Character))) then
    begin
      AStart := mSymbol.Range.StartPos;
      Result := True;
    end;
  end;
end;

function TDefaultPropertyScan.SameOwner(const A, B: TIndexSymbol): Boolean;
var
  mStartA, mStartB: TTextPosition;
begin
  Result := True;
  if OwnerStart(A, mStartA) and OwnerStart(B, mStartB) then
  begin
    Result := (mStartA.Line = mStartB.Line) and (mStartA.Character = mStartB.Character);
  end;
end;

function TDefaultPropertyScan.ReportsConflict(const ARange: TTextRange; const AEarlier,
  ASymbol: TIndexSymbol): Boolean;
begin
  Result := Comparable(AEarlier, ASymbol) and SameOwner(AEarlier, ASymbol);
  if not Result then
  begin
    Exit;
  end;
  // Überladene default-Properties gleichen Namens unterscheiden sich in den Indextypen; zwei verschiedene Namen
  // lässt dcc nie zu (Cm.E2131, #1380).
  if not SameText(AEarlier.Name, ASymbol.Name) then
  begin
    FReport.Add(ARange, cTexts[TPropertiesText.DefaultExists].Fmt([ASymbol.Container, AEarlier.Name]),
      TRuleConfidence.High);
  end
  else if SameIndexTypes(AEarlier, ASymbol) then
  begin
    FReport.Add(ARange, cTexts[TPropertiesText.DefaultSameIndex].Fmt(
      [ASymbol.Container, AEarlier.Name]), TRuleConfidence.High);
  end
  else
  begin
    Result := False;
  end;
end;

procedure TDefaultPropertyScan.CheckDeclaration(const ASymbol: TIndexSymbol; var ASeen: TArray<TIndexSymbol>);
var
  mToken: Integer;
  mRange: TTextRange;
  mEarlier: TIndexSymbol;
begin
  mToken := DefaultToken(ASymbol);
  if mToken < 0 then
  begin
    Exit;
  end;
  mRange := TTextRange.Create(FTokens[mToken].StartPos, FTokens[mToken].EndPos);
  // Ohne Typ übernimmt eine Neudeklaration (property Items; default;) die Indexparameter des Vorfahren.
  if (ASymbol.MaxArgs = 0) and (ASymbol.TypeName <> '') then
  begin
    FReport.Add(mRange, cTexts[TPropertiesText.DefaultArrayOnly].Text, TRuleConfidence.High);
    Exit;
  end;
  for mEarlier in ASeen do
  begin
    if ReportsConflict(mRange, mEarlier, ASymbol) then
    begin
      Break;
    end;
  end;
  ASeen := ASeen + [ASymbol];
end;

procedure TDefaultPropertyScan.CheckDeclarations;
var
  mSymbol: TIndexSymbol;
  mSeen: TArray<TIndexSymbol>;
begin
  mSeen := nil;
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if IsDefaultProperty(mSymbol) then
    begin
      CheckDeclaration(mSymbol, mSeen);
    end;
  end;
end;

function TDefaultPropertyScan.ChainHasDefault(const AChain: TArray<TSymbolLocation>): Boolean;
var
  mLocation: TSymbolLocation;
  mMember: TIndexSymbol;
begin
  for mLocation in AChain do
  begin
    for mMember in FAncestry.Members(mLocation) do
    begin
      if (mMember.Kind = TIndexSymbolKind.Property_) and mMember.IsDefault then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TDefaultPropertyScan.HelperMayProvide(const AChain: TArray<TSymbolLocation>): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.HelperType) and HelperNames(mSymbol, AChain) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TDefaultPropertyScan.LacksDefault(const ATypeName: string): Boolean;
var
  mOwn: TSymbolLocation;
  mChain: TArray<TSymbolLocation>;
  mComplete, mObjectMissing: Boolean;
begin
  Result := False;
  if not FAncestry.FindClass(ATypeName, mOwn) or (mOwn.Symbol.Kind <> TIndexSymbolKind.ClassType) then
  begin
    Exit;
  end;
  mChain := [mOwn] + FAncestry.Ancestors(mOwn.Symbol.Name, mComplete, mObjectMissing);
  Result := mComplete and not ChainHasDefault(mChain) and not HelperMayProvide(mChain);
end;

procedure TDefaultPropertyScan.CheckAccess(ANode: TSyntaxNode);
var
  mBase: TSyntaxNode;
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  mBase := ANode[0];
  if not (mBase.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Call]) then
  begin
    Exit;
  end;
  if not FResolver.NodeType(FContext.Tree, FFileName, mBase, mSymbol, mTypeInfo, mTypeFound) or not mTypeFound or
    mSymbol.IsType or (mTypeInfo.SymbolKind <> TIndexSymbolKind.ClassType) or mTypeInfo.Builtin then
  begin
    Exit;
  end;
  // Bei einer Array-Property (Items[I]) ist Base selbst schon der indizierte Zugriff.
  if ((mSymbol.SymbolKind <> TIndexSymbolKind.Property_) or (mSymbol.MaxArgs <= 0) or
    (mBase.Kind = TSyntaxKind.IndexAccess)) and LacksDefault(mTypeInfo.Name) then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TPropertiesText.NoDefault].Fmt([mTypeInfo.Name,
      mSymbol.Name]), TRuleConfidence.High);
  end;
end;

procedure TDefaultPropertyScan.VisitBodies;
var
  mStack: TArray<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mStack := [FContext.Tree.Root];
  while mStack <> nil do
  begin
    mNode := mStack[High(mStack)];
    SetLength(mStack, Length(mStack) - 1);
    if (mNode.Kind = TSyntaxKind.IndexAccess) and (mNode.ChildCount > 1) then
    begin
      CheckAccess(mNode);
    end;
    for mIndex := mNode.ChildCount - 1 downto 0 do
    begin
      mStack := mStack + [mNode[mIndex]];
    end;
  end;
end;

procedure TDefaultPropertyScan.Run;
begin
  CheckDeclarations;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  FResolver := TRuleDerived.Resolver(FCache, FContext);
  FResolver.PinTree(FContext.Tree, FFileName);
  try
    VisitBodies;
  finally
    FResolver.UnpinTree;
  end;
end;

{ TDefaultPropertyInvalidRule }
function TDefaultPropertyInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDefaultPropertyInvalidRuleId, TRuleSeverity.Error,
    cTexts[TPropertiesText.DefaultTitle].Text);
end;

procedure TDefaultPropertyInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDefaultPropertyScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TDefaultPropertyScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
