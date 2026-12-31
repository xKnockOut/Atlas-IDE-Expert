unit Atlas.IDE.Welcome.Page.Hosting.OwnTileDialog.Tests;

// Dialog „Kachel bearbeiten“ (#3807): baut sich für jede Art, wechselt mit der Art die Felder, gibt „OK“ erst mit
// gültigen Angaben frei und zeigt Kacheln der .atlas nur lesbar.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileDialog,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Tests.OwnTileChoices;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileDialogTests = class
  private
    FLanguage: TAtlasLanguage;
    FFake: TFakeOwnTileChoices;
    FChoices: IAtlasOwnTileChoices;
    FDialog: TAtlasOwnTileDialog;
    /// <summary>Dialog für ATile bauen und mit Fenstern versehen.</summary>
    procedure Open(const ATile: TAtlasOwnTile);
    /// <summary>Im Dialog die Art AKind wählen.</summary>
    procedure Choose(AKind: TAtlasOwnTileKind);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsForEveryKind;
    [Test]
    procedure ShowsTheValuesOfAQuery;
    [Test]
    procedure QueryNeedsAChoiceForOk;
    [Test]
    procedure RowsOutOfRangeBlockOk;
    [Test]
    procedure SavedSearchesArriveLater;
    [Test]
    procedure KindSwitchesFieldsAndDefaultTitle;
    [Test]
    procedure NoteReturnsItsLines;
    [Test]
    procedure TeamTileIsReadOnly;
    [Test]
    procedure NoRequestBeforeAQueryIsShown;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Hosting.OwnTilePages,
  Atlas.Tests.DialogSmoke;

/// <summary>Persönliche Kachel der Art AKind mit Titel und Vorgaben.</summary>
function Tile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Id := 'a';
  Result.Kind := AKind;
  Result.Title := ATitle;
  Result.Enabled := True;
  Result.Rows := 5;
  Result.RefreshMinutes := 15;
end;

{ TAtlasOwnTileDialogTests }

procedure TAtlasOwnTileDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FFake := TFakeOwnTileChoices.Create;
  FChoices := FFake;
end;

procedure TAtlasOwnTileDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FChoices := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasOwnTileDialogTests.Open(const ATile: TAtlasOwnTile);
begin
  FreeAndNil(FDialog);
  FDialog := TAtlasOwnTileDialog.CreateFor(ATile, FChoices);
  Assert.IsTrue(TAtlasDialogSmoke.Realize(FDialog) > 1);
end;

procedure TAtlasOwnTileDialogTests.Choose(AKind: TAtlasOwnTileKind);
begin
  FDialog.KindBox.Choice := Ord(AKind);
  FDialog.KindBox.OnChange(FDialog.KindBox);
end;

procedure TAtlasOwnTileDialogTests.BuildsForEveryKind;
var
  mKind, mOther: TAtlasOwnTileKind;
begin
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    Open(Tile(mKind, 'Titel'));
    Assert.AreEqual('Edit tile', FDialog.Caption);
    Assert.AreEqual(Integer(Ord(mKind)), FDialog.KindBox.Choice);
    for mOther := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
    begin
      Assert.AreEqual(mOther = mKind, FDialog.Page(mOther).Visible, 'nur die Felder der Art');
    end;
    Assert.IsTrue(FDialog.OkButton.Default);
  end;
end;

procedure TAtlasOwnTileDialogTests.ShowsTheValuesOfAQuery;
var
  mTile: TAtlasOwnTile;
  mPage: TAtlasOwnTileQueryPage;
begin
  mTile := Tile(TAtlasOwnTileKind.Query, 'Offene Fehler');
  mTile.Connection := 'Firma';
  mTile.Query := 'Offen';
  Open(mTile);
  mPage := FDialog.Page(TAtlasOwnTileKind.Query) as TAtlasOwnTileQueryPage;
  Assert.AreEqual('Offene Fehler', FDialog.TitleEdit.Text);
  Assert.AreEqual(1, mPage.ConnectionBox.Choice);
  Assert.AreEqual(0, mPage.QueryBox.Choice);
  Assert.AreEqual('5', mPage.RowsEdit.Text);
  Assert.AreEqual('Me (all projects)', mPage.SaveInBox.Items[0]);
  Assert.IsFalse(mPage.SaveInBox.Enabled, 'nur Anzeige');
  Assert.AreEqual('Loading …', mPage.PreviewLabel.Caption);
  FFake.AnswerPreview(12);
  Assert.AreEqual('12 issues · first: ATL-412 Crash', mPage.PreviewLabel.Caption);
  Assert.IsTrue(FDialog.OkButton.Enabled);
  Assert.IsTrue(FDialog.OwnTile.SameAs(mTile), 'ohne Eingabe unverändert');
end;

procedure TAtlasOwnTileDialogTests.QueryNeedsAChoiceForOk;
var
  mPage: TAtlasOwnTileQueryPage;
begin
  Open(Tile(TAtlasOwnTileKind.Query, ''));
  mPage := FDialog.Page(TAtlasOwnTileKind.Query) as TAtlasOwnTileQueryPage;
  Assert.IsFalse(FDialog.OkButton.Enabled);
  Assert.AreEqual('Choose a query.', FDialog.NoteLabel.Caption);
  mPage.QueryBox.Choice := 0;
  mPage.QueryBox.OnChange(mPage.QueryBox);
  Assert.IsTrue(FDialog.OkButton.Enabled);
  Assert.AreEqual('', FDialog.NoteLabel.Caption);
  Assert.AreEqual('Offen', FDialog.TitleEdit.TextHint, 'ohne Titel heißt sie wie die Abfrage');
  Assert.AreEqual('Offen', FDialog.OwnTile.Title);
