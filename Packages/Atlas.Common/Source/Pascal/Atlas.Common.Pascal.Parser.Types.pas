/// <summary>Typen des Parsers: Typverweise, Klassen, Records, Properties, Aufzählungen, Mengen, Arrays und
/// Prozedurtypen.</summary>
/// <remarks>
/// Typen des Parsers (Pascal.Parser): Typverweise, Klassen, Records mit
/// varianten Teilen, Properties, Aufzählungen, Mengen, Arrays und
/// Prozedurtypen.</remarks>
unit Atlas.Common.Pascal.Parser.Types;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser.Declarations;

type

  /// <summary>Typen und Typverweise.</summary>
  TTypeParser = class(TDeclarationParser)
  protected
    function ParseType(AParent: TSyntaxNode): TSyntaxNode; override;
    /// <summary>Liest einen Typ (packed, strukturiert, einfach, benannt oder Teilbereich) und hängt ihn an
    /// AParent.</summary>
    function ParseTypeBody(AParent: TSyntaxNode): TSyntaxNode;
    /// <summary>Steht auf class bzw. record: folgt "helper for" oder "helper (…)"?</summary>
    function IsHelperStart: Boolean;
    /// <summary>class, object, record, interface; nil bei anderen Typen. Ohne Bereich und Elternknoten.</summary>
    function ParseStructuredType: TSyntaxNode;
    /// <summary>Liest ab class: Forward-Deklaration, class helper, class of oder Klasse samt Rumpf; ohne Bereich und
    /// Elternknoten.</summary>
    function ParseClassType: TSyntaxNode;
    /// <summary>Liest ab record: record helper oder Record mit Mitgliedern, end und end align; ohne Bereich und
    /// Elternknoten.</summary>
    function ParseRecordType: TSyntaxNode;
    /// <summary>Liest ab interface bzw. dispinterface: Forward-Deklaration oder Interface samt Rumpf; ohne Bereich und
    /// Elternknoten.</summary>
    function ParseInterfaceType: TSyntaxNode;
    /// <summary>Aufzählung, set, array, Zeiger, Prozedurtyp, file of; nil bei anderen Typen. Ohne Bereich und
    /// Elternknoten.</summary>
    function ParseSimpleType: TSyntaxNode;
    /// <summary>Liest eine Aufzählung (a, b = 2, c); ein fester Wert hängt am Namen. Ohne Bereich und
    /// Elternknoten.</summary>
    function ParseEnumType: TSyntaxNode;
    /// <summary>Liest array [Indextypen] of Elementtyp, auch array of const; ohne Bereich und Elternknoten.</summary>
    function ParseArrayType: TSyntaxNode;
    /// <summary>Beginnt hier ein benannter Typ (kein Teilbereich wie Low(X)..High(X))?</summary>
    function IsNamedTypeStart: Boolean;
    /// <summary>Benannter Typ; ist er der Anfang eines Teilbereichs (A.B..C), der Teilbereich. Hängt das
    /// Ergebnis an AParent.</summary>
    function ParseNamedType(AParent: TSyntaxNode; AStart: Integer): TSyntaxNode;
    /// <summary>Teilbereich 1..10 bzw. ein einzelner Bezeichner als Typverweis.</summary>
    function ParseSubrange: TSyntaxNode;
    function ParseTypeReference(AParent: TSyntaxNode): TSyntaxNode; override;
    /// <summary>Liest einen Typverweis (Unit.Name, generisch, string[20], AnsiString(CP)) als Knoten TypeReference
    /// unter AParent.</summary>
    function ParseTypeReferenceBody(AParent: TSyntaxNode): TSyntaxNode;
    /// <summary>Name eines Typverweises mit Unit und generischen Argumenten (an AReference).</summary>
    function ParseTypeName(AReference: TSyntaxNode): string;
    /// <summary>Liest hinter class, interface oder helper die Vorfahren, bei Helpern "for Typ", bei Interfaces die
    /// GUID, dann Mitglieder bis end; Kurzform ohne Rumpf endet vor ";".</summary>
    procedure ParseClassBody(ANode: TSyntaxNode; AKind: TSyntaxKind);
    /// <summary>Liest Mitglieder unter AParent bis end; geht bei einem unlesbaren Token mindestens eins
    /// weiter.</summary>
    procedure ParseMembers(AParent: TSyntaxNode);
    /// <summary>Ein Mitglied einer Klasse oder eines Records; False, wenn hier das end fehlt.</summary>
    function ParseMember(AParent: TSyntaxNode): Boolean;
    /// <summary>private, protected, public, published, automated, strict private, strict protected.</summary>
    procedure ParseVisibility(AParent: TSyntaxNode);
    /// <summary>class var, class property, class procedure … .</summary>
    procedure ParseClassMember(AParent: TSyntaxNode);
    /// <summary>Abschnitt, Property, Methode, varianter Teil oder Feld; False, wenn keins davon beginnt.</summary>
    function ParseMemberDeclaration(AParent: TSyntaxNode): Boolean;
    /// <summary>Unerwartetes Token in der Mitgliederliste; False, wenn hier das end fehlt.</summary>
    function ParseMemberError(AParent: TSyntaxNode): Boolean;
    /// <summary>Liest eine Property mit Indexparametern und Typ als Knoten PropertyDecl unter AParent; Spezifizierer
    /// werden übersprungen, ein Wort statt default gilt als Direktive (Tippfehler).</summary>
    procedure ParseProperty(AParent: TSyntaxNode);
    /// <summary>Wie unten außerhalb eines varianten Zweigs.</summary>
    procedure ParseFieldDecl(AParent: TSyntaxNode); overload;
    /// <summary>AInVariant: Feld in der Klammer eines varianten Zweigs; vor ")" fehlt das ";".</summary>
    procedure ParseFieldDecl(AParent: TSyntaxNode; AInVariant: Boolean); overload;
    /// <summary>Liest einen varianten Teil "case [Tag:] Typ of …" als Knoten VariantPart unter AParent; zu tief
    /// verschachtelt: Knoten Error.</summary>
    procedure ParseVariantPart(AParent: TSyntaxNode);
    /// <summary>end align Ausdruck hinter dem end eines Records.</summary>
    procedure ParseRecordAlign(ARecord: TSyntaxNode);
    /// <summary>Liest Selektor, of und die Zweige des varianten Teils ANode.</summary>
    procedure ParseVariantBody(ANode: TSyntaxNode);
    /// <summary>Hinter case: Selektorfeld "Art: TArt" oder nur der Typ.</summary>
    procedure ParseVariantSelector(ANode: TSyntaxNode);
    /// <summary>Ein Zweig "Marken: (Felder)".</summary>
    procedure ParseVariantItem(ANode: TSyntaxNode);
    /// <summary>Marken eines Zweigs als Text bis vor ":".</summary>
    function VariantLabels: string;
    /// <summary>Endet hier die Marke eines Zweigs (":", "(", ";", ")" oder end)?</summary>
    function AtVariantLabelEnd: Boolean;
    /// <summary>Steht auf "(": gehört die Klammer zur Marke (TI(1):) statt den Zweig zu öffnen?</summary>
    function ParenBelongsToLabel: Boolean;
    /// <summary>Liest die Felder eines varianten Zweigs unter AParent bis ")" oder end, auch verschachtelte case-Teile
    /// und Attribute.</summary>
    procedure ParseVariantFields(AParent: TSyntaxNode);
    /// <summary>Liest einen Prozedurtyp (procedure oder function, Parameter, Ergebnis, of object, Aufrufkonventionen)
    /// in ANode.</summary>
    procedure ParseProcedureType(ANode: TSyntaxNode);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Parser.Cursor,
  Atlas.Common.Localization.Texts,
  System.StrUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTypesText = (PrivateOrProtected, ProcedureFunctionPropertyOrVar, Identifier, FieldName, TypeWord);

