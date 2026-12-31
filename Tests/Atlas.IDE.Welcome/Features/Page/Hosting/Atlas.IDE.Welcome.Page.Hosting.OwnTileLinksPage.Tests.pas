unit Atlas.IDE.Welcome.Page.Hosting.OwnTileLinksPage.Tests;

// Knöpfe einer Links-Kachel im Dialog „Kachel bearbeiten“ (#3807): aufnehmen, ändern, entfernen; dazu der Dialog für
// einen Knopf.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileDialog,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileLinksPage,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileLinksPageTests = class
  private
    FLanguage: TAtlasLanguage;
    FChoices: IAtlasOwnTileChoices;
    FDialog: TAtlasOwnTileDialog;
    FPage: TAtlasOwnTileLinksPage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WebLinkComesFromItsDialog;
    [Test]
    procedure CommandComesFromTheList;
    [Test]
    procedure KeysChangeAndRemove;
    /// <summary>Klick neben die Zeilen: Keine ist mehr markiert, also gilt auch kein Befehl.</summary>
    [Test]
    procedure WithoutSelectionNothingIsRemoved;
    [Test]
    procedure LinkDialogNeedsAWebAddress;
    [Test]
    procedure LinkDialogKeepsTheCommand;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileLinkDialog,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Tests.DialogSmoke,
  Atlas.Tests.OwnTileChoices;

{ TAtlasOwnTileLinksPageTests }

procedure TAtlasOwnTileLinksPageTests.Setup;
var
  mTile: TAtlasOwnTile;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FChoices := TFakeOwnTileChoices.Create;
  mTile := Default(TAtlasOwnTile);
  mTile.Kind := TAtlasOwnTileKind.Links;
  mTile.Title := 'Team links';
  FDialog := TAtlasOwnTileDialog.CreateFor(mTile, FChoices);
  TAtlasDialogSmoke.Realize(FDialog);
  FPage := FDialog.Page(TAtlasOwnTileKind.Links) as TAtlasOwnTileLinksPage;
end;

procedure TAtlasOwnTileLinksPageTests.TearDown;
begin
  FPage := nil;
  FreeAndNil(FDialog);
  FChoices := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasOwnTileLinksPageTests.WebLinkComesFromItsDialog;
begin
  Assert.IsFalse(FDialog.OkButton.Enabled, 'noch kein Knopf');
  Assert.IsFalse(FPage.RemoveButton.Enabled);
  FPage.OnEditLink :=
    function(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean
    begin
      ALink.Caption := 'Wiki';
      ALink.Target := 'https://wiki.example.com';
      Result := True;
    end;
  FPage.AddUrlButton.Click;
  Assert.AreEqual(1, Integer(FPage.List.Items.Count));
  Assert.AreEqual('Wiki', FPage.List.Items[0].Caption);
  Assert.AreEqual('https://wiki.example.com', FPage.List.Items[0].SubItems[0]);
  Assert.IsTrue(FPage.RemoveButton.Enabled);
  Assert.IsTrue(FDialog.OkButton.Enabled);
  FPage.OnEditLink :=
    function(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean
    begin
      Result := False;
    end;
  FPage.AddUrlButton.Click;
  Assert.AreEqual(1, Integer(FPage.List.Items.Count), 'abgebrochen');
end;

procedure TAtlasOwnTileLinksPageTests.CommandComesFromTheList;
var
  mOffered: string;
begin
  mOffered := '';
  FPage.OnPickCommand :=
    function(const ACaptions: TArray<string>; var AIndex: Integer): Boolean
    begin
      mOffered := string.Join('|', ACaptions);
      AIndex := 1;
      Result := True;
    end;
  FPage.AddCommandButton.Click;
  Assert.AreEqual('Alle Projekte bauen|Board öffnen', mOffered);
  Assert.AreEqual('Board öffnen', FPage.List.Items[0].Caption);
  Assert.AreEqual('Atlas command: Board öffnen', FPage.List.Items[0].SubItems[0]);
  Assert.AreEqual('Atlas.Board.Open', FDialog.OwnTile.Links[0].Target);
end;

procedure TAtlasOwnTileLinksPageTests.KeysChangeAndRemove;
var
  mKey: Word;
begin
  FPage.OnPickCommand :=
    function(const ACaptions: TArray<string>; var AIndex: Integer): Boolean
    begin
      AIndex := 0;
      Result := True;
    end;
  FPage.AddCommandButton.Click;
  FPage.OnEditLink :=
    function(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean
    begin
      ALink.Caption := ACommand + '!';
      Result := True;
    end;
  mKey := VK_F2;
  FPage.List.OnKeyDown(FPage.List, mKey, []);
  Assert.AreEqual('Alle Projekte bauen!', FPage.List.Items[0].Caption);
  mKey := VK_DELETE;
  FPage.List.OnKeyDown(FPage.List, mKey, []);
  Assert.AreEqual(0, Integer(FPage.List.Items.Count));
  Assert.IsFalse(FDialog.OkButton.Enabled);
end;

procedure TAtlasOwnTileLinksPageTests.WithoutSelectionNothingIsRemoved;
var
  mKey: Word;
begin
  FPage.OnPickCommand :=
    function(const ACaptions: TArray<string>; var AIndex: Integer): Boolean
    begin
      AIndex := 0;
      Result := True;
    end;
  FPage.AddCommandButton.Click;
  FPage.List.Items[0].Selected := False;
  Assert.IsFalse(FPage.RemoveButton.Enabled);
  mKey := VK_DELETE;
  FPage.List.OnKeyDown(FPage.List, mKey, []);
  Assert.AreEqual(1, Integer(FPage.List.Items.Count));
end;

procedure TAtlasOwnTileLinksPageTests.LinkDialogNeedsAWebAddress;
var
  mDialog: TAtlasOwnTileLinkDialog;
begin
  mDialog := TAtlasOwnTileLinkDialog.CreateFor(TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, '', ''), '');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual('Web link', mDialog.Caption);
    Assert.IsFalse(mDialog.OkButton.Enabled);
    mDialog.TargetEdit.Text := 'C:\Windows\notepad.exe';
    Assert.IsFalse(mDialog.OkButton.Enabled, 'kein Programm');
    mDialog.TargetEdit.Text := 'https://wiki.example.com';
    Assert.IsTrue(mDialog.OkButton.Enabled);
    Assert.AreEqual('https://wiki.example.com', mDialog.Link.Target);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOwnTileLinksPageTests.LinkDialogKeepsTheCommand;
var
  mDialog: TAtlasOwnTileLinkDialog;
begin
  mDialog := TAtlasOwnTileLinkDialog.CreateFor(TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, 'Bauen',
    'Atlas.Build.All'), 'Alle Projekte bauen');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual('Atlas command', mDialog.Caption);
    Assert.IsTrue(mDialog.TargetEdit.ReadOnly);
    Assert.AreEqual('Alle Projekte bauen', mDialog.TargetEdit.Text);
    mDialog.CaptionEdit.Text := 'Alles bauen';
    Assert.IsTrue(mDialog.OkButton.Enabled);
    Assert.AreEqual('Alles bauen', mDialog.Link.Caption);
    Assert.AreEqual('Atlas.Build.All', mDialog.Link.Target);
  finally
    mDialog.Free;
  end;
end;

initialization
  // Wie die Shell beim Anmelden des Moduls: Die Ansichten fragen ihre Regeln über TAtlasWelcomeRules.
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  TDUnitX.RegisterTestFixture(TAtlasOwnTileLinksPageTests);

end.
