unit Atlas.Common.Pascal.DeclarationParts.Tests;

// Tests der Teile oberster Ebene (#2154, #2294): Methodenrümpfe gehören zu ihrem Typ (auch generisch und
// verschachtelt), Namen von Variablen und Aufzählungen, Kommentare über der Deklaration, interface oder
// implementation, Vorfahren und unit-sichtbare Mitglieder, Suche nach Offset.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Pascal.DeclarationParts;

type
  [TestFixture]
  TDeclarationPartsTests = class
  private
    FParts: TArray<TDeclarationPart>;
    FText: string;
    procedure Collect(const AText: string);
    function PartNamed(const AName: string): TDeclarationPart;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MethodBodiesBelongToTheirType;
    [Test]
    procedure GenericAndNestedOwners;
    [Test]
    procedure VariablesAndEnumsDeclareAllNames;
    [Test]
    procedure LeadingCommentsCountToThePart;
    [Test]
    procedure SectionsAndBodies;
    [Test]
    procedure AncestorsAndUnitVisibleMembers;
    [Test]
    procedure InitializationIsOnePart;
    [Test]
    procedure PartAtFindsContainingPart;
    [Test]
    procedure OwnerOfDropsTypeParameters;
    [Test]
    procedure TypesCarryTheirShape;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

const
  cUnit =
    'unit Probe;' + sLineBreak +
    'interface' + sLineBreak +
    'type' + sLineBreak +
    '  TState = (stIdle, stBusy);' + sLineBreak +
    '  /// <summary>Basis.</summary>' + sLineBreak +
    '  TBase = class(TObject, IInterface)' + sLineBreak +
    '  private' + sLineBreak +
    '    FCount: Integer;' + sLineBreak +
    '    procedure Hidden;' + sLineBreak +
    '  strict private' + sLineBreak +
    '    FSecret: Integer;' + sLineBreak +
    '  public' + sLineBreak +
    '    procedure Run;' + sLineBreak +
    '  end;' + sLineBreak +
    '  TBox<T> = class' + sLineBreak +
    '    procedure Put(const AValue: T);' + sLineBreak +
    '  end;' + sLineBreak +
    'var' + sLineBreak +
    '  GFirst, GSecond: Integer;' + sLineBreak +
    'procedure Visible;' + sLineBreak +
    'implementation' + sLineBreak +
    'const' + sLineBreak +
    '  cLimit = 3;' + sLineBreak +
    '' + sLineBreak +
    '// Hilfe für Visible.' + sLineBreak +
    'procedure Helper;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'procedure Visible;' + sLineBreak +
    'begin' + sLineBreak +
    '  Helper;' + sLineBreak +
    'end;' + sLineBreak +
    'procedure TBase.Hidden;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'procedure TBase.Run;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'procedure TBox<T>.Put(const AValue: T);' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'initialization' + sLineBreak +
    '  Visible;' + sLineBreak +
    'end.' + sLineBreak;

{ TDeclarationPartsTests }

procedure TDeclarationPartsTests.TearDown;
begin
  FParts := nil;
  FText := '';
end;

procedure TDeclarationPartsTests.Collect(const AText: string);
var
  mTree: TSyntaxTree;
begin
  FText := AText;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    FParts := TDeclarationParts.Collect(mTree);
  finally
    mTree.Free;
  end;
end;

function TDeclarationPartsTests.PartNamed(const AName: string): TDeclarationPart;
var
  mPart: TDeclarationPart;
begin
  for mPart in FParts do
  begin
    if mPart.Name = AName then
    begin
      Exit(mPart);
    end;
  end;
  Assert.Fail('Teil fehlt: ' + AName);
  Result := Default(TDeclarationPart);
end;

procedure TDeclarationPartsTests.MethodBodiesBelongToTheirType;
begin
  Collect(cUnit);
  Assert.AreEqual('TBase', PartNamed('TBase.Run').Owner);
  Assert.AreEqual('TBase', PartNamed('TBase.Hidden').Owner);
  Assert.AreEqual('Visible', PartNamed('Visible').Owner);
end;

procedure TDeclarationPartsTests.GenericAndNestedOwners;
begin
  Collect(cUnit);
  Assert.AreEqual('TBox', PartNamed('TBox.Put').Owner);
  Assert.AreEqual('TBox', PartNamed('TBox').Owner);
  Assert.AreEqual('TOuter', TDeclarationParts.OwnerOf('TOuter.TInner.Run'));
  Assert.AreEqual('Free', TDeclarationParts.OwnerOf('Free'));
end;

procedure TDeclarationPartsTests.VariablesAndEnumsDeclareAllNames;
var
  mVar, mEnum: TDeclarationPart;
begin
  Collect(cUnit);
  mVar := PartNamed('GFirst');
  Assert.AreEqual(2, Integer(Length(mVar.Names)));
  Assert.AreEqual('GSecond', mVar.Names[1]);
  mEnum := PartNamed('TState');
  Assert.AreEqual(3, Integer(Length(mEnum.Names)));
  Assert.AreEqual('stBusy', mEnum.Names[2]);
