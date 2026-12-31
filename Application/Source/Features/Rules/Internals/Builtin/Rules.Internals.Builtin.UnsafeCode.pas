/// <summary>Regel unsafe-code: Code, den dcc als unsicher meldet.</summary>
/// <remarks>
/// unsafe-code (#1378, Gruppe „Compiler vorab“): Code, den dcc aus der Zeit von
/// Delphi für .NET als unsicher meldet. dcc schaltet diese Warnungen ab Werk
/// ab; die Regel meldet nur, wo sie wie bei dcc an sind
/// ({$WARN UNSAFE_CODE ON}, DCC_UNSAFE_CODE = true in der .dproj usw., siehe
/// Rules.Internals.WarnSwitches):
///   @-Operator        @mWert auf eine Variable, ein Feld oder einen Parameter
///                     mit bekanntem Typ (wie W1047, UNSAFE_CODE). @ auf
///                     Routinen und Methoden bleibt still.
///   Umwandlung        TObject(mZeiger) bzw. TKunde(mZeiger) von einem
///                     untypisierten Pointer in eine Klasse (wie W1048,
///                     UNSAFE_CAST). TObject gilt auch ohne System im Index,
///                     solange der Name sich auf nichts anderes auflöst.
///                     Typisierte Zeiger, Umwandlungen als Argument
///                     (TObject(Pointer(I))) und Interfaces bleiben still.
/// Gemeldet wird nur, wenn der Typ sicher bekannt ist und seine Deklaration
/// immer mit der Stelle übersetzt wird (TTypedScope).
/// </remarks>
unit Rules.Internals.Builtin.UnsafeCode;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cUnsafeCodeRuleId = 'unsafe-code';

type
  TUnsafeCodeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regel TUnsafeCodeRule in ARegistry ein.</summary>
procedure RegisterUnsafeCodeRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.TypedScope,
  Rules.Internals.WarnSwitches,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TUnsafeCodeText = (Title, AtOperator, PointerCast);

const
  cTexts: array[TUnsafeCodeText] of TAtlasText = (
    (De: 'Unsicherer Code: @-Operator oder Umwandlung von Pointer in eine Klasse (wie W1047, W1048)';
     En: 'Unsafe code: @ operator or cast from Pointer to a class (like W1047, W1048)'),
    (De: '@%s: Der @-Operator ist unsicherer Code (wie W1047).';
     En: '@%s: the @ operator is unsafe code (like W1047).'),
    (De: 'Umwandlung von Pointer nach %s ist unsicher (wie W1048).';
     En: 'Cast from Pointer to %s is unsafe (like W1048).'));

{$SCOPEDENUMS OFF}

const
  cUnsafeCode = 'UNSAFE_CODE';
  cUnsafeCast = 'UNSAFE_CAST';

/// <summary>Echte Klasse (kein Interface, keine Klassenreferenz, kein generischer Parameter).</summary>
function IsPlainClass(const ASymbol: TResolvedSymbol): Boolean;
var
  mText: string;
  mEqual: Integer;
begin
  Result := not ASymbol.Builtin and (ASymbol.SymbolKind = TIndexSymbolKind.ClassType) and (ASymbol.TypeParams = '');
  if not Result then
  begin
    Exit;
  end;
  // Klassenreferenzen (class of) führt der Index als ClassType ohne Vorfahren.
  mText := LowerCase(ASymbol.Signature);
  mEqual := Pos('=', mText);
  Result := not ((mEqual > 0) and StartsStr('class of', Trim(Copy(mText, mEqual + 1, MaxInt))));
end;

type
  /// <summary>Ein Lauf von unsafe-code über eine Unit.</summary>
  TUnsafeCodeScan = class
  private
    /// <summary>Datei, Baum und Optionen der geprüften Unit.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Stand der Warnungsschalter in Projekt und Unit.</summary>
    FSwitches: TRuleWarnSwitches;
    /// <summary>Typauflösung; nil, bis feststeht, dass eine der Warnungen an ist.</summary>
    FScope: TTypedScope;
    /// <summary>Meldet AMessage an ANode, wenn die Warnung AName dort an ist.</summary>
    procedure Report(ANode: TSyntaxNode; const AName, AMessage: string);
    /// <summary>Meldet den @-Operator ANode auf eine Variable oder ein Feld mit bekanntem Typ.</summary>
    procedure CheckAddress(ANode: TSyntaxNode);
    /// <summary>Name der Klasse, in die der Aufruf ANode umwandelt; False, wenn ANode sicher keine Umwandlung in eine
    /// Klasse ist oder das nicht sicher feststeht.</summary>
    function TargetClass(ANode: TSyntaxNode; out AName: string): Boolean;
    /// <summary>Meldet den Aufruf ANode, wenn er einen untypisierten Pointer in eine Klasse umwandelt.</summary>
    procedure CheckCast(ANode: TSyntaxNode);
    /// <summary>Prüft jeden @-Operator und jeden Aufruf unter ARoot.</summary>
    procedure Visit(ARoot: TSyntaxNode);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt die Hilfsobjekte des Laufs frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

