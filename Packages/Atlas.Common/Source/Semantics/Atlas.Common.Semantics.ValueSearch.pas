/// <summary>Suche nach Werten: Zahlen und Farben in allen Schreibweisen.</summary>
/// <remarks>
/// Suche nach Werten (#2607): Zahlen und Farben in allen Schreibweisen finden. Die Eingabe ist eine Zahl (dezimal,
/// $hex, 0x als Eingabe, %binär, &amp;oktal, Ziffern-Trenner 1_000), ein Zeichen (#13), RGB(r, g, b), eine benannte
/// oder Systemfarbe, eine Konstante des Index oder ein konstanter Ausdruck (10 * 60 * 1000).
///
/// Fundstellen im Quelltext (Kommentare und Strings zählen nicht): Zahlen und Zeichen mit gleichem Wert, konstante
/// Ausdrücke aus Zahlen, Zeichen und Konstanten, die als Ganzes den Wert ergeben (dann nicht noch einmal ihre
/// Teile), Namen von Konstanten des Index mit diesem Wert ("über cPanel") und Farben als RGB(…) oder benannte
/// Farbe (Pascal.Colors); Systemfarben nur auf Wunsch, weil ihr Wert vom Rechner abhängt. Werte gelten auch als
/// gleich, wenn sie als 32-Bit-Wert gleich sind ($FFFFFFFB = -5, $80004005 = -2147467259).
///
/// Konstanten kommen über ihre Signatur im Index (wie ConstantValues bei fremden Units), nach Namen: Ein Name mit
/// verschiedenen Werten in verschiedenen Units zählt nicht. Ausgewertet wird mit TOrdinalConstants.</remarks>
unit Atlas.Common.Semantics.ValueSearch;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Schreibweise einer Fundstelle.</summary>
  TValueForm = (Decimal, Hex, Binary, Octal, Char, Expression, Rgb, NamedColor, SystemColor, Constant);

  /// <summary>Werte der Konstanten des Index nach Namen, bei Bedarf ausgewertet und gemerkt.</summary>
  TValueConstants = class
  private
    FSignatures: TDictionary<string, TArray<string>>;
    FValues: TDictionary<string, Int64>;
    FUnknown: TDictionary<string, Boolean>;
    FDepth: Integer;
    /// <summary>Wert aus der Signatur einer Konstanten ("cX = 60 * cY", "cX: Integer = 5"), Namen darin über TryValue;
    /// False bei gekürzter Signatur oder nicht auswertbarem Ausdruck.</summary>
    function Evaluate(const ASignature: string; out AValue: Int64): Boolean;
  public
    /// <summary>Sammelt die Signaturen aller verfügbaren Konstanten aus AIndex nach Namen (klein); AIndex nil:
    /// leer.</summary>
    constructor Create(const AIndex: ISymbolIndex);
    destructor Destroy; override;
    /// <summary>Wert der Konstanten AName; False, wenn sie unbekannt, nicht auswertbar oder mehrdeutig ist.
    /// </summary>
    function TryValue(const AName: string; out AValue: Int64): Boolean;
  end;

  TValueQuery = record
    Value: Int64;
    /// <summary>Eingabe, wie sie gelesen wurde.</summary>
    Text: string;
    /// <summary>Auch Systemfarben mit diesem Standardwert finden.</summary>
    SystemColors: Boolean;
    /// <summary>Liest AText als Wert; AConstants darf nil sein. AError nennt den Grund, wenn nichts erkennbar ist.
    /// </summary>
    class function TryParse(const AText: string; AConstants: TValueConstants; out AQuery: TValueQuery;
      out AError: string): Boolean; static;
  end;

  TValueHit = record
    Range: TTextRange;
    Text: string;
    Form: TValueForm;
    /// <summary>Name der Konstanten bei Form = Constant.</summary>
    Constant: string;
  end;

  TValueSearch = class
  public
    /// <summary>Fundstellen des Werts AQuery in AText nach Position; AConstants darf nil sein.</summary>
    class function Find(const AText: string; const AQuery: TValueQuery;
      AConstants: TValueConstants): TArray<TValueHit>; static;
    /// <summary>Gleich, auch als 32-Bit-Wert ($FFFFFFFF = -1)?</summary>
    class function SameValue(A, B: Int64): Boolean; static;
    /// <summary>decimal, hex, binary, octal, char, expression, rgb, named color, system color, constant &lt;Name&gt;.
    /// </summary>
    class function FormName(const AHit: TValueHit): string; static;
    /// <summary>„15790320 ($F0F0F0)“; negative 32-Bit-Werte hexadezimal mit 8 Stellen („-5 ($FFFFFFFB)“).
    /// </summary>
    class function Display(AValue: Int64): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Colors,
  Atlas.Common.Semantics.OrdinalConstants,
  Atlas.Common.Localization.Texts;

