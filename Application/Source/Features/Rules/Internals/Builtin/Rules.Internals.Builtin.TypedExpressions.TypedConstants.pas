/// <summary>Regeln case-selector-not-ordinal und constant-initializer-mismatch.</summary>
/// <remarks>
/// Regeln case-selector-not-ordinal und constant-initializer-mismatch aus Rules.Internals.Builtin.TypedExpressions
/// (#3096); angemeldet werden sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.TypedConstants;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Constants;

const
  cConstantInitializerMismatchRuleId = 'constant-initializer-mismatch';
  cCaseSelectorNotOrdinalRuleId = 'case-selector-not-ordinal';

type
  TConstantInitializerMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Platzhalter für ein fehlendes Element vom Typ ATypeName ('' = keiner bekannt): '' für Strings,
    /// 0 für Zahlen, False, #0, nil für Zeiger.</summary>
    class function Placeholder(const ATypeName: string): string; static;
    /// <summary>Zahl der Werte des eingebauten ordinalen Typs ATypeName als Indexbereich (Boolean 2, Byte
    /// 256, Char 65536 …); 0 für andere.</summary>
    class function BuiltinIndexCount(const ATypeName: string): Int64; static;
  end;
  TCaseSelectorNotOrdinalRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ist der eingebaute Typ ATypeName sicher nicht ordinal (Strings, Gleitkommazahlen)?</summary>
    class function NotOrdinal(const ATypeName: string): Boolean; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.OrdinalConstants,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Rules.Internals.TypedScope,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Numbers,
  Atlas.Text.PathKeys,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypedExpressions.Shared,
  Atlas.Common.Severity.Contract;

{ TConstantInitializerMismatchRule }
function TConstantInitializerMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cConstantInitializerMismatchRuleId, TRuleSeverity.Error,
    cTexts[TTypedExpressionsText.InitTitle].Text);
end;

class function TConstantInitializerMismatchRule.Placeholder(const ATypeName: string): string;
begin
  case IndexText(ATypeName, ['string', 'UnicodeString', 'AnsiString', 'WideString', 'ShortString', 'RawByteString',
    'UTF8String', 'Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt', 'Byte', 'Word', 'ShortInt',
    'SmallInt', 'LongInt', 'LongWord', 'Double', 'Single', 'Extended', 'Currency', 'Real', 'Boolean', 'Char',
    'WideChar', 'AnsiChar', 'Pointer', 'PChar', 'PWideChar', 'PAnsiChar']) of
    0..6:
      Result := '''''';
    7..23:
      Result := '0';
    24:
      Result := 'False';
    25..27:
      Result := '#0';
    28..31:
      Result := 'nil';
  else
    Result := '';
  end;
end;

class function TConstantInitializerMismatchRule.BuiltinIndexCount(const ATypeName: string): Int64;
begin
  case IndexText(ATypeName, ['Boolean', 'Byte', 'UInt8', 'ShortInt', 'Int8', 'AnsiChar', 'Word', 'UInt16',
    'SmallInt', 'Int16', 'Char', 'WideChar']) of
    0:
      Result := 2;
    1..5:
      Result := 256;
    6..11:
      Result := 65536;
  else
    Result := 0;
  end;
end;

