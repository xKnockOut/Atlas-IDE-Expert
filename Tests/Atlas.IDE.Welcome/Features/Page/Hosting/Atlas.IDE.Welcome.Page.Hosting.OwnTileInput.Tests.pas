unit Atlas.IDE.Welcome.Page.Hosting.OwnTileInput.Tests;

// Eingaben des Dialogs „Kachel bearbeiten“ (#3807): was für „OK“ noch fehlt, Angaben für die Ablage und die Liste
// der Knöpfe einer Links-Kachel.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileInputTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TitleIsNeededExceptForQueries;
    [Test]
    procedure QueryNeedsQueryAndRows;
    [Test]
    procedure NoteNeedsTextAndLinksNeedOne;
    [Test]
    procedure EveryMissingValueHasAHint;
    [Test]
    procedure CleanTakesTheNameOfTheQueryAsTitle;
    /// <summary>Wer im Dialog die Art wechselt, nimmt keine Angaben der alten Art mit.</summary>
    [Test]
    procedure CleanKeepsOnlyValuesOfTheKind;
    /// <summary>Eine Notiz hat keine Zeilenzahl; wird im Dialog eine Abfrage daraus, gelten die Vorgaben.</summary>
    [Test]
    procedure DialogStartsWithDefaultsOfAQuery;
    /// <summary>Ohne eigenen Titel heißt die Kachel wie ihre Abfrage, auch nachdem der Dialog eine andere
    /// gewählt hat.</summary>
    [Test]
    procedure TitleFollowsTheQueryUnlessItIsYourOwn;
    [Test]
    procedure RefreshOffersTheCurrentValueToo;
    [Test]
    procedure WebLinkNeedsHttpAddress;
    [Test]
    procedure CommandShowsItsCaption;
    [Test]
    procedure LinksChangeAndRemoveTheSelectedOne;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileInput,
  Atlas.Tests.OwnTileChoices;

/// <summary>Kachel der Art AKind mit Titel und den Vorgaben für Zeilen und Takt.</summary>
function Tile(AKind: TAtlasOwnTileKind): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Kind := AKind;
  Result.Title := 'Titel';
  Result.Rows := 5;
  Result.RefreshMinutes := 15;
end;

/// <summary>Leere Knopfliste mit den Befehlen der Attrappe.</summary>
function NewLinks: TAtlasOwnTileLinkList;
var
  mChoices: IAtlasOwnTileChoices;
begin
  mChoices := TFakeOwnTileChoices.Create;
  Result := TAtlasOwnTileLinkList.Create(nil, mChoices.Commands);
end;

{ TAtlasOwnTileInputTests }

procedure TAtlasOwnTileInputTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasOwnTileInputTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasOwnTileInputTests.TitleIsNeededExceptForQueries;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Numbers);
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.None);
  mTile.Title := '  ';
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Title);
  mTile.Kind := TAtlasOwnTileKind.Query;
  mTile.Query := 'Offen';
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.None, 'heißt wie die Abfrage');
end;

procedure TAtlasOwnTileInputTests.QueryNeedsQueryAndRows;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Query);
  mTile.Query := 'Offen';
  mTile.Rows := 0;
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Rows, 'zu wenige');
  mTile.Rows := 21;
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Rows, 'zu viele');
  mTile.Rows := 20;
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.None);
end;

procedure TAtlasOwnTileInputTests.NoteNeedsTextAndLinksNeedOne;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Note);
  mTile.Text := #10' '#10;
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Text);
  mTile.Text := 'Tag setzen';
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.None);
  mTile := Tile(TAtlasOwnTileKind.Links);
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.Links);
  mTile.Links := mTile.Links + [TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, '', 'Atlas.Build.All')];
  Assert.IsTrue(TAtlasOwnTileInput.Missing(mTile) = TAtlasOwnTileMissing.None);
end;

procedure TAtlasOwnTileInputTests.EveryMissingValueHasAHint;
var
  mMissing: TAtlasOwnTileMissing;
begin
  for mMissing := Low(TAtlasOwnTileMissing) to High(TAtlasOwnTileMissing) do
  begin
    Assert.AreEqual(mMissing = TAtlasOwnTileMissing.None, TAtlasOwnTileInput.Hint(mMissing) = '',
      IntToStr(Ord(mMissing)));
  end;
  Assert.AreEqual('Rows shown: 1 to 20.', TAtlasOwnTileInput.Hint(TAtlasOwnTileMissing.Rows));
end;

procedure TAtlasOwnTileInputTests.CleanTakesTheNameOfTheQueryAsTitle;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  mTile.Query := 'Offen';
  mTile.Title := ' ';
  Assert.AreEqual('Offen', TAtlasOwnTileInput.Clean(mTile).Title);
  mTile.Title := ' Fehler ';
  Assert.AreEqual('Fehler', TAtlasOwnTileInput.Clean(mTile).Title);
end;

