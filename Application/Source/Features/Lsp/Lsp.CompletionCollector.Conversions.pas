/// <summary>Typkonvertierung im Sammler der Vervollständigung (#490): Grundtypen hinter Aliasen und Aufzählungen und
/// Einträge, die erst mit einer Konvertierung (IntToStr(X) usw.) passen.</summary>
/// <remarks>
/// Typkonvertierung im Sammler der Vervollständigung (#490): Grundtypen nach Aliasen und Aufzählungstypen und
/// Einträge, die erst mit einer Konvertierung (IntToStr(X) usw.) zum erwarteten Typ passen, samt uses-Einträgen.
/// </remarks>
unit Lsp.CompletionCollector.Conversions;

interface

uses
  Atlas.Common.Semantics.NameResolver,
  Lsp.CompletionCollector.Shared;

/// <summary>Eingebauter Typ oder TDateTime/TDate/TTime?</summary>
function KnownBaseType(const AText: string): Boolean;

/// <summary>Typ nach Aliasen bis zu einem eingebauten Typ oder TDateTime (TCaption → string); Aufzählungen mit dem
/// Präfix "enum:". Unbekannte bleiben, wie sie sind. Gemerkt in ACollector.BaseTypes.</summary>
function BaseTypeOf(ACollector: TCompletionCollectorCore; const AType: string): string;

/// <summary>Umwandlungseintrag zu AOriginal (#490) bzw. Hinweis Lossy daran; False ohne Umwandlung.</summary>
function ConversionOf(ACollector: TCompletionCollectorCore; const AName: string; const ASymbol: TResolvedSymbol;
  var AOriginal: TScoredItem; out AConverted: TScoredItem): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.TypeConversions;

function KnownBaseType(const AText: string): Boolean;
begin
  Result := (TypeFamily(PlainType(AText)) <> TTypeFamily.None) or
    MatchText(PlainType(AText), ['tdatetime', 'tdate', 'ttime']);
end;

/// <summary>Zieltyp eines Alias ohne das Wort type ("TCaption = type string").</summary>
function AliasTarget(const ASymbol: TResolvedSymbol): string;
begin
  Result := Trim(ASymbol.TypeName);
  if Result.StartsWith('type ', True) then
  begin
    Result := Trim(Copy(Result, 6, MaxInt));
  end;
end;

function BaseTypeOf(ACollector: TCompletionCollectorCore; const AType: string): string;
var
  mCurrent: TResolvedSymbol;
  mDepth: Integer;
begin
  Result := AType;
  if (AType = '') or KnownBaseType(AType) then
  begin
    Exit;
  end;
  // Übliche Aliase der RTL und VCL auch ohne deren Quellen im Index.
  if MatchText(PlainType(AType), ['tcaption', 'tfilename']) then
  begin
    Exit('string');
  end;
  if ACollector.BaseTypes.TryGetValue(LowerCase(AType), Result) then
  begin
    Exit;
  end;
  Result := AType;
  mCurrent := ACollector.Request.Resolver.ResolveChain(ACollector.Request.Tree, ACollector.Request.FileName,
    AType.Split(['.']), ACollector.Context.Offset);
  mDepth := 0;
  while mCurrent.Found and mCurrent.IsType and (mDepth < 8) do
  begin
    if mCurrent.SymbolKind = TIndexSymbolKind.EnumType then
    begin
      Result := 'enum:' + AType;
      Break;
    end;
    if (mCurrent.SymbolKind <> TIndexSymbolKind.TypeAlias) or (mCurrent.TypeName = '') then
    begin
      Break;
    end;
    Result := AliasTarget(mCurrent);
    if KnownBaseType(Result) then
    begin
      Break;
    end;
    mCurrent := ACollector.Request.Resolver.ResolveChain(ACollector.Request.Tree, ACollector.Request.FileName,
      Result.Split(['.']), ACollector.Context.Offset);
    Inc(mDepth);
  end;
  ACollector.BaseTypes.AddOrSetValue(LowerCase(AType), Result);
end;