/// <summary>Erste Stelle, deren Position kleiner ist als die vorige; -1, wenn alle aufsteigen.</summary>
function FirstDisorder(const APositions: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 1 to High(APositions) do
  begin
    if APositions[mIndex] < APositions[mIndex - 1] then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Stellen 0..High(APositions), sortiert nach ihrer Position (stabil).</summary>
function DeclarationOrder(const APositions: TArray<Integer>): TArray<Integer>;
var
  mEarlier, mLater, mSwap: Integer;
begin
  Result := nil;
  for mEarlier := 0 to High(APositions) do
  begin
    Result := Result + [mEarlier];
  end;
  for mEarlier := 0 to High(Result) do
  begin
    for mLater := mEarlier + 1 to High(Result) do
    begin
      if APositions[Result[mLater]] < APositions[Result[mEarlier]] then
      begin
        mSwap := Result[mEarlier];
        Result[mEarlier] := Result[mLater];
        Result[mLater] := mSwap;
      end;
    end;
  end;
end;

type
  /// <summary>Indexbereich einer Dimension: Zahl der Werte, bei Aufzählungen ihre Namen, Text für die Meldung.
  /// </summary>
  TIndexInfo = record
    Count: Int64;
    Names: TArray<string>;
    Text: string;
  end;
  /// <summary>Ein Lauf von TConstantInitializerMismatchRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TConstantInitializerMismatchScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScope: TTypedScope;
    FTokens: TArray<TPascalToken>;
    function HasConditional(ANode: TSyntaxNode): Boolean;
    function TypeDeclOf(const ASymbol: TResolvedSymbol): TSyntaxNode;
    function DeclaredType(ADecl: TSyntaxNode): TSyntaxNode;
    function NamedType(ARef: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
    function InThisFile(const ASymbol: TResolvedSymbol): Boolean;
    function SubrangeInfo(ANode: TSyntaxNode; var AInfo: TIndexInfo): Boolean;
    function EnumInfo(ANode: TSyntaxNode; var AInfo: TIndexInfo): Boolean;
    function FollowNamed(var ANode: TSyntaxNode; var AInfo: TIndexInfo; out AResult: Boolean): Boolean;
    function IndexInfo(ANode: TSyntaxNode; out AInfo: TIndexInfo): Boolean;
    function Expanded(ANode: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): TSyntaxNode;
    function ElementPlaceholder(ANode: TSyntaxNode): string;
    function ElementValues(ANode: TSyntaxNode; const AIndexType: string): TEnumTableValues;
    function MissingText(const AInfo: TIndexInfo; AGiven: Integer; const APlaceholder: string): string;
    function RecordFields(const AType: TResolvedSymbol; out AFields: TArray<string>): Boolean;
    function GivenFields(AValue: TSyntaxNode; const AFields: TArray<string>; out AGiven: TArray<string>;
      out APositions: TArray<Integer>): Boolean;
    function OrderedText(AValue: TSyntaxNode; const APositions: TArray<Integer>): string;
    procedure CheckRecord(const AType: TResolvedSymbol; AValue: TSyntaxNode);
    function MissingNames(const AInfo: TIndexInfo; AGiven: Integer; ARepaired: Boolean;
      const ARepair: TEnumTableRepair): TArray<string>;
    function MissingNote(const ANames: TArray<string>): string;
    function PlaceholderFix(AArray, AValue: TSyntaxNode; const AInfo: TIndexInfo): TArray<TRuleFix>;
    procedure ReportCount(AArray: TSyntaxNode; ADimension: Integer; AValue: TSyntaxNode; const AInfo: TIndexInfo);
    procedure CheckArray(AArray: TSyntaxNode; ADimension: Integer; AValue: TSyntaxNode);
    procedure CheckValue(ATypeNode, AValue: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TConstantInitializerMismatchScan }
constructor TConstantInitializerMismatchScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Steht in ANode eine bedingte Direktive ({$IFDEF}, {$ELSE} …)? Dann ist der Inhalt unsicher.
/// </summary>
function TConstantInitializerMismatchScan.HasConditional(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mName: string;
begin
  Result := False;
  mIndex := TokenFrom(FTokens, ANode.StartOffset);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < ANode.EndOffset) do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Directive then
    begin
      mName := TPascalLexer.DirectiveName(FTokens[mIndex].Text);
      if StartsText('IF', mName) or StartsText('ELSE', mName) or SameText(mName, 'ENDIF') then
      begin
        Exit(True);
      end;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Deklaration (TypeDecl) des Typs ASymbol in diesem Baum; nil in anderen Units, ohne Treffer oder mit
/// bedingten Direktiven.</summary>
function TConstantInitializerMismatchScan.TypeDeclOf(const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mFound: TSyntaxNode;

  procedure Search(ARoot: TSyntaxNode);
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
        if (mNode.Kind = TSyntaxKind.TypeDecl) and SameText(mNode.Name, ASymbol.Name) and
          (mNode.StartPos.Line <= ASymbol.SelectionRange.StartPos.Line) and
          (mNode.EndPos.Line >= ASymbol.SelectionRange.StartPos.Line) then
        begin
          mFound := mNode;
          Exit;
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
  mFound := nil;
  if (ASymbol.Kind = TResolvedKind.Local) or (ASymbol.FileName = '') or
    TPathKeys.Same(ASymbol.FileName, FScope.FileName) then
  begin
    Search(FContext.Tree.Root);
  end;
  if (mFound <> nil) and HasConditional(mFound) then
  begin
    mFound := nil;
  end;
  Result := mFound;
end;

/// <summary>Typknoten einer TypeDecl (ohne Typparameter); nil ohne.</summary>
function TConstantInitializerMismatchScan.DeclaredType(ADecl: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  if ADecl = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to ADecl.ChildCount - 1 do
  begin
    if not (ADecl[mIndex].Kind in [TSyntaxKind.GenericParams, TSyntaxKind.Attribute]) then
    begin
      Exit(ADecl[mIndex]);
    end;
  end;
end;

/// <summary>Symbol und Typ eines benannten Typs (TypeReference) an seiner Stelle; False, wenn unbekannt oder
/// nicht immer mit ANode übersetzt.</summary>
function TConstantInitializerMismatchScan.NamedType(ARef: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
begin
  AType := Default(TResolvedSymbol);
  Result := False;
  if (ARef.Kind <> TSyntaxKind.TypeReference) or (ARef.ChildCount > 0) or (Pos('.', ARef.Name) > 0) then
  begin
    Exit;
  end;
  ASymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ARef.StartPos);
  if not ASymbol.Found or not FScope.DeclarationSure(ASymbol, ARef) then
  begin
    Exit;
  end;
  AType := FScope.Resolver.ResolveType(FContext.Tree, FScope.FileName, ARef.StartPos);
  Result := True;
end;

/// <summary>Ist ASymbol in dieser Datei deklariert?</summary>
function TConstantInitializerMismatchScan.InThisFile(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := (ASymbol.Kind = TResolvedKind.Local) or (ASymbol.FileName = '') or
    TPathKeys.Same(ASymbol.FileName, FScope.FileName);
end;

/// <summary>Anzahl und Text eines Teilbereichs mit konstanten Grenzen.</summary>
function TConstantInitializerMismatchScan.SubrangeInfo(ANode: TSyntaxNode; var AInfo: TIndexInfo): Boolean;
var
  mLow, mHigh: Int64;
begin
  Result := (ANode.ChildCount = 2) and FScope.Values.EvaluateNode(ANode[0], mLow) and
    FScope.Values.EvaluateNode(ANode[1], mHigh) and (mHigh >= mLow);
  if Result then
  begin
    // Ab High(Int64) Werten ist die Zahl nicht genau bekannt (#4083). Solche Typen meldet type-too-large (wie E2100).
    AInfo.Count := TOrdinalConstants.RangeCount(mLow, mHigh, High(Int64));
    AInfo.Text := FScope.Text(ANode);
    Result := AInfo.Count < High(Int64);
  end;
end;

/// <summary>Namen, Anzahl und Text einer Aufzählung ohne zugewiesene Werte.</summary>
function TConstantInitializerMismatchScan.EnumInfo(ANode: TSyntaxNode; var AInfo: TIndexInfo): Boolean;
var
  mIndex: Integer;
begin
  // Aufzählungen mit festen Werten (B = A) haben keine fortlaufenden Ordinalwerte; der Wert hängt am Namen
  // (#3131).
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if (ANode[mIndex].Kind <> TSyntaxKind.Identifier) or (ANode[mIndex].ChildCount > 0) then
    begin
      Exit(False);
    end;
    AInfo.Names := AInfo.Names + [ANode[mIndex].Name];
  end;
  AInfo.Count := Length(AInfo.Names);
  AInfo.Text := FScope.Text(ANode);
  Result := AInfo.Count > 0;
end;

/// <summary>Ein Schritt über den benannten Typ ANode: True mit ANode = Typknoten seiner Deklaration, wenn dieser
/// weiter aufzulösen ist; sonst steht in AResult, ob AInfo gefüllt ist.</summary>
function TConstantInitializerMismatchScan.FollowNamed(var ANode: TSyntaxNode; var AInfo: TIndexInfo;
  out AResult: Boolean): Boolean;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
begin
  Result := False;
  AResult := False;
  if (ANode.ChildCount > 0) or (Pos('.', ANode.Name) > 0) then
  begin
    Exit;
  end;
  mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode.StartPos);
  if not mSymbol.Found or SameText(mSymbol.UnitName, 'System') then
  begin
    // Eingebaute Typen haben keine Deklaration im Quelltext.
    AInfo.Count := TConstantInitializerMismatchRule.BuiltinIndexCount(ANode.Name);
    AInfo.Text := ANode.Name;
    AResult := AInfo.Count > 0;
    Exit;
  end;
  // Typ dieser Datei: Die Extraktion aus dem Baum kennt keine Bedingungen, deshalb die Direktiven in der
  // Deklaration selbst prüfen (TypeDeclOf liefert dann nil).
  if not FScope.DeclarationSure(mSymbol, ANode) or (InThisFile(mSymbol) and (TypeDeclOf(mSymbol) = nil)) then
  begin
    Exit;
  end;
  mTypeInfo := FScope.Resolver.ResolveType(FContext.Tree, FScope.FileName, ANode.StartPos);
  if mTypeInfo.Found and (mTypeInfo.SymbolKind = TIndexSymbolKind.EnumType) then
  begin
    AResult := FScope.Values.EnumMembers(mTypeInfo, AInfo.Names);
    AInfo.Count := Length(AInfo.Names);
    AInfo.Text := ANode.Name;
    Exit;
  end;
  // Teilbereich oder Aufzählung als benannter Typ dieser Datei: TIndex = 1..5.
  ANode := DeclaredType(TypeDeclOf(mSymbol));
  Result := True;
end;

function TConstantInitializerMismatchScan.IndexInfo(ANode: TSyntaxNode; out AInfo: TIndexInfo): Boolean;
var
  mNode: TSyntaxNode;
  mName, mOuterName: string;
  mSeen: THashSet<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): benannte Typen dieser Datei (TIndex = TBereich) werden in einer
  // Schleife aufgelöst; die Meldung nennt den äußersten Namen. mSeen schützt vor Zyklen wie TA = TB; TB = TA.
  AInfo := Default(TIndexInfo);
  Result := False;
  mOuterName := '';
  mNode := ANode;
  mSeen := THashSet<TSyntaxNode>.Create;

  try
    while (mNode <> nil) and not mSeen.Contains(mNode) do
    begin
      mSeen.Add(mNode);
      case mNode.Kind of
        TSyntaxKind.SubrangeType:
          Result := SubrangeInfo(mNode, AInfo);
        TSyntaxKind.EnumType:
          Result := EnumInfo(mNode, AInfo);
        TSyntaxKind.TypeReference:
          begin
            mName := mNode.Name;
            if FollowNamed(mNode, AInfo, Result) then
            begin
              mOuterName := IfThen(mOuterName = '', mName, mOuterName);
              Continue;
            end;
          end;
      else
        // Übrige Werte bewusst ohne Wirkung.
      end;
      Break;
    end;
    if Result and (mOuterName <> '') then
    begin
      AInfo.Text := mOuterName;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Typknoten hinter einem benannten Typ dieser Datei (TNamen = array[…] of string); sonst ANode.
/// ASymbol und AType sind bei benannten Typen gesetzt.</summary>
function TConstantInitializerMismatchScan.Expanded(ANode: TSyntaxNode; out ASymbol,
  AType: TResolvedSymbol): TSyntaxNode;
var
  mInner: TSyntaxNode;
begin
  Result := ANode;
  ASymbol := Default(TResolvedSymbol);
  AType := Default(TResolvedSymbol);
  if (ANode = nil) or (ANode.Kind <> TSyntaxKind.TypeReference) or not NamedType(ANode, ASymbol, AType) then
  begin
    Exit;
  end;
  mInner := DeclaredType(TypeDeclOf(ASymbol));
  if (mInner <> nil) and (mInner.Kind in [TSyntaxKind.ArrayType, TSyntaxKind.TypeReference]) and
    (mInner <> ANode) then
  begin
    Result := mInner;
  end;
end;

/// <summary>Platzhalter für ein Element vom Typ ANode ('' = keiner).</summary>
function TConstantInitializerMismatchScan.ElementPlaceholder(ANode: TSyntaxNode): string;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
begin
  Result := '';
  if (ANode = nil) or (ANode.Kind <> TSyntaxKind.TypeReference) or (ANode.ChildCount > 0) then
  begin
    Exit;
  end;
  Result := TConstantInitializerMismatchRule.Placeholder(ANode.Name);
  if Result <> '' then
  begin
    Exit;
  end;
  if not NamedType(ANode, mSymbol, mTypeInfo) or not mTypeInfo.Found then
  begin
    Exit;
  end;
  if mTypeInfo.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType] then
  begin
    Result := 'nil';
  end
  else if mTypeInfo.SymbolKind = TIndexSymbolKind.EnumType then
  begin
    Result := 'Low(' + ANode.Name + ')';
  end
  else if mTypeInfo.Builtin then
  begin
    Result := TConstantInitializerMismatchRule.Placeholder(mTypeInfo.Name);
  end;
end;

/// <summary>Wie neue Einträge einer Tabelle mit Elementtyp ANode aussehen (#667).</summary>
function TConstantInitializerMismatchScan.ElementValues(ANode: TSyntaxNode; const AIndexType: string): TEnumTableValues;
var
  mFiller, mName: string;
  mElement: TEnumTableElement;
begin
  mName := '';
  if ANode.Kind = TSyntaxKind.TypeReference then
  begin
    mName := ANode.Name;
  end;
  mElement := TEnumTables.ElementOf(mName);
  if mElement = TEnumTableElement.Other then
  begin
    mFiller := ElementPlaceholder(ANode);
    if mFiller = 'nil' then
    begin
      mElement := TEnumTableElement.Pointer_;
    end
    else if StartsStr('Low(', mFiller) then
    begin
      mElement := TEnumTableElement.Enum;
    end;
  end;
  Result := TEnumTableValues.Create(mElement, mName, AIndexType);
end;

/// <summary>Text für die fehlenden Einträge ab AGiven: ", ''{stArchiviert}" je Eintrag.</summary>
function TConstantInitializerMismatchScan.MissingText(const AInfo: TIndexInfo; AGiven: Integer;
  const APlaceholder: string): string;
var
  mIndex: Int64;
begin
  Result := '';
  // Int64 wie AInfo.Count; Integer schnitte ab 2^31 Werten ab (#4083).
  mIndex := AGiven;
  while mIndex < AInfo.Count do
  begin
    Result := Result + ', ' + APlaceholder;
    if mIndex < Length(AInfo.Names) then
    begin
      Result := Result + '{' + AInfo.Names[mIndex] + '}';
    end;
    Inc(mIndex);
  end;
end;


/// <summary>Felder des Records AType in der Reihenfolge der Deklaration; False bei varianten oder bedingten
/// Feldern und ohne Felder.</summary>
function TConstantInitializerMismatchScan.RecordFields(const AType: TResolvedSymbol;
  out AFields: TArray<string>): Boolean;
var
  mOwner: TUnitIndex;
  mSymbol: TIndexSymbol;
  mContainer: string;
begin
  AFields := nil;
  if not FScope.Resolver.DeclaringUnit(AType, mOwner) then
  begin
    Exit(False);
  end;
  mContainer := AType.QualifiedName;
  for mSymbol in mOwner.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Field) and SameText(mSymbol.Container, mContainer) then
    begin
      // Variante Teile und bedingte Felder: Reihenfolge nicht sicher.
      if (mSymbol.VariantBranch <> '') or (mSymbol.Condition <> '') then
      begin
        Exit(False);
      end;
      AFields := AFields + [mSymbol.Name];
    end;
  end;
  Result := AFields <> nil;
end;

/// <summary>(X: 1; Y: 2): Kinder abwechselnd Feldname und Wert. AGiven sind die genannten Felder, APositions ihre
/// Stellen in AFields; False bei unbekannten Feldern.</summary>
function TConstantInitializerMismatchScan.GivenFields(AValue: TSyntaxNode; const AFields: TArray<string>;
  out AGiven: TArray<string>;
  out APositions: TArray<Integer>): Boolean;
var
  mIndex, mField: Integer;
begin
  AGiven := nil;
  APositions := nil;
  mIndex := 0;
  while mIndex < AValue.ChildCount do
  begin
    mField := -1;
    if AValue[mIndex].Kind = TSyntaxKind.Identifier then
    begin
      mField := IndexText(AValue[mIndex].Name, AFields);
    end;
    if mField < 0 then
    begin
      Exit(False);
    end;
    AGiven := AGiven + [AValue[mIndex].Name];
    APositions := APositions + [mField];
    Inc(mIndex, 2);
  end;
  Result := True;
end;

/// <summary>Die Paare in der Reihenfolge der Deklaration, je Paar der Text aus der Datei.</summary>
function TConstantInitializerMismatchScan.OrderedText(AValue: TSyntaxNode; const APositions: TArray<Integer>): string;
var
  mOrder: TArray<Integer>;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mOrder := DeclarationOrder(APositions);
  mParts := nil;
  for mIndex := 0 to High(mOrder) do
  begin
    mParts := mParts + [Copy(FContext.Text, AValue[mOrder[mIndex] * 2].StartOffset + 1,
      AValue[mOrder[mIndex] * 2 + 1].EndOffset - AValue[mOrder[mIndex] * 2].StartOffset)];
  end;
  Result := string.Join('; ', mParts);
end;

procedure TConstantInitializerMismatchScan.CheckRecord(const AType: TResolvedSymbol; AValue: TSyntaxNode);
var
  mFields, mGiven: TArray<string>;
  mPositions: TArray<Integer>;
  mIndex: Integer;
begin
  if (AValue.Kind <> TSyntaxKind.ParenExpr) or (AValue.ChildCount = 0) or Odd(AValue.ChildCount) or
    not RecordFields(AType, mFields) or not GivenFields(AValue, mFields, mGiven, mPositions) then
  begin
    Exit;
  end;
  mIndex := FirstDisorder(mPositions);
  if mIndex > 0 then
  begin
    // Korrektur: die Paare in der Reihenfolge der Deklaration.
    FReport.Add(TTextRange.Create(AValue[mIndex * 2].StartPos, AValue[mIndex * 2].EndPos),
      cTexts[TTypedExpressionsText.FieldOrder].Fmt(
      [mGiven[mIndex], AType.Name, mGiven[mIndex - 1]]), TRuleConfidence.High,
      [TRuleFix.Create(cTexts[TTypedExpressionsText.SortFields].Text, [TTextEdit.Create(TTextRange.Create(
      AValue[0].StartPos, AValue[AValue.ChildCount - 1].EndPos), OrderedText(AValue, mPositions))])]);
  end;
  // Werte der Felder: verschachtelte Records und Arrays sind hier nicht bekannt.
end;

/// <summary>Namen der fehlenden Werte einer Aufzählung ab AGiven; nach einer sicheren Zuordnung die wirklich
/// fehlenden (#667).</summary>
function TConstantInitializerMismatchScan.MissingNames(const AInfo: TIndexInfo; AGiven: Integer; ARepaired: Boolean;
  const ARepair: TEnumTableRepair): TArray<string>;
var
  mIndex: Integer;
begin
  if ARepaired and not ARepair.Uncertain then
  begin
    Exit(ARepair.Added);
  end;
  Result := nil;
  for mIndex := AGiven to Integer(Length(AInfo.Names)) - 1 do
  begin
    Result := Result + [AInfo.Names[mIndex]];
  end;
end;

/// <summary>"; X fehlt" bzw. "; X, Y fehlen" (höchstens drei Namen).</summary>
function TConstantInitializerMismatchScan.MissingNote(const ANames: TArray<string>): string;
begin
  Result := '';
  if Length(ANames) = 1 then
  begin
    Result := cTexts[TTypedExpressionsText.MissingOne].Fmt([ANames[0]]);
  end
  else if Length(ANames) > 3 then
  begin
    Result := cTexts[TTypedExpressionsText.MissingMore].Fmt([string.Join(', ', Copy(ANames, 0, 3))]);
  end
  else if Length(ANames) > 1 then
  begin
    Result := cTexts[TTypedExpressionsText.MissingMany].Fmt([string.Join(', ', ANames)]);
  end;
end;

/// <summary>Korrektur, die die fehlenden Einträge mit einem Platzhalter des Elementtyps ergänzt; nil ohne.
/// </summary>
function TConstantInitializerMismatchScan.PlaceholderFix(AArray, AValue: TSyntaxNode;
  const AInfo: TIndexInfo): TArray<TRuleFix>;
var
  mFiller: string;
  mLast: TSyntaxNode;
begin
  Result := nil;
  mFiller := ElementPlaceholder(AArray[AArray.ChildCount - 1]);
  if mFiller = '' then
  begin
    Exit;
  end;
  mLast := AValue[AValue.ChildCount - 1];
  Result := [TRuleFix.Create(cTexts[TTypedExpressionsText.AddPlaceholders].Text, [TTextEdit.Create(TTextRange.Create(
    mLast.EndPos, mLast.EndPos), MissingText(AInfo, AValue.ChildCount, mFiller))])];
end;

/// <summary>Meldet, dass die Konstante AValue nicht so viele Einträge hat wie die Dimension ADimension.</summary>
procedure TConstantInitializerMismatchScan.ReportCount(AArray: TSyntaxNode; ADimension: Integer; AValue: TSyntaxNode;
  const AInfo: TIndexInfo);
var
  mMessage: string;
  mFixes: TArray<TRuleFix>;
  mRepair: TEnumTableRepair;
  mRepaired, mInnermost: Boolean;
begin
  mInnermost := ADimension = AArray.ChildCount - 2;
  mMessage := cTexts[TTypedExpressionsText.CountMismatch].Fmt([AInfo.Text, TTextNumbers.Counted(AInfo.Count, cTexts[TTypedExpressionsText.ValueOne].Text, cTexts[TTypedExpressionsText.ValueMany].Text),
    TTextNumbers.Counted(AValue.ChildCount, cTexts[TTypedExpressionsText.EntryOne].Text, cTexts[TTypedExpressionsText.EntryMany].Text)]);
  // Über einer Aufzählung nennt die Zuordnung die wirklich fehlenden Werte, nicht die letzten (#667).
  mRepaired := (Length(AInfo.Names) = AInfo.Count) and mInnermost and
    TEnumTables.Repair(FContext.Text, FContext.Tree, AValue, AInfo.Names,
    ElementValues(AArray[AArray.ChildCount - 1], AInfo.Text), mRepair);
  mMessage := mMessage + MissingNote(MissingNames(AInfo, AValue.ChildCount, mRepaired, mRepair));
  mFixes := nil;
  // Über einer Aufzählung: Einträge an ihrer Stelle ergänzen bzw. entfernen (#667).
  if mRepaired then
  begin
    mFixes := [TRuleFix.Create(mRepair.Title, mRepair.Edits)];
  end
  else if mInnermost and (AInfo.Count > AValue.ChildCount) and (AInfo.Count - AValue.ChildCount <= 64) then
  begin
    mFixes := PlaceholderFix(AArray, AValue, AInfo);
  end;
  FReport.Add(TTextRange.Create(AValue.StartPos, AValue.EndPos), mMessage +
    cTexts[TTypedExpressionsText.LikeE2072].Text, TRuleConfidence.High,
    mFixes);
end;

// CheckArray und CheckValue rufen sich gegenseitig auf; die Rekursion bleibt: jede Ebene ist eine
// Dimension bzw. ein Elementtyp des deklarierten Arraytyps und ein Klammerpaar der Konstanten, keine Kette.
procedure TConstantInitializerMismatchScan.CheckArray(AArray: TSyntaxNode; ADimension: Integer; AValue: TSyntaxNode);
var
  mDimensions, mIndex: Integer;
  mInfo: TIndexInfo;
begin
  mDimensions := AArray.ChildCount - 1;
  // () setzt alle Elemente auf null, wie bei Records (#1138).
  if (AValue.Kind <> TSyntaxKind.ParenExpr) or (AValue.ChildCount = 0) then
  begin
    Exit;
  end;
  if ADimension >= mDimensions then
  begin
    // Dynamisches Array: keine Länge, aber Elemente prüfen.
    for mIndex := 0 to AValue.ChildCount - 1 do
    begin
      CheckValue(AArray[AArray.ChildCount - 1], AValue[mIndex]);
    end;
    Exit;
  end;
  if not IndexInfo(AArray[ADimension], mInfo) then
  begin
    Exit;
  end;
  if mInfo.Count <> AValue.ChildCount then
  begin
    ReportCount(AArray, ADimension, AValue, mInfo);
    Exit;
  end;
  for mIndex := 0 to AValue.ChildCount - 1 do
  begin
    if ADimension + 1 < mDimensions then
    begin
      CheckArray(AArray, ADimension + 1, AValue[mIndex]);
    end
    else
    begin
      CheckValue(AArray[AArray.ChildCount - 1], AValue[mIndex]);
    end;
  end;
end;

procedure TConstantInitializerMismatchScan.CheckValue(ATypeNode, AValue: TSyntaxNode);
var
  mNode: TSyntaxNode;
  mSymbol, mTypeInfo: TResolvedSymbol;
begin
  if (ATypeNode = nil) or (AValue = nil) then
  begin
    Exit;
  end;
  mNode := Expanded(ATypeNode, mSymbol, mTypeInfo);
  if mNode.Kind = TSyntaxKind.ArrayType then
  begin
    CheckArray(mNode, 0, AValue);
  end
  else if (mNode.Kind = TSyntaxKind.TypeReference) and mTypeInfo.Found and
    (mTypeInfo.SymbolKind = TIndexSymbolKind.RecordType) and not mTypeInfo.Builtin then
  begin
    CheckRecord(mTypeInfo, AValue);
  end;
end;

procedure TConstantInitializerMismatchScan.Visit(ARoot: TSyntaxNode);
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
      if (mNode.Kind in [TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl]) and (mNode.ChildCount >= 2) and
        (mNode[mNode.ChildCount - 1].Kind = TSyntaxKind.ParenExpr) and not HasConditional(mNode) then
      begin
        CheckValue(mNode[0], mNode[mNode.ChildCount - 1]);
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

procedure TConstantInitializerMismatchScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FScope := TTypedScope.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FScope.Free;
  end;
end;

procedure TConstantInitializerMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TConstantInitializerMismatchScan;
begin
  mScan := TConstantInitializerMismatchScan.Create(AContext, AReport);
  mScan.Run;
end;

{ TCaseSelectorNotOrdinalRule }
function TCaseSelectorNotOrdinalRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCaseSelectorNotOrdinalRuleId, TRuleSeverity.Error,
    cTexts[TTypedExpressionsText.OrdinalTitle].Text);