const
  cTexts: array[TTypesText] of TAtlasText = (
    (De: '"private" oder "protected"'; En: '"private" or "protected"'),
    (De: '"procedure", "function", "property" oder "var"'; En: '"procedure", "function", "property" or "var"'),
    (De: 'Bezeichner'; En: 'identifier'),
    (De: 'Feldname'; En: 'field name'),
    (De: 'Typ'; En: 'type'));

{$SCOPEDENUMS OFF}

{ TTypeParser }

function TTypeParser.ParseType(AParent: TSyntaxNode): TSyntaxNode;
begin
  if not EnterNesting then
  begin
    Result := TooDeep;
    AParent.Add(Result);
    Exit;
  end;
  try
    Result := ParseTypeBody(AParent);
  finally
    Dec(FDepth);
  end;
end;

function TTypeParser.ParseTypeReference(AParent: TSyntaxNode): TSyntaxNode;
begin
  if not EnterNesting then
  begin
    Result := TooDeep;
    AParent.Add(Result);
    Exit;
  end;
  try
    Result := ParseTypeReferenceBody(AParent);
  finally
    Dec(FDepth);
  end;
end;

function TTypeParser.ParseTypeBody(AParent: TSyntaxNode): TSyntaxNode;
var
  mStart: Integer;
begin
  mStart := NodeStart;
  AcceptKw('packed');
  Result := ParseStructuredType;
  if Result = nil then
  begin
    Result := ParseSimpleType;
  end;
  if Result = nil then
  begin
    if IsNamedTypeStart then
    begin
      Exit(ParseNamedType(AParent, mStart));
    end;
    Result := ParseSubrange;
  end;
  FinishNode(Result, mStart);
  AParent.Add(Result);
