/// <summary>Tests der Seite „Code-Vorlagen“: Die Liste folgt den Eingaben.</summary>
unit Atlas.IDE.Base.Settings.Hosting.SnippetsPage.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [Category('Atlas.IDE.Base')]
  [TestFixture]
  TAtlasSnippetsPageTests = class
  public
    /// <summary>#4613: Die Liste zeigt den neuen Namen einer Vorlage sofort.</summary>
    [Test]
    procedure RenamedSnippetShowsItsNewName;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.IDE.Base.Settings.Hosting.SnippetCatalog,
  Atlas.IDE.Base.Settings.Hosting.SnippetsPage;

{ TAtlasSnippetsPageTests }

procedure TAtlasSnippetsPageTests.RenamedSnippetShowsItsNewName;
var
  mHost: TForm;
  mPage: TAtlasSnippetsPage;
  mOwn: TAtlasSnippet;
  mList: TListView;
  mName: TEdit;
  mIndex: Integer;
begin
  mOwn := Default(TAtlasSnippet);
  mOwn.Prefix := 'eigen';
  mOwn.Name := 'Alter Name';
  mOwn.Body := 'X;';
  mOwn.Origin := TAtlasSnippetOrigin.User;
  mList := nil;
  mName := nil;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSnippetsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mPage.Load(TAtlasSnippetCatalog.Create(nil, nil, [mOwn]));
    for mIndex := 0 to mPage.ComponentCount - 1 do
    begin
      if mPage.Components[mIndex] is TListView then
      begin
        mList := TListView(mPage.Components[mIndex]);
        TAtlasListRows.SelectRowIn(mList, 0);
      end;
    end;
    for mIndex := 0 to mPage.ComponentCount - 1 do
    begin
      if (mPage.Components[mIndex] is TEdit) and (TEdit(mPage.Components[mIndex]).Text = 'Alter Name') then
      begin
        mName := TEdit(mPage.Components[mIndex]);
      end;
    end;
    Assert.IsNotNull(mName, 'Feld mit dem Namen');
    mName.Text := 'Neuer Name';
    mName.OnChange(mName);
    Assert.StartsWith('Neuer Name (', mList.Items[0].SubItems[0]);
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSnippetsPageTests);

end.