type
  TValueText = (Empty, NoValue);

const
  cTexts: array[TValueText] of TAtlasText = (
    (De: 'Kein Wert angegeben'; En: 'No value given'),
    (De: 'Kein Wert erkennbar in "%s": Zahl, #Zeichen, RGB(r, g, b), Farbname, Konstante oder konstanter Ausdruck';
     En: 'No value recognizable in "%s": number, #char, RGB(r, g, b), color name, constant or constant expression'));

  cFormNames: array[TValueForm] of string = ('decimal', 'hex', 'binary', 'octal', 'char', 'expression', 'rgb',
    'named color', 'system color', 'constant');
  /// <summary>Tiefe der Konstanten, die sich gegenseitig nennen (A = B + 1).</summary>
  cMaxDepth = 16;
  cLow32 = -2147483648;
  cHigh32 = 4294967295;
  cOperatorWords: array[0..7] of string = ('div', 'mod', 'shl', 'shr', 'and', 'or', 'xor', 'not');

{ TValueConstants }

constructor TValueConstants.Create(const AIndex: ISymbolIndex);
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mKey: string;
  mList: TArray<string>;
begin
  inherited Create;
  FSignatures := TDictionary<string, TArray<string>>.Create;
  FValues := TDictionary<string, Int64>.Create;
  FUnknown := TDictionary<string, Boolean>.Create;
  if AIndex = nil then
  begin
    Exit;
  end;
  for mUnit in AIndex.Units do
  begin
    for mSymbol in mUnit.Symbols do
    begin
      if (mSymbol.Kind = TIndexSymbolKind.Constant) and not mSymbol.Unavailable then
      begin
        mKey := LowerCase(mSymbol.Name);
        if not FSignatures.TryGetValue(mKey, mList) then
        begin
          mList := nil;
        end;
        FSignatures.AddOrSetValue(mKey, mList + [mSymbol.Signature]);
      end;
    end;
  end;
end;

destructor TValueConstants.Destroy;
begin
  FUnknown.Free;
  FValues.Free;
  FSignatures.Free;
  inherited;
end;

/// <summary>Erstes = auf Klammerebene 0; -1 ohne.</summary>
function EqualsAt(const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].IsSymbol('(') or ATokens[mIndex].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsSymbol(')') or ATokens[mIndex].IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and ATokens[mIndex].IsSymbol('=') then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TValueConstants.Evaluate(const ASignature: string; out AValue: Int64): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mEquals, mLast: Integer;
  mSelf: TValueConstants;
begin
  // "cMinute = 60 * cSekunde" bzw. "cX: Integer = 5"; gekürzte Signaturen (…) sind nicht sicher.
  Result := False;
  AValue := 0;
  if ASignature.EndsWith('…') then
  begin
    Exit;
  end;
  mTokens := TPascalLexer.Tokenize(ASignature);
  mEquals := EqualsAt(mTokens);
  mLast := High(mTokens);
  if (mLast >= 0) and mTokens[mLast].IsSymbol(';') then
  begin
    Dec(mLast);
  end;
  if (mEquals < 0) or (mEquals >= mLast) then
  begin
    Exit;
  end;
  mSelf := Self;
  Result := TOrdinalConstants.Evaluate(mTokens, mEquals + 1, mLast,
    function(const ANames: TArray<string>; ATokenIndex: Integer; out AName: Int64): Boolean
    begin
      Result := (Length(ANames) > 0) and mSelf.TryValue(ANames[High(ANames)], AName);
    end, AValue);
