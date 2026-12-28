/// <summary>Regel suspicious-string-pointer-cast: Zeiger und Zeichenbreite eines Strings passen nicht
/// zusammen.</summary>
/// <remarks>
/// Regel suspicious-string-pointer-cast aus Rules.Builtin.TypedExpressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Builtin.TypedExpressions.SuspiciousStringPointerCast;

interface

uses
  Rules.Contract,
  Rules.Builtin.Constants;

const
  cSuspiciousStringPointerCastRuleId = 'suspicious-string-pointer-cast';

type
  TSuspiciousStringPointerCastRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Zeichenbreite des eingebauten Stringtyps ATypeName: 1 für AnsiString, RawByteString und
    /// UTF8String, 2 für string, UnicodeString und WideString, 0 für andere.</summary>
    class function StringWidth(const ATypeName: string): Integer; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.NameResolver,
  Rules.TypedScope,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.TypedExpressions.Shared;

{ TSuspiciousStringPointerCastRule }
function TSuspiciousStringPointerCastRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSuspiciousStringPointerCastRuleId, TRuleSeverity.Warning,
    cTexts[TTypedExpressionsText.PointerTitle].Text);
end;

class function TSuspiciousStringPointerCastRule.StringWidth(const ATypeName: string): Integer;
begin
  Result := 0;
  if MatchText(ATypeName, ['AnsiString', 'RawByteString', 'UTF8String']) then
  begin
    Result := 1;
  end
  else if MatchText(ATypeName, ['string', 'UnicodeString', 'WideString']) then
  begin
    Result := 2;
  end;
end;

/// <summary>Zeichenbreite, auf die der Zeigertyp AName zeigt: 2 bei PChar/PWideChar, 1 bei PAnsiChar, sonst 0.
/// </summary>
function CharPointerWidth(const AName: string): Integer;
begin
  Result := 0;
  if MatchText(AName, ['PChar', 'PWideChar']) then
  begin
    Result := 2;
  end
  else if SameText(AName, 'PAnsiChar') then
  begin
    Result := 1;
  end;
end;

procedure TSuspiciousStringPointerCastRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCall: TSyntaxNode;
  mScope: TTypedScope;
  mTokens: TArray<TPascalToken>;

  /// <summary>Index des Typ-Tokens hinter "Name:", wenn die Variable ASymbol allein so deklariert ist; -1 sonst.
  /// </summary>
  function DeclaredTypeToken(const ASymbol: TResolvedSymbol): Integer;
  var
    mIndex: Integer;
  begin
    Result := -1;
    mIndex := mScope.TokenAtPosition(ASymbol.SelectionRange.StartPos);
    // Vor dem Namen kein Komma (A, B: AnsiString änderte beide).
    if (mIndex > High(mTokens)) or not SameText(mTokens[mIndex].Text, ASymbol.Name) or
      ((mIndex > 0) and (mTokens[mIndex - 1].Text = ',')) then
    begin
      Exit;
    end;
    mIndex := NextUncommented(mTokens, mIndex + 1);
    if (mIndex > High(mTokens)) or (mTokens[mIndex].Text <> ':') then
    begin
      Exit;
    end;
    mIndex := NextUncommented(mTokens, mIndex + 1);
    if mIndex <= High(mTokens) then
    begin
      Result := mIndex;
    end;
  end;

  /// <summary>Korrektur "Pfad als string deklarieren": nur für eine Variable dieser Datei, die allein mit
  /// "Name: Typ" deklariert ist, wobei Typ einer der Stringtypen der Breite AWidth ist.</summary>
  function DeclarationFix(const ASymbol: TResolvedSymbol; AWidth: Integer; out AFix: TRuleFix): Boolean;
  var
    mIndex, mNext: Integer;
  begin
    Result := False;
    if ASymbol.IsParameter or (ASymbol.SymbolKind <> TIndexSymbolKind.Variable) or ((ASymbol.Kind <>
      TResolvedKind.Local) and not TPathKeys.Same(ASymbol.FileName, mScope.FileName)) then
    begin
      Exit;
    end;
    mIndex := DeclaredTypeToken(ASymbol);
    if (mIndex < 0) or (mTokens[mIndex].Kind <> TPascalTokenKind.Identifier) or
      (StringWidth(mTokens[mIndex].Text) <> AWidth) then
    begin
      Exit;
    end;
    mNext := NextUncommented(mTokens, mIndex + 1);
    if (mNext > High(mTokens)) or not MatchStr(mTokens[mNext].Text, [';', '=', ':=']) then
    begin
      Exit;
    end;
    AFix := TRuleFix.Create(cTexts[TTypedExpressionsText.DeclareString].Fmt([ASymbol.Name]),
      [TTextEdit.Create(TTextRange.Create(mTokens[mIndex].StartPos, mTokens[mIndex].EndPos), 'string')]);
    Result := True;
  end;

  /// <summary>Meldet den Zeiger ANode auf den String AArgument vom Typ ATypeName mit der Zeichenbreite AWidth.
  /// </summary>
  procedure ReportCast(ANode, AArgument: TSyntaxNode; const ASymbol: TResolvedSymbol; const ATypeName: string;
    AWidth: Integer);
  var
    mMessage, mConversion, mOtherPointer: string;
    mFix: TRuleFix;
    mFixes: TArray<TRuleFix>;
  begin
    mFixes := nil;
    if CharPointerWidth(ANode.Name) = 2 then
    begin
      mMessage := cTexts[TTypedExpressionsText.WideGarbage].Fmt([ANode.Name, mScope.Text(AArgument), ATypeName]);
      if DeclarationFix(ASymbol, AWidth, mFix) then
      begin
        mFixes := [mFix];
      end;
      mConversion := 'string';
      mOtherPointer := 'PAnsiChar';
    end
    else
    begin
      mMessage := cTexts[TTypedExpressionsText.AnsiFirstOnly].Fmt([ANode.Name, mScope.Text(AArgument), ATypeName]);
      mConversion := 'AnsiString';
      mOtherPointer := 'PChar';
    end;
    mFix := TRuleFix.Create(cTexts[TTypedExpressionsText.ConvertTo].Fmt([mConversion, ANode.Name, mConversion]),
      [TTextEdit.Create(TTextRange.Create(ANode[1].StartPos, ANode[1].EndPos), Format('%s(%s)', [mConversion,
      mScope.Text(ANode[1])]))]);
    mFix.Alternative := mFixes <> nil;
    mFixes := mFixes + [mFix];
    mFix := TRuleFix.Create(cTexts[TTypedExpressionsText.UsePointerType].Fmt([mOtherPointer]),
      [TTextEdit.Create(TTextRange.Create(ANode[0].StartPos, ANode[0].EndPos), mOtherPointer)]);
    mFix.Alternative := True;
    mFixes := mFixes + [mFix];
    AReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), mMessage, TRuleConfidence.High, mFixes);
  end;

  procedure CheckCast(ANode: TSyntaxNode);
  var
    mArgument: TSyntaxNode;
    mSymbol, mTypeInfo: TResolvedSymbol;
    mPointerWidth, mWidth: Integer;
  begin
    // PChar(X): Callee und genau ein Argument.
    if ANode.ChildCount <> 2 then
    begin
      Exit;
    end;
    mPointerWidth := CharPointerWidth(ANode.Name);
    mArgument := TSyntaxNodes.Unparen(ANode[1]);
    if (mPointerWidth = 0) or not mScope.SureType(mArgument, mSymbol, mTypeInfo) or
      (not mTypeInfo.Builtin and not SameText(mTypeInfo.UnitName, 'System')) then
    begin
      Exit;
    end;
    mWidth := StringWidth(mTypeInfo.Name);
    if (mWidth <> 0) and (mWidth <> mPointerWidth) then
    begin
      ReportCast(ANode, mArgument, mSymbol, mTypeInfo.Name, mWidth);
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mScope := TTypedScope.Create(AContext);
  try
    for mCall in TSyntaxNodes.OfKind(AContext.Tree.Root, TSyntaxKind.Call) do
    begin
      CheckCast(mCall);
    end;
  finally
    mScope.Free;
  end;
end;

end.
