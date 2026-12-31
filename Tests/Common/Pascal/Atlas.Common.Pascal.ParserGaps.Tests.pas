unit Atlas.Common.Pascal.ParserGaps.Tests;

// Tests für die Lücken aus der Gegenprüfung mit DelphiAST
// (berichte/parser-gegenpruefung-delphiast-2026-10-23.md). Die Quellen folgen
// den Proben aus werkzeuge/delphiast/gegenpruefung/proben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TParserGapsTests = class
  public
    /// <summary>#1137 (Probe p05): &amp;&amp;op_Equality ohne Diagnose, Methode im Typ und im
    /// implementation-Teil.</summary>
    /// <summary>Hinweiswort vor dem Startwert (System.NoErrMsg).</summary>
    [Test]
    procedure HintBeforeInitialValue;
    [Test]
    procedure DoubleAmpersandParses;
    /// <summary>#1137: Deklarationen hinter der Stelle bleiben im Index, der Name ohne &amp;.</summary>
    [Test]
    procedure DoubleAmpersandKeepsIndex;
    /// <summary>#1137: Gliederung nennt &amp;op_Equality, Gehe zu führt von Rumpf und Aufruf zur Deklaration.</summary>
    [Test]
    procedure DoubleAmpersandOutlineAndResolve;
    /// <summary>#1137: Mitglied &amp;Type wird über TFoo.&amp;Type gefunden; Index und Gliederung nennen es
    /// Type.</summary>
    [Test]
    procedure EscapedMemberResolves;
    /// <summary>#1137: PlainName nimmt genau ein Escape-&amp; je Namensteil, SourceName setzt es wieder.</summary>
    [Test]
    procedure PlainAndSourceNames;
    /// <summary>#1138 (Probe p02): () an Unit-, Klassen- und lokalen Konstanten und Variablen ohne Diagnose.
    /// </summary>
    [Test]
    procedure EmptyRecordConstant;
    /// <summary>#1138: () bleibt außerhalb einer Initialisierung ein Syntaxfehler.</summary>
    [Test]
    procedure EmptyParenOnlyAsInitializer;
    /// <summary>#1134 (Proben p01, p09): Methodenzuordnung einer Funktion, auch mit generischem Interface,
    /// meldet kein E2023; die Zuordnung steht im Baum.</summary>
    [Test]
    procedure FunctionResolutionWithoutResultType;
    /// <summary>#1134 Gegentest: function GetX; in einer Klasse meldet E2023 weiterhin.</summary>
    [Test]
    procedure FunctionWithoutResultStillReported;
    /// <summary>#1140 (Probe p03): private class threadvar ohne Diagnose, Feld und Methode im Index.</summary>
    [Test]
    procedure ClassThreadVar;
    /// <summary>#1140 (Probe p04): class operator In und weitere reservierte Operatornamen.</summary>
    [Test]
    procedure ClassOperatorKeywordNames;
    /// <summary>#1140 (Probe p06): type AnsiString(Codepage).</summary>
    [Test]
    procedure CodepageString;
    /// <summary>#1142 (Probe p07): end align 16 am Record.</summary>
    [Test]
    procedure RecordAlign;
    /// <summary>#1142 (Probe p08): Attribut an einem Feld im varianten Zweig.</summary>
    [Test]
    procedure AttributeInVariantPart;
    /// <summary>#1142 (Probe p10): Vorgabewert direkt hinter generischem Typ (IBaz&lt;string&gt;=nil).</summary>
    [Test]
    procedure GenericDefaultParameter;
    /// <summary>#1142 (Probe p11): %_0101 wie $_FF.</summary>
    [Test]
    procedure BinaryWithLeadingSeparator;
    /// <summary>#1167 (Probe p13): reserviertes Wort als Name eines benannten Arguments.</summary>
    [Test]
    procedure NamedArgumentWithKeyword;
    /// <summary>#1167 (Probe p14): Aufrufkonvention an einer anonymen Methode, die Routine dahinter bleibt.</summary>
    [Test]
    procedure AnonymousMethodWithCallingConvention;
    /// <summary>#1167 (Probe p15): Attribut an einer Inline-Variablen; Typ und Wert bleiben die Kinder.</summary>
    [Test]
    procedure InlineVariableWithAttribute;
    /// <summary>#3130: end align mit Klammerausdruck und Konstante; kein Scheintyp "align", Ausrichtung als
    /// Direktive am Record.</summary>
    [Test]
    procedure RecordAlignExpression;
    /// <summary>#3132: "'" im asm-Block ohne Diagnose, die Routine dahinter bleibt.</summary>
    [Test]
    procedure AsmDoubleQuotedString;
    /// <summary>#3134: Declared(AnsiChar) ist ohne Index wahr, nur der erste Zweig gilt.</summary>
    [Test]
    procedure DeclaredBuiltinType;
    /// <summary>#3137: inherited Methode&lt;T&gt; mit und ohne Argumente, auch als Ausdruck.</summary>
    [Test]
    procedure InheritedGenericCall;
    /// <summary>#3138: Typumwandlung, Konstante, Bereich und Liste als Marke im Variantenteil.</summary>
    [Test]
    procedure VariantLabelExpressions;
    /// <summary>#3131: Der Wert einer Aufzählung hängt am Namen; direkte Kinder sind nur die Namen, Index und
    /// Gliederung nennen jeden Wert einmal.</summary>
    [Test]
    procedure EnumValueBelowName;
    /// <summary>Y: T absolute X kennzeichnet den VarDecl; ein Startwert X: T = Wert nicht.</summary>
    [Test]
    procedure AbsoluteFlag;
    /// <summary>#3139: Code aus {$I} mitten in uses, Vorfahr, Feldliste und Anweisungen steht im Baum, an der
    /// Stelle der Direktive.</summary>
    [Test]
    procedure IncludedCodeInTree;
    /// <summary>#3139: Fehler hinter einem Code-Include bleiben, Fehler im eingebundenen Code nicht.</summary>
    [Test]
    procedure IncludedCodeKeepsLaterErrors;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Tests.SourceText,
  Atlas.Common.Pascal.TestSupport;