end;

function TValueConstants.TryValue(const AName: string; out AValue: Int64): Boolean;
var
  mKey, mSignature: string;
  mSignatures: TArray<string>;
  mValue: Int64;
  mFirst: Boolean;
begin
  mKey := LowerCase(AName);
  if FValues.TryGetValue(mKey, AValue) then
  begin
    Exit(True);
  end;
  AValue := 0;
  if FUnknown.ContainsKey(mKey) or not FSignatures.TryGetValue(mKey, mSignatures) or (FDepth >= cMaxDepth) then
  begin
    Exit(False);
  end;
  Inc(FDepth);
  try
    Result := True;
    mFirst := True;
    for mSignature in mSignatures do
    begin
      // Alle Deklarationen dieses Namens müssen denselben Wert haben.
      if not Evaluate(mSignature, mValue) or (not mFirst and (mValue <> AValue)) then
      begin
        Result := False;
        Break;
      end;
      AValue := mValue;
      mFirst := False;
    end;
  finally
    Dec(FDepth);
  end;
  if Result then
  begin
    FValues.AddOrSetValue(mKey, AValue);
  end
  else if FDepth = 0 then
  begin
    FUnknown.AddOrSetValue(mKey, True);
  end;
end;

{ TValueQuery }

/// <summary>Lookup der Konstanten für TOrdinalConstants; nil ohne AConstants.</summary>
function ConstantLookup(AConstants: TValueConstants): TOrdinalNameLookup;
begin
  Result := nil;
  if AConstants <> nil then
  begin
    Result :=
      function(const ANames: TArray<string>; ATokenIndex: Integer; out AValue: Int64): Boolean
      begin
        Result := (Length(ANames) > 0) and AConstants.TryValue(ANames[High(ANames)], AValue);
      end;
  end;
end;

/// <summary>Farbe als ganze Eingabe (RGB(…), benannte oder Systemfarbe) als TColor-Wert.</summary>
function TryColorText(const AText: string; out AValue: Int64): Boolean;
var
  mMatches: TArray<TColorMatch>;
begin
  mMatches := TSourceColors.Find(AText);
  Result := (Length(mMatches) = 1) and (mMatches[0].Format <> TColorFormat.Hex) and
    (mMatches[0].Text = AText);
  if Result then
  begin
    AValue := mMatches[0].Color.ToTColor;
  end;
end;

class function TValueQuery.TryParse(const AText: string; AConstants: TValueConstants; out AQuery: TValueQuery;
  out AError: string): Boolean;
var
  mText: string;
begin
  AQuery := Default(TValueQuery);
  AError := '';
  mText := AText.Trim;
  AQuery.Text := mText;
  if mText = '' then
  begin
    AError := cTexts[TValueText.Empty].Text;
    Exit(False);
  end;
  if StartsText('0x', mText) then
  begin
    mText := '$' + Copy(mText, 3, MaxInt);
  end;
  Result := TryColorText(mText, AQuery.Value) or
    TOrdinalConstants.Evaluate(mText, ConstantLookup(AConstants), AQuery.Value);
  if not Result then
  begin
    AError := cTexts[TValueText.NoValue].Fmt([AText.Trim]);
  end;
end;

{ Fundstellen }

type
  /// <summary>Durchlauf über die Token einer Datei; Sig enthält die Stellen der Token ohne Kommentare und
  /// Direktiven.</summary>
  TValueScan = record
    Text: string;
    Tokens: TArray<TPascalToken>;
    Sig: TArray<Integer>;
    Query: TValueQuery;
    Constants: TValueConstants;
    Lookup: TOrdinalNameLookup;
    Hits: TList<TValueHit>;
    function Token(APosition: Integer): TPascalToken;
    function IsOperator(APosition: Integer): Boolean;
    function IsOperand(APosition: Integer; out AValue: Int64): Boolean;
    function IsRunToken(APosition: Integer): Boolean;
    function IsDeclarationName(APosition: Integer): Boolean;
    function SourceText(AFirst, ALast: Integer): string;
    procedure Add(AFirst, ALast: Integer; AForm: TValueForm; const AConstant: string = '');
    procedure AddOperand(APosition: Integer);
    function TryExpression(AFirst, ALast: Integer): Boolean;
    procedure Run(AFirst, ALast: Integer);
    procedure Scan;
    procedure AddColors;
  end;