end;

type
  /// <summary>Ein Lauf von TCaseSelectorNotOrdinalRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TCaseSelectorNotOrdinalScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScope: TTypedScope;
    FTokens: TArray<TPascalToken>;
    function NonOrdinalName(const ATypeInfo: TResolvedSymbol): string;
    function IndexStrFix(ACase: TSyntaxNode; const ATypeName: string; out AFix: TRuleFix): Boolean;
    procedure CheckCase(ANode: TSyntaxNode);
    function ForVariable(ANode: TSyntaxNode; out AVariable: TPascalToken): Boolean;
    function InlineTypeName(ANode: TSyntaxNode; out AName: string): Boolean;
    function VariableTypeName(ANode: TSyntaxNode; const AVariable: TPascalToken; out AName: string): Boolean;
    procedure CheckFor(ANode: TSyntaxNode);
    function NotConstant(const ASymbol: TResolvedSymbol): string;
    procedure CheckConstant(AExpr: TSyntaxNode; const AWhat: string);
    procedure CheckLabels(ANode: TSyntaxNode);
    procedure CheckBounds(AArray: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TCaseSelectorNotOrdinalScan }
constructor TCaseSelectorNotOrdinalScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Name des Typs, wenn ATypeInfo sicher nicht ordinal ist; '' sonst.</summary>
function TCaseSelectorNotOrdinalScan.NonOrdinalName(const ATypeInfo: TResolvedSymbol): string;
begin
  Result := '';
  if not ATypeInfo.Found then
  begin
    Exit;
  end;
  if (ATypeInfo.Builtin or SameText(ATypeInfo.UnitName, 'System')) and
    TCaseSelectorNotOrdinalRule.NotOrdinal(ATypeInfo.Name) then
  begin
    Result := ATypeInfo.Name;
  end
  else if not ATypeInfo.Builtin and (ATypeInfo.SymbolKind in [TIndexSymbolKind.ClassType,
    TIndexSymbolKind.InterfaceType]) then
  begin
    Result := ATypeInfo.Name;
  end;
