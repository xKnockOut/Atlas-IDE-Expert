unit Atlas.IDE.Editor.Outline.Hosting.Bar.Tests;

// Leiste anpassen im Fenster „Atlas-Gliederung“ (#3546): Untermenü im Kontextmenü der Liste, ausgeblendetes
// Suchfeld wird geleert, die leere Leiste verschwindet.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineBarTests = class
  private
    FForm: TForm;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HidesSearchAndEmptyBar;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Editor.Outline.Hosting.Bar;

procedure TAtlasOutlineBarTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
end;

procedure TAtlasOutlineBarTests.HidesSearchAndEmptyBar;
var
  mSearch: TEdit;
  mBar: TFlowPanel;
  mButtons: array[0..2] of TButton;
  mIndex: Integer;
  mMenu: TPopupMenu;
  mBars: TAtlasBarCustomizer;
  mStore: TAtlasBarStore;
begin
  FForm := TForm.CreateNew(nil);
  mSearch := TEdit.Create(FForm);
  mSearch.Parent := FForm;
  mBar := TFlowPanel.Create(FForm);
  mBar.Parent := FForm;
  for mIndex := 0 to High(mButtons) do
  begin
    mButtons[mIndex] := TButton.Create(FForm);
    mButtons[mIndex].Parent := mBar;
  end;
  mMenu := TPopupMenu.Create(FForm);
  mBars := TAtlasOutlineBar.Customize(FForm, mSearch, mButtons[0], mButtons[1], mButtons[2], mMenu);
  mStore.Load :=
    function: string
    begin
      Result := '';
    end;
  mStore.Save :=
    procedure(AText: string)
    begin
    end;
  mBars.SetStore(mStore);
  Assert.AreEqual(TAtlasBarCustomizer.Text(TAtlasBarTextId.CustomizeBar),
    mMenu.Items[mMenu.Items.Count - 1].Caption);
  mSearch.Text := 'Form';
  mBars.SetHidden(TArray<string>.Create('search', 'visibility', 'kind', 'sort'));
  Assert.IsFalse(mSearch.Visible);
  Assert.AreEqual('', mSearch.Text);
  Assert.IsFalse(mBar.Visible, 'leere Leiste');
  mBars.SetHidden(nil);
  Assert.IsTrue(mSearch.Visible);
  Assert.IsTrue(mBar.Visible);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineBarTests);

end.
