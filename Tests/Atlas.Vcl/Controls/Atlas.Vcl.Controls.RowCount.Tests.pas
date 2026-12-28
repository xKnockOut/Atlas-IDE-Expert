unit Atlas.Vcl.Controls.RowCount.Tests;

// Zeilen der größten Liste eines Fensters (Atlas.Vcl.Controls.RowCount, #4381): Listen, Bäume und Auswahllisten in
// verschachtelten Panels; ohne Fenster zählt nichts und es entsteht auch keins.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasRowCountTests = class
  private
    FForm: TForm;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Liste und ohne Steuerelement gibt es keine Zahl.</summary>
    [Test]
    procedure NothingToCount;
    /// <summary>Die größte Liste gilt, auch tief verschachtelt.</summary>
    [Test]
    procedure LargestNestedListWins;
    /// <summary>Eine virtuelle Liste nennt ihre Anzahl.</summary>
    [Test]
    procedure VirtualListCounts;
    /// <summary>Knoten in eingeklappten Zweigen zählen mit.</summary>
    [Test]
    procedure CollapsedNodesCount;
    /// <summary>Eine leere Liste ist gefüllt mit null Zeilen, nicht „keine Liste“.</summary>
    [Test]
    procedure EmptyListCountsZero;
    /// <summary>Eine Liste ohne Fenster zählt nicht und bekommt durch die Frage keins.</summary>
    [Test]
    procedure ListWithoutWindowStaysWithoutWindow;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.RowCount;

{ TAtlasRowCountTests }

procedure TAtlasRowCountTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FForm.HandleNeeded;
end;

procedure TAtlasRowCountTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TAtlasRowCountTests.NothingToCount;
var
  mRows: Integer;
begin
  Assert.IsFalse(TAtlasRowCount.Largest(nil, mRows));
  Assert.IsFalse(TAtlasRowCount.Largest(FForm, mRows));
  Assert.AreEqual(0, mRows);
end;

procedure TAtlasRowCountTests.LargestNestedListWins;
var
  mPanel: TPanel;
  mBox: TListBox;
  mTree: TTreeView;
  mRows: Integer;
begin
  mBox := TListBox.Create(FForm);
  mBox.Parent := FForm;
  mBox.HandleNeeded;
  mBox.Items.Add('a');
  mPanel := TPanel.Create(FForm);
  mPanel.Parent := FForm;
  mTree := TTreeView.Create(FForm);
  mTree.Parent := mPanel;
  mTree.HandleNeeded;
  mTree.Items.Add(nil, 'a');
  mTree.Items.Add(nil, 'b');
  Assert.IsTrue(TAtlasRowCount.Largest(FForm, mRows));
  Assert.AreEqual(2, mRows);
end;

procedure TAtlasRowCountTests.VirtualListCounts;
var
  mList: TListView;
  mRows: Integer;
begin
  mList := TListView.Create(FForm);
  mList.Parent := FForm;
  mList.OwnerData := True;
  mList.HandleNeeded;
  mList.Items.Count := 5000;
  Assert.IsTrue(TAtlasRowCount.Largest(FForm, mRows));
  Assert.AreEqual(5000, mRows);
end;

procedure TAtlasRowCountTests.CollapsedNodesCount;
var
  mTree: TTreeView;
  mRoot: TTreeNode;
  mRows: Integer;
begin
  mTree := TTreeView.Create(FForm);
  mTree.Parent := FForm;
  mTree.HandleNeeded;
  mRoot := mTree.Items.Add(nil, 'root');
  mTree.Items.AddChild(mRoot, 'a');
  mTree.Items.AddChild(mRoot, 'b');
  Assert.IsTrue(TAtlasRowCount.Largest(mTree, mRows));
  Assert.AreEqual(3, mRows);
end;

procedure TAtlasRowCountTests.EmptyListCountsZero;
var
  mBox: TListBox;
  mRows: Integer;
begin
  mBox := TListBox.Create(FForm);
  mBox.Parent := FForm;
  mBox.HandleNeeded;
  Assert.IsTrue(TAtlasRowCount.Largest(FForm, mRows));
  Assert.AreEqual(0, mRows);
end;

procedure TAtlasRowCountTests.ListWithoutWindowStaysWithoutWindow;
var
  mPanel: TPanel;
  mTree: TTreeView;
  mRows: Integer;
begin
  mPanel := TPanel.Create(FForm);
  mTree := TTreeView.Create(FForm);
  mTree.Parent := mPanel;
  Assert.IsFalse(TAtlasRowCount.Largest(mPanel, mRows));
  Assert.IsFalse(mTree.HandleAllocated);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRowCountTests);

end.
