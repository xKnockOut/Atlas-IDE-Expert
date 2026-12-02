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
  end;

implementation

uses
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Base.Settings.Hosting.OptionsTree;

type
  /// <summary>Eigene Ableitung wie der Baum des Optionsdialogs in Delphi 13.</summary>
  TDialogTree = class(TCustomTreeView);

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionsTreeTests);

end.
