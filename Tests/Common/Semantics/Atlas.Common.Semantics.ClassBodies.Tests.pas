unit Atlas.Common.Semantics.ClassBodies.Tests;

// Rümpfe einer Klasse (#1834): Gestalt aus der Deklaration, Rang beim Ordnen
// (#1836), Vorbefüllung (#1837) und Kommentar um die Rümpfe (#1835).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TClassBodiesTests = class
  public
    [Test]
    procedure ReadsShape;
    [Test]
    procedure RanksLifecycleAccessorsOverrides;
    [Test]
    procedure ReadsParameterNames;
    [Test]
    procedure StubsForOverridesAndAccessors;
    [Test]
    procedure NoStubsWithoutMatchingField;
    [Test]
    procedure WrapsWithTypeComment;
    [Test]
    procedure FindsExistingTypeComment;
    /// <summary>TTypeShapes liest alle Typen in einem Durchlauf und liefert dasselbe wie TTypeShape.Read je Typ.
    /// </summary>
    [Test]
    procedure TypeShapesMatchRead;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.TypeComments,
  Atlas.Common.Semantics.ClassBodies;

const
  cQuelle =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  /// <summary>Kunde mit Adresse.</summary>'#10 +
    '  TKunde = class(TComponent)'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '    FAlter: Int64;'#10 +
    '    function GetName: string;'#10 +
    '    procedure SetName(const AValue: string);'#10 +
    '    function GetAlter: Integer;'#10 +
    '    function GetPosten(AIndex: Integer): string;'#10 +
    '  public'#10 +
    '    constructor Create(AOwner: TComponent); override;'#10 +
    '    destructor Destroy; override;'#10 +
    '    procedure AfterConstruction; override;'#10 +
    '    class constructor Init;'#10 +
    '    procedure Loaded; override;'#10 +
    '    property Name: string read GetName write SetName;'#10 +
    '    property Alter: Integer read GetAlter;'#10 +
    '    property Posten[AIndex: Integer]: string read GetPosten;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

