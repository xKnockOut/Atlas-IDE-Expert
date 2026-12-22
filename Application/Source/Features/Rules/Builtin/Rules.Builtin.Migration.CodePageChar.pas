/// <summary>Regel codepage-char-constant: Zeichenkonstanten über 127, deren Wert von der Codepage abhängt.</summary>
/// <remarks>
/// Regel codepage-char-constant (#4192, Gruppe „Migration“). Ohne {$HIGHCHARUNICODE ON} liest dcc eine
/// Zeichenkonstante mit zwei Hexziffern (#$E4) oder dezimal (#228) als AnsiChar und wandelt sie erst bei Bedarf
/// über die ANSI-Codepage des übersetzenden Rechners in ein WideChar um. Unter Codepage 1252 ergibt #$E4 das ä,
/// unter 936 oder 1251 ein anderes Zeichen oder dasselbe für mehrere Konstanten: W1063 und in einem case
/// E2030 „Duplicate case label“. Vierstellig geschrieben (#$00E4) ist die Konstante ein WideChar, überall gleich.
///
/// Gemeldet wird jede solche Konstante von 128 bis 255 im Code, auch zwischen Strings ('zur'#$FC'ck'). Still:
///   - in Strings, Kommentaren und inaktiven Zweigen, mit {$HIGHCHARUNICODE ON} in der Datei und vor Delphi 2009,
///   - an Bereichsgrenzen (#$80..#$FF) und in Ord(…), Byte(…) und anderen Ganzzahlumwandlungen,
///   - wo ein AnsiChar gemeint ist und die Konstante deshalb nicht von der Codepage abhängt: in Mengen
///     (C in [#$E4], CharInSet), in einem Index, in AnsiChar(…), AnsiString(…) und RawByteString(…), in einer
///     Anweisung oder Deklaration, die einen Ansi-Typ nennt (AnsiChar, AnsiString, RawByteString, ShortString,
///     PAnsiChar, TSysCharSet), und wo Ziel der Zuweisung, case-Selektor oder Vergleichspartner sicher einen
///     Ansi-Typ hat. UTF8String zählt nicht dazu: dcc wandelt die Konstante dort über die Codepage nach UTF-8.
/// Korrektur: die vierstellige Form mit dem Zeichen der Codepage 1252, der Bedeutung auf deutschen und
/// westeuropäischen Rechnern (#$E4 → #$00E4, #$80 → #$20AC). Sicher (auch für --fix) nur, wenn Ziel, Selektor
/// oder Vergleichspartner sicher string, Char oder WideChar ist; sonst Konfidenz mittel und ohne Sammelkorrektur,
/// weil ein unerkannter AnsiChar-Parameter durch die vierstellige Form erst von der Codepage abhinge. Schaltet
/// eine Include-Datei {$HIGHCHARUNICODE ON} ein, sieht die Regel das nicht.
/// </remarks>
unit Rules.Builtin.Migration.CodePageChar;

interface

uses
  Rules.Contract;

const
  cCodePageCharConstantRuleId = 'codepage-char-constant';