end;

function TTypeParser.IsHelperStart: Boolean;
begin
  // class helper [(TBaseHelper)] for T, record helper for T (#848)
  Result := SameWord(PeekToken(1).Text, 'helper') and (PeekIsKw(2, 'for') or PeekIsSym(2, '('));
end;

function TTypeParser.ParseStructuredType: TSyntaxNode;
begin
  Result := nil;
  if IsKw('class') then
  begin
    Result := ParseClassType;
  end
  else if IsKw('object') then
  begin
    Result := StartNode(TSyntaxKind.ObjectType);
    Advance;
    ParseClassBody(Result, TSyntaxKind.ObjectType);
  end
  else if IsKw('record') then
  begin
    Result := ParseRecordType;
  end
  else if IsKw(['interface', 'dispinterface']) then
  begin
    Result := ParseInterfaceType;
  end;
end;

function TTypeParser.ParseClassType: TSyntaxNode;
begin
  if PeekIsSym(1, ';') then
  begin
    Result := StartNode(TSyntaxKind.ForwardType);
    Result.Name := 'class';
    Advance;
  end
  else if IsHelperStart then
  begin
    Result := StartNode(TSyntaxKind.HelperType);
    Result.Name := 'class';
    Advance; // class
    Advance; // helper
    ParseClassBody(Result, TSyntaxKind.HelperType);
  end
  else if PeekIsKw(1, 'of') then
  begin
    Result := StartNode(TSyntaxKind.ClassOfType);
    Advance;
    Advance;
    ParseTypeReference(Result);
  end
  else
  begin
    Result := StartNode(TSyntaxKind.ClassType);
    Advance;
    // abstract, sealed
    while IsIdentText('abstract') or IsIdentText('sealed') do
    begin
      Advance;
    end;
    ParseClassBody(Result, TSyntaxKind.ClassType);
  end;
end;

function TTypeParser.ParseRecordType: TSyntaxNode;
begin
  if IsHelperStart then
  begin
    Result := StartNode(TSyntaxKind.HelperType);
    Result.Name := 'record';
    Advance;
    Advance;
    ParseClassBody(Result, TSyntaxKind.HelperType);
    Exit;
  end;
  Result := StartNode(TSyntaxKind.RecordType);
  Advance;
  ParseMembers(Result);
  ExpectKw('end');
  ParseRecordAlign(Result);
end;

procedure TTypeParser.ParseRecordAlign(ARecord: TSyntaxNode);
var
  mStart: Integer;
  mDirective: TSyntaxNode;
begin
  // Ausrichtung als konstanter Ausdruck: end align 16, end align (8), end align cSize (#1142, #3130). Sie steht
  // als Direktive "align" mit dem Ausdruck am Record.
  if not IsIdentText('align') or PeekIsSym(1, ';') or PeekIsSym(1, '=') then
  begin
    Exit;
  end;
  mStart := NodeStart;
  mDirective := StartNode(TSyntaxKind.Directive);
  mDirective.Name := 'align';
  ARecord.Add(mDirective);
  Advance;
  ParseExpression(mDirective);
  FinishNode(mDirective, mStart);