end;

/// <summary>Korrektur case IndexStr(S, ['a', 'b']) of, wenn jede Marke ein String-Literal ist.</summary>
function TCaseSelectorNotOrdinalScan.IndexStrFix(ACase: TSyntaxNode; const ATypeName: string;
  out AFix: TRuleFix): Boolean;
var
  mItemIndex, mLabelIndex, mPosition: Integer;
  mItem, mLabeled, mSelector: TSyntaxNode;
  mLiterals: TArray<string>;
  mEdits: TArray<TTextEdit>;
  mUsesEdit: TTextEdit;
begin
  Result := False;
  if not MatchText(ATypeName, ['string', 'UnicodeString']) then
  begin
    Exit;
  end;
  mSelector := ACase[0];
  mLiterals := nil;
  mEdits := nil;
  mPosition := 0;
  for mItemIndex := 1 to ACase.ChildCount - 1 do
  begin
    mItem := ACase[mItemIndex];
    if mItem.Kind <> TSyntaxKind.CaseItem then
    begin
      Continue;
    end;
    for mLabelIndex := 0 to mItem.ChildCount - 2 do
    begin
      mLabeled := mItem[mLabelIndex];
      if (mLabeled.Kind <> TSyntaxKind.Literal) or not StartsStr('''', mLabeled.Name) then
      begin
        Exit;
      end;
      mLiterals := mLiterals + [FScope.Text(mLabeled)];
      mEdits := mEdits + [TTextEdit.Create(TTextRange.Create(mLabeled.StartPos, mLabeled.EndPos),
        IntToStr(mPosition))];
      Inc(mPosition);
    end;
  end;
  if mLiterals = nil then
  begin
    Exit;
  end;
  mEdits := [TTextEdit.Create(TTextRange.Create(mSelector.StartPos, mSelector.EndPos), Format('IndexStr(%s, [%s])',
    [FScope.Text(mSelector), string.Join(', ', mLiterals)]))] + mEdits;
  if not TPascalUses.IsUsed(TPascalUses.UsedUnits(FTokens), 'System.StrUtils', FContext.Namespaces) then
  begin
    if not TPascalUsesEdits.AddUnit(FTokens, ACase.StartOffset, 'System.StrUtils', TTextLines.LineBreakOf(FContext.Text),
      mUsesEdit) then
    begin
      Exit;
    end;
    mEdits := mEdits + [mUsesEdit];
  end;
  AFix := TRuleFix.Create(cTexts[TTypedExpressionsText.ToCaseIndexStr].Text, mEdits);
  Result := True;
end;

procedure TCaseSelectorNotOrdinalScan.CheckCase(ANode: TSyntaxNode);
var
  mSelector: TSyntaxNode;
  mSymbol, mTypeInfo: TResolvedSymbol;
  mName: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mSelector := TSyntaxNodes.Unparen(ANode[0]);
  if not FScope.SureType(mSelector, mSymbol, mTypeInfo) then
  begin
    Exit;
  end;
  mName := NonOrdinalName(mTypeInfo);
  if mName = '' then
  begin
    Exit;
  end;
  mFixes := nil;
  if IndexStrFix(ANode, mName, mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(TTextRange.Create(ANode[0].StartPos, ANode[0].EndPos),
    cTexts[TTypedExpressionsText.CaseOrdinal].Fmt([FScope.Text(ANode[0]), mName]),
    TRuleConfidence.High, mFixes);
end;

/// <summary>Token der Zählvariablen: for [var] I [: Typ] := …, das erste Bezeichner-Token nach for bzw. var.
/// </summary>
function TCaseSelectorNotOrdinalScan.ForVariable(ANode: TSyntaxNode; out AVariable: TPascalToken): Boolean;
var
  mIndex: Integer;
begin
  mIndex := TokenFrom(FTokens, ANode.StartOffset);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].Kind <> TPascalTokenKind.Identifier) do
  begin
    Inc(mIndex);
  end;
  Result := (mIndex <= High(FTokens)) and SameText(FTokens[mIndex].Text, ANode.Name);
  if Result then
  begin
    AVariable := FTokens[mIndex];
  end;
end;

/// <summary>for var X: Double := …: nicht ordinaler Name des angegebenen Typs ('' bei ordinalem).</summary>
function TCaseSelectorNotOrdinalScan.InlineTypeName(ANode: TSyntaxNode; out AName: string): Boolean;
var
  mType: TSyntaxNode;
  mChain: TResolvedChainType;
begin
  AName := '';
  mType := ANode[0];
  Result := (mType.ChildCount = 0) and (Pos('.', mType.Name) = 0);
  if Result and TCaseSelectorNotOrdinalRule.NotOrdinal(mType.Name) then
  begin
    AName := mType.Name;
  end
  else if Result then
  begin
    Result := FScope.Resolver.ChainType(FContext.Tree, FScope.FileName, [mType.Name], mType.StartOffset, mChain) and
      mChain.TypeFound and FScope.DeclarationSure(mChain.Owner, ANode);
    if Result then
    begin
      AName := NonOrdinalName(mChain.TypeInfo);
    end;
  end;
end;

/// <summary>Nicht ordinaler Name des Typs der Zählvariablen AVariable ('' bei ordinalem).</summary>
function TCaseSelectorNotOrdinalScan.VariableTypeName(ANode: TSyntaxNode; const AVariable: TPascalToken;
  out AName: string): Boolean;
var
  mChain: TResolvedChainType;
begin
  AName := '';
  Result := FScope.Resolver.ChainType(FContext.Tree, FScope.FileName, [ANode.Name], AVariable.Offset, mChain) and
    mChain.TypeFound and not mChain.Owner.IsType;
  Result := Result and FScope.DeclarationSure(mChain.Owner, ANode);
  if Result then
  begin
    AName := NonOrdinalName(mChain.TypeInfo);
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckFor(ANode: TSyntaxNode);
var
  mVariable: TPascalToken;
  mName: string;
  mKnown: Boolean;
begin
  if not ForVariable(ANode, mVariable) then
  begin
    Exit;
  end;
  if (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.TypeReference) then
  begin
    mKnown := InlineTypeName(ANode, mName);
  end
  else
  begin
    mKnown := VariableTypeName(ANode, mVariable, mName);
  end;
  if mKnown and (mName <> '') then
  begin
    FReport.Add(TTextRange.Create(mVariable.StartPos, mVariable.EndPos),
      cTexts[TTypedExpressionsText.ForOrdinal].Fmt([ANode.Name, mName]), TRuleConfidence.High);
  end;
end;

/// <summary>"eine Variable", "ein Feld" … wenn ASymbol sicher keine echte Konstante ist; '' sonst.</summary>
function TCaseSelectorNotOrdinalScan.NotConstant(const ASymbol: TResolvedSymbol): string;
begin
  Result := '';
  if ASymbol.IsParameter then
  begin
    Result := cTexts[TTypedExpressionsText.AParameter].Text;
  end
  else
    case ASymbol.SymbolKind of
      TIndexSymbolKind.Variable:
        Result := cTexts[TTypedExpressionsText.AVariable].Text;
      TIndexSymbolKind.Field:
        Result := cTexts[TTypedExpressionsText.AField].Text;
      TIndexSymbolKind.Property_:
        Result := cTexts[TTypedExpressionsText.AProperty].Text;
      TIndexSymbolKind.Constant:
        if ASymbol.TypeName <> '' then
        begin
          Result := cTexts[TTypedExpressionsText.ATypedConstant].Text;
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
end;

/// <summary>Meldet AExpr (case-Marke bzw. Arraygrenze), wenn es ein Name für etwas Veränderliches ist.</summary>
procedure TCaseSelectorNotOrdinalScan.CheckConstant(AExpr: TSyntaxNode; const AWhat: string);
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
  mKind: string;
begin
  if AExpr.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
  begin
    if not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, AExpr, mSymbol, mTypeInfo, mTypeFound) then
    begin
      Exit;
    end;
  end
  else if (AExpr.Kind = TSyntaxKind.TypeReference) and (AExpr.ChildCount = 0) and (Pos('.', AExpr.Name) = 0) then
  begin
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, AExpr.StartPos);
  end
  else
  begin
    Exit;
  end;
  if not mSymbol.Found or (mSymbol.Kind = TResolvedKind.UnitName) or not FScope.DeclarationSure(mSymbol, AExpr) then
  begin
    Exit;
  end;
  mKind := NotConstant(mSymbol);
  if mKind <> '' then
  begin
    FReport.Add(TTextRange.Create(AExpr.StartPos, AExpr.EndPos), cTexts[TTypedExpressionsText.NotConstant].Fmt(
      [AWhat, FScope.Text(AExpr), mKind]), TRuleConfidence.High);
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckLabels(ANode: TSyntaxNode);
var
  mItemIndex, mLabelIndex: Integer;
  mItem, mLabeled: TSyntaxNode;
begin
  for mItemIndex := 1 to ANode.ChildCount - 1 do
  begin
    mItem := ANode[mItemIndex];
    if mItem.Kind <> TSyntaxKind.CaseItem then
    begin
      Continue;
    end;
    for mLabelIndex := 0 to mItem.ChildCount - 2 do
    begin
      mLabeled := mItem[mLabelIndex];
      if (mLabeled.Kind = TSyntaxKind.RangeExpr) and (mLabeled.ChildCount = 2) then
      begin
        CheckConstant(TSyntaxNodes.Unparen(mLabeled[0]), cTexts[TTypedExpressionsText.CaseLabel].Text);
        CheckConstant(TSyntaxNodes.Unparen(mLabeled[1]), cTexts[TTypedExpressionsText.CaseLabel].Text);
      end
      else
      begin
        CheckConstant(TSyntaxNodes.Unparen(mLabeled), cTexts[TTypedExpressionsText.CaseLabel].Text);
      end;
    end;
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckBounds(AArray: TSyntaxNode);
var
  mIndex: Integer;
  mBound: TSyntaxNode;
begin
  for mIndex := 0 to AArray.ChildCount - 2 do
  begin
    mBound := AArray[mIndex];
    if (mBound.Kind = TSyntaxKind.SubrangeType) and (mBound.ChildCount = 2) then
    begin
      CheckConstant(TSyntaxNodes.Unparen(mBound[0]), cTexts[TTypedExpressionsText.ArrayBound].Text);
      CheckConstant(TSyntaxNodes.Unparen(mBound[1]), cTexts[TTypedExpressionsText.ArrayBound].Text);
    end;
  end;
end;

procedure TCaseSelectorNotOrdinalScan.Visit(ARoot: TSyntaxNode);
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
      case mNode.Kind of
        TSyntaxKind.CaseStatement:
          begin
            CheckCase(mNode);
            CheckLabels(mNode);
          end;
        TSyntaxKind.ForStatement:
          CheckFor(mNode);
        TSyntaxKind.ArrayType:
          CheckBounds(mNode);
      else
        // Übrige Werte bewusst ohne Wirkung.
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

procedure TCaseSelectorNotOrdinalScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FScope := TTypedScope.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FScope.Free;
  end;
end;

procedure TCaseSelectorNotOrdinalRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCaseSelectorNotOrdinalScan;
begin
  mScan := TCaseSelectorNotOrdinalScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TCaseSelectorNotOrdinalRule.NotOrdinal(const ATypeName: string): Boolean;
begin
  Result := MatchText(ATypeName, ['string', 'UnicodeString', 'AnsiString', 'WideString', 'ShortString',
    'RawByteString', 'UTF8String', 'Double', 'Single', 'Extended', 'Real', 'Currency', 'Comp', 'Real48']);
end;

end.
