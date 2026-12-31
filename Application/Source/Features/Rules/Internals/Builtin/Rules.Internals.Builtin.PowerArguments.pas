/// <summary>Regel power-integer-arguments: Power mit ganzzahligen Argumenten.</summary>
/// <remarks>
/// Regel power-integer-arguments (#3318, Gruppe Fehler finden):
///   Power(A, B) aus System.Math, beide Argumente sicher ganzzahlig (Ganzzahl-Literal, Konstante mit
///   ganzzahligem Wert, Variable bzw. Ausdruck der Typen Integer, Cardinal, Byte … oder eine Rechnung daraus mit
///   + - * div mod and or xor shl shr). Delphi wählt dann die Single-Überladung: nur etwa sieben gültige Stellen,
///   aus 0,5 wird 0,500000007. Free Pascal rechnet hier genauer, Tests unter FPC bleiben grün. Auch Math.Power und
///   System.Math.Power. Still bei Gleitkomma oder unbekanntem Typ auf einer Seite, bei Int64, NativeInt und UInt64
///   (welche Überladung Delphi dann nimmt, ist nicht nachgemessen), mit Typargument, ohne System.Math bzw. Math in
///   uses und wenn die Namensauflösung ein Power außerhalb von System.Math findet (eigene Routine).
///   Korrektur (sicher): beide Argumente in Double(...) setzen.
/// </remarks>
unit Rules.Internals.Builtin.PowerArguments;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cPowerIntegerArgumentsRuleId = 'power-integer-arguments';

type
  TPowerIntegerArgumentsRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterPowerArgumentsRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TPowerText = (Title, Explanation, Fix);

const
  cTexts: array[TPowerText] of TAtlasText = (
    (De: 'Power mit ganzzahligen Argumenten'; En: 'Power with integer arguments'),
    (De: '%s hat nur ganzzahlige Argumente: Delphi nimmt die Single-Fassung (etwa sieben gültige Stellen, aus 0,5 ' +
      'wird 0,500000007), Free Pascal rechnet genauer. Beide Argumente in Double(...) setzen.';
     En: '%s has only integer arguments: Delphi picks the Single overload (about seven significant digits, 0.5 ' +
      'becomes 0.500000007), Free Pascal is more precise. Wrap both arguments in Double(...).'),
    (De: 'Argumente in Double(...) setzen'; En: 'Wrap the arguments in Double(...)'));

{$SCOPEDENUMS OFF}

const
  cPowerNames: array[0..2] of string = ('Power', 'Math.Power', 'System.Math.Power');
  cMathUnits: array[0..1] of string = ('System.Math', 'Math');
  // Ganzzahltypen bis 32 Bit: Für sie wählt Delphi bei Power nachweislich die Single-Fassung.
  cIntegerTypes: array[0..11] of string = ('Integer', 'Cardinal', 'LongInt', 'LongWord', 'SmallInt', 'Word',
    'ShortInt', 'Byte', 'FixedInt', 'FixedUInt', 'UInt32', 'Int32');
  // Operatoren, die aus zwei Ganzzahlen wieder eine Ganzzahl machen (nicht /).
  cIntegerOperators: array[0..9] of string = ('+', '-', '*', 'div', 'mod', 'and', 'or', 'xor', 'shl', 'shr');
  cSignOperators: array[0..2] of string = ('+', '-', 'not');

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TPowerCheck = class(TTypedExpressionRun)
  private
    /// <summary>Ist ANode sicher ein ganzzahliger Ausdruck bis 32 Bit?</summary>
    function IsInteger(ANode: TSyntaxNode): Boolean;
    /// <summary>Ruft ACall das Power aus System.Math auf (Name, kein Typargument, zwei Argumente)?</summary>
    function IsRtlPower(ACall: TSyntaxNode): Boolean;
  protected
    procedure CheckCall(ACall: TSyntaxNode); override;
  end;