{ TUnsafeCodeScan }

constructor TUnsafeCodeScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FSwitches := TRuleWarnSwitches.Create(AContext);
end;

destructor TUnsafeCodeScan.Destroy;
begin
  FScope.Free;
  FSwitches.Free;
  inherited;
end;

procedure TUnsafeCodeScan.Report(ANode: TSyntaxNode; const AName, AMessage: string);
var
  mState: TRuleWarnState;
  mSeverity: TRuleSeverity;
begin
  mState := FSwitches.StateAt(AName, False, FScope.TokenAtPosition(ANode.StartPos));
  if not TRuleWarnSwitches.Reported(mState) then
  begin
    Exit;
  end;
  mSeverity := TRuleSeverity.Default;
  if mState = TRuleWarnState.AsError then
  begin
    mSeverity := TRuleSeverity.Error;
  end;
  FReport.AddWithSeverity(TTextRange.Create(ANode.StartPos, ANode.EndPos), AMessage, mSeverity, nil);
end;

procedure TUnsafeCodeScan.CheckAddress(ANode: TSyntaxNode);
var
  mOperand: TSyntaxNode;
  mSymbol, mType: TResolvedSymbol;
begin
  if ANode.ChildCount <> 1 then
  begin
    Exit;
  end;
  mOperand := TSyntaxNodes.Unparen(ANode[0]);
  if (mOperand = nil) or (mOperand.Kind <> TSyntaxKind.Identifier) then
  begin
    Exit;
  end;
  if not FScope.SureType(mOperand, mSymbol, mType) or mSymbol.IsType or
    not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field]) then
  begin
    Exit;
  end;
  Report(ANode, cUnsafeCode, cTexts[TUnsafeCodeText.AtOperator].Fmt([mOperand.Name]));
end;

function TUnsafeCodeScan.TargetClass(ANode: TSyntaxNode; out AName: string): Boolean;
var
  mTargetSymbol, mTargetType: TResolvedSymbol;
begin
  AName := '';
  if FScope.SureType(ANode, mTargetSymbol, mTargetType) then
  begin
    Result := mTargetSymbol.IsType and IsPlainClass(mTargetType);
    if Result then
    begin
      AName := mTargetType.Name;
    end;
    Exit;
  end;
  // TObject ohne System im Index (Linter ohne RTL): nur, wenn der Name nichts anderes meint.
  Result := (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'TObject') and
    not FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode[0].StartPos).Found;
  if Result then
  begin
    AName := 'TObject';
  end;
end;

procedure TUnsafeCodeScan.CheckCast(ANode: TSyntaxNode);
var
  mArgument: TSyntaxNode;
  mSourceSymbol, mSourceType: TResolvedSymbol;
  mTarget: string;
begin
  // T(X): Bezeichner bzw. qualifizierter Name ohne Typargumente und genau ein Argument.
  if (ANode.ChildCount <> 2) or not (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    (ANode[0].FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  if not TargetClass(ANode, mTarget) then
  begin
    Exit;
  end;
  mArgument := TSyntaxNodes.Unparen(ANode[1]);
  if not FScope.SureType(mArgument, mSourceSymbol, mSourceType) or mSourceSymbol.IsType or
    not mSourceType.Builtin or not SameText(mSourceType.Name, 'Pointer') then
  begin
    Exit;
  end;
  Report(ANode, cUnsafeCast, cTexts[TUnsafeCodeText.PointerCast].Fmt([mTarget]));
end;

procedure TUnsafeCodeScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AddressOf then
      begin
        CheckAddress(mNode);
      end
      else if mNode.Kind = TSyntaxKind.Call then
      begin
        CheckCast(mNode);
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

procedure TUnsafeCodeScan.Run;
begin
  // Ohne eingeschaltete Warnung gibt es nichts zu melden; der Baum wird dann gar nicht aufgelöst.
  if not TRuleWarnSwitches.Reported(FSwitches.ProjectState(cUnsafeCode, False)) and
    not TRuleWarnSwitches.Reported(FSwitches.ProjectState(cUnsafeCast, False)) and
    not FSwitches.MentionsAny([cUnsafeCode, cUnsafeCast]) then
  begin
    Exit;
  end;
  FScope := TTypedScope.Create(FContext);
  Visit(FContext.Tree.Root);
end;

{ TUnsafeCodeRule }

function TUnsafeCodeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUnsafeCodeRuleId, TRuleSeverity.Warning,
    cTexts[TUnsafeCodeText.Title].Text);
end;

procedure TUnsafeCodeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TUnsafeCodeScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TUnsafeCodeScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

procedure RegisterUnsafeCodeRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TUnsafeCodeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.UnsafeCode', cTexts);

end.
