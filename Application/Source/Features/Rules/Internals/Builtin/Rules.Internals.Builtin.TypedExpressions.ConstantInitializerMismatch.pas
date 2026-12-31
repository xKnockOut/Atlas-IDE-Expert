/// <summary>Regel constant-initializer-mismatch: Initialisierung einer Konstanten passt nicht zu ihrem Typ.</summary>
/// <remarks>
/// Regel constant-initializer-mismatch aus Rules.Internals.Builtin.TypedExpressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.ConstantInitializerMismatch;

interface

uses
  Rules.Contract;

const
  cConstantInitializerMismatchRuleId = 'constant-initializer-mismatch';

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

implementation

uses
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
  Atlas.Common.Pascal.EnumTables,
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
  /// <summary>Ein Lauf von TConstantInitializerMismatchRule über eine Unit. Check legt ihn an und ruft Run.</summary>
  TConstantInitializerMismatchScan = class(TTypedTreeScan)
  private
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
  protected
    /// <inheritdoc/>
    procedure Visit(ARoot: TSyntaxNode); override;
  end;

{ TConstantInitializerMismatchScan }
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

procedure TConstantInitializerMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TConstantInitializerMismatchScan;
begin
  mScan := TConstantInitializerMismatchScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