end;

function TTypeParser.ParseInterfaceType: TSyntaxNode;
begin
  if PeekIsSym(1, ';') then
  begin
    Result := StartNode(TSyntaxKind.ForwardType);
    Result.Name := LowerCase(Current.Text);
    Advance;
  end
  else
  begin
    Result := StartNode(TSyntaxKind.InterfaceType);
    Advance;
    ParseClassBody(Result, TSyntaxKind.InterfaceType);
  end;
end;

function TTypeParser.ParseSimpleType: TSyntaxNode;
begin
  Result := nil;
  if IsSym('(') then
  begin
    Result := ParseEnumType;
  end
  else if IsKw('set') then
  begin
    Result := StartNode(TSyntaxKind.SetType);
    Advance;
    ExpectKw('of');
    ParseType(Result);
  end
  else if IsKw('array') then
  begin
    Result := ParseArrayType;
  end
  else if IsSym('^') then
  begin
    Result := StartNode(TSyntaxKind.PointerType);
    Advance;
    ParseTypeReference(Result);
  end
  else if IsKw(['procedure', 'function']) then
  begin
    Result := StartNode(TSyntaxKind.ProcedureType);
    ParseProcedureType(Result);
  end
  else if IsIdentText('reference') and PeekIsKw(1, 'to') then
  begin
    Result := StartNode(TSyntaxKind.ProcedureType);
    Result.Name := 'reference';
    Advance;
    Advance;
    ParseProcedureType(Result);
  end
  else if IsKw('file') and PeekIsKw(1, 'of') then
  begin
    Result := StartNode(TSyntaxKind.FileType);
    Advance;
    Advance;
    ParseTypeReference(Result);
  end;
end;

function TTypeParser.ParseEnumType: TSyntaxNode;
var
  mName: TSyntaxNode;
  mStart: Integer;
begin
  // Aufzählung: (rot, gruen = 2, blau). Der Wert hängt am Namen (Identifier gruen → Literal 2), damit die
  // direkten Kinder nur die Namen sind (#3131); der Bereich des Namens reicht dann bis zum Ende des Werts.
  Result := StartNode(TSyntaxKind.EnumType);
  Advance;
  while not AtEnd and not IsSym(')') do
  begin
    mName := Result;
    mStart := NodeStart;
    if IsIdent then
    begin
      mName := Leaf(TSyntaxKind.Identifier, Current.Text);
      Result.Add(mName);
    end
    else
    begin
      DiagnoseUnexpected(cTexts[TTypesText.Identifier].Text);
    end;
    if AcceptSym('=') then
    begin
      ParseExpression(mName);
      if mName <> Result then
      begin
        FinishNode(mName, mStart);
      end;
    end;
    if not AcceptSym(',') then
    begin
      Break;
    end;
  end;
  ExpectSym(')');
end;

function TTypeParser.ParseArrayType: TSyntaxNode;
begin
  Result := StartNode(TSyntaxKind.ArrayType);
  Advance;
  if AcceptSym('[') then
  begin
    repeat
      ParseType(Result);
    until not AcceptSym(',');
    ExpectSym(']');
  end;
  ExpectKw('of');
  if IsKw('const') then
  begin
    ParseTypeReference(Result);
  end
  else
  begin
    ParseType(Result);
  end;
end;

function TTypeParser.IsNamedTypeStart: Boolean;
begin
  if IsKw(['string', 'file', 'const']) then
  begin
    Exit(True);
  end;
  // AnsiString(Codepage) ist ein Typ, kein Teilbereich wie Low(X)..High(X) (#1140).
  if IsIdentText('AnsiString') and PeekIsSym(1, '(') then
  begin
    Exit(True);
  end;
  Result := IsIdent and not PeekIsSym(1, '..') and not PeekIsSym(1, '(');
end;

function TTypeParser.ParseNamedType(AParent: TSyntaxNode; AStart: Integer): TSyntaxNode;
var
  mHolder: TSyntaxNode;
