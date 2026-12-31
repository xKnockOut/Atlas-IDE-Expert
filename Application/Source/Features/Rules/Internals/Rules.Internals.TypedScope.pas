/// <summary>Gemeinsamer Rahmen der Regeln, die Typen von Ausdrücken brauchen: Namensauflösung und
/// Konstantenwerte.</summary>
/// <remarks>
/// Gemeinsamer Rahmen der Regeln, die Typen von Ausdrücken brauchen (#1024,
/// #1129): Namensauflösung über den gepinnten Baum, Konstantenwerte und die
/// Prüfung, ob eine Deklaration immer mit einer Stelle übersetzt wird. Gemeldet
/// wird nur, was sicher bekannt ist.
/// </remarks>
unit Rules.Internals.TypedScope;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ConstantValues,
  Atlas.Common.Semantics.ExpressionTypes;

type
  /// <summary>Namensauflösung und Konstantenwerte für eine Prüfung; pinnt den Baum des Kontexts bis Destroy.
  /// </summary>
  TTypedScope = class
  private
    FContext: TRuleContext;
    FFileName: string;
    // Hält einen eigenen Cache, wenn Check ohne Engine läuft; der Resolver lebt so lange wie er.
    FCache: IRuleDerivedCache;
    FResolver: TNameResolver;
    FValues: TConstantValues;
    FPaths: TArray<string>;
    FTokens: TArray<TPascalToken>;
  public
    /// <summary>Typbereich der Datei aus AContext mit dem Resolver des Laufs.</summary>
    constructor Create(const AContext: TRuleContext);
    destructor Destroy; override;
    /// <summary>Quelltext von ANode, Leerraum zu einem Leerzeichen zusammengefasst.</summary>
    function Text(ANode: TSyntaxNode): string;
    /// <summary>Index des ersten Tokens, das bei APosition oder dahinter beginnt.</summary>
    function TokenAtPosition(const APosition: TTextPosition): Integer;
    /// <summary>Bedingungspfad der Stelle ANode (Zweige von {$IFDEF} … {$ELSE}, siehe TConditionalBranches); '' ohne
    /// bedingte Übersetzung. Zwei Stellen mit gleichem Pfad werden immer zusammen übersetzt.</summary>
    function PathOf(ANode: TSyntaxNode): string;
    /// <summary>Wird die Deklaration ASymbol immer übersetzt, wenn ANode übersetzt wird?</summary>
    function DeclarationSure(const ASymbol: TResolvedSymbol; ANode: TSyntaxNode): Boolean;
    /// <summary>Deklaration und Typ von ANode wie TNameResolver.NodeType, aber nur bei sicher bekanntem Typ und
    /// einer Deklaration, die immer mit ANode übersetzt wird.</summary>
    function SureType(ANode: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
    /// <summary>Steht der Interface-Typ ATypeName unter diesem Namen auch in dieser Unit zur Verfügung?</summary>
    function InterfaceVisible(const ATypeName: string): Boolean;
    /// <summary>Namensauflösung des Laufs.</summary>
    property Resolver: TNameResolver read FResolver;
    /// <summary>Konstantenwerte der Datei.</summary>
    property Values: TConstantValues read FValues;
    /// <summary>Dateiname, unter dem der Resolver die geprüfte Datei kennt.</summary>
    property FileName: string read FFileName;
    /// <summary>Token der geprüften Datei.</summary>
    property Tokens: TArray<TPascalToken> read FTokens;
  end;

  /// <summary>Grundlage eines Laufs einer Regel über eine Unit, der Ausdruckstypen braucht: Kontext, Bericht und
  /// der Typbereich der Unit, angelegt im Konstruktor und freigegeben in Destroy. Check prüft vorher, dass der
  /// Kontext einen Baum hat.</summary>
  TTypedScopeRun = class
  protected
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScope: TTypedScope;
  public
    /// <summary>Lauf über AContext mit Bericht AReport; legt den Typbereich der Unit an.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
  end;

  /// <summary>Wie TTypedScopeRun, dazu die Ausdruckstypen der Unit ohne Umwandlungen und Konstantenwerte (nur
  /// der deklarierte Typ zählt).</summary>
  TTypedExpressionRun = class(TTypedScopeRun)
  protected
    FTypes: TExpressionTypes;
    /// <summary>Typname von ANode: der Basistyp, wenn es einen gibt, sonst der Typ; '' bei unbekanntem Typ.
    /// </summary>
    function TypeNameOf(ANode: TSyntaxNode): string;
    /// <summary>Prüft einen Aufruf (Kind Call) der Unit; RunCalls ruft sie für jeden Aufruf. Die Vorgabe tut nichts.
    /// </summary>
    procedure CheckCall(ACall: TSyntaxNode); virtual;
  public
    /// <summary>Wie TTypedScopeRun.Create, dazu die Ausdruckstypen der Unit.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    /// <summary>Ruft CheckCall für jeden Aufruf des Baums der Unit.</summary>
    procedure RunCalls;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.ExpressionTypes.Contract,
  Rules.Internals.Trees;

{ TTypedScope }

constructor TTypedScope.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
  FFileName := AContext.ResolverFileName;
  FTokens := AContext.Tree.Tokens;
  FPaths := TConditionalBranches.Paths(FTokens);
  // Der Resolver des Laufs (TRuleDerived.Resolver): Seine Antworten teilen sich alle Regeln einer Datei.
  FCache := TRuleDerived.Open(AContext);
  FResolver := TRuleDerived.Resolver(FCache, AContext);
  FResolver.PinTree(AContext.Tree, FFileName);
  FValues := TConstantValues.Create(AContext.Tree, FFileName, AContext.Index, FResolver);
end;

destructor TTypedScope.Destroy;
begin
  FValues.Free;
  // Der Resolver gehört dem Cache.
  if FResolver <> nil then
  begin
    FResolver.UnpinTree;
  end;
  FCache := nil;
  inherited;
end;

function TTypedScope.Text(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
  mSpace: Boolean;
  mRaw: string;
begin
  mRaw := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  Result := '';
  mSpace := False;
  for mIndex := 1 to Length(mRaw) do
  begin
    if CharInSet(mRaw[mIndex], [' ', #9, #10, #13]) then
    begin
      mSpace := True;
    end
    else
    begin
      if mSpace and (Result <> '') then
      begin
        Result := Result + ' ';
      end;
      mSpace := False;
      Result := Result + mRaw[mIndex];
    end;
  end;
end;

function TTypedScope.TokenAtPosition(const APosition: TTextPosition): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := Length(FTokens);
  while mLow < mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if (FTokens[mMiddle].StartPos.Line < APosition.Line) or ((FTokens[mMiddle].StartPos.Line = APosition.Line) and
      (FTokens[mMiddle].StartPos.Character < APosition.Character)) then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
  Result := mLow;
end;

function TTypedScope.PathOf(ANode: TSyntaxNode): string;
begin
  Result := TConditionalBranches.PathAt(FPaths, TokenFrom(FTokens, ANode.StartOffset));
end;

function TTypedScope.DeclarationSure(const ASymbol: TResolvedSymbol; ANode: TSyntaxNode): Boolean;
var
  mUse: Integer;
begin
  if ASymbol.Condition <> '' then
  begin
    Exit(False);
  end;
  if (ASymbol.Kind <> TResolvedKind.Local) and (ASymbol.FileName <> '') and
    not TPathKeys.Same(ASymbol.FileName, FFileName) then
  begin
    Exit(True);
  end;
  // Deklaration in dieser Datei: Der Baum enthält beide Zweige von {$IFDEF} … {$ELSE}.
  if FPaths = nil then
  begin
    Exit(True);
  end;
  mUse := TokenFrom(FTokens, ANode.StartOffset);
  Result := TConditionalBranches.Implies(TConditionalBranches.PathAt(FPaths, mUse),
    TConditionalBranches.PathAt(FPaths, TokenAtPosition(ASymbol.Range.StartPos)));
end;

function TTypedScope.InterfaceVisible(const ATypeName: string): Boolean;
var
  mType: TResolvedSymbol;
begin
  Result := FResolver.ResolveTypeTextFrom(TRuleDerived.UnitIndex(FCache, FContext), ATypeName, mType) and
    (mType.SymbolKind = TIndexSymbolKind.InterfaceType);
end;

function TTypedScope.SureType(ANode: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
var
  mTypeFound: Boolean;
begin
  Result := (ANode <> nil) and (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call,
    TSyntaxKind.IndexAccess]) and FResolver.NodeType(FContext.Tree, FFileName, ANode, ASymbol, AType, mTypeFound) and
    mTypeFound and (ASymbol.Kind <> TResolvedKind.UnitName) and DeclarationSure(ASymbol, ANode);
end;

{ TTypedScopeRun }

constructor TTypedScopeRun.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FScope := TTypedScope.Create(AContext);
end;

destructor TTypedScopeRun.Destroy;
begin
  FScope.Free;
  inherited Destroy;
end;

{ TTypedExpressionRun }

constructor TTypedExpressionRun.Create(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TExpressionTypeOptions;
begin
  inherited Create(AContext, AReport);
  mOptions := TExpressionTypeOptions.Default;
  mOptions.Conversions := False;
  mOptions.ConstValue := False;
  FTypes := TExpressionTypes.Create(FScope.Resolver, AContext.Tree, FScope.FileName, AContext.Text, AContext.Index,
    mOptions);
end;

destructor TTypedExpressionRun.Destroy;
begin
  FTypes.Free;
  inherited Destroy;
end;

procedure TTypedExpressionRun.CheckCall(ACall: TSyntaxNode);
begin
  // Ableitungen, die Aufrufe prüfen, überschreiben das.
end;

procedure TTypedExpressionRun.RunCalls;
var
  mCall: TSyntaxNode;
begin
  for mCall in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.Call) do
  begin
    CheckCall(mCall);
  end;
end;

function TTypedExpressionRun.TypeNameOf(ANode: TSyntaxNode): string;
var
  mInfo: TExpressionTypeInfo;
begin
  mInfo := FTypes.Describe(ANode);
  Result := '';
  if mInfo.Found then
  begin
    Result := mInfo.TypeName;
    if mInfo.BaseName <> '' then
    begin
      Result := mInfo.BaseName;
    end;
  end;
end;

end.