type
  TCodePageCharConstantRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Hängt die Zeichenkonstante AText (#$E4, #228) von der Codepage ab? AValue ist dann ihr Wert
    /// (128 bis 255). Vierstellige Hexform, Werte unter 128 und Ziffern mit _ zählen nicht.</summary>
    class function CodePageValue(const AText: string; out AValue: Integer): Boolean; static;
    /// <summary>Vierstellige Form von AValue (128 bis 255) mit dem Zeichen der Codepage 1252, z. B. #$00E4,
    /// #$20AC für $80.</summary>
    class function Replacement(AValue: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.TypedScope,
  Rules.Builtin.Migration.Shared,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TCodePageCharText = (Title, Depends, Write);

const
  cTexts: array[TCodePageCharText] of TAtlasText = (
    (De: 'Zeichenkonstante hängt von der Codepage ab'; En: 'Character constant depends on the code page'),
    (De: 'Die Zeichenkonstante %s hängt von der Codepage des Rechners ab, auf dem übersetzt wird: dcc liest sie ' +
     'als AnsiChar (unter Codepage 1252 %s, unter anderen ein anderes Zeichen; W1063, doppelte case-Marken ' +
     'E2030).';
     En: 'The character constant %s depends on the code page of the machine that compiles it: dcc reads it as ' +
     'AnsiChar (%s under code page 1252, another character under others; W1063, duplicate case labels E2030).'),
    (De: '%s schreiben'; En: 'Write %s'));

  /// <summary>Zeichen der Codepage 1252 für $80 bis $9F; ab $A0 gleicht sie Latin-1.</summary>
  cCp1252High: array[$80..$9F] of Word = ($20AC, $0081, $201A, $0192, $201E, $2026, $2020, $2021, $02C6, $2030,
    $0160, $2039, $0152, $008D, $017D, $008F, $0090, $2018, $2019, $201C, $201D, $2022, $2013, $2014, $02DC,
    $2122, $0161, $203A, $0153, $009D, $017E, $0178);

  /// <summary>Ansi-Typen und Umwandlungen: Wo einer davon in der Anweisung steht, ist ein AnsiChar gemeint.
  /// </summary>
  cAnsiNames: array[0..7] of string = ('AnsiChar', 'AnsiString', 'RawByteString', 'ShortString', 'PAnsiChar',
    'TSysCharSet', 'CharInSet', 'UTF8Char');

  /// <summary>Typen, bei denen die Konstante sicher ein WideChar wird.</summary>
  cUnicodeNames: array[0..6] of string = ('string', 'Char', 'WideChar', 'UnicodeString', 'WideString', 'PChar',
    'PWideChar');

  /// <summary>Umwandlungen in Ganzzahlen: Ord(#$80) ist überall 128.</summary>
  cOrdinalNames: array[0..12] of string = ('Ord', 'Byte', 'Word', 'Integer', 'Cardinal', 'ShortInt', 'SmallInt',
    'LongInt', 'LongWord', 'NativeInt', 'NativeUInt', 'UInt8', 'Int8');

  /// <summary>Vergleichsoperatoren, deren anderer Teil den Typ der Konstante bestimmt.</summary>
  cComparisons: array[0..5] of string = ('=', '<>', '<', '>', '<=', '>=');

  /// <summary>Schlüsselwörter, vor denen eine Anweisung oder Deklaration beginnt.</summary>
  cStatementStarts: array[0..12] of string = ('begin', 'then', 'else', 'do', 'of', 'repeat', 'try', 'except',
    'finally', 'const', 'var', 'type', 'until');

  /// <summary>So weit sucht die Regel vor einer Konstante nach dem Anfang der Anweisung (große Tabellen).</summary>
  cMaxLookBack = 400;

{$SCOPEDENUMS OFF}

/// <summary>Nennt die Typangabe ATypeName (AnsiChar, array[0..1] of AnsiChar, string[20] …) einen Ansi-Typ?
/// </summary>
function NamesAnsiType(const ATypeName: string): Boolean;
var
  mWord: string;
begin
  Result := ContainsText(StringReplace(ATypeName, ' ', '', [rfReplaceAll]), 'string[');
  for mWord in ATypeName.Split([' ', '[', ']', '(', ')', ',', ';', '.', '^']) do
  begin
    Result := Result or MatchText(mWord, cAnsiNames);
  end;
end;

/// <summary>Schaltet die Direktive AText {$HIGHCHARUNICODE …} um? AOn ist dann der neue Zustand.</summary>
function HighCharSwitch(const AText: string; out AOn: Boolean): Boolean;
var
  mText: string;
begin
  Result := TPascalLexer.DirectiveName(AText) = 'HIGHCHARUNICODE';
  mText := UpperCase(AText);
  AOn := Result and ContainsStr(mText, ' ON');
end;

type
  /// <summary>Ein Durchlauf der Regel über eine Datei.</summary>
  TCodePageCharCheck = class
  private
    FContext: TRuleContext;
    FTokens: TArray<TPascalToken>;
    FMigration: TMigrationScope;
    FScope: TTypedScope;
    /// <summary>Vorheriges Token vor AIndex, das kein Kommentar und keine Direktive ist; -1 ohne.</summary>
    function Previous(AIndex: Integer): Integer;
    /// <summary>Nächstes Token nach AIndex, das kein Kommentar und keine Direktive ist; -1 ohne.</summary>
    function Next(AIndex: Integer): Integer;
    /// <summary>Sucht vor dem Token AIndex bis zum Anfang der Anweisung einen Ansi-Typ, eine offene Menge oder
    /// Indexklammer und eine offene Umwandlung in AnsiChar oder eine Zahl.</summary>
    function AnsiBefore(AIndex: Integer): Boolean;
    /// <summary>Zählt Klammern am Token AIndex beim Rückwärtslesen; True bei einer offenen Menge, einem offenen
    /// Index oder einer offenen Umwandlung in eine Zahl.</summary>
    function OpensAnsi(AIndex: Integer; var AParens, ABrackets: Integer): Boolean;
    /// <summary>Typ von ANode, wenn er sicher bekannt ist; sonst ''.</summary>
    function TypeOf(ANode: TSyntaxNode): string;
    /// <summary>Typ, den die Konstante am Token AIndex annimmt: Ziel der Zuweisung, case-Selektor oder
    /// Vergleichspartner; '' unbekannt.</summary>
    function TargetType(AIndex: Integer): string;
    /// <summary>Steht das Token AIndex dort, wo ein AnsiChar oder eine Zahl gemeint ist (Bereich, Ord, Menge,
    /// Umwandlung, Ansi-Typ)?</summary>
    function Silent(AIndex: Integer): Boolean;
    /// <summary>Meldet die Konstante AToken mit dem Wert AValue; ASafe: Ziel sicher string, Char oder WideChar.
    /// </summary>
    procedure Report(const AReport: IRuleReport; const AToken: TPascalToken; AValue: Integer; ASafe: Boolean);
  public
    constructor Create(const AContext: TRuleContext);
    destructor Destroy; override;
    procedure Run(const AReport: IRuleReport);
  end;

constructor TCodePageCharCheck.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
  FTokens := AContext.Tree.Tokens;
  FMigration := TMigrationScope.Create(AContext);
  FScope := TTypedScope.Create(AContext);
end;

destructor TCodePageCharCheck.Destroy;
begin
  FScope.Free;
  FMigration.Free;
  inherited Destroy;
end;

function TCodePageCharCheck.Previous(AIndex: Integer): Integer;
begin
  Result := AIndex - 1;
  while (Result >= 0) and (FTokens[Result].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Dec(Result);
  end;
end;

function TCodePageCharCheck.Next(AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result <= High(FTokens)) and (FTokens[Result].Kind in [TPascalTokenKind.Comment,
    TPascalTokenKind.Directive]) do
  begin
    Inc(Result);
  end;
  if Result > High(FTokens) then
  begin
    Result := -1;
  end;
end;

function TCodePageCharCheck.TypeOf(ANode: TSyntaxNode): string;
var
  mSymbol, mType: TResolvedSymbol;
  mNode: TSyntaxNode;
begin
  Result := '';
  mNode := TSyntaxNodes.Unparen(ANode);
  if (mNode.Kind = TSyntaxKind.Dereference) and (mNode.ChildCount > 0) then
  begin
    // P^ mit P: PAnsiChar ist ein AnsiChar, mit PChar ein Char.
    Result := TypeOf(mNode[0]);
    if (Length(Result) > 1) and SameText(Result[1], 'P') then
    begin
      Result := Copy(Result, 2, MaxInt);
    end;
    Exit;
  end;
  if FScope.SureType(mNode, mSymbol, mType) and (mType.Builtin or SameText(mType.UnitName, 'System')) then
  begin
    Result := mType.Name;
  end
  else if not TMigrationTypes.DeclaredTypeName(FScope, FContext, mNode, Result) then
  begin
    Result := '';
  end;
end;

function TCodePageCharCheck.TargetType(AIndex: Integer): string;
var
  mNode, mChild: TSyntaxNode;
begin
  Result := '';
  mChild := nil;
  mNode := FContext.Tree.InnermostAt(FTokens[AIndex].Offset);
  while (mNode <> nil) and not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.RoutineDecl]) do
  begin
    if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 1) and (mChild <> mNode[0]) then
    begin
      Exit(TypeOf(mNode[0]));
    end;
    if (mNode.Kind = TSyntaxKind.CaseStatement) and (mNode.ChildCount > 0) and (mChild <> mNode[0]) then
    begin
      Exit(TypeOf(mNode[0]));
    end;
    if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.ChildCount = 2) and MatchStr(mNode.Name, cComparisons) then
    begin
      if mChild = mNode[0] then
      begin
        Exit(TypeOf(mNode[1]));
      end;
      Exit(TypeOf(mNode[0]));
    end;
    mChild := mNode;
    mNode := mNode.Parent;
  end;
