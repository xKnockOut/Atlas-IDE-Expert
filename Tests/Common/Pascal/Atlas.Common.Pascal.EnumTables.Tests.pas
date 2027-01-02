unit Atlas.Common.Pascal.EnumTables.Tests;

// Aufzählung mit Namenstabelle (#667): Präfix und Texte aus den Namen, Art der Elemente; Tabellen nachziehen an
// der richtigen Stelle über Texte, Kommentare und Bezeichner, ein- und mehrzeilig, Record-Elemente, geschätzte
// Stelle, resourcestring-Tabellen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEnumTablesTests = class
  public
    [Test]
    procedure PrefixAndDisplayText;
    [Test]
    procedure RepairInsertsAtTextPosition;
    [Test]
    procedure RepairRemovesByComment;
    [Test]
    procedure RepairMultiLineInMiddleKeepsComments;
    [Test]
    procedure RepairMultiLineAtEndWithRecords;
    [Test]
    procedure RepairWithoutHintsIsUncertain;
    [Test]
    procedure RepairAddsResourceString;
    [Test]
    procedure RepairNothingToDo;
    [Test]
    procedure ElementKindByTypeName;
    /// <summary>Die Titel der Korrekturen stehen im Verzeichnis der Texttabellen; nur dort prüft AllTablesComplete
    /// Platzhalter und fehlende Übersetzungen.</summary>
    [Test]
    procedure TitlesAreRegisteredTexts;
    /// <summary>Kommen Einträge hinzu und fallen andere weg, nennt der Titel den Typ (#4623).</summary>
    [Test]
    procedure AdjustTitleNamesTheType;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.EnumTables,
  Atlas.Tests.SourceText,
  Atlas.Common.Pascal.EnumTables.Repair,
  Atlas.Common.Pascal.EnumTables.Shared;

const
  cStates: array[0..2] of string = ('osNew', 'osPaid', 'osPaymentDue');

function Names: TArray<string>;
begin
  Result := TArray<string>.Create(cStates[0], cStates[1], cStates[2]);
end;

/// <summary>Klammerwert der ersten Tabelle im Baum ATree.</summary>
function TableValue(ATree: TSyntaxTree): TSyntaxNode;
begin
  Result := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.ParenExpr) and (ANode.Parent.Kind = TSyntaxKind.ConstDecl) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  Assert.IsNotNull(Result);
end;

/// <summary>Repariert die erste Tabelle von ASource.</summary>
function Repaired(const ASource: string; const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): string;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(ASource);
  try
    Assert.IsTrue(TEnumTables.Repair(ASource, mTree, TableValue(mTree), Names, AValues, ARepair));
    Result := TTextChanges.Apply(ASource, ARepair.Edits);
  finally
    mTree.Free;
  end;
end;

{ TEnumTablesTests }

procedure TEnumTablesTests.PrefixAndDisplayText;
begin
  Assert.AreEqual('os', TEnumTableNames.CommonPrefix(Names));
  Assert.AreEqual('Payment due', TEnumTableNames.DisplayText('osPaymentDue', 'os'));
  Assert.AreEqual('HTTP error', TEnumTableNames.DisplayText('HTTPError', ''));
  Assert.AreEqual('Red', TEnumTableNames.DisplayText('red', ''));
  Assert.AreEqual('', TEnumTableNames.CommonPrefix(TArray<string>.Create('Red', 'Green')));
  Assert.AreEqual('', TEnumTableNames.CommonPrefix(TArray<string>.Create('open', 'other')));
  Assert.AreEqual('COrderStateNames', TEnumTableNames.TableName('TOrderState'));
  Assert.AreEqual('SOrderStatePaid', TEnumTableNames.ResourceName('TOrderState', 'osPaid', 'os'));
end;

procedure TEnumTablesTests.RepairInsertsAtTextPosition;
const
  cSource = 'const'#10'  A: array[TOrderState] of string = (''New'', ''Payment due'');'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Text, 'string', 'TOrderState'), mRepair);
  Assert.IsTrue(Pos('(''New'', ''Paid'', ''Payment due'');', mText) > 0, mText);
  Assert.IsFalse(mRepair.Uncertain);
  Assert.AreEqual('Fehlenden Eintrag ergänzen (osPaid)', mRepair.Title);
end;

