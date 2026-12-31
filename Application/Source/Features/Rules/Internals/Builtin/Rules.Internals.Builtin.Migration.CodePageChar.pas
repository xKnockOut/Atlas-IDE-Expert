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
///     (C in [#$E4], CharInSet, eine untypisierte Konstante Name = […], […] für ein Ziel mit Mengentyp, auch über
///     Aliase, Include und Exclude), in einem Index, in AnsiChar(…), AnsiString(…) und RawByteString(…), in einer
///     Anweisung oder Deklaration, die einen Ansi-Typ nennt (AnsiChar, AnsiString, RawByteString, ShortString,
///     PAnsiChar, TSysCharSet), und wo Ziel der Zuweisung, case-Selektor oder Vergleichspartner sicher einen
///     Ansi-Typ hat, auch als Element (S[i] mit S: AnsiString, P[i] und (P + 1)^ mit P: PAnsiChar, array of
///     AnsiChar). UTF8String als Ganzes zählt nicht dazu: dcc wandelt die Konstante dort über die Codepage nach
///     UTF-8; ein Element davon ist ein AnsiChar.
/// Korrektur: die vierstellige Form mit dem Zeichen der Codepage 1252, der Bedeutung auf deutschen und
/// westeuropäischen Rechnern (#$E4 → #$00E4, #$80 → #$20AC). Sicher nur, wenn Ziel, Selektor oder
/// Vergleichspartner sicher string, Char oder WideChar ist; sonst Konfidenz mittel, weil ein unerkannter
/// AnsiChar-Parameter durch die vierstellige Form erst von der Codepage abhinge. Das gilt für jedes Argument eines
/// Aufrufs: Es nimmt den Typ des Parameters an, nicht den des Ziels. Für die Sammelkorrektur --fix ist die Regel
/// nicht freigegeben (safeFix). Schaltet eine Include-Datei {$HIGHCHARUNICODE ON} ein, sieht die Regel das nicht.
/// </remarks>
unit Rules.Internals.Builtin.Migration.CodePageChar;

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
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.TypeKinds,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.TypedScope,
  Rules.Internals.Builtin.Migration.Shared,
  Rules.Internals.Builtin.TypeChecks.Types,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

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

  /// <summary>Rechnungen, die es zwischen Mengen gibt, aber nicht zwischen Arrays; dazu kommen alle Vergleiche.
  /// </summary>
  cSetOperators: array[0..2] of string = ('-', '*', 'in');

  /// <summary>Schlüsselwörter, vor denen eine Anweisung oder Deklaration beginnt.</summary>
  cStatementStarts: array[0..12] of string = ('begin', 'then', 'else', 'do', 'of', 'repeat', 'try', 'except',
    'finally', 'const', 'var', 'type', 'until');

  /// <summary>Typen, deren Element ein AnsiChar ist.</summary>
  cAnsiTexts: array[0..5] of string = ('AnsiString', 'RawByteString', 'UTF8String', 'ShortString', 'PAnsiChar',
    'PUTF8Char');

  /// <summary>Zeiger auf Zeichen, mit denen (P + 1)^ und P[1] rechnen.</summary>
  cCharPointers: array[0..3] of string = ('PAnsiChar', 'PUTF8Char', 'PChar', 'PWideChar');

  /// <summary>So viele Aliase (TKurz = string[8]) verfolgt die Regel höchstens.</summary>
  cMaxAliases = 8;

{$SCOPEDENUMS OFF}

/// <summary>Nennt die Signatur ASignature (Text: string[20], TKurz = string[8]) eine Stringlänge?</summary>
function NamesLength(const ASignature: string): Boolean;
begin
  Result := ContainsText(StringReplace(ASignature, ' ', '', [rfReplaceAll]), 'string[');
end;

/// <summary>Nennt die Typangabe ATypeName (AnsiChar, array[0..1] of AnsiChar, string[20] …) einen Ansi-Typ?
/// </summary>
function NamesAnsiType(const ATypeName: string): Boolean;
var
  mWord: string;