function TValueScan.Token(APosition: Integer): TPascalToken;
begin
  Result := Tokens[Sig[APosition]];
end;

function TValueScan.IsOperator(APosition: Integer): Boolean;
var
  mToken: TPascalToken;
begin
  mToken := Token(APosition);
  Result := ((mToken.Kind = TPascalTokenKind.Symbol) and MatchStr(mToken.Text, ['+', '-', '*'])) or
    ((mToken.Kind = TPascalTokenKind.Keyword) and MatchText(mToken.Text, cOperatorWords));
end;

function TValueScan.IsOperand(APosition: Integer; out AValue: Int64): Boolean;
var
  mToken: TPascalToken;
begin
  mToken := Token(APosition);
  case mToken.Kind of
    TPascalTokenKind.Number, TPascalTokenKind.CharLiteral:
      Result := TOrdinalConstants.Evaluate(Tokens, Sig[APosition], Sig[APosition], nil, AValue);
    TPascalTokenKind.Identifier:
      Result := (Constants <> nil) and Constants.TryValue(mToken.Text, AValue);
  else
    Result := False;
  end;
end;

function TValueScan.IsRunToken(APosition: Integer): Boolean;
var
  mValue: Int64;
begin
  Result := IsOperator(APosition) or Token(APosition).IsSymbol('(') or Token(APosition).IsSymbol(')') or
    IsOperand(APosition, mValue);
end;

function TValueScan.IsDeclarationName(APosition: Integer): Boolean;
var
  mBefore: TPascalToken;
begin
  // cPanel = …; bzw. cX: Integer = …; im const-Abschnitt.
  Result := (APosition < High(Sig)) and (Token(APosition + 1).IsSymbol('=') or Token(APosition + 1).IsSymbol(':'));
  if Result and (APosition > 0) then
  begin
    mBefore := Token(APosition - 1);
    Result := mBefore.IsSymbol(';') or mBefore.IsKeyword('const');
  end;
end;

function TValueScan.SourceText(AFirst, ALast: Integer): string;
begin
  Result := Copy(Text, Token(AFirst).Offset + 1, Token(ALast).Offset + Length(Token(ALast).Text) -
    Token(AFirst).Offset);
end;

procedure TValueScan.Add(AFirst, ALast: Integer; AForm: TValueForm; const AConstant: string);
var
  mHit: TValueHit;
begin
  mHit.Range := TTextRange.Create(Token(AFirst).StartPos, Token(ALast).EndPos);
  mHit.Text := SourceText(AFirst, ALast);
  mHit.Form := AForm;
  mHit.Constant := AConstant;
  Hits.Add(mHit);
end;

/// <summary>Schreibweise eines Zahl-Tokens nach seinem Präfix.</summary>
function NumberForm(const AText: string): TValueForm;
begin
  if AText.StartsWith('$') then
  begin
    Result := TValueForm.Hex;
  end
  else if AText.StartsWith('%') then
  begin
    Result := TValueForm.Binary;
  end
  else if AText.StartsWith('&') then
  begin
    Result := TValueForm.Octal;
  end
  else
  begin
    Result := TValueForm.Decimal;
  end;
end;

procedure TValueScan.AddOperand(APosition: Integer);
var
  mValue: Int64;
  mToken: TPascalToken;
begin
  if not IsOperand(APosition, mValue) or not TValueSearch.SameValue(mValue, Query.Value) then
  begin
    Exit;
  end;
  mToken := Token(APosition);
  case mToken.Kind of
    TPascalTokenKind.Number:
      Add(APosition, APosition, NumberForm(mToken.Text));
    TPascalTokenKind.CharLiteral:
      Add(APosition, APosition, TValueForm.Char);
  else
    if not IsDeclarationName(APosition) then
    begin
      Add(APosition, APosition, TValueForm.Constant, mToken.Text);
    end;
  end;
