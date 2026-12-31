/// <summary>Regel signed-unsigned-mix: vorzeichenbehaftete und vorzeichenlose Werte gemischt.</summary>
/// <remarks>
/// Regel signed-unsigned-mix aus Rules.Internals.Builtin.Conversions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conversions.SignedUnsignedMix;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cSignedUnsignedMixRuleId = 'signed-unsigned-mix';

type
  TSignedUnsignedMixRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  System.Generics.Collections,
  Rules.Internals.Derived,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.Constants.Types,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conversions.Shared,
  Atlas.Common.Severity.Contract;

{ TSignedUnsignedMixRule }
function TSignedUnsignedMixRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSignedUnsignedMixRuleId, TRuleSeverity.Warning,
    cTexts[TConstantsConversionsText.SignTitle].Text);
end;

/// <summary>Vergleich oder Rechnung, in der dcc Vorzeichen mischt? AComparison sagt, ob es ein Vergleich ist.
/// </summary>
function IsMixOperator(const AName: string; out AComparison: Boolean): Boolean;
begin
  AComparison := MatchStr(AName, ['=', '<>', '<', '>', '<=', '>=']);
  Result := AComparison or MatchText(AName, ['+', '-', '*', 'div', 'mod']);
end;

/// <summary>Meldung zur Mischung eines Operanden mit Vorzeichen (ASignedType, Text ASignedText) und eines
/// vorzeichenlosen (AUnsignedType mit AUnsignedBits Bit).</summary>
function MixMessage(AComparison: Boolean; AUnsignedBits: Integer; const ASignedType, AUnsignedType,
  ASignedText: string): string;
begin
  if (AUnsignedBits = 64) and AComparison then
  begin
    Result := cTexts[TConstantsConversionsText.ComparedUnsigned].Fmt([ASignedType, AUnsignedType, ASignedText]);
  end
  else if AUnsignedBits = 64 then
  begin
    Result := cTexts[TConstantsConversionsText.MixedUnsigned].Fmt([ASignedType, AUnsignedType, ASignedText]);
  end
  else if AComparison then
  begin
    Result := cTexts[TConstantsConversionsText.ComparedInt64].Fmt([ASignedType, AUnsignedType]);
  end
  else
  begin
    Result := cTexts[TConstantsConversionsText.MixedInt64].Fmt([ASignedType, AUnsignedType]);
  end;
end;

procedure TSignedUnsignedMixRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
type
  TOperandKinds = array[0..1] of TIntegerKind;
  TOperandTypes = array[0..1] of string;
const
  // Kürzer gehaltene Operanden erscheinen mit Namen in der Meldung.
  cMaxOperandText = 30;
var
  mFileName: string;
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  // Vorfilter vor der Namensauflösung: Namen mit vorzeichenlosem Typ.
  mUnsignedNames: TTypedNames;

  function NodeText(ANode: TSyntaxNode): string;
  begin
    Result := Copy(AContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  end;

  procedure EnsureResolver;
  begin
    if mResolver = nil then
    begin
      // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
      mCache := TRuleDerived.Open(AContext);
      mResolver := TRuleDerived.Resolver(mCache, AContext);
      mResolver.PinTree(AContext.Tree, mFileName);
    end;
  end;

  /// <summary>Typen beider Operanden von ANode; False, wenn einer nicht sicher bekannt ist oder beide dasselbe
  /// Vorzeichen haben.</summary>
  function OperandKinds(ANode: TSyntaxNode; out AKinds: TOperandKinds; out ATypes: TOperandTypes): Boolean;
  begin
    EnsureResolver;
    Result := OperandKind(mResolver, AContext.Tree, mFileName, ANode[0], AKinds[0], ATypes[0]) and
      OperandKind(mResolver, AContext.Tree, mFileName, ANode[1], AKinds[1], ATypes[1]) and
      (AKinds[0].Signed <> AKinds[1].Signed);
  end;

  procedure CheckMix(ANode: TSyntaxNode);
  var
    mComparison: Boolean;
    mKinds: TOperandKinds;
    mTypes: TOperandTypes;
    mSigned, mUnsigned: Integer;
    mSignedText: string;
    mUnsignedNode: TSyntaxNode;
  begin
    if (ANode.ChildCount <> 2) or not IsMixOperator(ANode.Name, mComparison) or
      (not mUnsignedNames.Suspect(OperandName(ANode[0])) and not mUnsignedNames.Suspect(OperandName(ANode[1]))) or
      not OperandKinds(ANode, mKinds, mTypes) then
    begin
      Exit;
    end;
    mSigned := 1;
    if mKinds[0].Signed then
    begin
      mSigned := 0;
    end;
    mUnsigned := 1 - mSigned;
    // Byte und Word passen in Integer, Cardinal passt in Int64: dann rechnet Delphi ohne Warnung.
    if (mKinds[mUnsigned].Bits < 32) or ((mKinds[mUnsigned].Bits = 32) and (mKinds[mSigned].Bits = 64)) then
    begin
      Exit;
    end;
    mSignedText := NodeText(ANode[mSigned]);
    if (Length(mSignedText) > cMaxOperandText) or (Pos(#10, mSignedText) > 0) then
    begin
      mSignedText := cTexts[TConstantsConversionsText.Value].Text;
    end;
    mUnsignedNode := ANode[mUnsigned];
    AReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), MixMessage(mComparison, mKinds[mUnsigned].Bits,
      mTypes[mSigned], mTypes[mUnsigned], mSignedText), TRuleConfidence.Medium,
      [TRuleFix.Create(cTexts[TConstantsConversionsText.CastInt64].Fmt([NodeText(mUnsignedNode)]),
      [TTextEdit.Create(TTextRange.Create(mUnsignedNode.StartPos, mUnsignedNode.EndPos),
      'Int64(' + NodeText(mUnsignedNode) + ')')])]);
  end;

  procedure Visit(ARoot: TSyntaxNode);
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
        if mNode.Kind = TSyntaxKind.BinaryExpr then
        begin
          CheckMix(mNode);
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

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mFileName := AContext.ResolverFileName;
  mResolver := nil;
  mUnsignedNames := TTypedNames.Create(AContext, ['Cardinal', 'UInt64']);
  try
    Visit(AContext.Tree.Root);
  finally
    if mResolver <> nil then
    begin
      mResolver.UnpinTree;
    end;
    mUnsignedNames.Free;
  end;
end;

end.