begin
  Result := NamesLength(ATypeName);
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
  TCodePageCharCheck = class(TTypedExpressionRun)
  private
    FTokens: TArray<TPascalToken>;
    FMigration: TMigrationScope;
    /// <summary>Stand vor dem aktuellen Token: Die Anweisung bzw. Deklaration hat schon einen Ansi-Typ genannt.
    /// </summary>
    FNamed: Boolean;
    /// <summary>Offene runde und eckige Klammern seit dem Anfang der Anweisung.</summary>
    FDepth: Integer;
    /// <summary>Tiefe der äußersten offenen Klammer, in der ein AnsiChar oder eine Zahl gemeint ist (Menge, Index,
    /// Umwandlung in eine Zahl); 0 ohne.</summary>
    FAnsiDepth: Integer;
    /// <summary>Zuletzt gefragter Ausdruck in TargetType und sein Typ: Alle Marken eines case fragen denselben Selektor.
    /// </summary>
    FAskedNode: TSyntaxNode;
    FAskedType: string;
    /// <summary>Zuletzt gefragte Klammer […] in IsSet und ihre Antwort: Alle Elemente fragen dieselbe.</summary>
    FAskedBrackets: TSyntaxNode;
    FAskedIsSet: Boolean;
    /// <summary>Führt FNamed, FDepth und FAnsiDepth über das Token AIndex fort; ABefore ist das Code-Token davor (-1
    /// ohne).</summary>
    procedure Track(AIndex, ABefore: Integer);
    /// <summary>Öffnet die Klammer am Token AIndex eine Menge, einen Index oder eine Umwandlung in eine Zahl? ABefore ist
    /// das Code-Token davor (-1 ohne).</summary>
    function OpensAnsi(AIndex, ABefore: Integer): Boolean;
    /// <summary>Ist ASymbol als string[N] deklariert, auch über Aliase?</summary>
    function IsSizedString(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Steht hinter dem Namen an APosition in dieser Datei die Typangabe string[N]?</summary>
    function DeclaresLength(const APosition: TTextPosition): Boolean;
    /// <summary>Typ des Namens, Mitglieds oder Aufrufs ANode, wenn er sicher bekannt ist (ShortString bei string[N]);
    /// sonst ''.</summary>
    function NameType(ANode: TSyntaxNode): string;
    /// <summary>Typ des Elements ANode (X[i]) eines Strings, Zeigers auf Zeichen oder Arrays, wenn er sicher bekannt ist;
    /// sonst ''.</summary>
    function ElementType(ANode: TSyntaxNode): string;
    /// <summary>Typ von ANode, wenn er sicher bekannt ist; sonst ''.</summary>
    function TypeOf(ANode: TSyntaxNode): string;
    /// <summary>Wie TypeOf; fragt denselben Knoten nacheinander nur einmal.</summary>
    function AskedType(ANode: TSyntaxNode): string;
    /// <summary>Typ, den die Konstante am Token AIndex annimmt: Ziel der Zuweisung, case-Selektor (für eine Marke) oder
    /// Vergleichspartner; '' unbekannt, auch bei einem Argument.</summary>
    function TargetType(AIndex: Integer): string;
    /// <summary>Hat die Variable ANode sicher einen Mengentyp, auch über Aliase oder als set of … ohne Namen?</summary>
    function IsSetVariable(ANode: TSyntaxNode): Boolean;
    /// <summary>Nennt die Typangabe AType einer Deklaration einen Mengentyp? AListed: Gefragt ist ein Element aus der
    /// Liste (…) eines Arrays.</summary>
    function NamesSetType(AType: TSyntaxNode; AListed: Boolean): Boolean;
    /// <summary>Ist die Klammer ABrackets ([…]) sicher eine Menge und kein Array-Literal?</summary>
    function IsSet(ABrackets: TSyntaxNode): Boolean;
    /// <summary>Ist die Konstante am Token AIndex Element einer Menge: in […] mit IsSet, in Include oder Exclude?
    /// </summary>
    function IsSetElement(AIndex: Integer): Boolean;
    /// <summary>Steht das Token AIndex an einer Bereichsgrenze (#$80..#$FF)?</summary>
    function AtRange(AIndex, ABefore: Integer): Boolean;
    /// <summary>Prüft die Konstante mit dem Wert AValue am Token AIndex.</summary>
    procedure CheckConstant(AIndex, ABefore, AValue: Integer);
    /// <summary>Meldet die Konstante AToken mit dem Wert AValue; ASafe: Ziel sicher string, Char oder WideChar.
    /// </summary>
    procedure Report(const AToken: TPascalToken; AValue: Integer; ASafe: Boolean);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

constructor TCodePageCharCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FTokens := AContext.Tree.Tokens;
  FMigration := TMigrationScope.Create(AContext);
end;

destructor TCodePageCharCheck.Destroy;
begin
  FMigration.Free;
  inherited Destroy;
end;

function TCodePageCharCheck.DeclaresLength(const APosition: TTextPosition): Boolean;
var
  mIndex, mOpen: Integer;
begin
  // A, B: string[20]
  mIndex := FScope.TokenAtPosition(APosition);
  while (mIndex <= High(FTokens)) and not (FTokens[mIndex].IsSymbol(':') or FTokens[mIndex].IsSymbol(';') or
    FTokens[mIndex].IsSymbol('=')) do
  begin
    Inc(mIndex);
  end;
  mIndex := NextCodeAfter(FTokens, mIndex);
  mOpen := NextCodeAfter(FTokens, mIndex);
  Result := (mOpen <= High(FTokens)) and FTokens[mIndex].IsKeyword('string') and FTokens[mOpen].IsSymbol('[');
end;

function TCodePageCharCheck.IsSizedString(const ASymbol: TResolvedSymbol): Boolean;
var
  mSymbol, mNext: TResolvedSymbol;
  mUnit: TUnitIndex;
  mDepth: Integer;
begin
  mSymbol := ASymbol;
  mDepth := 0;
  Result := False;
  while not Result and (mDepth < cMaxAliases) do
  begin
    Inc(mDepth);
    // Lokale Variablen tragen keine Signatur; ihre Länge steht nur im Text.
    Result := NamesLength(mSymbol.Signature) or ((mSymbol.Kind = TResolvedKind.Local) and
      DeclaresLength(mSymbol.SelectionRange.StartPos));
    if Result or (mSymbol.TypeName = '') or SameText(mSymbol.TypeName, 'string') or
      not FScope.Resolver.DeclaringUnit(mSymbol, mUnit) or
      not FScope.Resolver.ResolveTypeTextFrom(mUnit, mSymbol.TypeName, mNext) then
    begin
      Break;
    end;
    mSymbol := mNext;
  end;
end;

function TCodePageCharCheck.NameType(ANode: TSyntaxNode): string;
var
  mSymbol, mType: TResolvedSymbol;
begin
  if FScope.SureType(ANode, mSymbol, mType) and (mType.Builtin or SameText(mType.UnitName, 'System')) then
  begin
    Result := mType.Name;
    if SameText(Result, 'string') and IsSizedString(mSymbol) then
    begin
      Result := 'ShortString';
    end;
  end
  else if not TMigrationTypes.DeclaredTypeName(FScope, FContext, ANode, Result) then
  begin
    Result := '';
  end;
end;

function TCodePageCharCheck.ElementType(ANode: TSyntaxNode): string;
var
  mBase: string;
begin
  mBase := TypeOf(ANode[0]);
  if MatchText(mBase, cAnsiTexts) then
  begin
    Result := 'AnsiChar';
  end
  else if MatchText(mBase, cUnicodeNames) then
  begin
    Result := 'Char';
  end
  else
  begin
    // Array: Ein Ansi-Typ als Element genügt; sonst zählt nur eine Eigenschaft wie Zeilen[i] mit sicherem Typ.
    Result := TypeNameOf(ANode);
    if not NamesAnsiType(Result) then
    begin
      Result := '';
      if mBase <> '' then
      begin
        Result := NameType(ANode);
      end;
    end;
  end;
end;

function TCodePageCharCheck.TypeOf(ANode: TSyntaxNode): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  mNode := TSyntaxNodes.Unparen(ANode);
  if mNode.ChildCount = 0 then
  begin
    Exit(NameType(mNode));
  end;
  case mNode.Kind of
    TSyntaxKind.Dereference:
      begin
        // P^ mit P: PAnsiChar ist ein AnsiChar, mit PChar ein Char.
        Result := TypeOf(mNode[0]);
        if (Length(Result) > 1) and SameText(Result[1], 'P') then
        begin
          Result := Copy(Result, 2, MaxInt);
        end;
      end;
    TSyntaxKind.BinaryExpr:
      if MatchStr(mNode.Name, ['+', '-']) then
      begin
        // P + 1 bleibt ein Zeiger auf Zeichen.
        Result := TypeOf(mNode[0]);
        if not MatchText(Result, cCharPointers) then
        begin
          Result := '';
        end;
      end;
    TSyntaxKind.IndexAccess:
      Result := ElementType(mNode);
  else
    Result := NameType(mNode);
  end;
end;

function TCodePageCharCheck.AskedType(ANode: TSyntaxNode): string;
begin
  if ANode <> FAskedNode then
  begin
    FAskedType := TypeOf(ANode);
    FAskedNode := ANode;
  end;
  Result := FAskedType;
end;

function TCodePageCharCheck.TargetType(AIndex: Integer): string;
var
  mNode, mChild, mInner: TSyntaxNode;
begin
  Result := '';
  mInner := nil;
  mChild := nil;
  mNode := FContext.Tree.InnermostAt(FTokens[AIndex].Offset);
  // An Aufruf und Index endet der Weg: Ein Argument nimmt den Typ des Parameters an.
  while (mNode <> nil) and not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.RoutineDecl, TSyntaxKind.Call,
    TSyntaxKind.IndexAccess]) do
  begin
    if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 1) and (mChild <> mNode[0]) then
    begin
      Exit(AskedType(mNode[0]));
    end;
    if mNode.Kind = TSyntaxKind.CaseStatement then
    begin
      // Der Selektor zählt nur für die Marken, nicht für die Anweisungen der Zweige.
      if (mInner <> nil) and (mChild.Kind = TSyntaxKind.CaseItem) and not TRoutineBody.IsStatement(mInner) then
      begin
        Result := AskedType(mNode[0]);
      end;
      Exit;
    end;
    if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.ChildCount = 2) and MatchStr(mNode.Name, cComparisons) then
    begin
      if mChild = mNode[0] then
      begin
        Exit(AskedType(mNode[1]));
      end;
      Exit(AskedType(mNode[0]));
    end;
    mInner := mChild;
    mChild := mNode;
    mNode := mNode.Parent;
  end;