end;

/// <summary>Klammern in AFirst..ALast ausgeglichen und nie unter null?</summary>
function Balanced(const AScan: TValueScan; AFirst, ALast: Integer): Boolean;
var
  mPosition, mDepth: Integer;
begin
  mDepth := 0;
  for mPosition := AFirst to ALast do
  begin
    if AScan.Token(mPosition).IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if AScan.Token(mPosition).IsSymbol(')') then
    begin
      Dec(mDepth);
      if mDepth < 0 then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := mDepth = 0;
end;

/// <summary>Zahl der Operanden in AFirst..ALast.</summary>
function CountOperands(var AScan: TValueScan; AFirst, ALast: Integer): Integer;
var
  mPosition: Integer;
  mValue: Int64;
begin
  Result := 0;
  for mPosition := AFirst to ALast do
  begin
    if AScan.IsOperand(mPosition, mValue) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>(cMinute * 10) ohne die umschließenden Klammern.</summary>
procedure StripParens(const AScan: TValueScan; var AFirst, ALast: Integer);
begin
  while AScan.Token(AFirst).IsSymbol('(') and AScan.Token(ALast).IsSymbol(')') and
    Balanced(AScan, AFirst + 1, ALast - 1) do
  begin
    Inc(AFirst);
    Dec(ALast);
  end;
end;

function TValueScan.TryExpression(AFirst, ALast: Integer): Boolean;
var
  mOperands: Integer;
  mValue: Int64;
begin
  Result := False;
  mOperands := CountOperands(Self, AFirst, ALast);
  if (mOperands = 0) or not Balanced(Self, AFirst, ALast) or
    not TOrdinalConstants.Evaluate(Tokens, Sig[AFirst], Sig[ALast], Lookup, mValue) or
    not TValueSearch.SameValue(mValue, Query.Value) then
  begin
    Exit;
  end;
  StripParens(Self, AFirst, ALast);
  if (mOperands = 1) and (AFirst < ALast) and Token(AFirst).IsSymbol('-') and
    (Token(ALast).Kind = TPascalTokenKind.Number) and (ALast = AFirst + 1) then
  begin
    // -5: die Zahl mit Vorzeichen in ihrer Schreibweise.
    Add(AFirst, ALast, NumberForm(Token(ALast).Text));
  end
  else if mOperands = 1 then
  begin
    Exit;
  end
  else
  begin
    Add(AFirst, ALast, TValueForm.Expression);
  end;
  Result := True;
end;

/// <summary>Ist das Token vor APosition ein Operand (Name, Zahl, schließende Klammer), sodass + und - dort
/// zweistellig sind?</summary>
function FollowsOperand(const AScan: TValueScan; APosition: Integer): Boolean;
var
  mBefore: TPascalToken;
begin
  Result := False;
  if APosition > 0 then
  begin
    mBefore := AScan.Token(APosition - 1);
    Result := (mBefore.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Number, TPascalTokenKind.CharLiteral,
      TPascalTokenKind.StringLiteral]) or mBefore.IsSymbol(')') or mBefore.IsSymbol(']');
  end;
end;

procedure TValueScan.Run(AFirst, ALast: Integer);
var
  mPosition: Integer;
begin
  // Operatoren und Klammern am Rand gehören nicht zum Ausdruck; ein + oder - hinter einem Operanden außerhalb
  // ist zweistellig (X - 5).
  while (AFirst <= ALast) and (Token(AFirst).IsSymbol(')') or (IsOperator(AFirst) and
    not (Token(AFirst).IsSymbol('-') or Token(AFirst).IsKeyword('not')) or
    (Token(AFirst).IsSymbol('-') and FollowsOperand(Self, AFirst)))) do
  begin
    Inc(AFirst);
  end;
  while (ALast >= AFirst) and (IsOperator(ALast) or Token(ALast).IsSymbol('(')) do
  begin
    Dec(ALast);
  end;
  if (AFirst > ALast) or TryExpression(AFirst, ALast) then
  begin
    Exit;
  end;
  for mPosition := AFirst to ALast do
  begin
    AddOperand(mPosition);
  end;
