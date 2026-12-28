unit Atlas.Vcl.Controls.ListView.Rows.Tests;

// Zeilen über ihre Position beim Anfügen (#3878): nach dem Sortieren findet,
// wählt und ändert TAtlasListRows die Zeile der Daten, nicht die an gleicher
// Anzeigeposition; Listen ohne TAtlasListItem (TListView) nehmen den Index.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView;

type
  [TestFixture]
  TAtlasListRowsTests = class
  private
    FForm: TForm;
    FList: TAtlasListView;
    procedure AddRow(AList: TListView; const ACaption, ACell: string);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowIndexOfKeepsPositionAfterSort;
    [Test]
    procedure FindRowFindsDataRow;
    [Test]
    procedure SelectRowInSelectsDataRow;
    [Test]
    procedure SetRowCellChangesDataRow;
    [Test]
    procedure PlainListViewUsesIndex;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.Vcl.Controls.ListView.Rows;

procedure TAtlasListRowsTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FList := TAtlasListView.Create(FForm);
  FList.Parent := FForm;
  FList.Align := alClient;
  FList.AddColumn('Name', 100);
  FList.AddColumn('Wert', 100);
  AddRow(FList, 'c', '3');
  AddRow(FList, 'a', '1');
  AddRow(FList, 'b', '2');
  FList.SortBy(0, False);
end;

procedure TAtlasListRowsTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FList := nil;
end;

procedure TAtlasListRowsTests.AddRow(AList: TListView; const ACaption, ACell: string);
var
  mItem: TListItem;
begin
  mItem := AList.Items.Add;
  mItem.Caption := ACaption;
  mItem.SubItems.Add(ACell);
end;

procedure TAtlasListRowsTests.RowIndexOfKeepsPositionAfterSort;
begin
  Assert.AreEqual('a', FList.Items[0].Caption, 'sortiert');
  Assert.AreEqual(1, TAtlasListRows.RowIndexOf(FList.Items[0]), 'a als zweite angefügt');
  Assert.AreEqual(0, TAtlasListRows.RowIndexOf(FList.Items[2]), 'c als erste');
  Assert.AreEqual(-1, TAtlasListRows.RowIndexOf(nil), 'nil');
end;

procedure TAtlasListRowsTests.FindRowFindsDataRow;
begin
  Assert.AreEqual('c', TAtlasListRows.FindRow(FList, 0).Caption);
  Assert.AreEqual('b', TAtlasListRows.FindRow(FList, 2).Caption);
  Assert.IsNull(TAtlasListRows.FindRow(FList, 3), 'außerhalb');
  Assert.IsNull(TAtlasListRows.FindRow(FList, -1), 'negativ');
  Assert.IsNull(TAtlasListRows.FindRow(nil, 0), 'ohne Liste');
end;

procedure TAtlasListRowsTests.SelectRowInSelectsDataRow;
begin
  TAtlasListRows.SelectRowIn(FList, 0);
  Assert.AreEqual('c', FList.Selected.Caption, 'gewählt');
  TAtlasListRows.SelectRowIn(FList, 1, True);
  Assert.AreEqual('a', FList.ItemFocused.Caption, 'fokussiert');
  TAtlasListRows.SelectRowIn(FList, 2, True, True);
  Assert.AreEqual('b', FList.ItemFocused.Caption, 'fokussiert und gezeigt');
  TAtlasListRows.SelectRowIn(FList, 7);
  Assert.AreEqual('b', FList.ItemFocused.Caption, 'ohne Zeile unverändert');
end;

procedure TAtlasListRowsTests.SetRowCellChangesDataRow;
begin
  TAtlasListRows.SetRowCell(FList, 0, 0, 'cc');
  TAtlasListRows.SetRowCell(FList, 0, 1, '33');
  TAtlasListRows.SetRowCell(FList, 0, 5, 'x');
  TAtlasListRows.SetRowCell(FList, 9, 0, 'x');
  Assert.AreEqual('cc', FList.Items[2].Caption, 'Caption');
  Assert.AreEqual('33', FList.Items[2].SubItems[0], 'Zelle');
  Assert.AreEqual('a', FList.Items[0].Caption, 'andere Zeilen unverändert');
end;

procedure TAtlasListRowsTests.PlainListViewUsesIndex;
var
  mList: TListView;
begin
  mList := TListView.Create(FForm);
  mList.Parent := FForm;
  mList.ViewStyle := vsReport;
  mList.Columns.Add.Caption := 'Name';
  AddRow(mList, 'x', '');
  AddRow(mList, 'y', '');
  Assert.AreEqual(1, TAtlasListRows.RowIndexOf(mList.Items[1]), 'Index');
  Assert.AreEqual('y', TAtlasListRows.FindRow(mList, 1).Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListRowsTests);

end.