end;

function TCodePageCharCheck.IsSetVariable(ANode: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
  mToken: Integer;
begin
  if FScope.SureType(ANode, mSymbol, mType) then
  begin
    Exit(TResolvedTypeKinds.OfType(mType) = TResolvedTypeKind.Set_);
  end;
  // set of AnsiChar ohne eigenen Namen kennt die Namensauflösung nicht als Typ; er steht an der Deklaration.
  Result := False;
  if FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mTypeFound) and
    (mSymbol.TypeName = '') and TPathKeys.Same(mSymbol.FileName, FScope.FileName) then
  begin
    mToken := FContext.Tree.IdentifierAt(mSymbol.SelectionRange.StartPos);
    Result := (mToken >= 0) and
      (FContext.Tree.InnermostAt(FTokens[mToken].Offset).FindChild(TSyntaxKind.SetType) <> nil);
  end;
end;

function TCodePageCharCheck.NamesSetType(AType: TSyntaxNode; AListed: Boolean): Boolean;
var
  mType: TSyntaxNode;
  mPosition: TTextPosition;
begin
  mType := AType;
  while AListed and (mType.Kind = TSyntaxKind.ArrayType) and (mType.ChildCount > 0) do
  begin
    mType := mType[mType.ChildCount - 1];
  end;
  Result := mType.Kind = TSyntaxKind.SetType;
  if mType.Kind = TSyntaxKind.TypeReference then
  begin
    // Am letzten Namen: Die Angabe kann mit der Unit beginnen (Texte.TZeichen).
    mPosition := mType.EndPos;
    Dec(mPosition.Character);
    Result := TResolvedTypeKinds.OfType(FScope.Resolver.ResolveType(FContext.Tree, FScope.FileName, mPosition)) =
      TResolvedTypeKind.Set_;
  end;