/// <summary>Ein Wert ohne Pflichtargumente; keine Typen und Aufzählungswerte.</summary>
function SymbolConvertible(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := (ASymbol.Name <> '') and not ASymbol.IsType and (ASymbol.SymbolKind <> TIndexSymbolKind.EnumMember) and
    (ASymbol.MinArgs = 0) and (ASymbol.TypeName <> '');
end;

/// <summary>Umwandlungen eingeschaltet, erwarteter Typ bekannt, gewöhnliche Liste mit Baum.</summary>
function ContextConvertible(ACollector: TCompletionCollectorCore): Boolean;
begin
  Result := (ACollector.Request.Settings.TypeConversion <> TCompletionTypeConversion.Off) and
    (ACollector.Expected <> '') and (ACollector.Context.Filter = TCompletionFilter.Any) and
    (ACollector.Request.Tree <> nil);
end;

/// <summary>Eingesetzt wird die ganze Kette: "Lines.Cou" → "IntToStr(Lines.Count)"; AStart ist ihr Anfang.
/// </summary>
function ConversionExpression(ACollector: TCompletionCollectorCore; const AName: string;
  out AStart: TTextPosition): string;
var
  mRequest: TCompletionRequest;
begin
  mRequest := ACollector.Request;
  if ACollector.Context.Kind = TCompletionContextKind.Member then
  begin
    AStart := ACollector.Context.ChainStart;
    Result := Copy(mRequest.Text, mRequest.OffsetAt(AStart) + 1, mRequest.OffsetAt(ACollector.Context.DotPos) -
      mRequest.OffsetAt(AStart)) + '.' + AName;
  end
  else
  begin
    AStart := TTextPosition.Create(mRequest.Position.Line, mRequest.Position.Character -
      Length(ACollector.Context.Prefix));
    Result := AName;
  end;
end;

/// <summary>uses-Einträge für AUnits an AItem, wie bei #180.</summary>
procedure AddConversionUnits(ACollector: TCompletionCollectorCore; const AUnits: TArray<string>;
  var AItem: TCompletionItem);
var
  mUnitName: string;
  mEdit: TTextEdit;
begin
  for mUnitName in AUnits do
  begin
    if not TPascalUses.IsUsed(ACollector.UsedUnits, mUnitName, ACollector.Request.Resolver.Namespaces) and
      not TPascalUses.IsUsed(ACollector.UsedUnits, mUnitName, ['System']) and
      TPascalUsesEdits.AddUnit(ACollector.Request.Tree.Tokens, ACollector.Context.Offset, mUnitName, #13#10, mEdit) then
    begin
      AItem.AdditionalEdits := AItem.AdditionalEdits + [mEdit];
    end;
  end;
end;

function ConversionOf(ACollector: TCompletionCollectorCore; const AName: string; const ASymbol: TResolvedSymbol;
  var AOriginal: TScoredItem; out AConverted: TScoredItem): Boolean;
var
  mActual, mExpected, mEnumType, mExpression: string;
  mConverted, mDisplay: TTypeConversion;
  mHelper: Boolean;
  mStart: TTextPosition;
begin
  AConverted := Default(TScoredItem);
  // Nur Werte ohne Pflichtargumente; Typen, Aufzählungswerte und Importe mit eigenem uses-Eintrag nicht.
  Result := ContextConvertible(ACollector) and SymbolConvertible(ASymbol) and
    (AOriginal.Item.AdditionalEdits = nil) and not AOriginal.Item.Unavailable;
  mActual := '';
  mExpected := '';
  if Result then
  begin
    mActual := BaseTypeOf(ACollector, ASymbol.TypeName);
    mExpected := BaseTypeOf(ACollector, ACollector.Expected);
  end;
  if not Result or mExpected.StartsWith('enum:') then
  begin
    Exit(False);
  end;
  mEnumType := '';
  if mActual.StartsWith('enum:') then
  begin
    mEnumType := ACollector.Request.Resolver.Queries.UnqualifyType(Copy(mActual, 6, MaxInt), ACollector.OwnUnit);
    mActual := '';
  end;
  mHelper := ACollector.Request.Settings.TypeConversion = TCompletionTypeConversion.Helper;
  mExpression := ConversionExpression(ACollector, AName, mStart);
  if (mStart.Character < 0) or not TypeConversion(mActual, mExpected, mEnumType, mExpression, mHelper,
    mConverted) then
  begin
    Exit(False);
  end;
  if mConverted.Lossy then
  begin
    AOriginal.Item.Lossy := ASymbol.TypeName;
    Exit(False);
  end;
  // Gezeigt wird nur der Name.
  TypeConversion(mActual, mExpected, mEnumType, AName, mHelper, mDisplay);
  AConverted := AOriginal;
  AConverted.Item.Name := mDisplay.Text;
  AConverted.Item.FilterText := AName;
  AConverted.Item.Conversion := ACollector.Expected;
  AConverted.Item.ConvertFrom := AName;
  AConverted.Item.Overloads := nil;
  AConverted.Item.HasParameters := False;
  AConverted.Item.HasTextEdit := True;
  AConverted.Item.TextEdit := TTextEdit.Create(TTextRange.Create(mStart, ACollector.Request.Position),
    mConverted.Text);
  AddConversionUnits(ACollector, mConverted.Units, AConverted.Item);
end;

end.
