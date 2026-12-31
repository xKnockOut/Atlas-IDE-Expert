/// <summary>Regel suspicious-string-pointer-cast: Zeiger und Zeichenbreite eines Strings passen nicht
/// zusammen.</summary>
/// <remarks>
/// Regel suspicious-string-pointer-cast aus Rules.Internals.Builtin.TypedExpressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.SuspiciousStringPointerCast;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Constants;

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
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.TypedScope,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypedExpressions.Shared,
  Atlas.Common.Severity.Contract;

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

type
  /// <summary>Eine Prüfung einer Datei auf Zeiger, deren Zeichenbreite nicht zum String passt.</summary>
  TStringPointerCastScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Löst Namen und Typen der Datei auf.</summary>
    FScope: TTypedScope;
    /// <summary>Token der Datei.</summary>
    FTokens: TArray<TPascalToken>;
    /// <summary>Index des Typ-Tokens hinter "Name:", wenn die Variable ASymbol allein so deklariert ist; -1
    /// sonst.</summary>
    function DeclaredTypeToken(const ASymbol: TResolvedSymbol): Integer;
    /// <summary>Korrektur "Pfad als string deklarieren": nur für eine Variable dieser Datei, die allein mit "Name: Typ"
    /// deklariert ist, wobei Typ einer der Stringtypen der Breite AWidth ist.</summary>
    function DeclarationFix(const ASymbol: TResolvedSymbol; AWidth: Integer; out AFix: TRuleFix): Boolean;
    /// <summary>Meldet den Zeiger ANode auf den String AArgument vom Typ ATypeName mit der Zeichenbreite
    /// AWidth.</summary>
    procedure ReportCast(ANode, AArgument: TSyntaxNode; const ASymbol: TResolvedSymbol; const ATypeName: string;
      AWidth: Integer);
    /// <summary>Meldet die Umwandlung ANode, wenn Zeiger und String verschieden breite Zeichen haben.</summary>
    procedure CheckCast(ANode: TSyntaxNode);
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft alle Aufrufe der Datei.</summary>
    procedure Run;
  end;

{ TStringPointerCastScan }

constructor TStringPointerCastScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TStringPointerCastScan.DeclaredTypeToken(const ASymbol: TResolvedSymbol): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := FScope.TokenAtPosition(ASymbol.SelectionRange.StartPos);
  // Vor dem Namen kein Komma (A, B: AnsiString änderte beide).
  if (mIndex > High(FTokens)) or not SameText(FTokens[mIndex].Text, ASymbol.Name) or
    ((mIndex > 0) and (FTokens[mIndex - 1].Text = ',')) then
  begin
    Exit;
  end;
  mIndex := NextUncommented(FTokens, mIndex + 1);
  if (mIndex > High(FTokens)) or (FTokens[mIndex].Text <> ':') then
  begin
    Exit;
  end;
  mIndex := NextUncommented(FTokens, mIndex + 1);
  if mIndex <= High(FTokens) then
  begin
    Result := mIndex;
  end;
end;

function TStringPointerCastScan.DeclarationFix(const ASymbol: TResolvedSymbol; AWidth: Integer;
  out AFix: TRuleFix): Boolean;
var
  mIndex, mNext: Integer;
begin
  Result := False;
  if ASymbol.IsParameter or (ASymbol.SymbolKind <> TIndexSymbolKind.Variable) or ((ASymbol.Kind <>
    TResolvedKind.Local) and not TPathKeys.Same(ASymbol.FileName, FScope.FileName)) then
  begin
    Exit;
  end;
  mIndex := DeclaredTypeToken(ASymbol);
  if (mIndex < 0) or (FTokens[mIndex].Kind <> TPascalTokenKind.Identifier) or
    (TSuspiciousStringPointerCastRule.StringWidth(FTokens[mIndex].Text) <> AWidth) then
  begin
    Exit;
  end;
  mNext := NextUncommented(FTokens, mIndex + 1);
  if (mNext > High(FTokens)) or not MatchStr(FTokens[mNext].Text, [';', '=', ':=']) then
  begin
    Exit;
  end;
  AFix := TRuleFix.Create(cTexts[TTypedExpressionsText.DeclareString].Fmt([ASymbol.Name]),
    [TTextEdit.Create(TTextRange.Create(FTokens[mIndex].StartPos, FTokens[mIndex].EndPos), 'string')]);
  Result := True;
end;

procedure TStringPointerCastScan.ReportCast(ANode, AArgument: TSyntaxNode; const ASymbol: TResolvedSymbol;
  const ATypeName: string; AWidth: Integer);
var
  mMessage, mConversion, mOtherPointer: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  if CharPointerWidth(ANode.Name) = 2 then
  begin
    mMessage := cTexts[TTypedExpressionsText.WideGarbage].Fmt([ANode.Name, FScope.Text(AArgument), ATypeName]);
    if DeclarationFix(ASymbol, AWidth, mFix) then
    begin
      mFixes := [mFix];
    end;
    mConversion := 'string';
    mOtherPointer := 'PAnsiChar';
  end
  else
  begin
    mMessage := cTexts[TTypedExpressionsText.AnsiFirstOnly].Fmt([ANode.Name, FScope.Text(AArgument), ATypeName]);
    mConversion := 'AnsiString';
    mOtherPointer := 'PChar';
  end;
  mFix := TRuleFix.Create(cTexts[TTypedExpressionsText.ConvertTo].Fmt([mConversion, ANode.Name, mConversion]),
    [TTextEdit.Create(TTextRange.Create(ANode[1].StartPos, ANode[1].EndPos), Format('%s(%s)', [mConversion,
    FScope.Text(ANode[1])]))]);
  mFix.Alternative := mFixes <> nil;
  mFixes := mFixes + [mFix];
  mFix := TRuleFix.Create(cTexts[TTypedExpressionsText.UsePointerType].Fmt([mOtherPointer]),
    [TTextEdit.Create(TTextRange.Create(ANode[0].StartPos, ANode[0].EndPos), mOtherPointer)]);
  mFix.Alternative := True;
  mFixes := mFixes + [mFix];
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), mMessage, TRuleConfidence.High, mFixes);
end;

procedure TStringPointerCastScan.CheckCast(ANode: TSyntaxNode);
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
  if (mPointerWidth = 0) or not FScope.SureType(mArgument, mSymbol, mTypeInfo) or
    (not mTypeInfo.Builtin and not SameText(mTypeInfo.UnitName, 'System')) then
  begin
    Exit;
  end;
  mWidth := TSuspiciousStringPointerCastRule.StringWidth(mTypeInfo.Name);
  if (mWidth <> 0) and (mWidth <> mPointerWidth) then
  begin
    ReportCast(ANode, mArgument, mSymbol, mTypeInfo.Name, mWidth);
  end;
end;

procedure TStringPointerCastScan.Run;
var
  mCall: TSyntaxNode;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FScope := TTypedScope.Create(FContext);
  try
    for mCall in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.Call) do
    begin
      CheckCast(mCall);
    end;
  finally
    FScope.Free;
  end;
end;

procedure TSuspiciousStringPointerCastRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TStringPointerCastScan;
begin
  mScan := TStringPointerCastScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