end;

function TCodePageCharCheck.IsSet(ABrackets: TSyntaxNode): Boolean;
var
  mNode, mChild: TSyntaxNode;
  mListed: Boolean;
begin
  Result := False;
  mListed := False;
  mChild := ABrackets;
  mNode := ABrackets.Parent;
  // + verbindet Mengen wie dynamische Arrays: Erst das Ziel entscheidet.
  while (mNode <> nil) and ((mNode.Kind = TSyntaxKind.ParenExpr) or TSyntaxNodes.IsBinary(mNode, '+')) do
  begin
    mListed := mListed or (mNode.Kind = TSyntaxKind.ParenExpr);
    mChild := mNode;
    mNode := mNode.Parent;
  end;
  if mNode = nil then
  begin
    Exit;
  end;
  case mNode.Kind of
    TSyntaxKind.BinaryExpr:
      Result := MatchText(mNode.Name, cSetOperators) or MatchStr(mNode.Name, cComparisons);
    TSyntaxKind.AssignStatement:
      Result := (mNode[0] <> mChild) and IsSetVariable(mNode[0]);
    TSyntaxKind.ConstDecl, TSyntaxKind.InlineConst:
      // Name = […] ohne Typ ist immer eine Menge.
      Result := (mNode[0] = mChild) or NamesSetType(mNode[0], mListed);
    TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.InlineVar:
      Result := (mNode[0] <> mChild) and NamesSetType(mNode[0], mListed);
  end;