begin
  // Benannter Typ, ggf. doch ein Teilbereich wie Low(X)..High(X) oder A.B..C.
  Result := ParseTypeReference(AParent);
  if not IsSym('..') then
  begin
    Exit;
  end;
  // Der Name war der Anfang eines Teilbereichs.
  AParent.Extract(Result);
  mHolder := StartNode(TSyntaxKind.SubrangeType);
  mHolder.Add(Result);
  Advance;
  // Ohne Vergleich: in "X: 1..3 = 2" gehört "= 2" nicht zur Obergrenze (#849).
  mHolder.Add(ParseSimpleExpression);
  FinishNode(mHolder, AStart);
  AParent.Add(mHolder);
  Result := mHolder;
end;

function TTypeParser.ParseSubrange: TSyntaxNode;
var
  mExpr: TSyntaxNode;
begin
  // Teilbereich: 1..10, 'a'..'z', Low(X)..High(X)
  Result := StartNode(TSyntaxKind.SubrangeType);
  mExpr := ParseExpression(Result);
  if AcceptSym('..') then
  begin
    Result.Add(ParseSimpleExpression);
  end
  else if mExpr.Kind = TSyntaxKind.Identifier then
  begin
    Result.Kind := TSyntaxKind.TypeReference;
  end
  else
  begin
    DiagnoseUnexpected(cTexts[TTypesText.TypeWord].Text);
  end;
end;

function TTypeParser.ParseTypeReferenceBody(AParent: TSyntaxNode): TSyntaxNode;
var
  mStart: Integer;
  mName: string;
begin
  // Name, Unit.Name, TList<Integer>, string, string[20], file, array of const
  mStart := NodeStart;
  Result := StartNode(TSyntaxKind.TypeReference);
  AParent.Add(Result);
  mName := ParseTypeName(Result);
  if SameWord(mName, 'string') and IsSym('[') then
  begin
    // ShortString-Länge: string[20]
    Advance;
    ParseExpression(Result);
    ExpectSym(']');
  end
  else if SameWord(mName, 'AnsiString') and IsSym('(') then
  begin
    // Codepage: type AnsiString(CP_WINANSI) bzw. AnsiString(1200) (#1140).
    Advance;
    ParseExpression(Result);
    ExpectSym(')');
  end;
  Result.Name := mName;
  FinishNode(Result, mStart);
end;

function TTypeParser.ParseTypeName(AReference: TSyntaxNode): string;
begin
  if IsKw(['string', 'file']) or IsIdent then
  begin
    Result := Current.Text;
    Advance;
  end
  else if IsKw('const') then
  begin
    Result := 'const';
    Advance;
  end
  else
  begin
    Result := '';
    DiagnoseUnexpected(cTexts[TTypesText.TypeWord].Text);
  end;
  repeat
    if IsSym('<') and LooksLikeGenericArgs(True) then
    begin
      ParseGenericArgs(AReference);
    end;
    if IsSym('.') and (PeekToken(1).Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) then
    begin
      Advance;
      Result := Result + '.' + Current.Text;
      Advance;
    end
    else
    begin
      Break;
    end;
  until False;
end;

procedure TTypeParser.ParseClassBody(ANode: TSyntaxNode; AKind: TSyntaxKind);
begin
  // Nach class, object, interface oder helper: (Vorfahren), [GUID], Mitglieder, end.
  if IsSym('(') then
  begin
    Advance;
    while not AtEnd and not IsSym(')') do
    begin
      ParseTypeReference(ANode);
      if not AcceptSym(',') then
      begin
        Break;
      end;
    end;
    ExpectSym(')');
  end;
  if AKind = TSyntaxKind.HelperType then
  begin
    ExpectKw('for');
    ParseTypeReference(ANode);
  end;
  // Kurzform ohne Rumpf: TFehler = class(Exception);
  if IsSym(';') then
  begin
    Exit;
  end;
  if (AKind = TSyntaxKind.InterfaceType) and IsSym('[') then
  begin
    // GUID
    Advance;
    ParseExpression(ANode);
    ExpectSym(']');
  end;
  ParseMembers(ANode);
  ExpectKw('end');
end;

procedure TTypeParser.ParseMembers(AParent: TSyntaxNode);
var
  mBefore: Integer;
begin
  while not AtEnd and not IsKw('end') do
  begin
    mBefore := FIndex;
    if not ParseMember(AParent) then
    begin
      Exit;
    end;
    AcceptSym(';');
    if FIndex = mBefore then
    begin
      Advance;
    end;
  end;
