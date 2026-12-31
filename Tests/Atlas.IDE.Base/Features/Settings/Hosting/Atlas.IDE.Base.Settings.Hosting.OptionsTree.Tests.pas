unit Atlas.IDE.Base.Settings.Hosting.OptionsTree.Tests;

// Navigationsbaum von Tools › Optionen (TAtlasOptionsTree): Der Baum des Dialogs gilt vor dem Baum einer Seite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasOptionsTreeTests = class
  public
    /// <summary>Seite (Frame) mit eigenem Baum vor dem Baum des Dialogs: gefunden wird der des Dialogs.</summary>
    [Test]
    procedure DialogTreeBeforePageTree;
    /// <summary>Ohne Baum im Dialog selbst zählt der Baum einer Seite.</summary>
    [Test]
    procedure PageTreeAsFallback;
    [Test]
    procedure NilWithoutTree;
    /// <summary>Ein anderer Baum liegt vor dem des Dialogs: Locate findet Atlas › Module › Base trotzdem (#3430).
    /// </summary>
    [Test]
    procedure LocateAsksEveryTree;
    /// <summary>Kein Baum hat den Pfad: False, Describe nennt die Kinder von Atlas.</summary>
    [Test]
    procedure LocateFailsWithoutPath;
    /// <summary>Aus der Beschriftung einer angemeldeten Seite der Pfad unter „Atlas“; Punkte im Namen bleiben.
    /// </summary>
    [Test]
    procedure PathOfCaption;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Base.Settings.Hosting.OptionsTree;

type
  /// <summary>Eigene Ableitung wie der Baum des Optionsdialogs in Delphi 13.</summary>
  TDialogTree = class(TCustomTreeView);

procedure TAtlasOptionsTreeTests.PathOfCaption;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasOptionsTree.PathOf('Atlas'))), 'Übersicht');
  Assert.AreEqual('Module', string.Join('|', TAtlasOptionsTree.PathOf('Atlas.Module')));
  Assert.AreEqual('Module|Base', string.Join('|', TAtlasOptionsTree.PathOf('Atlas.Module.Base')));
  Assert.AreEqual('Module|A.B', string.Join('|', TAtlasOptionsTree.PathOf('Atlas.Module.A.B')));
end;

procedure TAtlasOptionsTreeTests.DialogTreeBeforePageTree;
var
  mForm: TForm;
  mPage: TFrame;
  mPageTree: TTreeView;
  mPanel: TPanel;
  mDialogTree: TDialogTree;
begin
  mForm := TForm.CreateNew(nil);
  try
    mPage := TFrame.Create(mForm);
    mPage.Parent := mForm;
    mPageTree := TTreeView.Create(mForm);
    mPageTree.Parent := mPage;
    mPanel := TPanel.Create(mForm);
    mPanel.Parent := mForm;
    mDialogTree := TDialogTree.Create(mForm);
    mDialogTree.Parent := mPanel;
    Assert.AreSame(TObject(mDialogTree), TObject(TAtlasOptionsTree.Find(mForm)));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasOptionsTreeTests.PageTreeAsFallback;
var
  mForm: TForm;
  mPage: TFrame;
  mPageTree: TTreeView;
begin
  mForm := TForm.CreateNew(nil);
  try
    mPage := TFrame.Create(mForm);
    mPage.Parent := mForm;
    mPageTree := TTreeView.Create(mForm);
    mPageTree.Parent := mPage;
    Assert.AreSame(TObject(mPageTree), TObject(TAtlasOptionsTree.Find(mForm)));
  finally
    mForm.Free;
  end;
end;

procedure TAtlasOptionsTreeTests.NilWithoutTree;
var
  mForm: TForm;
begin
  mForm := TForm.CreateNew(nil);
  try
    Assert.IsNull(TAtlasOptionsTree.Find(mForm));
    Assert.IsNull(TAtlasOptionsTree.Find(nil));
  finally
    mForm.Free;
  end;
end;

/// <summary>Baum unter AParent mit Fremdhersteller › Atlas › Module › Base.</summary>
function AtlasTree(AOwner: TComponent; AParent: TWinControl): TTreeView;
var
  mThird, mAtlas, mModules: TTreeNode;
begin
  Result := TTreeView.Create(AOwner);
  Result.Parent := AParent;
  mThird := Result.Items.Add(nil, 'Fremdhersteller');
  mAtlas := Result.Items.AddChild(mThird, 'Atlas');
  mModules := Result.Items.AddChild(mAtlas, 'Module');
  Result.Items.AddChild(mModules, 'Base');
end;

procedure TAtlasOptionsTreeTests.LocateAsksEveryTree;
var
  mForm: TForm;
  mOther: TTreeView;
  mPanel: TPanel;
  mDialogTree: TTreeView;
  mTree: TCustomTreeView;
  mNode: TTreeNode;
begin
  mForm := TForm.CreateNew(nil);
  try
    mOther := TTreeView.Create(mForm);
    mOther.Parent := mForm;
    mOther.Items.Add(nil, 'Anderes');
    mPanel := TPanel.Create(mForm);
    mPanel.Parent := mForm;
    mDialogTree := AtlasTree(mForm, mPanel);
    Assert.IsTrue(TAtlasOptionsTree.Locate(mForm, TArray<string>.Create('Module', 'Base'), mTree, mNode));
    Assert.AreSame(TObject(mDialogTree), TObject(mTree));
    Assert.AreEqual('Base', mNode.Text);
    Assert.IsTrue(TAtlasOptionsTree.Locate(mForm, nil, mTree, mNode), 'Atlas selbst');
    Assert.AreEqual('Atlas', mNode.Text);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasOptionsTreeTests.LocateFailsWithoutPath;
var
  mForm: TForm;
  mTree: TCustomTreeView;
  mNode: TTreeNode;
begin
  mForm := TForm.CreateNew(nil);
  try
    AtlasTree(mForm, mForm);
    Assert.IsFalse(TAtlasOptionsTree.Locate(mForm, TArray<string>.Create('Module', 'Fehlt'), mTree, mNode));
    Assert.IsNull(mTree);
    Assert.IsNull(mNode);
    Assert.Contains(TAtlasOptionsTree.Describe(mForm), '|Module');
  finally
    mForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionsTreeTests);

end.