end;

function TCodePageCharCheck.IsSetElement(AIndex: Integer): Boolean;
var
  mNode, mChild: TSyntaxNode;
begin
  mChild := nil;
  mNode := FContext.Tree.InnermostAt(FTokens[AIndex].Offset);
  while (mNode <> nil) and (mNode.Kind in [TSyntaxKind.Literal, TSyntaxKind.ParenExpr]) do
  begin
    mChild := mNode;
    mNode := mNode.Parent;
  end;
  Result := False;
  if mNode = nil then
  begin
    Exit;
  end;
  if mNode.Kind = TSyntaxKind.SetConstructor then
  begin
    if mNode <> FAskedBrackets then
    begin
      FAskedIsSet := IsSet(mNode);
      FAskedBrackets := mNode;
    end;
    Result := FAskedIsSet;
  end
  else if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 3) and (mNode[2] = mChild) then
  begin
    // Eine eigene Routine dieses Namens nimmt vorn etwas anderes als eine Menge.
    Result := IsIntrinsicCall(FScope.Resolver, FContext, FScope.FileName, mNode[0], 'Include') or
      IsIntrinsicCall(FScope.Resolver, FContext, FScope.FileName, mNode[0], 'Exclude');
  end;
end;

function TCodePageCharCheck.OpensAnsi(AIndex, ABefore: Integer): Boolean;
var
  mBefore: TPascalToken;
