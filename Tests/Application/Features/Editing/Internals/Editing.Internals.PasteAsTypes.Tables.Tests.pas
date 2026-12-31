unit Editing.Internals.PasteAsTypes.Tables.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tabellen lesen und als Record mit Array-Konstante ausgeben (#2558).</summary>
  [TestFixture]
  TPasteAsTablesTests = class
  public
    [Test]
    procedure ParsesQuotedCsv;
    [Test]
    procedure ParsesMarkdownWithoutSeparatorRow;
    [Test]
    procedure RejectsRaggedOrSingleColumn;
    [Test]
    procedure ConvertsWithTypesFromColumns;
  end;

implementation

uses
  System.SysUtils,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.PasteAsTypes.Tables;

{ TPasteAsTablesTests }

procedure TPasteAsTablesTests.ParsesQuotedCsv;
var
  mTable: TPasteAsTable;
begin
  Assert.IsTrue(TPasteAsTables.Parse('Name,Note'#13#10'"Smith, J.","said ""hi"""'#13#10, mTable));
  Assert.AreEqual(2, Integer(Length(mTable.Header)));
  Assert.AreEqual(1, Integer(Length(mTable.Rows)));
  Assert.AreEqual('Smith, J.', mTable.Rows[0][0]);
  Assert.AreEqual('said "hi"', mTable.Rows[0][1]);
end;

procedure TPasteAsTablesTests.ParsesMarkdownWithoutSeparatorRow;
var
  mTable: TPasteAsTable;
begin
  Assert.IsTrue(TPasteAsTables.Parse('| a | b |'#10'| --- | --- |'#10'| 1 | x |'#10, mTable));
  Assert.AreEqual('a', mTable.Header[0]);
  Assert.AreEqual(1, Integer(Length(mTable.Rows)));
  Assert.AreEqual('x', mTable.Rows[0][1]);
end;

procedure TPasteAsTablesTests.RejectsRaggedOrSingleColumn;
var
  mTable: TPasteAsTable;
begin
  Assert.IsFalse(TPasteAsTables.Parse('a,b'#10'1'#10, mTable));
  Assert.IsFalse(TPasteAsTables.Parse('a'#10'1'#10, mTable));
  Assert.IsFalse(TPasteAsTables.Parse('just some text', mTable));
end;

procedure TPasteAsTablesTests.ConvertsWithTypesFromColumns;
var
  mTable: TPasteAsTable;
  mOptions: TPasteAsOptions;
  mCode: string;
begin
  mOptions := TPasteAsOptions.Default;
  mOptions.LineBreak := #10;
  mOptions.RootName := 'TItem';
  Assert.IsTrue(TPasteAsTables.Parse('id;price;active;name'#10'1;2.5;true;A'#10'2;3;false;B'#10, mTable));
  mCode := TPasteAsTables.Convert(mTable, mOptions);
  Assert.IsTrue(mCode.Contains('    Id: Integer;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Price: Double;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Active: Boolean;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Name: string;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    (Id: 1; Price: 2.5; Active: True; Name: ''A''),'#10), mCode);
end;

end.