end;

function TCodePageCharCheck.OpensAnsi(AIndex: Integer; var AParens, ABrackets: Integer): Boolean;
var
  mToken: TPascalToken;
  mBefore: Integer;
begin
  Result := False;
  mToken := FTokens[AIndex];
  mBefore := Previous(AIndex);
  if mToken.IsSymbol(')') then
  begin
    Inc(AParens);
  end
  else if mToken.IsSymbol(']') then
  begin
    Inc(ABrackets);
  end
  else if mToken.IsSymbol('[') and (ABrackets > 0) then
  begin
    Dec(ABrackets);
  end
  else if mToken.IsSymbol('(') and (AParens > 0) then
  begin
    Dec(AParens);
  end
  else if mBefore >= 0 then
  begin
    // Offenes [ nach in, einem Namen oder einer Klammer: Menge bzw. Index; ein Array-Literal ([#$E4]) nicht.
    // Offenes ( nach Ord, Byte …: Zahl.
    Result := (mToken.IsSymbol('[') and (FTokens[mBefore].IsKeyword('in') or FTokens[mBefore].IsSymbol(']') or
      FTokens[mBefore].IsSymbol(')') or (FTokens[mBefore].Kind = TPascalTokenKind.Identifier))) or
      (mToken.IsSymbol('(') and MatchText(FTokens[mBefore].Text, cOrdinalNames));
  end;
end;