procedure TAtlasOwnTileInputTests.CleanKeepsOnlyValuesOfTheKind;
var
  mTile, mClean: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Note);
  mTile.Id := 'a';
  mTile.Enabled := True;
  mTile.Connection := 'Firma';
  mTile.Query := 'Offen';
  mTile.SavedId := '9-1';
  mTile.Text := 'eins'#13#10'zwei';
  mTile.Links := mTile.Links + [TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, '', 'Atlas.Build.All')];
  mClean := TAtlasOwnTileInput.Clean(mTile);
  Assert.AreEqual('a', mClean.Id);
  Assert.IsTrue(mClean.Enabled);
  Assert.AreEqual('eins'#10'zwei', mClean.Text);
  Assert.AreEqual('', mClean.Connection + mClean.Query + mClean.SavedId);
  Assert.AreEqual(0, Integer(Length(mClean.Links)));
  mTile.Kind := TAtlasOwnTileKind.Query;
  mClean := TAtlasOwnTileInput.Clean(mTile);
  Assert.AreEqual('Firma/Offen/9-1', mClean.Connection + '/' + mClean.Query + '/' + mClean.SavedId);
  Assert.AreEqual('', mClean.Text);
end;

procedure TAtlasOwnTileInputTests.DialogStartsWithDefaultsOfAQuery;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Note);
  mTile.Rows := 0;
  mTile.RefreshMinutes := 0;
  mTile := TAtlasOwnTileInput.ForDialog(mTile);
  Assert.AreEqual(5, mTile.Rows);
  Assert.AreEqual(15, mTile.RefreshMinutes);
  mTile.Rows := 7;
  mTile.RefreshMinutes := 30;
  mTile := TAtlasOwnTileInput.ForDialog(mTile);
  Assert.AreEqual(7, mTile.Rows, 'gespeicherte Werte bleiben');
  Assert.AreEqual(30, mTile.RefreshMinutes);
end;

procedure TAtlasOwnTileInputTests.TitleFollowsTheQueryUnlessItIsYourOwn;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  mTile.Title := '';
  mTile.Query := 'Meine Bugs';
  mTile := TAtlasOwnTileInput.ForDialog(TAtlasOwnTileInput.Clean(mTile));
  mTile.Query := 'Offene Reviews';
  Assert.AreEqual('Offene Reviews', TAtlasOwnTileInput.Clean(mTile).Title);
  mTile.Title := 'Eigener';
  mTile := TAtlasOwnTileInput.ForDialog(TAtlasOwnTileInput.Clean(mTile));
  Assert.AreEqual('Eigener', mTile.Title);
end;

procedure TAtlasOwnTileInputTests.RefreshOffersTheCurrentValueToo;
var
  mMinutes: TArray<Integer>;
begin
  mMinutes := TAtlasOwnTileInput.RefreshMinutes(15);
  Assert.AreEqual(5, mMinutes[0], 'kürzester Takt');
  Assert.AreEqual(6, Integer(Length(mMinutes)));
  mMinutes := TAtlasOwnTileInput.RefreshMinutes(45);
  Assert.AreEqual(7, Integer(Length(mMinutes)), 'von Hand eingetragen');
  Assert.AreEqual(45, mMinutes[4], 'an seiner Stelle');
end;

procedure TAtlasOwnTileInputTests.WebLinkNeedsHttpAddress;
var
  mLinks: TAtlasOwnTileLinkList;
begin
  mLinks := NewLinks;
  try
    Assert.IsFalse(mLinks.AddUrl('Editor', 'C:\Windows\notepad.exe'));
    Assert.IsFalse(mLinks.AddUrl('Editor', 'file:///c:/x.exe'));
    Assert.IsFalse(mLinks.AddUrl('Skript', 'javascript:alert(1)'));
    Assert.AreEqual(0, Integer(Length(mLinks.Links)));
    Assert.IsTrue(mLinks.AddUrl(' Wiki ', ' https://wiki.example.com '));
    Assert.AreEqual('Wiki', mLinks.Caption(0));
    Assert.AreEqual('https://wiki.example.com', mLinks.Target(0));
    Assert.IsTrue(mLinks.AddUrl('', 'https://ci.example.com'));
    Assert.AreEqual('https://ci.example.com', mLinks.Caption(1), 'ohne Beschriftung die Adresse');
    Assert.AreEqual(1, mLinks.Selected, 'der neue ist gewählt');
  finally
    mLinks.Free;
  end;
end;

procedure TAtlasOwnTileInputTests.CommandShowsItsCaption;
var
  mLinks: TAtlasOwnTileLinkList;
begin
  mLinks := NewLinks;
  try
    mLinks.AddCommand(0);
    Assert.AreEqual('Atlas.Build.All', mLinks.Links[0].Target);
    Assert.AreEqual('Alle Projekte bauen', mLinks.Caption(0));
    Assert.AreEqual('Atlas command: Alle Projekte bauen', mLinks.Target(0));
    mLinks.AddCommand(7);
    Assert.AreEqual(1, Integer(Length(mLinks.Links)), 'keinen gewählt');
  finally
    mLinks.Free;
  end;
end;

procedure TAtlasOwnTileInputTests.LinksChangeAndRemoveTheSelectedOne;
var
  mLinks: TAtlasOwnTileLinkList;
begin
  mLinks := NewLinks;
  try
    mLinks.AddUrl('A', 'https://a.example.com');
    mLinks.AddUrl('B', 'https://b.example.com');
    mLinks.AddCommand(1);
    mLinks.Selected := 1;
    Assert.IsFalse(mLinks.Change('B', 'mailto:b@example.com'));
    Assert.IsTrue(mLinks.Change('B2', 'https://b2.example.com'));
    Assert.AreEqual('B2', mLinks.Caption(1));
    mLinks.Selected := 2;
    Assert.IsTrue(mLinks.Change('Board', 'wird nicht gelesen'));
    Assert.AreEqual('Atlas.Board.Open', mLinks.Links[2].Target, 'der Befehl bleibt');
    mLinks.Remove;
    Assert.AreEqual(1, mLinks.Selected, 'der letzte');
    mLinks.Remove;
    mLinks.Remove;
    Assert.AreEqual(-1, mLinks.Selected);
    mLinks.Remove;
    Assert.AreEqual(0, Integer(Length(mLinks.Links)));
  finally
    mLinks.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileInputTests);

end.