end;

function TTypeParser.ParseMember(AParent: TSyntaxNode): Boolean;
begin
  Result := True;
  if IsIdent and MatchText(Current.Text, cVisibilityWords) and not PeekIsSym(1, ':') and not PeekIsSym(1, ',') then
  begin
    ParseVisibility(AParent);
  end
  else if IsSym('[') then
  begin
    ParseAttributes(AParent);
  end
  else if IsKw('class') then
  begin
    ParseClassMember(AParent);
  end
  else if not ParseMemberDeclaration(AParent) then
  begin
    Result := ParseMemberError(AParent);
  end;
end;

procedure TTypeParser.ParseVisibility(AParent: TSyntaxNode);
var
  mStart: Integer;
  mNode: TSyntaxNode;
begin
  mStart := NodeStart;
  mNode := StartNode(TSyntaxKind.Visibility);
  mNode.Name := LowerCase(Current.Text);
  Advance;
  if (mNode.Name = 'strict') and (IsIdentText('private') or IsIdentText('protected')) then
  begin
    mNode.Name := 'strict ' + LowerCase(Current.Text);
    Advance;
  end
  else if mNode.Name = 'strict' then
  begin
    DiagnoseUnexpected('E2375', cTexts[TTypesText.PrivateOrProtected].Text);
  end;
  FinishNode(mNode, mStart);
  AParent.Add(mNode);
end;

procedure TTypeParser.ParseClassMember(AParent: TSyntaxNode);
begin
  if PeekIsKw(1, 'var') or PeekIsKw(1, 'threadvar') then
  begin
    // class var und class threadvar (#1140).
    Advance;
    ParseVarSection(AParent);
  end
  else if PeekIsKw(1, 'property') then
  begin
    Advance;
    ParseProperty(AParent);
  end
  else if IsRoutineStart then
  begin
    ParseRoutineHeader(AParent, TSyntaxKind.RoutineHeader);
  end
  else
  begin
    // class vor etwas anderem als Routine, var, property; Delphi 13 meldet E2123 (#1382).
    Advance;
    DiagnoseUnexpected('E2123', cTexts[TTypesText.ProcedureFunctionPropertyOrVar].Text);
  end;
end;

function TTypeParser.ParseMemberDeclaration(AParent: TSyntaxNode): Boolean;
begin
  Result := True;
  if IsKw(['var', 'threadvar']) then
  begin
    ParseVarSection(AParent);
  end
  else if IsKw(['const', 'resourcestring']) then
  begin
    ParseConstSection(AParent);
  end
  else if IsKw('type') then
  begin
    ParseTypeSection(AParent);
  end
  else if IsKw('property') then
  begin
    ParseProperty(AParent);
  end
  else if IsRoutineStart then
  begin
    ParseRoutineHeader(AParent, TSyntaxKind.RoutineHeader);
  end
  else if IsKw('case') then
  begin
    ParseVariantPart(AParent);
  end
  else if IsIdent then
  begin
    ParseFieldDecl(AParent);
  end
  else
  begin
    Result := False;
  end;
end;

function TTypeParser.ParseMemberError(AParent: TSyntaxNode): Boolean;
begin
  Result := not IsKw(['begin', 'implementation', 'initialization', 'finalization']) and
    not (IsKw(['type', 'var', 'const']) and FInImplementation);
  if Result then
  begin
    SkipError(AParent, TRecovery.Members);
  end
  else
  begin
    // Fehlendes end: Mitgliederliste hier beenden.
    DiagnoseUnexpected('"end"');
  end;
end;

procedure TTypeParser.ParseProperty(AParent: TSyntaxNode);
var
  mStart, mDirectiveStart: Integer;
  mNode, mDirective: TSyntaxNode;
