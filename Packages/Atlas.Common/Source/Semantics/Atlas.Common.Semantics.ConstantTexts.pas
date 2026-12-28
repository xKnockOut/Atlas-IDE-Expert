/// <summary>Werte konstanter Gleitkomma-, Text- und Mengenausdrücke als Text für „Typ des Ausdrucks“.</summary>
/// <remarks>
/// Werte konstanter Gleitkomma-, Text- und Mengenausdrücke als Text (#2561), für „Typ des Ausdrucks“ neben dem
/// Ganzzahlwert aus TConstantValues: cTimeout / 1000 → 2.5, cPrefix + 'x' → 'Atlas.x', [fsBold] + cExtra →
/// [fsBold, fsItalic].
///   - Operanden: Literale, Konstanten ohne Typ aus der eigenen Unit (ihr Ausdruck rekursiv, Tiefe cMaxDepth),
///     Aufzählungswerte als Mengenelemente, Ganzzahlen über TConstantValues (auch aus anderen Units).
///   - Operatoren: + - * / und Vorzeichen für Zahlen, + für Texte, + - * für Mengen, Klammern.
///   - Gleitkomma rechnet in Double und zeigt die Stellen des Typs (Single 7, sonst 15); Division durch null,
///     Überlauf und alles andere ergibt keinen Wert. Typisierte Konstanten sind für dcc keine konstanten
///     Ausdrücke ({$J+}) und bleiben ohne Wert, ebenso Konstanten anderer Units mit Text- oder Mengenwert.
///   - Texte stehen als Pascal-Literal da, gekürzt auf cMaxTextLength Zeichen mit „…“; Mengen in der
///     Reihenfolge der Elemente ohne Doppelte, Bereiche nur für Zahlen bis cMaxSetElements.</remarks>
unit Atlas.Common.Semantics.ConstantTexts;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  TConstantTexts = class
  public const
    /// <summary>Höchstlänge eines Textwerts (Zeichen des Inhalts) vor dem Kürzen.</summary>
    cMaxTextLength = 60;
    /// <summary>Höchstzahl der Elemente einer Menge; mehr ergibt keinen Wert.</summary>
    cMaxSetElements = 64;
    cMaxDepth = 16;
  private type
{$SCOPEDENUMS ON}
    TKind = (Ordinal, Float, Text, Set_);
{$SCOPEDENUMS OFF}
    TValue = record
      Kind: TKind;
      Ordinal: Int64;
      Float: Double;
      Text: string;
      Elements: TArray<string>;
      /// <summary>Wert als Gleitkommazahl, auch bei Ganzzahlen.</summary>
      function AsFloat: Double;
    end;
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FIndex: ISymbolIndex;
    FDepth: Integer;
    /// <summary>Wert des Ausdrucks ANode nach seiner Art (Klammer, Literal, Name, Operator, Menge); False jenseits der
    /// Tiefengrenze oder wenn er nicht sicher berechenbar ist.</summary>
    function ValueOf(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Wert eines Literals: Text, Gleitkomma oder Ganzzahl.</summary>
    function LiteralValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Wert eines Namens: einer untypisierten Konstanten über ihren Ausdruck, sonst als Ganzzahl
    /// (Aufzählungswerte und Verwandte).</summary>
    function NamedValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Ganzzahlwert von ANode über TConstantValues.</summary>
    function OrdinalValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Wert aus dem Ausdruck der Deklaration von ASymbol in dieser Datei; False bei typisierten oder fremden
    /// Konstanten.</summary>
    function DeclaredValue(const ASymbol: TResolvedSymbol; out AValue: TValue): Boolean;
    /// <summary>Wert eines binären Ausdrucks: Texte nur mit +, Mengenoperationen, Gleitkomma (auch /), Ganzzahlen über
    /// TConstantValues.</summary>
    function BinaryValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Wert von -X oder +X für Zahlen; False bei Low(Int64).</summary>
    function UnaryValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Menge aus den Elementen von ANode; False, wenn eins nicht bestimmbar ist.</summary>
    function SetValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
    /// <summary>Fügt die Elemente von ANode zu AElements hinzu: Zahlenbereiche (unter cMaxSetElements),
    /// Aufzählungswerte wie im Quelltext oder Zahlen.</summary>
    function AddElements(ANode: TSyntaxNode; var AElements: TArray<string>): Boolean;
  public
    /// <summary>AResolver muss ATree (AFileName) gepinnt haben; AText ist der Text des Baums. AIndex darf nil sein.
    /// </summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const AIndex: ISymbolIndex);
    /// <summary>Wert des Ausdrucks ANode als Text für den Ergebnistyp ATypeName (Grundtyp eines Alias):
    /// Gleitkomma, Text oder Menge. False, wenn der Wert nicht sicher berechenbar ist oder eine Ganzzahl ist.
    /// </summary>
    function TextOf(ANode: TSyntaxNode; const ATypeName: string; out AText: string): Boolean;
    /// <summary>Ausdruck hinter "=" der Konstanten ASymbol ohne Typ, deren Deklaration in ATree (AFileName) steht;
    /// nil bei typisierten Konstanten und Deklarationen anderer Units.</summary>
    class function DeclarationValue(ATree: TSyntaxTree; const AFileName: string;
      const ASymbol: TResolvedSymbol): TSyntaxNode; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Semantics.ConstantValues,
  Atlas.Common.Semantics.OrdinalConstants;

const
  cSingleDigits = 7;
  cDoubleDigits = 15;
  cEllipsis = '…';

function InvariantFormat: TFormatSettings;
begin
  Result := TFormatSettings.Invariant;
end;

function IsFloatLiteral(const AText: string): Boolean;
begin
  Result := (AText <> '') and CharInSet(AText[1], ['0'..'9']) and
    ((Pos('.', AText) > 0) or (Pos('e', LowerCase(AText)) > 0));
end;

function FloatText(AValue: Double; const ATypeName: string): string;
var
  mDigits: Integer;
begin
  mDigits := cDoubleDigits;
  if SameText(ATypeName, 'Single') then
  begin
    mDigits := cSingleDigits;
  end;
  Result := FloatToStrF(AValue, ffGeneral, mDigits, 0, InvariantFormat);
  // Wie ein Gleitkomma-Literal: 2.0 statt 2.
  if (Pos('.', Result) = 0) and (Pos('E', Result) = 0) then
  begin
    Result := Result + '.0';
  end;
end;

function QuotedText(const AText: string): string;
begin
  if Length(AText) <= TConstantTexts.cMaxTextLength then
  begin
    Result := TStringLiterals.Quote(AText);
  end
  else
  begin
    Result := TStringLiterals.Quote(Copy(AText, 1, TConstantTexts.cMaxTextLength)) + cEllipsis;
  end;
end;

function IndexOfText(const AItems: TArray<string>; const AItem: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex], AItem) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function Union(const ALeft, ARight: TArray<string>): TArray<string>;
var
  mItem: string;