end;

procedure TDeclarationPartsTests.LeadingCommentsCountToThePart;
var
  mBase, mHelper: TDeclarationPart;
begin
  Collect(cUnit);
  mBase := PartNamed('TBase');
  Assert.AreEqual(4, mBase.StartLine, 'beginnt bei der XML-Doku');
  Assert.IsTrue(mBase.StartOffset < mBase.DeclOffset);
  mHelper := PartNamed('Helper');
  Assert.AreEqual(24, mHelper.StartLine, 'beginnt beim Kommentar nach der Leerzeile');
  Assert.AreEqual(27, mHelper.EndLine);
  Assert.AreEqual(3, mHelper.CodeLines, 'nur Codezeilen, ohne den Kommentar darüber (#4158)');
end;

procedure TDeclarationPartsTests.SectionsAndBodies;
var
  mPart: TDeclarationPart;
  mBodies: Integer;
begin
  Collect(cUnit);
  Assert.IsTrue(PartNamed('TBase').InInterface);
  Assert.IsFalse(PartNamed('cLimit').InInterface);
  mBodies := 0;
  for mPart in FParts do
  begin
    if (mPart.Name = 'Visible') and mPart.IsBody then
    begin
      Inc(mBodies);
      Assert.IsFalse(mPart.InInterface);
      Assert.IsTrue(mPart.HeaderEndOffset < mPart.EndOffset);
    end;
    if (mPart.Name = 'Visible') and mPart.InInterface then
    begin
      Assert.IsFalse(mPart.IsBody);
    end;
  end;
  Assert.AreEqual(1, mBodies);
end;

procedure TDeclarationPartsTests.AncestorsAndUnitVisibleMembers;
var
  mBase: TDeclarationPart;
begin
  Collect(cUnit);
  mBase := PartNamed('TBase');
  Assert.AreEqual(2, Integer(Length(mBase.Ancestors)));
  Assert.AreEqual('IInterface', mBase.Ancestors[1]);
  Assert.AreEqual(2, Integer(Length(mBase.UnitVisibleMembers)), 'FCount, Hidden; FSecret ist strict private');
  Assert.AreEqual('Hidden', mBase.UnitVisibleMembers[1]);
  Assert.AreEqual(4, Integer(Length(mBase.Members)));
end;

procedure TDeclarationPartsTests.InitializationIsOnePart;
var
  mPart: TDeclarationPart;
begin
  Collect(cUnit);
  mPart := FParts[High(FParts)];
  Assert.AreEqual('initialization', mPart.Owner);
  Assert.AreEqual(Ord(TDeclarationPartKind.Section), Ord(mPart.Kind));
  Assert.IsTrue(mPart.IsBody);
end;

procedure TDeclarationPartsTests.PartAtFindsContainingPart;
var
  mAt: Integer;
begin
  Collect(cUnit);
  mAt := TDeclarationParts.PartAt(FParts, Pos('Helper;' + sLineBreak + 'end;', FText) - 1);
  Assert.IsTrue(mAt >= 0);
  Assert.AreEqual('Visible', FParts[mAt].Name);
  Assert.AreEqual(-1, TDeclarationParts.PartAt(FParts, 0), 'Unit-Kopf gehört zu keinem Teil');
end;

procedure TDeclarationPartsTests.OwnerOfDropsTypeParameters;
begin
  Assert.AreEqual('TFoo', TDeclarationParts.OwnerOf('TFoo<T>.Bar<U, V>'));
  Assert.AreEqual('TFoo', TDeclarationParts.OwnerOf('TFoo<TList<T>>.Bar'));
  Assert.AreEqual('Bar', TDeclarationParts.OwnerOf('Bar'), 'freie Routine');
end;

procedure TDeclarationPartsTests.TypesCarryTheirShape;
begin
  Collect('unit Probe;' + sLineBreak + 'interface' + sLineBreak + 'type' + sLineBreak +
    '  TState = (stIdle, stBusy);' + sLineBreak + '  TPoint = record X: Integer; end;' + sLineBreak +
    '  IRun = interface procedure Run; end;' + sLineBreak + '  TBase = class procedure Run; end;' + sLineBreak +
    '  TName = string;' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak);
  Assert.AreEqual(Ord(TDeclarationShape.EnumType), Ord(PartNamed('TState').Shape));
  Assert.AreEqual(Ord(TDeclarationShape.RecordType), Ord(PartNamed('TPoint').Shape));
  Assert.AreEqual(Ord(TDeclarationShape.InterfaceType), Ord(PartNamed('IRun').Shape));
  Assert.AreEqual(Ord(TDeclarationShape.ClassType), Ord(PartNamed('TBase').Shape));
  Assert.AreEqual(Ord(TDeclarationShape.Other), Ord(PartNamed('TName').Shape));
end;

initialization
  TDUnitX.RegisterTestFixture(TDeclarationPartsTests);

end.