procedure TEnumTablesTests.RepairRemovesByComment;
const
  cSource = 'const'#10'  A: array[TOrderState] of Integer = ('#10 +
    '    1, // osNew'#10 +
    '    7, // osOld'#10 +
    '    2, // osPaid'#10 +
    '    3  // osPaymentDue'#10 +
    '  );'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Number, 'Integer', 'TOrderState'), mRepair);
  Assert.AreEqual('const'#10'  A: array[TOrderState] of Integer = ('#10'    1, // osNew'#10'    2, // osPaid'#10 +
    '    3  // osPaymentDue'#10'  );'#10, mText);
  Assert.AreEqual(1, Integer(Length(mRepair.Removed)));
  Assert.AreEqual('Überzähligen Eintrag entfernen (7)', mRepair.Title);
  Assert.IsFalse(mRepair.Uncertain);
end;

procedure TEnumTablesTests.RepairMultiLineInMiddleKeepsComments;
const
  cSource = 'const'#10'  A: array[TOrderState] of Boolean = ('#10 +
    '    True,  // osNew'#10 +
    '    False  // osPaymentDue'#10 +
    '  );'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Boolean_, 'Boolean', 'TOrderState'), mRepair);
  Assert.AreEqual('const'#10'  A: array[TOrderState] of Boolean = ('#10'    True,  // osNew'#10 +
    '    False {TODO osPaid}, // osPaid'#10'    False  // osPaymentDue'#10'  );'#10, mText);
  Assert.IsFalse(mRepair.Uncertain);
end;

procedure TEnumTablesTests.RepairMultiLineAtEndWithRecords;
const
  cSource = 'const'#10'  A: array[TOrderState] of TRec = ('#10 +
    '    (Name: ''New''; Code: 1),'#10 +
    '    (Name: ''Paid''; Code: 2)'#10 +
    '  );'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Other, 'TRec', 'TOrderState'), mRepair);
  Assert.AreEqual('const'#10'  A: array[TOrderState] of TRec = ('#10'    (Name: ''New''; Code: 1),'#10 +
    '    (Name: ''Paid''; Code: 2),'#10'    (Name: ''Paid''; Code: 2) {TODO osPaymentDue}'#10'  );'#10, mText);
  Assert.IsFalse(mRepair.Uncertain);
end;

procedure TEnumTablesTests.RepairWithoutHintsIsUncertain;
const
  cSource = 'const'#10'  A: array[TOrderState] of Integer = (10, 20);'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Number, 'Integer', 'TOrderState'), mRepair);
  Assert.IsTrue(Pos('(10, 20, 0 {TODO osPaymentDue});', mText) > 0, mText);
  Assert.IsTrue(mRepair.Uncertain);
end;

procedure TEnumTablesTests.RepairAddsResourceString;
const
  cSource = 'unit U;'#10'interface'#10'implementation'#10'resourcestring'#10'  SOrderStateNew = ''New'';'#10 +
    '  SOrderStatePaymentDue = ''Payment due'';'#10'const'#10 +
    '  A: array[TOrderState] of PResStringRec = (@SOrderStateNew, @SOrderStatePaymentDue);'#10'end.'#10;
var
  mRepair: TEnumTableRepair;
  mText: string;
begin
  mText := Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.ResourceString_, 'PResStringRec',
    'TOrderState'), mRepair);
  Assert.IsTrue(Pos('  SOrderStateNew = ''New'';'#10'  SOrderStatePaid = ''Paid'';'#10, mText) > 0, mText);
  Assert.IsTrue(Pos('(@SOrderStateNew, @SOrderStatePaid, @SOrderStatePaymentDue);', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TEnumTablesTests.RepairNothingToDo;
const
  cSource = 'const'#10'  A: array[TOrderState] of string = (''Neu'', ''Bezahlt'', ''Faellig'');'#10;
var
  mTree: TSyntaxTree;
  mRepair: TEnumTableRepair;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.IsFalse(TEnumTables.Repair(cSource, mTree, TableValue(mTree), Names,
      TEnumTableValues.Create(TEnumTableElement.Text, 'string', 'TOrderState'), mRepair));
  finally
    mTree.Free;
  end;
end;

procedure TEnumTablesTests.ElementKindByTypeName;
begin
  Assert.AreEqual<TEnumTableElement>(TEnumTableElement.Text, TEnumTables.ElementOf('String'));
  Assert.AreEqual<TEnumTableElement>(TEnumTableElement.Number, TEnumTables.ElementOf('Integer'));
  Assert.AreEqual<TEnumTableElement>(TEnumTableElement.Other, TEnumTables.ElementOf('TKunde'));
end;

procedure TEnumTablesTests.TitlesAreRegisteredTexts;
var
  mTable: TAtlasTextTable;
  mFound: Boolean;
begin
  mFound := False;
  for mTable in TAtlasTextTables.Tables do
  begin
    mFound := mFound or (mTable.Texts[0].Text = TEnumTableNames.AddTitle);
  end;
  Assert.IsTrue(mFound);
end;

procedure TEnumTablesTests.AdjustTitleNamesTheType;
const
  cSource = 'const'#10'  A: array[TOrderState] of Integer = ('#10 +
    '    2, // osPaid'#10 +
    '    7, // osOld'#10 +
    '    3  // osPaymentDue'#10 +
    '  );'#10;
var
  mRepair: TEnumTableRepair;
begin
  Repaired(cSource, TEnumTableValues.Create(TEnumTableElement.Number, 'Integer', 'TOrderState'), mRepair);
  Assert.AreEqual(1, Integer(Length(mRepair.Added)));
  Assert.AreEqual(1, Integer(Length(mRepair.Removed)));
  Assert.AreEqual('Tabelle an TOrderState anpassen', mRepair.Title);
end;

initialization
  TDUnitX.RegisterTestFixture(TEnumTablesTests);

end.