end;

procedure TAtlasOwnTileDialogTests.RowsOutOfRangeBlockOk;
var
  mTile: TAtlasOwnTile;
  mPage: TAtlasOwnTileQueryPage;
begin
  mTile := Tile(TAtlasOwnTileKind.Query, 'Fehler');
  mTile.Query := 'Offen';
  Open(mTile);
  mPage := FDialog.Page(TAtlasOwnTileKind.Query) as TAtlasOwnTileQueryPage;
  mPage.RowsEdit.Text := '21';
  Assert.IsFalse(FDialog.OkButton.Enabled);
  Assert.AreEqual('Rows shown: 1 to 20.', FDialog.NoteLabel.Caption);
  mPage.RowsEdit.Text := '';
  Assert.IsFalse(FDialog.OkButton.Enabled, 'leer');
  mPage.RowsEdit.Text := '8';
  mPage.RefreshBox.Choice := 0;
  Assert.IsTrue(FDialog.OkButton.Enabled);
  Assert.AreEqual(8, FDialog.OwnTile.Rows);
  Assert.AreEqual(5, FDialog.OwnTile.RefreshMinutes);
end;

procedure TAtlasOwnTileDialogTests.SavedSearchesArriveLater;
var
  mTile: TAtlasOwnTile;
  mPage: TAtlasOwnTileQueryPage;
begin
  mTile := Tile(TAtlasOwnTileKind.Query, 'Fehler');
  mTile.Connection := 'Firma';
  mTile.Query := 'Offen';
  Open(mTile);
  mPage := FDialog.Page(TAtlasOwnTileKind.Query) as TAtlasOwnTileQueryPage;
  Assert.AreEqual(1, Integer(mPage.QueryBox.Items.Count));
  FFake.AnswerSaved([TFakeOwnTileChoices.Saved('9-1', 'Bugs 2.6', 'mine')]);
  Assert.AreEqual(2, Integer(mPage.QueryBox.Items.Count));
  Assert.AreEqual(0, mPage.QueryBox.Choice, 'die Auswahl bleibt');
end;

procedure TAtlasOwnTileDialogTests.KindSwitchesFieldsAndDefaultTitle;
begin
  Open(Tile(TAtlasOwnTileKind.Note, 'Note'));
  Assert.IsFalse(FDialog.OkButton.Enabled, 'Text fehlt');
  Choose(TAtlasOwnTileKind.Numbers);
  Assert.IsTrue(FDialog.Page(TAtlasOwnTileKind.Numbers).Visible);
  Assert.IsFalse(FDialog.Page(TAtlasOwnTileKind.Note).Visible);
  Assert.AreEqual('Atlas numbers', FDialog.TitleEdit.Text, 'die Vorgabe folgt der Art');
  Assert.IsTrue(FDialog.OkButton.Enabled);
  FDialog.TitleEdit.Text := 'Mein Stand';
  Choose(TAtlasOwnTileKind.Links);
  Assert.AreEqual('Mein Stand', FDialog.TitleEdit.Text, 'ein eigener Titel bleibt');
  Assert.IsFalse(FDialog.OkButton.Enabled);
end;

procedure TAtlasOwnTileDialogTests.NoteReturnsItsLines;
var
  mTile: TAtlasOwnTile;
  mPage: TAtlasOwnTileNotePage;
begin
  mTile := Tile(TAtlasOwnTileKind.Note, 'Release');
  mTile.Text := 'eins'#10'- [ ] zwei';
  Open(mTile);
  mPage := FDialog.Page(TAtlasOwnTileKind.Note) as TAtlasOwnTileNotePage;
  Assert.AreEqual(mTile.Text, FDialog.OwnTile.Text);
  mPage.Memo.Text := 'eins'#13#10'drei';
  Assert.AreEqual('eins'#10'drei', FDialog.OwnTile.Text);
  mPage.Memo.Text := '';
  Assert.IsFalse(FDialog.OkButton.Enabled);
end;

procedure TAtlasOwnTileDialogTests.TeamTileIsReadOnly;
var
  mTile: TAtlasOwnTile;
  mKind: TAtlasOwnTileKind;
begin
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    mTile := Tile(mKind, 'Team');
    mTile.Source := TAtlasOwnTileSource.Team;
    Open(mTile);
    Assert.IsTrue(FDialog.OkButton = nil, 'nur Schließen');
    Assert.IsTrue(FDialog.TitleEdit.ReadOnly);
    Assert.IsFalse(FDialog.KindBox.Enabled);
    Assert.IsTrue(Pos('.atlas', FDialog.NoteLabel.Caption) > 0, 'sagt, warum');
  end;
end;

procedure TAtlasOwnTileDialogTests.NoRequestBeforeAQueryIsShown;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Numbers, 'Zahlen');
  mTile.Query := 'Offen';
  Open(mTile);
  Assert.AreEqual(0, Integer(Length(FFake.Previews)), 'kein Netzzugriff für andere Arten');
  Choose(TAtlasOwnTileKind.Query);
  Assert.AreEqual(1, Integer(Length(FFake.Previews)));
end;

initialization
  // Wie die Shell beim Anmelden des Moduls: Die Ansichten fragen ihre Regeln über TAtlasWelcomeRules.
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  TDUnitX.RegisterTestFixture(TAtlasOwnTileDialogTests);

end.