begin
  Result := Copy(ALeft);
  for mItem in ARight do
  begin
    if IndexOfText(Result, mItem) < 0 then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

/// <summary>Elemente von ALeft, die in ARight stehen (AKeep True) bzw. nicht stehen.</summary>
function Filtered(const ALeft, ARight: TArray<string>; AKeep: Boolean): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in ALeft do
  begin
    if (IndexOfText(ARight, mItem) >= 0) = AKeep then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

function SetText(const AElements: TArray<string>): string;
begin
  Result := '[' + string.Join(', ', AElements) + ']';
end;

/// <summary>ALeft AOperator ARight in Double; False bei unbekanntem Operator, Division durch null und Überlauf.
/// </summary>
function FloatValue(const AOperator: string; ALeft, ARight: Double; out AValue: TConstantTexts.TValue): Boolean;
begin
  AValue := Default(TConstantTexts.TValue);
  AValue.Kind := TConstantTexts.TKind.Float;
  Result := True;
  try
    if AOperator = '+' then
    begin
      AValue.Float := ALeft + ARight;
    end
    else if AOperator = '-' then
    begin
      AValue.Float := ALeft - ARight;
    end
    else if AOperator = '*' then
    begin
      AValue.Float := ALeft * ARight;
    end
    else if (AOperator = '/') and (ARight <> 0) then
    begin
      AValue.Float := ALeft / ARight;
    end
    else
    begin
      Result := False;
    end;
  except
    on EMathError do
    begin
      Result := False;
    end;
  end;
end;

/// <summary>ALeft AOperator ARight für Mengen (+ Vereinigung, - Differenz, * Schnitt); False bei anderen.</summary>
function SetOperation(const AOperator: string; const ALeft, ARight: TArray<string>;
  out AValue: TConstantTexts.TValue): Boolean;
begin
  AValue := Default(TConstantTexts.TValue);
  AValue.Kind := TConstantTexts.TKind.Set_;
  Result := True;
  if AOperator = '+' then
  begin
    AValue.Elements := Union(ALeft, ARight);
  end
  else if AOperator = '-' then
  begin
    AValue.Elements := Filtered(ALeft, ARight, False);
  end
  else if AOperator = '*' then
  begin
    AValue.Elements := Filtered(ALeft, ARight, True);
  end
  else
  begin
    Result := False;
  end;
end;

{ TConstantTexts.TValue }

function TConstantTexts.TValue.AsFloat: Double;
begin
  Result := Float;
  if Kind = TKind.Ordinal then
  begin
    Result := Ordinal;
  end;
end;

{ TConstantTexts }

constructor TConstantTexts.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
  const AIndex: ISymbolIndex);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FIndex := AIndex;
