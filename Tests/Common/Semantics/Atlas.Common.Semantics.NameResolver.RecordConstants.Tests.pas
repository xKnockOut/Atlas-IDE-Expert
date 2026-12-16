unit Atlas.Common.Semantics.NameResolver.RecordConstants.Tests;

// Tests der Feldnamen in typisierten Record-Konstanten (#3984): (De: 'Hallo'; En: 'Hello') meint die Felder des
// Record-Typs der Konstante, auch in Arrays von Records, in verschachtelten Records und bei Record-Typen aus anderen
// Units. Ein Feldname, den der Record nicht hat, löst nicht auf, auch wenn es einen gleichnamigen Bezeichner gibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  [TestFixture]
  TRecordConstantFieldTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function ResolveAllAt(const AMarker: string): TArray<TResolvedSymbol>;
    procedure AssertField(const AMarker, AContainer, AName: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SimpleRecordFieldIsField;
    /// <summary>array[TArt] of TText mit TText aus einer anderen Unit: wie die Texttabellen von Atlas.</summary>
    [Test]
    procedure ArrayOfRecordsFieldIsField;
    [Test]
    procedure NestedRecordFieldIsField;
    /// <summary>Typ-Alias eines Arrays und ein zweidimensionales Array: je Dimension eine Klammerebene.</summary>
    [Test]
    procedure ArrayAliasAndDimensionsAreFollowed;
    /// <summary>Zahl gibt es als Konstante, aber nicht als Feld von TPunkt: kein Treffer.</summary>
    [Test]
    procedure UnknownFieldStaysUnresolved;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText;

const
  cHauptFile = 'C:\P\Haupt.pas';

  cUnitTexte =
    'unit Texte;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TText = record'#10 +
    '    De: string;'#10 +
    '    En: string;'#10 +
    '    function Text: string;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'function TText.Text: string; begin Result := De; end;'#10 +
    'end.';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Texte;'#10 +
    'type'#10 +
    '  TArt = (Eins, Zwei);'#10 +
    '  TPunkt = record'#10 +
    '    X, Y: Integer;'#10 +
    '  end;'#10 +
    '  TLinie = record'#10 +
    '    Start: TPunkt;'#10 +
    '    Ende: TPunkt;'#10 +
    '    Farbe: Integer;'#10 +
    '  end;'#10 +
    '  TPunkte = array[TArt] of TPunkt;'#10 +
    'const'#10 +
    '  Zahl = 1;'#10 +
    '  cPunkt: TPunkt = (X: 1; Y: 2);'#10 +
    '  cTexte: array[TArt] of TText = ('#10 +
    '    (De: ''Eins''; En: ''One''),'#10 +
    '    (De: ''Zwei''; En: ''Two''));'#10 +
    '  cLinie: TLinie = (Start: (X: 10; Y: 11); Ende: (X: 12; Y: 13); Farbe: 7);'#10 +
    '  cPunkte: TPunkte = ((X: 20; Y: 21), (X: 22; Y: 23));'#10 +
    '  cFeld: array[0..1, 0..1] of TPunkt = (((X: 30; Y: 0), (X: 31; Y: 0)), ((X: 32; Y: 0), (X: 33; Y: 0)));'#10 +
    '  cFalsch: TPunkt = (X: 40; Zahl: 41);'#10 +
    'implementation'#10 +
    'end.';

{ TRecordConstantFieldTests }

procedure TRecordConstantFieldTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitTexte, 'C:\P\Texte.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TRecordConstantFieldTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

function TRecordConstantFieldTests.ResolveAllAt(const AMarker: string): TArray<TResolvedSymbol>;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    Result := FResolver.ResolveAll(mTree, cHauptFile, TTestSource.PositionOf(cUnitHaupt, AMarker));
  finally
    mTree.Free;
  end;
end;

procedure TRecordConstantFieldTests.AssertField(const AMarker, AContainer, AName: string);
var
  mResults: TArray<TResolvedSymbol>;
begin
  mResults := ResolveAllAt(AMarker);
  Assert.AreEqual(1, Integer(Length(mResults)), AMarker);
  Assert.AreEqual(AName, mResults[0].Name, AMarker);
  Assert.AreEqual(AContainer, mResults[0].Container, AMarker);
  Assert.AreEqual(Ord(TIndexSymbolKind.Field), Ord(mResults[0].SymbolKind), AMarker);
end;

procedure TRecordConstantFieldTests.SimpleRecordFieldIsField;
begin
  AssertField('X: 1; Y: 2', 'TPunkt', 'X');
  AssertField('Y: 2)', 'TPunkt', 'Y');
end;

procedure TRecordConstantFieldTests.ArrayOfRecordsFieldIsField;
var
  mResults: TArray<TResolvedSymbol>;
begin
  AssertField('De: ''Eins''', 'TText', 'De');
  AssertField('En: ''Two''', 'TText', 'En');
  mResults := ResolveAllAt('De: ''Zwei''');
  Assert.AreEqual(1, Integer(Length(mResults)));
  Assert.AreEqual('Texte', mResults[0].UnitName);
end;

procedure TRecordConstantFieldTests.NestedRecordFieldIsField;
begin
  AssertField('Start: (X', 'TLinie', 'Start');
  AssertField('X: 10', 'TPunkt', 'X');
  AssertField('Y: 13', 'TPunkt', 'Y');
  AssertField('Farbe: 7', 'TLinie', 'Farbe');
end;

procedure TRecordConstantFieldTests.ArrayAliasAndDimensionsAreFollowed;
begin
  AssertField('X: 22', 'TPunkt', 'X');
  AssertField('Y: 21', 'TPunkt', 'Y');
  AssertField('X: 33', 'TPunkt', 'X');
end;

procedure TRecordConstantFieldTests.UnknownFieldStaysUnresolved;
begin
  AssertField('X: 40', 'TPunkt', 'X');
  Assert.AreEqual(0, Integer(Length(ResolveAllAt('Zahl: 41'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TRecordConstantFieldTests);

end.
