/// <summary>Tests zu Lsp.Internals.ConditionTypes (#3927): Typen der Werte in einer Bedingung.</summary>
/// <remarks>
/// Die Urteile über ganze Ausdrücke prüft Lsp.Internals.ConditionSafety.Tests; hier stehen Art, Klassenoperatoren und
/// Element einzelner Deklarationen.</remarks>
unit Lsp.Internals.ConditionTypes.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLspConditionTypesTests = class
  private
    FIndex: ISymbolIndex;
    /// <summary>Typ des Namens AName in der Bedingung von TKiste.Lauf: Art, dahinter "!" bei Klassenoperatoren und
    /// ">" mit dem Element.</summary>
    function TypeOf(const AName: string): string;
    /// <summary>Erwartet den Typ AExpected für jeden Namen aus ANames.</summary>
    procedure Expect(const AExpected: string; const ANames: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KindsOfNamedTypes;
    [Test]
    procedure KindsOfNamelessTypes;
    [Test]
    procedure ElementsOfArraysAndPointers;
    [Test]
    procedure OperatorsBehindAliases;
    [Test]
    procedure TypeParametersStayUnknown;
    [Test]
    procedure BuiltinTypes;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.TypeKinds,
  Atlas.Tests.SourceText,
  Lsp.Internals.ConditionTypes;

const
  cFile = 'C:\P\Kiste.pas';
  cSource =
    'unit Kiste;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TArt = (arA, arB);'#10 +
    '  T = class end;'#10 +
    '  TBetrag = record'#10 +
    '    Cent: Integer;'#10 +
    '    class operator Equal(const A, B: TBetrag): Boolean;'#10 +
    '  end;'#10 +
    '  TGeld = TBetrag;'#10 +
    '  TPunkt = packed record'#10 +
    '    X: Integer;'#10 +
    '  end;'#10 +
    '  PPunkt = ^TPunkt;'#10 +
    '  TLauf = reference to procedure;'#10 +
    '  TKiste<T> = class'#10 +
    '    FArt: TArt;'#10 +
    '    FGeld: TGeld;'#10 +
    '    FPunkt: TPunkt;'#10 +
    '    FZeiger: PPunkt;'#10 +
    '    FLauf: TLauf;'#10 +
    '    FKlasse: TKiste<T>;'#10 +
    '    FInhalt: T;'#10 +
    '    FReihe: array of T;'#10 +
    '    FFeld: array[0..1, TArt] of TGeld;'#10 +
    '    FNamen: TArray<string>;'#10 +
    '    FFremd: TNichtDa;'#10 +
    '    procedure Lauf(const AWerte: array of Byte; AInhalt: T);'#10 +
    '  end;'#10 +
    'const'#10 +
    '  cMax = 3;'#10 +
    '  cNamen: array[TArt] of string = (''a'', ''b'');'#10 +
    'implementation'#10 +
    'procedure TKiste<T>.Lauf(const AWerte: array of Byte; AInhalt: T);'#10 +
    'var'#10 +
    '  LZiel: ^TPunkt;'#10 +
    '  LTeil: 1..7;'#10 +
    '  LMenge: set of TArt;'#10 +
    '  LRecord: record A: Integer; end;'#10 +
    '  LProc: procedure of object;'#10 +
    '  LText: string[20];'#10 +
    '  LLose: OleVariant;'#10 +
    'begin'#10 +
    '  if @@ = 1 then ;'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>Name der Art AKind.</summary>
function KindName(AKind: TResolvedTypeKind): string;
begin
  Result := GetEnumName(TypeInfo(TResolvedTypeKind), Ord(AKind));
end;

{ TLspConditionTypesTests }

procedure TLspConditionTypesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cSource.Replace('@@', 'cMax'), cFile, nil));
end;

procedure TLspConditionTypesTests.TearDown;
begin
  FIndex := nil;
end;

function TLspConditionTypesTests.TypeOf(const AName: string): string;
var
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mTypes: TLspConditionTypes;
  mPosition: TTextPosition;
  mType: TLspValueType;
begin
  mText := cSource.Replace('@@', AName);
  mPosition := TTextPosition.Create(TTestSource.LineOf(mText, '  if '), 5);
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mResolver := TNameResolver.Create(FIndex);
    try
      mTypes := TLspConditionTypes.Create(mResolver, mTree, cFile);
      try
        mTypes.EnterScope(mTree.InnermostAt(mText.IndexOf('  if ') + 5));
        mType := mTypes.OfSymbol(mResolver.Resolve(mTree, cFile, mPosition));
        Result := KindName(mType.Kind);
        if mType.Operators then
        begin
          Result := Result + '!';
        end;
        if mType.Element <> '' then
        begin
          Result := Result + '>' + KindName(mTypes.ElementOf(mType).Kind);
        end;
      finally
        mTypes.Free;
      end;
    finally
      mResolver.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspConditionTypesTests.Expect(const AExpected: string; const ANames: TArray<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    Assert.AreEqual(AExpected, TypeOf(mName), mName);
  end;
end;

procedure TLspConditionTypesTests.KindsOfNamedTypes;
begin
  Expect('Enumeration', ['FArt']);
  Expect('Record_', ['FPunkt']);
  Expect('Class_', ['FKlasse']);
  Expect('Procedure_', ['FLauf']);
  Expect('Variant_', ['LLose']);
  Expect('Unknown', ['FFremd', 'GibtEsNicht']);
end;

procedure TLspConditionTypesTests.KindsOfNamelessTypes;
begin
  Expect('Set_', ['LMenge']);
  Expect('Record_', ['LRecord']);
  Expect('Procedure_', ['LProc']);
  Expect('String_', ['LText']);
  // Teilbereich, Konstante ohne Typ und Aufzählungswert sind einfache Werte.
  Expect('Integer_', ['LTeil', 'cMax', 'arA']);
end;

procedure TLspConditionTypesTests.ElementsOfArraysAndPointers;
begin
  Expect('Array_>Integer_', ['AWerte']);
  Expect('Array_>String_', ['FNamen', 'cNamen']);
  // Zwei Dimensionen: Ein Index lässt ein Array übrig.
  Expect('Array_>Array_', ['FFeld']);
  Expect('Pointer_>Record_', ['FZeiger', 'LZiel']);
end;

procedure TLspConditionTypesTests.OperatorsBehindAliases;
begin
  Expect('Record_!', ['FGeld']);
end;

procedure TLspConditionTypesTests.TypeParametersStayUnknown;
begin
  // Die Unit hat auch eine Klasse T.
  Expect('Unknown', ['FInhalt', 'AInhalt']);
  Expect('Array_>Unknown', ['FReihe']);
end;

procedure TLspConditionTypesTests.BuiltinTypes;
begin
  Assert.AreEqual('Integer_', KindName(TLspConditionTypes.OfBuiltin('System.Integer').Kind));
  Assert.AreEqual('Interface_', KindName(TLspConditionTypes.OfBuiltin('IInterface').Kind));
  Assert.AreEqual('Class_', KindName(TLspConditionTypes.OfBuiltin('TObject').Kind));
  Assert.AreEqual('Char', TLspConditionTypes.OfBuiltin('PChar').Element);
  Assert.IsFalse(TLspConditionTypes.OfBuiltin('TNichtDa').Known);
end;

end.