end;

procedure TValueScan.Scan;
var
  mIndex, mFirst, mPosition: Integer;
begin
  Sig := nil;
  for mIndex := 0 to High(Tokens) do
  begin
    if not (Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      Sig := Sig + [mIndex];
    end;
  end;
  mPosition := 0;
  while mPosition <= High(Sig) do
  begin
    if not IsRunToken(mPosition) then
    begin
      Inc(mPosition);
      Continue;
    end;
    mFirst := mPosition;
    while (mPosition <= High(Sig)) and IsRunToken(mPosition) do
    begin
      Inc(mPosition);
    end;
    Run(mFirst, mPosition - 1);
  end;
end;

procedure TValueScan.AddColors;
var
  mMatch: TColorMatch;
  mHit: TValueHit;
const
  cForms: array[TColorFormat] of TValueForm = (TValueForm.Hex, TValueForm.Rgb, TValueForm.NamedColor,
    TValueForm.SystemColor);
begin
  for mMatch in TSourceColors.Find(Text) do
  begin
    // Hex zählt schon als Zahl; Systemfarben nur auf Wunsch.
    if (mMatch.Format = TColorFormat.Hex) or ((mMatch.Format = TColorFormat.SystemColor) and
      not Query.SystemColors) or not TValueSearch.SameValue(mMatch.Color.ToTColor, Query.Value) then
    begin
      Continue;
    end;
    mHit.Range := mMatch.Range;
    mHit.Text := mMatch.Text;
    mHit.Form := cForms[mMatch.Format];
    mHit.Constant := '';
    Hits.Add(mHit);
  end;
end;

function CompareHits(const A, B: TValueHit): Integer;
begin
  Result := A.Range.StartPos.Line - B.Range.StartPos.Line;
  if Result = 0 then
  begin
    Result := A.Range.StartPos.Character - B.Range.StartPos.Character;
  end;
  if Result = 0 then
  begin
    Result := Ord(A.Form) - Ord(B.Form);
  end;
end;

class function TValueSearch.Find(const AText: string; const AQuery: TValueQuery;
  AConstants: TValueConstants): TArray<TValueHit>;
var
  mScan: TValueScan;
  mIndex: Integer;
begin
  mScan := Default(TValueScan);
  mScan.Text := AText;
  mScan.Tokens := TPascalLexer.Tokenize(AText);
  mScan.Query := AQuery;
  mScan.Constants := AConstants;
  mScan.Lookup := ConstantLookup(AConstants);
  mScan.Hits := TList<TValueHit>.Create;
  try
    mScan.Scan;
    mScan.AddColors;
    mScan.Hits.Sort(TComparer<TValueHit>.Construct(CompareHits));
    // Dieselbe Stelle nur einmal (eine Konstante, die zugleich als Farbe erkannt wird).
    Result := nil;
    for mIndex := 0 to mScan.Hits.Count - 1 do
    begin
      if (Length(Result) = 0) or (Result[High(Result)].Range.StartPos.Line <> mScan.Hits[mIndex].Range.StartPos.Line) or
        (Result[High(Result)].Range.StartPos.Character <> mScan.Hits[mIndex].Range.StartPos.Character) then
      begin
        Result := Result + [mScan.Hits[mIndex]];
      end;
    end;
  finally
    mScan.Hits.Free;
  end;
end;

class function TValueSearch.SameValue(A, B: Int64): Boolean;
begin
  Result := (A = B) or ((A >= cLow32) and (A <= cHigh32) and (B >= cLow32) and (B <= cHigh32) and
    ((A and cHigh32) = (B and cHigh32)));
end;

class function TValueSearch.FormName(const AHit: TValueHit): string;
begin
  Result := cFormNames[AHit.Form];
  if AHit.Form = TValueForm.Constant then
  begin
    Result := Result + ' ' + AHit.Constant;
  end;
end;

class function TValueSearch.Display(AValue: Int64): string;
begin
  if (AValue < 0) and (AValue >= cLow32) then
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue and cHigh32, 8)]);
  end
  else
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue, 1)]);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.ValueSearch', cTexts);

end.