const
  cMainFile = 'C:\P\U.pas';
  cDoubleAmpersand =
    'unit p05_double_ampersand;'#10'interface'#10'type'#10'  TValue = record'#10 +
    '    class function &&op_Equality(const L, R: TValue): Boolean; static;'#10'    procedure Danach;'#10 +
    '  end;'#10'var'#10'  Letzte: Integer;'#10'implementation'#10 +
    'class function TValue.&&op_Equality(const L, R: TValue): Boolean;'#10'begin'#10'  Result := True;'#10 +
    'end;'#10'procedure TValue.Danach;'#10'begin'#10'  if TValue.&&op_Equality(Self, Self) then'#10'    Exit;'#10 +
    'end;'#10'procedure Zuletzt;'#10'begin'#10'end;'#10'end.';
  cEmptyRecord =
    'unit p02_empty_record_const;'#10'interface'#10'type'#10'  TRec = record'#10'    A: Integer;'#10'  end;'#10 +
    '  TComparer = record'#10'    const Ordinal: TRec = ();'#10'  end;'#10'const'#10'  Empty: TRec = ();'#10 +
    '  EmptyGuid: TGUID = ( );'#10'var'#10'  Start: TRec = ();'#10'implementation'#10'procedure P;'#10'const'#10 +
    '  Lokal: TRec = ();'#10'  Liste: array[0..2] of TRec = ((A: 1), (), (A: 3));'#10 +
    '  Tabelle: array[0..1] of TListe = ((Cnt: 1; Reg: ((A: 1), ())), (Cnt: 0; Reg: ((), ())));'#10'begin'#10 +
    'end;'#10'end.';
  cFunctionResolution =
    'unit p01_resolution_function;'#10'interface'#10'type'#10'  IFoo = interface'#10 +
    '    function GetX: Integer;'#10'  end;'#10'  TFoo = class(TInterfacedObject, IFoo)'#10 +
    '    function IFoo.GetX = MyGetX;'#10'    function MyGetX: Integer;'#10'  end;'#10 +
    'implementation'#10'function TFoo.MyGetX: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10'end.';
  cGenericResolution =
    'unit p09_generic_resolution;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'type'#10 +
    '  TGenerator<T> = class(TInterfacedObject, TFunc<T>)'#10'  private'#10 +
    '    function TFunc<T>.Invoke = Bind;'#10'  public'#10'    function Bind: T;'#10'  end;'#10 +
    'implementation'#10'function TGenerator<T>.Bind: T;'#10'begin'#10'  Result := Default(T);'#10'end;'#10'end.';
  cClassThreadVarSource =
    'unit p03_class_threadvar;'#10'interface'#10'type'#10'  TFoo = class'#10'  private class threadvar'#10 +
    '    FCurrent: Integer;'#10'  public'#10'    class function Current: Integer; static;'#10'  end;'#10 +
    'implementation'#10'class function TFoo.Current: Integer;'#10'begin'#10'  Result := FCurrent;'#10'end;'#10'end.';
  cOperatorIn =
    'unit p04_class_operator_in;'#10'interface'#10'type'#10'  TSet = record'#10 +
    '    class operator In(const A: Integer; const B: TSet): Boolean;'#10 +
    '    class operator And(const A, B: TSet): TSet;'#10'    class operator Not(const A: TSet): TSet;'#10 +
    '    class operator Shl(const A: TSet; B: Integer): TSet;'#10'    procedure Danach;'#10'  end;'#10 +
    'implementation'#10'class operator TSet.In(const A: Integer; const B: TSet): Boolean;'#10'begin'#10 +
    '  Result := A > 0;'#10'end;'#10'procedure TSet.Danach;'#10'begin'#10'end;'#10'end.';
  cCodepageSource =
    'unit p06_codepage_string;'#10'interface'#10'const'#10'  CP_WINANSI = 1252;'#10'type'#10 +
    '  WinAnsiString = type AnsiString(CP_WINANSI);'#10'  RawUnicode = type AnsiString(1200);'#10'var'#10 +
    '  W: WinAnsiString;'#10'implementation'#10'end.';
  cAlignExpression =
    'unit p3130;'#10'interface'#10'const'#10'  cAlignSize = 8;'#10'type'#10 +
    '  TR1 = record A: Integer; end align 16;'#10'  TR2 = record A: Integer; end align (8);'#10 +
    '  TR3 = record A: Integer; end align cAlignSize;'#10'  TDanach = Integer;'#10'implementation'#10'end.';
  cAsmQuote =
    'unit p3132;'#10'interface'#10'implementation'#10'procedure P;'#10'asm'#10'  CMP AL,"''"'#10 +
    '  JE @@x'#10'@@x:'#10'end;'#10'procedure Danach;'#10'begin'#10'end;'#10'end.';
  cDeclaredBuiltin =
    'unit p3134;'#10'interface'#10'type'#10'  TR = record'#10'{$IF Declared(AnsiChar)}'#10 +
    '    A: AnsiChar;'#10'{$ELSE}'#10'    B: Byte;'#10'{$IFEND}'#10'  end;'#10'implementation'#10'end.';
  cInheritedGeneric =
    'unit p3137;'#10'interface'#10'type'#10'  TA = class'#10'    function GetModel<T: class>: T;'#10 +
    '  end;'#10'  TB = class(TA)'#10'    procedure X;'#10'  end;'#10'implementation'#10 +
    'function TA.GetModel<T>: T;'#10'begin'#10'  Result := nil;'#10'end;'#10'procedure TB.X;'#10 +
    'var'#10'  O: TObject;'#10'begin'#10'  inherited GetModel<TObject>;'#10 +
    '  inherited GetModel<TObject>(1);'#10'  O := inherited GetModel<TObject>;'#10'end;'#10'end.';
  cVariantLabels =
    'unit p3138;'#10'interface'#10'const'#10'  cTwo = 2;'#10'type'#10'  TI = Integer;'#10'  TR = record'#10 +
    '    case Integer of'#10'      0: (a: Integer);'#10'      TI(1): (b: ShortString);'#10 +
    '      cTwo: (c: Byte);'#10'      3..4: (d: Word);'#10'      5, TI(6): (e: Char);'#10'  end;'#10 +
    'implementation'#10'end.';
  cEnumValues =
    'unit p3131;'#10'interface'#10'type'#10 +
    '  TE = (A, B = A, C = Ord(A) + 2, D = -1, E = High(Byte));'#10'implementation'#10'end.';
  cRecordAlignSource =
    'unit p07_record_align;'#10'interface'#10'type'#10'  TMyRecord = record'#10'    Value: Integer;'#10 +
    '  end align 16;'#10'  TDanach = Integer;'#10'implementation'#10'end.';
  cVariantAttribute =
    'unit p08_variant_attribute;'#10'interface'#10'type'#10'  TVariantRecord = record'#10'    case Byte of'#10 +
    '      1: ('#10'        Value: Double;'#10'        [Example]'#10'        ValueWithAttribute: Integer;'#10 +
    '        );'#10'  end;'#10'implementation'#10'end.';
  cGenericDefault =
    'unit p10_generic_default_param;'#10'interface'#10'type'#10'  IBaz<T> = interface'#10'  end;'#10 +
    '  TFoo = class(TObject)'#10'    procedure Bar(Baz: IBaz<string>=nil);'#10'    procedure Danach;'#10'  end;'#10 +
    'implementation'#10'procedure TFoo.Bar(Baz: IBaz<string>=nil);'#10'begin'#10 +
    '  if A < B >= C then'#10'    Exit;'#10'end;'#10'procedure TFoo.Danach;'#10'begin'#10'end;'#10'end.';
  cBinarySeparator =
    'unit p11_binary_separator;'#10'interface'#10'const'#10'  A = %_0101;'#10'  B = $_FF;'#10'  C = 1_000;'#10 +
    'implementation'#10'end.';
  cNamedKeyword =
    'unit p13_named_arg_keyword;'#10'interface'#10'implementation'#10'procedure Test(Word: OleVariant);'#10 +
    'begin'#10'  Word.Documents.Open(FileName := ''a.docx'', ReadOnly := True);'#10'  Word.Foo(Type := 1);'#10 +
    'end;'#10'end.';
  cAnonymousConvention =
    'unit p14_anon_callconv;'#10'interface'#10'implementation'#10'type'#10 +
    '  TPred = reference to function(const S: string): Boolean;'#10'procedure Use(P: TPred);'#10'begin'#10 +
    'end;'#10'procedure Test;'#10'begin'#10'  Use(function(const S: string): Boolean register'#10'    begin'#10 +
    '      Result := S = '''';'#10'    end);'#10'end;'#10'procedure Danach;'#10'begin'#10'end;'#10'end.';
  cInlineAttribute =
    'unit p15_inline_var_attribute;'#10'interface'#10'implementation'#10'procedure Test;'#10'begin'#10 +
    '  var [Weak] Obj: IInterface := nil;'#10'  var [Unsafe, Weak] A, B: TObject;'#10'end;'#10'end.';
  cEscapedMember =
    'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'    procedure &Type;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.&Type;'#10'begin'#10'end;'#10'procedure P(F: TFoo);'#10'begin'#10'  F.&Type;'#10'end;'#10'end.';

function OutlineText(const AText: string): string;
var
  mTree: TSyntaxTree;
  mOutline: TJSONArray;
begin
  mTree := TPascalParser.Parse(AText);
  try
    mOutline := TLspDocumentSymbols.BuildSymbols(mTree);
    try
      Result := mOutline.ToJSON;
    finally
      mOutline.Free;
    end;
  finally
    mTree.Free;
  end;
end;

{ TParserGapsTests }

procedure TParserGapsTests.HintBeforeInitialValue;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse('unit U;'#10'interface'#10'var'#10'  NoErrMsg: Boolean platform = False;'#10 +
    '  Weiter: Integer;'#10'implementation'#10'end.');
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.DoubleAmpersandParses;
var
  mTree: TSyntaxTree;
  mTypeNode, mMethod: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cDoubleAmpersand));
  mTree := TPascalParser.Parse(cDoubleAmpersand);
  try
    mTypeNode := TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TValue');
    Assert.IsNotNull(mTypeNode);
    mMethod := TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, '&&op_Equality');
    Assert.IsNotNull(mMethod, 'Methode im Typ');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'Danach'), 'Methode dahinter');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'TValue.&&op_Equality'), 'Rumpf');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'Zuletzt'), 'Routine am Ende');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.DoubleAmpersandKeepsIndex;
var
  U: TUnitIndex;
begin
  U := TIndexExtractor.ExtractText(cDoubleAmpersand, cMainFile, nil);
  // Der Bezeichner heißt &op_Equality; nur das erste & ist Escape.
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TValue', '&op_Equality'));
  Assert.IsFalse(TPascalTest.HasSymbol(U, 'TValue', '&&op_Equality'));
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TValue', 'Danach'));
  Assert.IsTrue(TPascalTest.HasSymbol(U, '', 'Letzte'));
  Assert.IsTrue(TPascalTest.HasSymbol(U, '', 'Zuletzt'));
end;

procedure TParserGapsTests.DoubleAmpersandOutlineAndResolve;
var
  mTree: TSyntaxTree;
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mFound: TResolvedSymbol;
  mText: string;
begin
  mText := OutlineText(cDoubleAmpersand);
  Assert.IsTrue(mText.Contains('"name":"&op_Equality"'), mText);
  Assert.IsTrue(mText.Contains('"name":"TValue.&op_Equality"'), mText);
  Assert.IsTrue(mText.Contains('"name":"Zuletzt"'), mText);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cDoubleAmpersand, cMainFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  mTree := TPascalParser.Parse(cDoubleAmpersand);
  try
    mFound := mResolver.Resolve(mTree, cMainFile, TTestSource.PositionOf(cDoubleAmpersand, 'op_Equality(Self'));
    Assert.IsTrue(mFound.Found, 'Aufruf');
    Assert.AreEqual('&op_Equality', mFound.Name);
    Assert.AreEqual('TValue', mFound.Container);
    Assert.AreEqual(4, mFound.SelectionRange.StartPos.Line);
    mFound := mResolver.Resolve(mTree, cMainFile, TTestSource.PositionOf(cDoubleAmpersand, 'op_Equality(const L, R: TValue): Boolean;'#10'begin'));
    Assert.IsTrue(mFound.Found, 'Rumpf');
    Assert.AreEqual(4, mFound.SelectionRange.StartPos.Line);
  finally
    mTree.Free;
    mResolver.Free;
  end;
  mIndex := nil;
end;

procedure TParserGapsTests.EscapedMemberResolves;
var
  U: TUnitIndex;
  mTree: TSyntaxTree;
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mFound: TResolvedSymbol;
  mText: string;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cEscapedMember));
  U := TIndexExtractor.ExtractText(cEscapedMember, cMainFile, nil);
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TFoo', 'Type'));
  mText := OutlineText(cEscapedMember);
  Assert.IsTrue(mText.Contains('"name":"Type"'), mText);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(U);
  mResolver := TNameResolver.Create(mIndex);
  mTree := TPascalParser.Parse(cEscapedMember);
  try
    mFound := mResolver.Resolve(mTree, cMainFile, TTestSource.PositionOf(cEscapedMember, 'Type;'#10'end;'#10'end.'));
    Assert.IsTrue(mFound.Found);
    Assert.AreEqual('Type', mFound.Name);
    Assert.AreEqual('TFoo', mFound.Container);
    Assert.AreEqual(4, mFound.SelectionRange.StartPos.Line);
    Assert.AreEqual(14, mFound.SelectionRange.StartPos.Character);
  finally
    mTree.Free;
    mResolver.Free;
  end;
  mIndex := nil;
end;

procedure TParserGapsTests.PlainAndSourceNames;
begin
  Assert.AreEqual('begin', TPascalLexer.PlainName('&begin'));
  Assert.AreEqual('&op_Equality', TPascalLexer.PlainName('&&op_Equality'));
  Assert.AreEqual('TValue.&op_Equality', TPascalLexer.PlainName('TValue.&&op_Equality'));
  Assert.AreEqual('TFoo.Type', TPascalLexer.PlainName('TFoo.&Type'));
  Assert.AreEqual('Wert', TPascalLexer.PlainName('Wert'));
  Assert.AreEqual('&begin', TPascalLexer.SourceName('begin'));
  Assert.AreEqual('&&op_Equality', TPascalLexer.SourceName('&op_Equality'));
  Assert.AreEqual('Wert', TPascalLexer.SourceName('Wert'));
  Assert.AreEqual('', TPascalLexer.SourceName(''));
end;

procedure TParserGapsTests.EmptyRecordConstant;
var
  mTree: TSyntaxTree;
  mDecl: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cEmptyRecord));
  mTree := TPascalParser.Parse(cEmptyRecord);
  try
    mDecl := TPascalTest.Find(mTree.Root, TSyntaxKind.ConstDecl, 'Empty');
    Assert.IsNotNull(mDecl);
    Assert.AreEqual<TSyntaxKind>(TSyntaxKind.ParenExpr, mDecl[mDecl.ChildCount - 1].Kind);
    Assert.AreEqual(0, mDecl[mDecl.ChildCount - 1].ChildCount);
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.ConstDecl, 'Ordinal'), 'Klassenkonstante');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.ConstDecl, 'Lokal'), 'lokale Konstante');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'P'), 'Routine dahinter');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.EmptyParenOnlyAsInitializer;
begin
  Assert.AreNotEqual('', TPascalTest.Diagnostics('unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10 +
    '  R: TRec;'#10'begin'#10'  R := ();'#10'end;'#10'end.'));
  Assert.AreNotEqual('', TPascalTest.Diagnostics('unit U;'#10'interface'#10'const'#10'  C = ();'#10'implementation'#10'end.'));
end;

procedure TParserGapsTests.FunctionResolutionWithoutResultType;
var
  mTree: TSyntaxTree;
  mHeader: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cFunctionResolution));
  Assert.AreEqual('', TPascalTest.Diagnostics(cGenericResolution));
  mTree := TPascalParser.Parse(cGenericResolution);
  try
    mHeader := TPascalTest.Find(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TGenerator'), TSyntaxKind.RoutineHeader, '');
    Assert.IsNotNull(mHeader);
    Assert.IsTrue(mHeader.IsMethodResolution, mHeader.Name);
    Assert.AreEqual('Bind', mHeader.ResolutionTarget);
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineHeader, 'Bind'), 'Methode dahinter');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.FunctionWithoutResultStillReported;
begin
  Assert.Contains(TPascalTest.Diagnostics('unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'    function GetX;'#10 +
    '  end;'#10'implementation'#10'end.'), 'E2023');
end;

procedure TParserGapsTests.ClassThreadVar;
var
  U: TUnitIndex;
  mSymbol: TIndexSymbol;
  mDirective: string;
  mClassField: Boolean;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cClassThreadVarSource));
  U := TIndexExtractor.ExtractText(cClassThreadVarSource, cMainFile, nil);
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TFoo', 'Current'));
  // Das Feld ist ein Klassenfeld wie bei class var.
  mClassField := False;
  for mSymbol in U.Symbols do
  begin
    if SameText(mSymbol.Container, 'TFoo') and SameText(mSymbol.Name, 'FCurrent') then
    begin
      for mDirective in mSymbol.Directives do
      begin
        mClassField := mClassField or SameText(mDirective, 'class');
      end;
    end;
  end;
  Assert.IsTrue(mClassField);
end;

procedure TParserGapsTests.ClassOperatorKeywordNames;
var
  mTree: TSyntaxTree;
  mTypeNode: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cOperatorIn));
  mTree := TPascalParser.Parse(cOperatorIn);
  try
    mTypeNode := TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TSet');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'In'), 'In');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'And'), 'And');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'Not'), 'Not');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'Shl'), 'Shl');
    Assert.IsNotNull(TPascalTest.Find(mTypeNode, TSyntaxKind.RoutineHeader, 'Danach'), 'Danach');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'TSet.In'), 'Rumpf');
  finally
    mTree.Free;
  end;
  Assert.IsTrue(TPascalTest.HasSymbol(TIndexExtractor.ExtractText(cOperatorIn, cMainFile, nil), 'TSet', 'In'));
end;

procedure TParserGapsTests.CodepageString;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cCodepageSource));
  mTree := TPascalParser.Parse(cCodepageSource);
  try
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'WinAnsiString'));
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'RawUnicode'));
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'W'));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.RecordAlign;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cRecordAlignSource));
  mTree := TPascalParser.Parse(cRecordAlignSource);
  try
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RecordType, ''));
    Assert.IsNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeReference, 'align'), 'align ist kein Typ');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TDanach'));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.AttributeInVariantPart;
var
  U: TUnitIndex;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cVariantAttribute));
  U := TIndexExtractor.ExtractText(cVariantAttribute, cMainFile, nil);
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TVariantRecord', 'Value'));
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TVariantRecord', 'ValueWithAttribute'));
end;

procedure TParserGapsTests.GenericDefaultParameter;
var
  mTree: TSyntaxTree;
  mParameter: TSyntaxNode;
begin
  // Der Ausdruck A < B >= C im Rumpf bleibt ein Vergleich, nur die Typen der Parameter teilen >=.
  Assert.AreEqual('', TPascalTest.Diagnostics(cGenericDefault));
  mTree := TPascalParser.Parse(cGenericDefault);
  try
    mParameter := TPascalTest.Find(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TFoo'), TSyntaxKind.Parameter, 'Baz');
    Assert.IsNotNull(mParameter);
    Assert.IsNotNull(TPascalTest.Find(mParameter, TSyntaxKind.GenericArgs, ''), 'IBaz<string>');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'TFoo.Danach'), 'Routine dahinter');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.BinaryWithLeadingSeparator;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cBinarySeparator));
end;

procedure TParserGapsTests.NamedArgumentWithKeyword;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cNamedKeyword));
end;

procedure TParserGapsTests.AnonymousMethodWithCallingConvention;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cAnonymousConvention));
  mTree := TPascalParser.Parse(cAnonymousConvention);
  try
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.AnonymousMethod, 'function'));
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'Danach'), 'Routine dahinter');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.InlineVariableWithAttribute;
var
  mTree: TSyntaxTree;
  mVariable: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cInlineAttribute));
  mTree := TPascalParser.Parse(cInlineAttribute);
  try
    mVariable := TPascalTest.Find(mTree.Root, TSyntaxKind.InlineVar, 'Obj');
    Assert.IsNotNull(mVariable);
    Assert.AreEqual(2, mVariable.ChildCount);
    Assert.AreEqual(Ord(TSyntaxKind.TypeReference), Ord(mVariable[0].Kind));
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.InlineVar, 'A,B'));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.RecordAlignExpression;
var
  mTree: TSyntaxTree;
  mRecord: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cAlignExpression));
  mTree := TPascalParser.Parse(cAlignExpression);
  try
    Assert.IsNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'align'), 'align ist kein Typ');
    Assert.IsNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeReference, 'align'), 'align ist kein Typ');
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TDanach'));
    mRecord := TPascalTest.Find(TPascalTest.Find(mTree.Root, TSyntaxKind.TypeDecl, 'TR3'), TSyntaxKind.RecordType, '');
    Assert.AreEqual('A', TPascalTest.ChildNames(mRecord, TSyntaxKind.Field));
    Assert.AreEqual('align', TPascalTest.ChildNames(mRecord, TSyntaxKind.Directive));
    Assert.IsNotNull(TPascalTest.Find(mRecord, TSyntaxKind.Identifier, 'cAlignSize'), 'Konstante im Baum');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.AsmDoubleQuotedString;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cAsmQuote));
  mTree := TPascalParser.Parse(cAsmQuote);
  try
    Assert.IsNotNull(TPascalTest.Find(mTree.Root, TSyntaxKind.RoutineDecl, 'Danach'), 'Routine dahinter');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.DeclaredBuiltinType;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.ParseActive(cDeclaredBuiltin, []);
  try
    Assert.AreEqual('A', TPascalTest.ChildNames(TPascalTest.Find(mTree.Root, TSyntaxKind.RecordType, ''),
      TSyntaxKind.Field));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.InheritedGenericCall;
var
  mTree: TSyntaxTree;
  mInherited: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cInheritedGeneric));
  mTree := TPascalParser.Parse(cInheritedGeneric);
  try
    mInherited := TPascalTest.Find(mTree.Root, TSyntaxKind.InheritedExpr, 'GetModel');
    Assert.IsNotNull(mInherited);
    Assert.IsNotNull(TPascalTest.Find(mInherited, TSyntaxKind.GenericArgs, ''), 'Typargument im Baum');
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.VariantLabelExpressions;
var
  mTree: TSyntaxTree;
  mVariant: TSyntaxNode;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cVariantLabels));
  mTree := TPascalParser.Parse(cVariantLabels);
  try
    mVariant := TPascalTest.Find(mTree.Root, TSyntaxKind.VariantPart, '');
    Assert.AreEqual('0,TI(1),cTwo,3..4,5, TI(6)', TPascalTest.ChildNames(mVariant, TSyntaxKind.CaseItem));
    Assert.IsNotNull(TPascalTest.Find(mVariant, TSyntaxKind.Field, 'b'));
    Assert.IsNotNull(TPascalTest.Find(mVariant, TSyntaxKind.Field, 'e'));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.EnumValueBelowName;
var
  mTree: TSyntaxTree;
  mEnum: TSyntaxNode;
  U: TUnitIndex;
  mSymbol: TIndexSymbol;
  mCount: Integer;
  mText: string;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cEnumValues));
  mTree := TPascalParser.Parse(cEnumValues);
  try
    mEnum := TPascalTest.Find(mTree.Root, TSyntaxKind.EnumType, '');
    Assert.AreEqual(5, mEnum.ChildCount);
    Assert.AreEqual('A,B,C,D,E', TPascalTest.ChildNames(mEnum, TSyntaxKind.Identifier));
    Assert.AreEqual(0, mEnum[0].ChildCount, 'A ohne Wert');
    Assert.AreEqual('A', TPascalTest.ChildNames(mEnum[1], TSyntaxKind.Identifier), 'Wert von B');
    Assert.AreEqual(1, mEnum[2].ChildCount, 'Wert von C');
    Assert.AreEqual(1, mEnum[3].ChildCount, 'Wert von D');
  finally
    mTree.Free;
  end;
  U := TIndexExtractor.ExtractText(cEnumValues, cMainFile, nil);
  mCount := 0;
  for mSymbol in U.Symbols do
  begin
    if SameText(mSymbol.Name, 'A') then
    begin
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(1, mCount, 'A einmal im Index');
  Assert.IsTrue(TPascalTest.HasSymbol(U, 'TE', 'E'));
  mText := OutlineText(cEnumValues);
  Assert.AreEqual(1, Integer(Length(mText.Split(['"name":"A"']))) - 1, mText);
end;

/// <summary>Optionen mit Include-Dateien aus festen Texten (Name=Inhalt).</summary>
function IncludeOptions: TPreprocessorOptions;
begin
  Result := TPascalPreprocessor.EditorOptions(nil, cMainFile,
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    begin
      AFileName := 'C:\P\' + AName;
      Result := True;
      if SameText(AName, 'c33uses.inc') then
      begin
        AText := ', Classes';
      end
      else if SameText(AName, 'c33anc.inc') then
      begin
        AText := 'TObject';
      end
      else if SameText(AName, 'fields.inc') then
      begin
        AText := 'A: Integer;'#10'B: string;';
      end
      else if SameText(AName, 'body.inc') then
      begin
        AText := 'X := 1;';
      end
      else if SameText(AName, 'broken.inc') then
      begin
        AText := 'X := ;';
      end
      else
      begin
        Result := False;
      end;
    end);
end;

function ActiveErrors(const AText: string): string;
var
  mDiagnostics: TArray<TSyntaxDiagnostic>;
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := '';
  if TPascalParser.ActiveDiagnostics(AText, IncludeOptions, mDiagnostics) then
  begin
    for mDiagnostic in mDiagnostics do
    begin
      Result := Result + IntToStr(mDiagnostic.StartPos.Line + 1) + ' ';
    end;
  end;
  Result := Trim(Result);
end;

procedure TParserGapsTests.IncludedCodeInTree;
const
  cSource = 'unit U;'#10'interface'#10'uses'#10'  SysUtils {$I c33uses.inc};'#10'type'#10 +
    '  TX = class({$I c33anc.inc})'#10'  end;'#10'  TR = record'#10'    {$I fields.inc}'#10'  end;'#10 +
    'implementation'#10'procedure P;'#10'var'#10'  X: Integer;'#10'begin'#10'  {$I body.inc}'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mProcessed: TPreprocessorResult;
  mClasses, mRecord: TSyntaxNode;
begin
  mTree := TPascalParser.ParseActive(cSource, IncludeOptions, nil, mProcessed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
    mClasses := TPascalTest.Find(mTree.Root, TSyntaxKind.UsedUnit, 'Classes');
    Assert.IsNotNull(mClasses, 'Classes in uses');
    Assert.AreEqual(3, mClasses.StartPos.Line, 'an der Stelle des {$I}');
    Assert.AreEqual(11, mClasses.StartPos.Character);
    Assert.IsNotNull(TPascalTest.Find(TPascalTest.Find(mTree.Root, TSyntaxKind.ClassType, ''),
      TSyntaxKind.TypeReference, 'TObject'), 'Vorfahr');
    mRecord := TPascalTest.Find(mTree.Root, TSyntaxKind.RecordType, '');
    Assert.AreEqual('A,B', TPascalTest.ChildNames(mRecord, TSyntaxKind.Field));
    Assert.IsNotNull(TPascalTest.Find(TPascalTest.Find(mTree.Root, TSyntaxKind.ImplementationSection, ''),
      TSyntaxKind.AssignStatement, ''), 'Anweisung');
    Assert.AreEqual(4, Integer(Length(mTree.IncludeRanges)));
  finally
    mTree.Free;
  end;
end;

procedure TParserGapsTests.IncludedCodeKeepsLaterErrors;
const
  cHead = 'unit U;'#10'interface'#10'uses'#10'  SysUtils {$I c33uses.inc};'#10'implementation'#10 +
    'procedure P;'#10'begin'#10;
begin
  Assert.AreEqual('', ActiveErrors(cHead + '  {$I body.inc}'#10'end;'#10'end.'));
  // Früher schnitt das erste Code-Include alle späteren Meldungen ab.
  Assert.AreEqual('8', ActiveErrors(cHead + '  X := ;'#10'end;'#10'end.'));
  // Ein Fehler im eingebundenen Code gehört zur eingebundenen Datei.
  Assert.AreEqual('', ActiveErrors(cHead + '  {$I broken.inc}'#10'end;'#10'end.'));
end;

procedure TParserGapsTests.AbsoluteFlag;
const
  cSource = 'unit U;'#10'interface'#10'var'#10'  G: Integer;'#10'  H: Cardinal absolute G;'#10 +
    '  K: Integer = 1;'#10'implementation'#10'procedure P;'#10'var'#10'  A: Integer;'#10 +
    '  B: Byte absolute A;'#10'begin'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('', TPascalTest.Diagnostics(cSource));
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.IsFalse(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'G').IsAbsolute, 'G');
    Assert.IsTrue(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'H').IsAbsolute, 'H');
    Assert.IsFalse(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'K').IsAbsolute, 'K');
    Assert.IsFalse(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'A').IsAbsolute, 'A');
    Assert.IsTrue(TPascalTest.Find(mTree.Root, TSyntaxKind.VarDecl, 'B').IsAbsolute, 'B');
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TParserGapsTests);

end.