function Shape: TTypeShape;
begin
  Result := TTypeShape.Read(TIndexExtractor.ExtractText(cQuelle, 'U.pas', nil), cQuelle.Split([#10]), 'TKunde');
end;

{ TClassBodiesTests }

procedure TClassBodiesTests.TypeShapesMatchRead;
const
  cZwei =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  /// <summary>Erster.</summary>'#10 +
    '  TEins = class(TBasis)'#10 +
    '  private'#10 +
    '    FA: Integer;'#10 +
    '    function GetA: Integer;'#10 +
    '  public'#10 +
    '    property A: Integer read GetA;'#10 +
    '  type'#10 +
    '    TInnen = record'#10 +
    '      FB: string;'#10 +
    '    end;'#10 +
    '  end;'#10 +
    '  TZwei = record'#10 +
    '    FC: Double;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
var
  mUnit: TUnitIndex;
  mLines: TArray<string>;
  mShapes: TTypeShapes;
  mName: string;
  mRead, mOne: TTypeShape;
  mIndex: Integer;
begin
  mUnit := TIndexExtractor.ExtractText(cZwei, 'U.pas', nil);
  mLines := cZwei.Split([#10]);
  mShapes := TTypeShapes.Create(mUnit, mLines);
  try
    for mName in TArray<string>.Create('TEins', 'teins', 'TEins.TInnen', 'TZwei', 'TFehlt') do
    begin
      mRead := TTypeShape.Read(mUnit, mLines, mName);
      mOne := mShapes.ShapeOf(mName);
      Assert.AreEqual(mRead.TypeName, mOne.TypeName, mName);
      Assert.AreEqual(mRead.IsClass, mOne.IsClass, mName + ' IsClass');
      Assert.AreEqual(mRead.Ancestor, mOne.Ancestor, mName + ' Ancestor');
      Assert.AreEqual(mRead.Summary, mOne.Summary, mName + ' Summary');
      Assert.AreEqual(Integer(Length(mRead.Fields)), Integer(Length(mOne.Fields)), mName + ' Felder');
      for mIndex := 0 to High(mRead.Fields) do
      begin
        Assert.AreEqual(mRead.Fields[mIndex].Name, mOne.Fields[mIndex].Name, mName + ' Feld');
      end;
      Assert.AreEqual(Integer(Length(mRead.Properties)), Integer(Length(mOne.Properties)), mName + ' Properties');
      for mIndex := 0 to High(mRead.Properties) do
      begin
        Assert.AreEqual(mRead.Properties[mIndex].ReadName, mOne.Properties[mIndex].ReadName, mName + ' read');
      end;
    end;
    Assert.AreEqual('TBasis', mShapes.ShapeOf('TEins').Ancestor);
    Assert.AreEqual(1, Integer(Length(mShapes.ShapeOf('TZwei').Fields)));
  finally
    mShapes.Free;
  end;
end;

procedure TClassBodiesTests.ReadsShape;
var
  mKunde: TTypeShape;
  mFieldType: string;
begin
  mKunde := Shape;
  Assert.AreEqual('TKunde', mKunde.TypeName);
  Assert.IsTrue(mKunde.IsClass);
  Assert.AreEqual('TComponent', mKunde.Ancestor);
  Assert.AreEqual('Kunde mit Adresse.', mKunde.Summary);
  Assert.AreEqual(3, Integer(Length(mKunde.Properties)));
  Assert.AreEqual('GetName', mKunde.Properties[0].ReadName);
  Assert.AreEqual('SetName', mKunde.Properties[0].WriteName);
  Assert.IsTrue(mKunde.Properties[2].Indexed);
  Assert.IsTrue(mKunde.FieldType('FName', mFieldType));
  Assert.AreEqual('string', mFieldType);
  Assert.IsFalse(mKunde.FieldType('FGibtsNicht', mFieldType));
end;

procedure TClassBodiesTests.RanksLifecycleAccessorsOverrides;
var
  mKunde: TTypeShape;

  function Rank(const ADeclaration, AName: string): Integer;
  var
    mFound: TMethodRank;
  begin
    mFound := TClassBodies.RankOf(mKunde, ADeclaration, AName);
    Result := mFound.Group * 100 + mFound.Sub;
  end;

begin
  mKunde := Shape;
  Assert.IsTrue(Rank('class constructor Init;', 'Init') < Rank('constructor Create(AOwner: TComponent); override;',
    'Create'), 'class constructor zuerst');
  Assert.IsTrue(Rank('constructor Create(AOwner: TComponent); override;', 'Create') <
    Rank('destructor Destroy; override;', 'Destroy'));
  Assert.IsTrue(Rank('destructor Destroy; override;', 'Destroy') <
    Rank('procedure AfterConstruction; override;', 'AfterConstruction'));
  Assert.AreEqual(TClassBodies.cGroupAccessor * 100, Rank('function GetName: string;', 'GetName'));
  Assert.AreEqual(TClassBodies.cGroupAccessor * 100 + 1, Rank('procedure SetName(const AValue: string);',
    'SetName'), 'Setter direkt hinter seinem Getter');
  Assert.AreEqual(TClassBodies.cGroupAccessor * 100 + 2, Rank('function GetAlter: Integer;', 'GetAlter'));
  Assert.AreEqual(TClassBodies.cGroupOverride * 100, Rank('procedure Loaded; override;', 'Loaded'));
  Assert.AreEqual(TClassBodies.cGroupOther * 100, Rank('procedure Zeichnen;', 'Zeichnen'));
end;

procedure TClassBodiesTests.ReadsParameterNames;
var
  mNames: TArray<string>;
begin
  mNames := TClassBodies.ParameterNames('function Wert(const A, B: Integer; var C: string; out D): Integer;');
  Assert.AreEqual('A,B,C,D', string.Join(',', mNames));
  Assert.AreEqual(0, Integer(Length(TClassBodies.ParameterNames('procedure Lauf;'))));
  mNames := TClassBodies.ParameterNames('procedure Lauf(const S: string = ''a;b''; X: TArray<Integer>);');
  Assert.AreEqual('S,X', string.Join(',', mNames), 'Standardwert und Generics');
end;

procedure TClassBodiesTests.StubsForOverridesAndAccessors;
var
  mKunde: TTypeShape;

  function Stub(const ADeclaration, AName: string): string;
  begin
    Result := string.Join('|', TClassBodies.StubLines(mKunde, ADeclaration, AName, '  '));
  end;

begin
  mKunde := Shape;
  Assert.AreEqual('  inherited;', Stub('constructor Create(AOwner: TComponent); override;', 'Create'));
  Assert.AreEqual('|  inherited;', Stub('destructor Destroy; override;', 'Destroy'), 'inherited am Ende');
  Assert.AreEqual('  Result := FName;', Stub('function GetName: string;', 'GetName'));
  Assert.AreEqual('  FName := AValue;', Stub('procedure SetName(const AValue: string);', 'SetName'));
  Assert.AreEqual('  inherited Loaded;', Stub('procedure Loaded; override;', 'Loaded'));
  Assert.AreEqual('  Result := inherited Wert(A, B);', Stub('function Wert(A, B: Integer): Integer; override;',
    'Wert'));
  Assert.AreEqual('', Stub('procedure Zeichnen;', 'Zeichnen'));
end;

procedure TClassBodiesTests.NoStubsWithoutMatchingField;
var
  mKunde: TTypeShape;
begin
  mKunde := Shape;
  Assert.AreEqual(0, Integer(Length(TClassBodies.StubLines(mKunde, 'function GetAlter: Integer;', 'GetAlter', '  '))),
    'FAlter hat einen anderen Typ');
  Assert.AreEqual(0, Integer(Length(TClassBodies.StubLines(mKunde, 'function GetPosten(AIndex: Integer): string;',
    'GetPosten', '  '))), 'Array-Property');
end;

procedure TClassBodiesTests.WrapsWithTypeComment;
var
  mKunde: TTypeShape;
  mOptions: TClassBodyOptions;
begin
  mKunde := Shape;
  mOptions := TClassBodyOptions.Default;
  Assert.AreEqual('{ TKunde }'#10#10'B', TClassBodies.Wrapped(mKunde, mOptions, 'B', #10));
  mOptions.TypeComment := TTypeCommentStyle.Summary;
  Assert.AreEqual('{ TKunde: Kunde mit Adresse. }'#10#10'B', TClassBodies.Wrapped(mKunde, mOptions, 'B', #10));
  mOptions.TypeComment := TTypeCommentStyle.Region;
  Assert.AreEqual('{$REGION ''TKunde''}'#10'B'#10'{$ENDREGION}', TClassBodies.Wrapped(mKunde, mOptions, 'B', #10));
  mOptions.TypeComment := TTypeCommentStyle.Off;
  Assert.AreEqual('B', TClassBodies.Wrapped(mKunde, mOptions, 'B', #10));
end;

procedure TClassBodiesTests.FindsExistingTypeComment;
var
  mText: TArray<string>;
begin
  mText := TArray<string>.Create('implementation', '', '{ TKunde }', '', 'procedure TKunde.A;');
  Assert.IsTrue(TClassBodies.HasTypeComment(mText, 0, 'TKunde'));
  Assert.IsFalse(TClassBodies.HasTypeComment(mText, 3, 'TKunde'), 'erst ab AFromLine');
  Assert.IsFalse(TClassBodies.HasTypeComment(mText, 0, 'TAnders'));
end;

initialization
  TDUnitX.RegisterTestFixture(TClassBodiesTests);

end.