/// <summary>Typname ohne vorangestelltes System.</summary>
function PlainTypeName(const AName: string): string;
begin
  Result := AName;
  if StartsText('System.', Result) then
  begin
    Result := Copy(Result, Length('System.') + 1, MaxInt);
  end;
end;

{ TPowerCheck }

function TPowerCheck.IsInteger(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
  mValue: Int64;
begin
  mNode := TSyntaxNodes.Unparen(ANode);
  if mNode = nil then
  begin
    Exit(False);
  end;
  if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.ChildCount = 2) then
  begin
    Exit(MatchText(mNode.Name, cIntegerOperators) and IsInteger(mNode[0]) and IsInteger(mNode[1]));
  end;
  if (mNode.Kind = TSyntaxKind.UnaryExpr) and (mNode.ChildCount = 1) then
  begin
    Exit(MatchText(mNode.Name, cSignOperators) and IsInteger(mNode[0]));
  end;
  // Literale und Konstanten: Der Wert entscheidet (10, $10, cBasis), Gleitkomma hat keinen ganzzahligen Wert.
  if FScope.Values.EvaluateNode(mNode, mValue) then
  begin
    Exit((mValue >= Low(Integer)) and (mValue <= High(Cardinal)));
  end;
  Result := MatchText(PlainTypeName(TypeNameOf(mNode)), cIntegerTypes);
end;

function TPowerCheck.IsRtlPower(ACall: TSyntaxNode): Boolean;
var
  mName: string;
  mSymbol: TResolvedSymbol;
begin
  Result := False;
  if (ACall.ChildCount <> 3) or (ACall.FindChild(TSyntaxKind.GenericArgs) <> nil) or
    (ACall[0].FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  mName := TSyntaxNodes.DottedName(ACall[0]);
  if not MatchText(mName, cPowerNames) then
  begin
    Exit;
  end;
  if ACall[0].Kind = TSyntaxKind.Identifier then
  begin
    // Ein Power der eigenen Unit oder einer anderen Bibliothek ist nicht das der RTL.
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ACall[0].StartPos);
    if mSymbol.Found and not MatchText(mSymbol.UnitName, cMathUnits) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

procedure TPowerCheck.CheckCall(ACall: TSyntaxNode);
var
  mFix: TRuleFix;
  mBase, mExponent: TSyntaxNode;
begin
  if not IsRtlPower(ACall) then
  begin
    Exit;
  end;
  mBase := ACall[1];
  mExponent := ACall[2];
  if not IsInteger(mBase) or not IsInteger(mExponent) then
  begin
    Exit;
  end;
  mFix := TRuleFix.Create(cTexts[TPowerText.Fix].Text, [
    TTextEdit.Create(TTextRange.Create(mBase.StartPos, mBase.EndPos), 'Double(' + FScope.Text(mBase) + ')'),
    TTextEdit.Create(TTextRange.Create(mExponent.StartPos, mExponent.EndPos),
      'Double(' + FScope.Text(mExponent) + ')')], True);
  FReport.Add(TTextRange.Create(ACall.StartPos, ACall.EndPos), cTexts[TPowerText.Explanation].Fmt([FScope.Text(ACall)]),
    TRuleConfidence.High, [mFix]);
end;

{ TPowerIntegerArgumentsRule }

function TPowerIntegerArgumentsRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cPowerIntegerArgumentsRuleId, TRuleSeverity.Warning,
    cTexts[TPowerText.Title].Text);
end;

procedure TPowerIntegerArgumentsRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TPowerCheck;
  mUnit: string;
  mUsesMath: Boolean;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Power') then
  begin
    Exit;
  end;
  mUsesMath := False;
  for mUnit in TPascalUses.UsedUnits(AContext.Tree.Tokens) do
  begin
    mUsesMath := mUsesMath or MatchText(mUnit, cMathUnits);
  end;
  if not mUsesMath then
  begin
    Exit;
  end;
  mCheck := TPowerCheck.Create(AContext, AReport);
  try
    mCheck.RunCalls;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterPowerArgumentsRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TPowerIntegerArgumentsRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.PowerArguments', cTexts);

end.