begin
  // property Name[Index: Integer]: Typ read GetX write SetX default 0; default;
  mStart := NodeStart;
  mNode := StartNode(TSyntaxKind.PropertyDecl);
  AParent.Add(mNode);
  Advance; // property
  mNode.Name := ExpectIdent;
  if IsSym('[') then
  begin
    ParseParameters(mNode);
  end;
  if AcceptSym(':') then
  begin
    ParseTypeReference(mNode);
  end;
  // Spezifizierer (read, write, index, default, stored, implements ...) bis ;
  while not AtEnd and not IsSym(';') and not IsKw('end') do
  begin
    Advance;
  end;
  ExpectSym(';');
  if IsIdentText('default') and PeekIsSym(1, ';') then
  begin
    Advance;
    Advance;
  end
  else if IsIdent and PeekIsSym(1, ';') then
  begin
    // property … ; defualt; – an dieser Stelle steht nur default, ein anderes Wort ist ein Tippfehler
    // (#1068, Regel directive-typo).
    mDirectiveStart := NodeStart;
    mDirective := StartNode(TSyntaxKind.Directive);
    mDirective.Name := LowerCase(Current.Text);
    mNode.Add(mDirective);
    Advance;
    FinishNode(mDirective, mDirectiveStart);
    Advance;
  end;
  FinishNode(mNode, mStart);
end;

procedure TTypeParser.ParseFieldDecl(AParent: TSyntaxNode);
begin
  ParseFieldDecl(AParent, False);
end;

procedure TTypeParser.ParseFieldDecl(AParent: TSyntaxNode; AInVariant: Boolean);
var
  mStart: Integer;
  mNode: TSyntaxNode;
  mNames: string;
begin
  mStart := NodeStart;
  mNode := StartNode(TSyntaxKind.Field);
  AParent.Add(mNode);
  mNames := ExpectIdent;
  while AcceptSym(',') do
  begin
    mNames := mNames + ',' + ExpectIdent;
  end;
  mNode.Name := mNames;
  ExpectSym(':');
  ParseType(mNode);
  ParseHints;
  // Das letzte Feld darf vor end bzw. vor der ")" eines varianten Zweigs ohne Semikolon stehen (#849).
  if not IsKw('end') and (not AInVariant or not IsSym(')')) then
  begin
    ExpectSym(';');
  end;
  FinishNode(mNode, mStart);
end;

procedure TTypeParser.ParseVariantPart(AParent: TSyntaxNode);
var
  mStart: Integer;
  mNode: TSyntaxNode;
begin
  // case [Tag:] Typ of Marken: (Felder); … (#846). Endet vor dem end des Records bzw. vor der ")" des
  // umschließenden Zweigs. VariantPart: Selektorfeld (Field) oder Selektortyp (TypeReference), dann je
  // Zweig ein CaseItem mit den Marken als Name und den Feldern (auch einem weiteren VariantPart).
  mStart := NodeStart;
  mNode := StartNode(TSyntaxKind.VariantPart);
  AParent.Add(mNode);
  if not EnterNesting then
  begin
    mNode.Add(TooDeep);
    FinishNode(mNode, mStart);
    Exit;
  end;
  try
    ParseVariantBody(mNode);
  finally
    Dec(FDepth);
  end;
  FinishNode(mNode, mStart);
end;

procedure TTypeParser.ParseVariantBody(ANode: TSyntaxNode);
var
  mBefore: Integer;
begin
  Advance; // case
  ParseVariantSelector(ANode);
  ExpectKw('of');
  while not AtEnd and not IsKw('end') and not IsSym(')') do
  begin
    mBefore := FIndex;
    ParseVariantItem(ANode);
    AcceptSym(';');
    if FIndex = mBefore then
    begin
      Advance;
    end;
  end;
end;

procedure TTypeParser.ParseVariantSelector(ANode: TSyntaxNode);
var
  mStart: Integer;
  mSelector: TSyntaxNode;
begin
  if not (IsIdent and PeekIsSym(1, ':')) then
  begin
    ParseTypeReference(ANode);
    Exit;
  end;
  mStart := NodeStart;
  mSelector := StartNode(TSyntaxKind.Field);
  ANode.Add(mSelector);
  mSelector.Name := ExpectIdent;
  ExpectSym(':');
  ParseTypeReference(mSelector);
  FinishNode(mSelector, mStart);
  ANode.Name := mSelector.Name;
end;

procedure TTypeParser.ParseVariantItem(ANode: TSyntaxNode);
var
  mStart: Integer;
  mItem: TSyntaxNode;