end;

function TConstantTexts.TextOf(ANode: TSyntaxNode; const ATypeName: string; out AText: string): Boolean;
var
  mValue: TValue;
begin
  AText := '';
  FDepth := 0;
  Result := (ANode <> nil) and ValueOf(ANode, mValue);
  if not Result then
  begin
    Exit;
  end;
  case mValue.Kind of
    TKind.Text:
      Result := True;
    TKind.Float:
      Result := not IsNan(mValue.Float) and not IsInfinite(mValue.Float);
    TKind.Set_:
      Result := Length(mValue.Elements) <= cMaxSetElements;
    TKind.Ordinal:
      // Ganzzahlen meldet TConstantValues; nur als Gleitkommaergebnis (cZahl: Extended) hier.
      Result := SameText(ATypeName, 'Single') or SameText(ATypeName, 'Double') or SameText(ATypeName, 'Extended') or
        SameText(ATypeName, 'Real');
  end;
  if not Result then
  begin
    Exit;
  end;
  case mValue.Kind of
    TKind.Float, TKind.Ordinal:
      AText := FloatText(mValue.AsFloat, ATypeName);
    TKind.Text:
      AText := QuotedText(mValue.Text);
    TKind.Set_:
      AText := SetText(mValue.Elements);
  end;
end;

function TConstantTexts.ValueOf(ANode: TSyntaxNode; out AValue: TValue): Boolean;
begin
  AValue := Default(TValue);
  Result := False;
  if (ANode = nil) or (FDepth >= cMaxDepth) then
  begin
    Exit;
  end;
  Inc(FDepth);
  try
    case ANode.Kind of
      TSyntaxKind.ParenExpr:
        Result := (ANode.ChildCount = 1) and ValueOf(ANode[0], AValue);
      TSyntaxKind.Literal:
        Result := LiteralValue(ANode, AValue);
      TSyntaxKind.Identifier, TSyntaxKind.MemberAccess:
        Result := NamedValue(ANode, AValue);
      TSyntaxKind.BinaryExpr:
        Result := BinaryValue(ANode, AValue);
      TSyntaxKind.UnaryExpr:
        Result := UnaryValue(ANode, AValue);
      TSyntaxKind.SetConstructor:
        Result := SetValue(ANode, AValue);
    end;
  finally
    Dec(FDepth);
  end;
end;

function TConstantTexts.LiteralValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
var
  mText: string;