function TCodePageCharCheck.AnsiBefore(AIndex: Integer): Boolean;
var
  mIndex, mParens, mBrackets, mSteps: Integer;
  mToken: TPascalToken;
begin
  Result := False;
  mParens := 0;
  mBrackets := 0;
  mSteps := 0;
  mIndex := Previous(AIndex);
  while (mIndex >= 0) and (mSteps < cMaxLookBack) and not Result do
  begin
    Inc(mSteps);
    mToken := FTokens[mIndex];
    if mToken.IsSymbol(';') or ((mToken.Kind = TPascalTokenKind.Keyword) and
      MatchText(mToken.Text, cStatementStarts)) then
    begin
      Break;
    end;
    Result := ((mToken.Kind = TPascalTokenKind.Identifier) and MatchText(mToken.Text, cAnsiNames)) or
      OpensAnsi(mIndex, mParens, mBrackets);
    mIndex := Previous(mIndex);
  end;
end;

function TCodePageCharCheck.Silent(AIndex: Integer): Boolean;
var
  mBefore, mAfter: Integer;
begin
  mBefore := Previous(AIndex);
  mAfter := Next(AIndex);
  Result := ((mBefore >= 0) and FTokens[mBefore].IsSymbol('..')) or
    ((mAfter >= 0) and FTokens[mAfter].IsSymbol('..')) or AnsiBefore(AIndex) or NamesAnsiType(TargetType(AIndex));
end;

procedure TCodePageCharCheck.Run(const AReport: IRuleReport);
var
  mIndex, mValue: Integer;
  mHighChar, mOn: Boolean;
  mToken: TPascalToken;
begin
  mHighChar := False;
  for mIndex := 0 to High(FTokens) do
  begin
    mToken := FTokens[mIndex];
    if FMigration.Inactive(mToken.StartPos) then
    begin
      Continue;
    end;
    if (mToken.Kind = TPascalTokenKind.Directive) and HighCharSwitch(mToken.Text, mOn) then
    begin
      mHighChar := mOn;
    end
    else if (mToken.Kind = TPascalTokenKind.CharLiteral) and not mHighChar and
      TCodePageCharConstantRule.CodePageValue(mToken.Text, mValue) and not Silent(mIndex) then
    begin
      Report(AReport, mToken, mValue, MatchText(TargetType(mIndex), cUnicodeNames));
    end;
  end;
end;

procedure TCodePageCharCheck.Report(const AReport: IRuleReport; const AToken: TPascalToken; AValue: Integer;
  ASafe: Boolean);
var
  mNew: string;
  mRange: TTextRange;
  mConfidence: TRuleConfidence;
begin
  mNew := TCodePageCharConstantRule.Replacement(AValue);
  mRange := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  mConfidence := TRuleConfidence.Medium;
  if ASafe then
  begin
    mConfidence := TRuleConfidence.High;
  end;
  AReport.Add(mRange, cTexts[TCodePageCharText.Depends].Fmt([AToken.Text, mNew]), mConfidence,
    [TRuleFix.Create(cTexts[TCodePageCharText.Write].Fmt([mNew]), [TTextEdit.Create(mRange, mNew)], ASafe)]);
end;

{ TCodePageCharConstantRule }

function TCodePageCharConstantRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCodePageCharConstantRuleId, TRuleSeverity.Warning,
    cTexts[TCodePageCharText.Title].Text);
end;

procedure TCodePageCharConstantRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TCodePageCharCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    not TMigrationTypes.UnicodeAvailable(AContext.DelphiVersion) then
  begin
    Exit;
  end;
  mCheck := TCodePageCharCheck.Create(AContext);
  try
    mCheck.Run(AReport);
  finally
    mCheck.Free;
  end;
end;

class function TCodePageCharConstantRule.CodePageValue(const AText: string; out AValue: Integer): Boolean;
var
  mDigits: string;
begin
  AValue := 0;
  Result := False;
  if (Length(AText) < 2) or (AText[1] <> '#') or ContainsStr(AText, '_') then
  begin
    Exit;
  end;
  if AText[2] = '$' then
  begin
    mDigits := Copy(AText, 3, MaxInt);
    Result := (Length(mDigits) in [1, 2]) and TryStrToInt('$' + mDigits, AValue);
  end
  else
  begin
    Result := TryStrToInt(Copy(AText, 2, MaxInt), AValue);
  end;
  Result := Result and (AValue >= $80) and (AValue <= $FF);
end;

class function TCodePageCharConstantRule.Replacement(AValue: Integer): string;
var
  mCode: Integer;
begin
  mCode := AValue;
  if (AValue >= Low(cCp1252High)) and (AValue <= High(cCp1252High)) then
  begin
    mCode := cCp1252High[AValue];
  end;
  Result := '#$' + IntToHex(mCode, 4);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Migration.CodePageChar', cTexts);

end.
