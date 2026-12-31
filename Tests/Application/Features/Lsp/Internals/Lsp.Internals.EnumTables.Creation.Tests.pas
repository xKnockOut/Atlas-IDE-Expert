unit Lsp.Internals.EnumTables.Creation.Tests;

// Namenstabelle zu einer Aufzählung anlegen (#667): hinter dem Typ, im implementation-Teil und mit resourcestring,
// Ablehnung bei festen Werten und vergebenem Namen; vorhandene Tabellen finden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEnumTableCreationTests = class
  public
    [Test]
    procedure CreateAfterType;
    [Test]
    procedure CreateInImplementation;
    [Test]
    procedure CreateWithResourceStrings;
    [Test]
    procedure CreateRefusesFixedValuesAndTakenName;
    [Test]
    procedure TablesAreFound;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Documents.TextChanges,
  Lsp.Internals.EnumTables.Creation,
  Atlas.Tests.SourceText;

function Created(const ASource, AName: string; APlacement: TEnumTablePlacement; AResource: Boolean): string;
var
  mTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
  mReason: string;
begin
  mTree := TPascalParser.Parse(ASource);
  try
    Assert.IsTrue(TEnumTableCreation.CreateTable(ASource, mTree, TTextPosition.Create(3, 4),
      TEnumTableRequest.Create(AName, APlacement, AResource), mEdits, mReason), mReason);
    Result := TTextChanges.Apply(ASource, mEdits);
  finally
    mTree.Free;
  end;
end;

const
  cUnit_ =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TOrderState = (osNew, osPaid, osPaymentDue);'#10 +
    '  TOther = class'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses System.SysUtils;'#10 +
    'end.'#10;

{ TEnumTableCreationTests }

procedure TEnumTableCreationTests.CreateAfterType;
var
  mText: string;
begin
  mText := Created(cUnit_, 'COrderStateNames', TEnumTablePlacement.AfterType, False);
  Assert.IsTrue(Pos('  TOrderState = (osNew, osPaid, osPaymentDue);'#10#10'const'#10 +
    '  COrderStateNames: array[TOrderState] of string = (''New'', ''Paid'', ''Payment due'');'#10#10'type'#10 +
    '  TOther = class', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TEnumTableCreationTests.CreateInImplementation;
var
  mText: string;
begin
  mText := Created(cUnit_, 'CNames', TEnumTablePlacement.InImplementation, False);
  Assert.IsTrue(Pos('uses System.SysUtils;'#10#10'const'#10'  CNames: array[TOrderState] of string', mText) > 0,
    mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TEnumTableCreationTests.CreateWithResourceStrings;
var
  mText: string;
begin
  mText := Created(cUnit_, 'COrderStateNames', TEnumTablePlacement.InImplementation, True);
  Assert.IsTrue(Pos('resourcestring'#10'  SOrderStateNew = ''New'';'#10'  SOrderStatePaid = ''Paid'';', mText) > 0,
    mText);
  // Zu lang für eine Zeile: je Eintrag eine.
  Assert.IsTrue(Pos('array[TOrderState] of PResStringRec = ('#10'    @SOrderStateNew,'#10'    @SOrderStatePaid,'#10 +
    '    @SOrderStatePaymentDue);', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TEnumTableCreationTests.CreateRefusesFixedValuesAndTakenName;
const
  cFixed = 'unit U;'#10'interface'#10'type'#10'  TCode = (cA = 1, cB = 5);'#10'implementation'#10'end.'#10;
var
  mTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
  mReason: string;
begin
  mTree := TPascalParser.Parse(cFixed);
  try
    Assert.IsFalse(TEnumTableCreation.CreateTable(cFixed, mTree, TTextPosition.Create(3, 4),
      TEnumTableRequest.Create('CNames', TEnumTablePlacement.AfterType, False), mEdits, mReason));
    Assert.IsTrue(Pos('festen Werten', mReason) > 0, mReason);
  finally
    mTree.Free;
  end;
  mTree := TPascalParser.Parse(cUnit_);
  try
    Assert.IsFalse(TEnumTableCreation.CreateTable(cUnit_, mTree, TTextPosition.Create(3, 4),
      TEnumTableRequest.Create('TOther', TEnumTablePlacement.AfterType, False), mEdits, mReason));
    Assert.IsTrue(Pos('schon vergeben', mReason) > 0, mReason);
    Assert.IsFalse(TEnumTableCreation.CreateTable(cUnit_, mTree, TTextPosition.Create(3, 4),
      TEnumTableRequest.Create('begin', TEnumTablePlacement.AfterType, False), mEdits, mReason));
  finally
    mTree.Free;
  end;
end;

procedure TEnumTableCreationTests.TablesAreFound;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TOrderState = (osNew, osPaid, osPaymentDue);'#10 +
    'const'#10'  A: array[TOrderState] of string = (''New'', ''Paid'', ''Payment due'');'#10 +
    '  B: array[0..2] of Integer = (1, 2, 3);'#10'var'#10'  C: array[TOrderState] of Integer = (1, 2, 3);'#10 +
    'implementation'#10'end.'#10;
var
  mTree: TSyntaxTree;
  mTables: TArray<TEnumTable>;
  mTable: TEnumTable;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mTables := TEnumTableCreation.Tables(mTree);
    Assert.AreEqual(2, Integer(Length(mTables)));
    Assert.AreEqual('A', mTables[0].Decl.Name);
    Assert.AreEqual('TOrderState', mTables[1].IndexType.Name);
    Assert.IsTrue(TEnumTableCreation.TableAt(mTree, TTextPosition.Create(5, 40), mTable));
    Assert.AreEqual('A', mTable.Decl.Name);
    Assert.IsFalse(TEnumTableCreation.TableAt(mTree, TTextPosition.Create(6, 10), mTable));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEnumTableCreationTests);

end.