begin
  Result := False;
  if ABefore < 0 then
  begin
    Exit;
  end;
  mBefore := FTokens[ABefore];
  // [ nach in, einem Namen oder einer Klammer: Menge bzw. Index. Bei jeder anderen ([#$E4]) entscheidet IsSet zwischen
  // Menge und Array-Literal. ( nach Ord, Byte …: Zahl.
  if FTokens[AIndex].IsSymbol('[') then
  begin
    Result := mBefore.IsKeyword('in') or mBefore.IsSymbol(']') or mBefore.IsSymbol(')') or
      (mBefore.Kind = TPascalTokenKind.Identifier);
  end
  else
  begin
    Result := MatchText(mBefore.Text, cOrdinalNames);
  end;
end;

procedure TCodePageCharCheck.Track(AIndex, ABefore: Integer);
var
  mToken: TPascalToken;
begin
  mToken := FTokens[AIndex];
  if mToken.IsSymbol(';') or ((mToken.Kind = TPascalTokenKind.Keyword) and
    MatchText(mToken.Text, cStatementStarts)) then
  begin
    FNamed := False;
    FDepth := 0;
    FAnsiDepth := 0;
  end
  else if mToken.IsSymbol('(') or mToken.IsSymbol('[') then
  begin
    Inc(FDepth);
    if (FAnsiDepth = 0) and OpensAnsi(AIndex, ABefore) then
    begin
      FAnsiDepth := FDepth;
    end;
  end
  else if (mToken.IsSymbol(')') or mToken.IsSymbol(']')) and (FDepth > 0) then
  begin
    if FAnsiDepth = FDepth then
    begin
      FAnsiDepth := 0;
    end;
    Dec(FDepth);
  end
  else if mToken.Kind = TPascalTokenKind.Identifier then
  begin
    FNamed := FNamed or MatchText(mToken.Text, cAnsiNames);
  end;
end;

function TCodePageCharCheck.AtRange(AIndex, ABefore: Integer): Boolean;
var
  mAfter: Integer;
begin
  mAfter := NextCodeAfter(FTokens, AIndex);
  Result := ((ABefore >= 0) and FTokens[ABefore].IsSymbol('..')) or
    ((mAfter <= High(FTokens)) and FTokens[mAfter].IsSymbol('..'));
end;

procedure TCodePageCharCheck.CheckConstant(AIndex, ABefore, AValue: Integer);
var
  mTarget: string;
begin
  if FNamed or (FAnsiDepth > 0) or AtRange(AIndex, ABefore) then
  begin
    Exit;
  end;
  mTarget := TargetType(AIndex);
  if not NamesAnsiType(mTarget) and not IsSetElement(AIndex) then
  begin
    Report(FTokens[AIndex], AValue, MatchText(mTarget, cUnicodeNames));
  end;
end;

procedure TCodePageCharCheck.Run;
var
  mIndex, mBefore, mValue: Integer;
  mHighChar, mOn: Boolean;
  mToken: TPascalToken;
begin
  mHighChar := False;
  mBefore := -1;
  for mIndex := 0 to High(FTokens) do
  begin
    mToken := FTokens[mIndex];
    if IsTrivia(mToken) then
    begin
      if (mToken.Kind = TPascalTokenKind.Directive) and HighCharSwitch(mToken.Text, mOn) and
        not FMigration.Inactive(mToken.StartPos) then
      begin
        mHighChar := mOn;
      end;
      Continue;
    end;
    if (mToken.Kind = TPascalTokenKind.CharLiteral) and not mHighChar and
      TCodePageCharConstantRule.CodePageValue(mToken.Text, mValue) and not FMigration.Inactive(mToken.StartPos) then
    begin
      CheckConstant(mIndex, mBefore, mValue);
    end;
    Track(mIndex, mBefore);
    mBefore := mIndex;
  end;
end;

procedure TCodePageCharCheck.Report(const AToken: TPascalToken; AValue: Integer; ASafe: Boolean);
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
  FReport.Add(mRange, cTexts[TCodePageCharText.Depends].Fmt([AToken.Text, mNew]), mConfidence,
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
  mCheck := TCodePageCharCheck.Create(AContext, AReport);
  try
    mCheck.Run;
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
  TAtlasTextTables.Add('Rules.Internals.Builtin.Migration.CodePageChar', cTexts);

end.