begin
  mStart := NodeStart;
  mItem := StartNode(TSyntaxKind.CaseItem);
  ANode.Add(mItem);
  mItem.Name := VariantLabels;
  ExpectSym(':');
  if AcceptSym('(') then
  begin
    ParseVariantFields(mItem);
    ExpectSym(')');
  end
  else
  begin
    DiagnoseUnexpected('"("');
  end;
  FinishNode(mItem, mStart);
end;

function TTypeParser.VariantLabels: string;
var
  mDepth: Integer;
begin
  // Marken: konstante Ausdrücke, Bereiche und Listen ("0", "1..3", "mkA, mkB", "TI(1)", #3138). Klammern
  // gehören zur Marke, wenn nach der schließenden noch ":", "," oder ".." folgt; sonst beginnt mit "(" der
  // Zweig (fehlender Doppelpunkt).
  Result := '';
  mDepth := 0;
  while not AtEnd and ((mDepth > 0) or not AtVariantLabelEnd or (IsSym('(') and ParenBelongsToLabel)) do
  begin
    if IsSym('(') then
    begin
      Inc(mDepth);
    end
    else if IsSym(')') then
    begin
      Dec(mDepth);
    end;
    if IsSym(',') and (mDepth = 0) then
    begin
      Result := Result + ', ';
    end
    else
    begin
      Result := Result + Current.Text;
    end;
    Advance;
  end;
end;

function TTypeParser.ParenBelongsToLabel: Boolean;
var
  mDelta: Integer;
  mDepth: Integer;
  mToken: TPascalToken;
begin
  // Steht auf "(": Sucht die schließende Klammer und prüft das Token danach.
  mDelta := 0;
  mDepth := 0;
  repeat
    mToken := PeekToken(mDelta);
    if mToken.IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if mToken.IsSymbol(')') then
    begin
      Dec(mDepth);
    end
    else if ((mToken.Kind = TPascalTokenKind.Unknown) and (mToken.Text = '')) or mToken.IsSymbol(';') or
      mToken.IsKeyword('end') then
    begin
      Exit(False);
    end;
    Inc(mDelta);
  until mDepth = 0;
  mToken := PeekToken(mDelta);
  Result := mToken.IsSymbol(':') or mToken.IsSymbol(',') or mToken.IsSymbol('..');
end;

function TTypeParser.AtVariantLabelEnd: Boolean;
begin
  Result := IsSym(':') or IsSym('(') or IsSym(';') or IsSym(')') or IsKw('end');
end;

procedure TTypeParser.ParseVariantFields(AParent: TSyntaxNode);
var
  mBefore: Integer;
begin
  while not AtEnd and not IsSym(')') and not IsKw('end') do
  begin
    mBefore := FIndex;
    if IsKw('case') then
    begin
      ParseVariantPart(AParent);
    end
    else if IsSym('[') then
    begin
      // Attribut an einem Feld im varianten Zweig (#1142).
      ParseAttributes(AParent);
    end
    else if IsIdent then
    begin
      ParseFieldDecl(AParent, True);
    end
    else
    begin
      DiagnoseUnexpected(cTexts[TTypesText.FieldName].Text);
    end;
    AcceptSym(';');
    if FIndex = mBefore then
    begin
      Advance;
    end;
  end;
end;

procedure TTypeParser.ParseProcedureType(ANode: TSyntaxNode);
begin
  // procedure(A: Integer) of object; function: Boolean; reference to procedure
  if IsKw(['procedure', 'function']) then
  begin
    Advance;
  end
  else
  begin
    DiagnoseUnexpected('"procedure"');
  end;
  if IsSym('(') then
  begin
    ParseParameters(ANode);
  end;
  if AcceptSym(':') then
  begin
    ParseTypeReference(ANode);
  end;
  if IsKw('of') and SameWord(PeekToken(1).Text, 'object') then
  begin
    Advance;
    Advance;
  end;
  // Aufrufkonventionen mit oder ohne Semikolon davor: procedure stdcall; procedure; cdecl
  while True do
  begin
    if IsIdent and MatchText(Current.Text, cCallingConventions) then
    begin
      Advance;
    end
    else if IsSym(';') and (PeekToken(1).Kind = TPascalTokenKind.Identifier) and
      MatchText(PeekToken(1).Text, cCallingConventions) then
    begin
      Advance;
    end
    else
    begin
      Break;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.Parser.Types', cTexts);

end.
