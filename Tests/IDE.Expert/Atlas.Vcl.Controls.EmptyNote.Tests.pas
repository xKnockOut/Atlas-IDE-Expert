unit Atlas.Vcl.Controls.EmptyNote.Tests;

// Leerhinweis: Vorgaben (alClient, Rand, unsichtbar, umbrechend), ShowIf mit und ohne gebundene Liste, Liste freigeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasEmptyNoteTests = class
  public
    [Test]
    procedure DefaultsHiddenClientWrapping;
    [Test]
    procedure ShowIfTogglesOnlyNoteWithoutList;
    [Test]
    procedure ShowIfTogglesBoundList;
    [Test]
    procedure FreedListIsForgotten;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.EmptyNote;

{ TAtlasEmptyNoteTests }

procedure TAtlasEmptyNoteTests.DefaultsHiddenClientWrapping;
var
  mForm: TForm;
  mNote: TAtlasEmptyNote;
begin
  mForm := TForm.CreateNew(nil);
  try
    mNote := TAtlasEmptyNote.Create(mForm);
    mNote.Parent := mForm;
    Assert.IsFalse(mNote.Visible, 'zunächst unsichtbar');
    Assert.IsTrue(mNote.Align = alClient, 'alClient');
    Assert.IsTrue(mNote.AlignWithMargins, 'mit Rand');
    Assert.IsTrue(mNote.WordWrap, 'umbrechend');
    Assert.IsFalse(mNote.ShowAccelChar, 'ohne Kürzel');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasEmptyNoteTests.ShowIfTogglesOnlyNoteWithoutList;
var
  mForm: TForm;
  mNote: TAtlasEmptyNote;
begin
  mForm := TForm.CreateNew(nil);
  try
    mNote := TAtlasEmptyNote.Create(mForm);
    mNote.Parent := mForm;
    mNote.ShowIf(True);
    Assert.IsTrue(mNote.Visible);
    mNote.ShowIf(False);
    Assert.IsFalse(mNote.Visible);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasEmptyNoteTests.ShowIfTogglesBoundList;
var
  mForm: TForm;
  mNote: TAtlasEmptyNote;
  mList: TListBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    mList := TListBox.Create(mForm);
    mList.Parent := mForm;
    mNote := TAtlasEmptyNote.Create(mForm);
    mNote.Parent := mForm;
    mNote.List := mList;
    mNote.ShowIf(True);
    Assert.IsTrue(mNote.Visible);
    Assert.IsFalse(mList.Visible, 'Liste verborgen');
    mNote.ShowIf(False);
    Assert.IsFalse(mNote.Visible);
    Assert.IsTrue(mList.Visible, 'Liste wieder sichtbar');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasEmptyNoteTests.FreedListIsForgotten;
var
  mForm: TForm;
  mNote: TAtlasEmptyNote;
  mList: TListBox;
begin
  mForm := TForm.CreateNew(nil);
  try
    mList := TListBox.Create(mForm);
    mNote := TAtlasEmptyNote.Create(mForm);
    mNote.List := mList;
    mList.Free;
    Assert.IsNull(mNote.List);
    mNote.ShowIf(True);
    Assert.IsTrue(mNote.Visible);
  finally
    mForm.Free;
  end;
end;

end.