begin
  AValue := Default(TValue);
  mText := ANode.Name;
  if (mText <> '') and CharInSet(mText[1], ['''', '#']) then
  begin
    AValue.Kind := TKind.Text;
    Result := TFormatString.LiteralValue(mText, AValue.Text);
  end
  else if IsFloatLiteral(mText) then
  begin
    AValue.Kind := TKind.Float;
    Result := TryStrToFloat(mText, AValue.Float, InvariantFormat);
  end
  else
  begin
    AValue.Kind := TKind.Ordinal;
    Result := TOrdinalConstants.TryNumber(mText, AValue.Ordinal);
  end;
end;

function TConstantTexts.NamedValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  AValue := Default(TValue);
  if not FResolver.NodeType(FTree, FFileName, ANode, mSymbol, mType, mTypeFound) then
  begin
    Exit(False);
  end;
  if mSymbol.SymbolKind = TIndexSymbolKind.Constant then
  begin
    Result := DeclaredValue(mSymbol, AValue) or OrdinalValue(ANode, AValue);
  end
  else
  begin
    // Aufzählungswerte und andere Ganzzahlen über TConstantValues.
    Result := OrdinalValue(ANode, AValue);
  end;
end;

function TConstantTexts.OrdinalValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
var
  mValues: TConstantValues;
begin
  AValue := Default(TValue);
  AValue.Kind := TKind.Ordinal;
  mValues := TConstantValues.Create(FTree, FFileName, FIndex, FResolver);
  try
    Result := mValues.EvaluateNode(ANode, AValue.Ordinal);
  finally
    mValues.Free;
  end;
end;

class function TConstantTexts.DeclarationValue(ATree: TSyntaxTree; const AFileName: string;
  const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mTokens: TArray<TPascalToken>;
  mToken, mOffset: Integer;
  mDecl: TSyntaxNode;
begin
  Result := nil;
  // Nur die eigene Unit: Text- und Mengenwerte anderer Units stehen nicht sicher im Index.
  if (ATree = nil) or (ATree.Root = nil) or (ASymbol.SymbolKind <> TIndexSymbolKind.Constant) or
    ((ASymbol.Kind <> TResolvedKind.Local) and (ASymbol.FileName <> '') and
    not TPathKeys.Same(ASymbol.FileName, AFileName)) then
  begin
    Exit;
  end;
  mTokens := ATree.Tokens;
  mToken := TokenFromPosition(mTokens, ASymbol.Range.StartPos);
  if mToken > High(mTokens) then
  begin
    Exit;
  end;
  mOffset := mTokens[mToken].Offset;
  mDecl := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if (ANode.StartOffset > mOffset) or (ANode.EndOffset < mOffset) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if (ANode.Kind = TSyntaxKind.ConstDecl) and SameText(ANode.Name, ASymbol.Name) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
  // Ohne Typ steht nur der Ausdruck darunter; mit Typ (X: Double = 1.5) erst der Typ.
  if (mDecl <> nil) and (mDecl.ChildCount = 1) then
  begin
    Result := mDecl[0];
  end;
end;

function TConstantTexts.DeclaredValue(const ASymbol: TResolvedSymbol; out AValue: TValue): Boolean;
begin
  AValue := Default(TValue);
  Result := ValueOf(DeclarationValue(FTree, FFileName, ASymbol), AValue);
end;

function TConstantTexts.BinaryValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
var
  mLeft, mRight: TValue;
  mOperator: string;
begin
  AValue := Default(TValue);
  Result := False;
  if (ANode.ChildCount <> 2) or not ValueOf(ANode[0], mLeft) or not ValueOf(ANode[1], mRight) then
  begin
    Exit;
  end;
  mOperator := LowerCase(ANode.Name);
  if (mLeft.Kind = TKind.Text) and (mRight.Kind = TKind.Text) then
  begin
    AValue.Kind := TKind.Text;
    AValue.Text := mLeft.Text + mRight.Text;
    Result := mOperator = '+';
  end
  else if (mLeft.Kind = TKind.Set_) and (mRight.Kind = TKind.Set_) then
  begin
    Result := SetOperation(mOperator, mLeft.Elements, mRight.Elements, AValue);
  end
  else if (mLeft.Kind in [TKind.Ordinal, TKind.Float]) and (mRight.Kind in [TKind.Ordinal, TKind.Float]) and
    ((mLeft.Kind = TKind.Float) or (mRight.Kind = TKind.Float) or (mOperator = '/')) then
  begin
    // Ganzzahl mit Ganzzahl (außer /) rechnet TConstantValues.
    Result := FloatValue(mOperator, mLeft.AsFloat, mRight.AsFloat, AValue);
  end
  else if (mLeft.Kind = TKind.Ordinal) and (mRight.Kind = TKind.Ordinal) then
  begin
    Result := OrdinalValue(ANode, AValue);
  end;
end;

function TConstantTexts.UnaryValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
begin
  Result := (ANode.ChildCount = 1) and ((ANode.Name = '-') or (ANode.Name = '+')) and ValueOf(ANode[0], AValue) and
    (AValue.Kind in [TKind.Ordinal, TKind.Float]) and (AValue.Ordinal <> Low(Int64));
  if Result and (ANode.Name = '-') then
  begin
    AValue.Float := -AValue.Float;
    AValue.Ordinal := -AValue.Ordinal;
  end;
end;

function TConstantTexts.SetValue(ANode: TSyntaxNode; out AValue: TValue): Boolean;
var
  mIndex: Integer;
begin
  AValue := Default(TValue);
  AValue.Kind := TKind.Set_;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if not AddElements(ANode[mIndex], AValue.Elements) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TConstantTexts.AddElements(ANode: TSyntaxNode; var AElements: TArray<string>): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
  mLow, mHigh: TValue;
  mValue: Int64;
begin
  if ANode.Kind = TSyntaxKind.RangeExpr then
  begin
    // Bereiche nur über Zahlen (1..5), Aufzählungsbereiche bräuchten die Reihenfolge.
    Result := (ANode.ChildCount = 2) and OrdinalValue(ANode[0], mLow) and OrdinalValue(ANode[1], mHigh) and
      (mHigh.Ordinal - mLow.Ordinal < cMaxSetElements);
    if Result then
    begin
      for mValue := mLow.Ordinal to mHigh.Ordinal do
      begin
        AElements := Union(AElements, TArray<string>.Create(IntToStr(mValue)));
      end;
    end;
    Exit;
  end;
  if (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    FResolver.NodeType(FTree, FFileName, ANode, mSymbol, mType, mTypeFound) and
    (mSymbol.SymbolKind = TIndexSymbolKind.EnumMember) then
  begin
    // Wie im Quelltext (TFontStyle.fsBold bleibt qualifiziert).
    AElements := Union(AElements, TArray<string>.Create(Copy(FText, ANode.StartOffset + 1,
      ANode.EndOffset - ANode.StartOffset)));
    Exit(True);
  end;
  Result := OrdinalValue(ANode, mLow);
  if Result then
  begin
    AElements := Union(AElements, TArray<string>.Create(IntToStr(mLow.Ordinal)));
  end;
end;

end.
