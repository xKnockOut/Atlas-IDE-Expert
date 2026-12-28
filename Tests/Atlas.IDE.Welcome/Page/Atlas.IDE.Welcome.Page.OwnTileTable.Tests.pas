unit Atlas.IDE.Welcome.Page.OwnTileTable.Tests;

// Tabelle „Eigene Kacheln“ der Optionsseite (#3807): persönliche Kacheln vor denen der .atlas, Anlegen, Kopieren,
// Entfernen, Verschieben und Anzeigen; Kacheln der .atlas bleiben unverändert.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Page.OwnTileTable;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileTableTests = class
  private
    FTable: TAtlasOwnTileTable;
    /// <summary>Kennungen der Zeilen in ihrer Reihenfolge, mit Komma; Kacheln der .atlas mit „*“.</summary>
    function Ids: string;
    /// <summary>Lädt ACount persönliche Notizen n1, n2 …</summary>
    procedure LoadNotes(ACount: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PersonalTilesStandBeforeTeamTiles;
    /// <summary>Ohne Änderung bleibt der gespeicherte Text, auch mit Einträgen, die diese Version nicht kennt.
    /// </summary>
    [Test]
    procedure UnchangedTableKeepsTheStoredText;
    /// <summary>Auch hin und zurück ist keine Änderung: Legt die VCL das Fenster der Liste neu an, meldet sie jedes
    /// Häkchen erst aus und dann wieder an.</summary>
    [Test]
    procedure ThereAndBackKeepsTheStoredText;
    [Test]
    procedure NewTileIsReadyToShow;
    [Test]
    procedure AddedTileStandsBehindThePersonalOnes;
    [Test]
    procedure TwelvePersonalTilesAtMost;
    [Test]
    procedure CopyOfTeamTileIsPersonal;
    [Test]
    procedure CopyStandsBehindItsOriginal;
    [Test]
    procedure RemoveTakesOnlyPersonalTiles;
    [Test]
    procedure MovesStayWithinThePersonalTiles;
    [Test]
    procedure ShowSwitchesPersonalTile;
    /// <summary>Ausblenden einer Kachel der .atlas merkt nur die Kennung; fremde Kennungen bleiben.</summary>
    [Test]
    procedure ShowHidesTeamTilePersonally;
    [Test]
    procedure TeamTileSwitchedOffInTheFileStaysOff;
    /// <summary>Ein Layout schaltet nach der Kennung auf der Seite: auch Kacheln der .atlas, die hier fehlen oder
    /// abgeschaltet sind; unbekannte persönliche bleiben ohne Wirkung.</summary>
    [Test]
    procedure LayoutsSwitchByTheIdOfThePage;
    [Test]
    procedure ReplaceKeepsIdentityOfTheRow;
    [Test]
    procedure NoteTellsWhatLimitsTheTable;
    /// <summary>Jede Änderung lässt stehen, was diese Version nicht versteht; Entfernen entfernt die Kachel.</summary>
    [Test]
    procedure ChangesKeepWhatAtlasDoesNotKnow;
    /// <summary>Kein JSON: Die Liste ist leer, nichts lässt sich anlegen, und der Text bleibt.</summary>
    [Test]
    procedure UnreadableTextLocksTheTable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store;

const
  cPersonal = '[{"id":"bugs","title":"Fehler","type":"query","query":"Offen","rows":5,"refresh":15},' +
    '{"id":"todo","title":"Release","type":"note","text":"- [ ] Tag","enabled":false}]';
  cTeam = '[{"id":"links","title":"Team links","type":"links","links":[' +
    '{"caption":"Wiki","url":"https://wiki.example.com"}]}]';

  // Unbekannte Art, unbekanntes Feld und ein Knopf ohne http(s): Read lässt alles drei weg.
  cForeign = '[{"id":"neu","type":"chart"},{"id":"q","title":"Q","type":"query","query":"Bugs","connection":"Firma",' +
    '"color":"red"},{"id":"l","title":"L","type":"links","links":[{"caption":"W","url":"wiki.example.com"}]},' +
    '{"id":"n","title":"N","type":"note","text":"- [ ] a"}]';
  // Abgeschnitten, also kein JSON.
  cBroken = '[{"id":"q","title":"Q","type":"query"';

{ TAtlasOwnTileTableTests }

procedure TAtlasOwnTileTableTests.Setup;
begin
  FTable := TAtlasOwnTileTable.Create;
end;

procedure TAtlasOwnTileTableTests.TearDown;
begin
  FreeAndNil(FTable);
end;

function TAtlasOwnTileTableTests.Ids: string;
var
  mTile: TAtlasOwnTile;
begin
  Result := '';
  for mTile in FTable.Rows do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mTile.Id;
    if mTile.Source = TAtlasOwnTileSource.Team then
    begin
      Result := Result + '*';
    end;
  end;
end;

procedure TAtlasOwnTileTableTests.LoadNotes(ACount: Integer);
var
  mTiles: TArray<TAtlasOwnTile>;
  mTile: TAtlasOwnTile;
  mIndex: Integer;
begin
  mTiles := nil;
  for mIndex := 1 to ACount do
  begin
    mTile := TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Note, 'Notiz');
    mTile.Id := 'n' + IntToStr(mIndex);
    mTiles := mTiles + [mTile];
  end;
  FTable.Load(TAtlasOwnTiles.ToJson(mTiles), cTeam, '');
end;

procedure TAtlasOwnTileTableTests.PersonalTilesStandBeforeTeamTiles;
begin
  FTable.Load(cPersonal, cTeam, '');
  Assert.AreEqual('bugs,todo,links*', Ids);
  Assert.AreEqual(0, FTable.Selected, 'erste Zeile gewählt');
  FTable.Load('[]', '', '');
  Assert.AreEqual('', Ids);
  Assert.AreEqual(-1, FTable.Selected, 'ohne Zeilen keine Auswahl');
  Assert.IsFalse(FTable.Editable);
end;

procedure TAtlasOwnTileTableTests.UnchangedTableKeepsTheStoredText;
const
  cFuture = '[{"id":"ci","title":"Bau","type":"ci"},{"id":"a","title":"A","type":"note","text":""}]';
begin
  FTable.Load(cFuture, cTeam, 'atlas.widget.team.links');
  Assert.AreEqual('a,links*', Ids);
  Assert.AreEqual(cFuture, FTable.PersonalJson);
  Assert.AreEqual('atlas.widget.team.links', FTable.Hidden);
  FTable.Show(0, True);
  Assert.AreEqual(cFuture, FTable.PersonalJson, 'schon angezeigt');
end;

procedure TAtlasOwnTileTableTests.ThereAndBackKeepsTheStoredText;
const
  cStored = '[ {"id":"x","type":"later","title":"Später"}, {"id":"n","title":"Zahlen","type":"numbers"} ]';
begin
  FTable.Load(cStored, '', '');
  FTable.Show(0, False);
  Assert.AreNotEqual(cStored, FTable.PersonalJson);
  FTable.Show(0, True);
  Assert.AreEqual(cStored, FTable.PersonalJson);
end;

procedure TAtlasOwnTileTableTests.NewTileIsReadyToShow;
var
  mTile: TAtlasOwnTile;
begin
  mTile := TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Query, 'Offene Fehler');
  Assert.AreNotEqual('', mTile.Id);
  Assert.AreEqual('Offene Fehler', mTile.Title);
  Assert.IsTrue(mTile.Enabled);
  Assert.IsTrue(mTile.Source = TAtlasOwnTileSource.Personal);
  Assert.IsTrue(mTile.Kind = TAtlasOwnTileKind.Query);
  Assert.AreEqual(TAtlasOwnTiles.cDefaultRows, mTile.Rows);
  Assert.AreEqual(TAtlasOwnTiles.cDefaultRefreshMinutes, mTile.RefreshMinutes);
end;

procedure TAtlasOwnTileTableTests.AddedTileStandsBehindThePersonalOnes;
var
  mTile: TAtlasOwnTile;
begin
  FTable.Load(cPersonal, cTeam, '');
  mTile := TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Numbers, 'Zahlen');
  mTile.Id := 'neu';
  Assert.IsTrue(FTable.Add(mTile));
  Assert.AreEqual('bugs,todo,neu,links*', Ids);
  Assert.AreEqual(2, FTable.Selected, 'die neue Zeile ist gewählt');
  Assert.AreEqual(3, Integer(Length(TAtlasOwnTiles.Read(FTable.PersonalJson, TAtlasOwnTileSource.Personal))),
    'gespeichert ohne die Kachel der .atlas');
end;

procedure TAtlasOwnTileTableTests.TwelvePersonalTilesAtMost;
begin
  LoadNotes(TAtlasOwnTiles.cMaxTiles - 1);
  Assert.IsTrue(FTable.CanAdd);
  Assert.IsTrue(FTable.Duplicate('Kopie'));
  Assert.IsFalse(FTable.CanAdd);
  Assert.IsFalse(FTable.Duplicate('Kopie'), 'Kopieren');
  Assert.IsFalse(FTable.Add(TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Note, 'Notiz')), 'Anlegen');
  Assert.AreEqual(TAtlasOwnTiles.cMaxTiles + 1, Integer(Length(FTable.Rows)), 'zwölf und die der .atlas');
end;

procedure TAtlasOwnTileTableTests.CopyOfTeamTileIsPersonal;
var
  mCopy: TAtlasOwnTile;
begin
  FTable.Load(cPersonal, cTeam, 'atlas.widget.team.links');
  FTable.Selected := 2;
  Assert.IsTrue(FTable.Duplicate('Kopie von Team links'));
  Assert.AreEqual(2, FTable.Selected);
  mCopy := FTable.Rows[2];
  Assert.IsTrue(mCopy.Source = TAtlasOwnTileSource.Personal);
  Assert.AreEqual('Kopie von Team links', mCopy.Title);
  Assert.AreNotEqual('links', mCopy.Id, 'eigene Kennung');
  Assert.IsTrue(mCopy.Enabled);
  Assert.AreEqual('https://wiki.example.com', mCopy.Links[0].Target);
  mCopy.Links[0].Caption := 'Anders';
  Assert.AreEqual('Wiki', FTable.Rows[3].Links[0].Caption, 'die Kachel der .atlas bleibt, wie sie ist');
end;

procedure TAtlasOwnTileTableTests.CopyStandsBehindItsOriginal;
begin
  FTable.Load(cPersonal, cTeam, '');
  Assert.IsTrue(FTable.Duplicate('Kopie von Fehler'));
  Assert.AreEqual(1, FTable.Selected);
  Assert.AreEqual('Kopie von Fehler', FTable.Rows[1].Title);
  Assert.AreEqual('Offen', FTable.Rows[1].Query);
  Assert.AreEqual('todo', FTable.Rows[2].Id);
end;

procedure TAtlasOwnTileTableTests.RemoveTakesOnlyPersonalTiles;
begin
  FTable.Load(cPersonal, cTeam, '');
  FTable.Selected := 2;
  Assert.IsFalse(FTable.Editable);
  FTable.Remove;
  Assert.AreEqual('bugs,todo,links*', Ids, 'die .atlas ändert der Dialog nicht');
  FTable.Selected := 1;
  FTable.Remove;
  Assert.AreEqual('bugs,links*', Ids);
  Assert.AreEqual(1, FTable.Selected, 'die nächste Zeile');
  FTable.Selected := 0;
  FTable.Remove;
  Assert.AreEqual('links*', Ids);
  Assert.AreEqual(0, FTable.Selected);
  Assert.AreEqual('[]', FTable.PersonalJson);
end;

procedure TAtlasOwnTileTableTests.MovesStayWithinThePersonalTiles;
begin
  FTable.Load(cPersonal, cTeam, '');
  Assert.IsFalse(FTable.CanMove(-1), 'oben');
  FTable.MoveBy(-1);
  Assert.AreEqual('bugs,todo,links*', Ids);
  Assert.IsTrue(FTable.CanMove(1));
  FTable.MoveBy(1);
  Assert.AreEqual('todo,bugs,links*', Ids);
  Assert.AreEqual(1, FTable.Selected, 'die Auswahl wandert mit');
  Assert.IsFalse(FTable.CanMove(1), 'darunter stehen die der .atlas');
  FTable.Selected := 2;
  Assert.IsFalse(FTable.CanMove(-1), '.atlas');
end;

procedure TAtlasOwnTileTableTests.ShowSwitchesPersonalTile;
begin
  FTable.Load(cPersonal, cTeam, '');
  Assert.IsTrue(FTable.IsShown(0));
  Assert.IsFalse(FTable.IsShown(1));
  FTable.Show(1, True);
  FTable.Show(0, False);
  Assert.IsFalse(FTable.IsShown(0));
  Assert.IsTrue(FTable.IsShown(1));
  Assert.IsFalse(TAtlasOwnTiles.Read(FTable.PersonalJson, TAtlasOwnTileSource.Personal)[0].Enabled, 'gespeichert');
  Assert.AreEqual('', FTable.Hidden, 'die Liste gilt nur für die .atlas');
end;

procedure TAtlasOwnTileTableTests.ShowHidesTeamTilePersonally;
begin
  FTable.Load(cPersonal, cTeam, 'atlas.widget.team.anderes');
  FTable.Show(2, False);
  Assert.IsFalse(FTable.IsShown(2));
  Assert.AreEqual('atlas.widget.team.anderes,atlas.widget.team.links', FTable.Hidden);
  Assert.AreEqual(cPersonal, FTable.PersonalJson, 'die persönlichen Kacheln bleiben');
  FTable.Show(2, True);
  Assert.IsTrue(FTable.IsShown(2));
  Assert.AreEqual('atlas.widget.team.anderes', FTable.Hidden);
end;

procedure TAtlasOwnTileTableTests.TeamTileSwitchedOffInTheFileStaysOff;
begin
  FTable.Load('[]', '[{"id":"z","title":"Zahlen","type":"numbers","enabled":false}]', '');
  Assert.IsFalse(FTable.IsShown(0));
  FTable.Show(0, True);
  Assert.IsFalse(FTable.IsShown(0), 'das entscheidet die .atlas');
  Assert.AreEqual('', FTable.Hidden);
end;

procedure TAtlasOwnTileTableTests.LayoutsSwitchByTheIdOfThePage;
var
  mStored: string;
begin
  FTable.Load(cPersonal, '[{"id":"aus","title":"Aus","type":"numbers","enabled":false}]', '');
  Assert.IsTrue(FTable.IsTileOn('atlas.widget.bugs'));
  Assert.IsFalse(FTable.IsTileOn('atlas.widget.todo'));
  Assert.IsTrue(FTable.IsTileOn('atlas.widget.team.aus'), 'ausgeschaltet vom Team, nicht vom Benutzer');
  Assert.IsTrue(FTable.IsTileOn('atlas.widget.fehlt'), 'unbekannt');
  FTable.SwitchTile('atlas.widget.fehlt', False);
  Assert.AreEqual(cPersonal, FTable.PersonalJson, 'unbekannte ändert nichts');
  FTable.SwitchTile('atlas.widget.todo', True);
  FTable.SwitchTile('Atlas.Widget.Bugs', False);
  Assert.IsTrue(FTable.IsShown(1));
  Assert.IsFalse(FTable.IsShown(0), 'Groß- und Kleinschreibung zählt nicht');
  mStored := FTable.PersonalJson;
  FTable.SwitchTile('atlas.widget.team.fremd', False);
  FTable.SwitchTile('atlas.widget.team.aus', False);
  Assert.IsFalse(FTable.IsTileOn('atlas.widget.team.fremd'));
  FTable.SwitchTile('atlas.widget.team.fremd', True);
  Assert.AreEqual('atlas.widget.team.aus', FTable.Hidden);
  Assert.AreEqual(mStored, FTable.PersonalJson, 'Kacheln der .atlas ändern die persönlichen nicht');
end;

procedure TAtlasOwnTileTableTests.ReplaceKeepsIdentityOfTheRow;
var
  mTile: TAtlasOwnTile;
begin
  FTable.Load(cPersonal, cTeam, '');
  mTile := TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Note, 'Notiz');
  mTile.Source := TAtlasOwnTileSource.Team;
  FTable.Replace(mTile);
  Assert.AreEqual('bugs,todo,links*', Ids);
  Assert.AreEqual('Notiz', FTable.Rows[0].Title);
  Assert.IsTrue(FTable.Rows[0].Kind = TAtlasOwnTileKind.Note);
  FTable.Selected := 2;
  FTable.Replace(mTile);
  Assert.AreEqual('Team links', FTable.Rows[2].Title, '.atlas');
end;

procedure TAtlasOwnTileTableTests.NoteTellsWhatLimitsTheTable;
begin
  FTable.Load(cPersonal, cTeam, '');
  Assert.IsTrue(FTable.Note = TAtlasOwnTileNote.None);
  FTable.Selected := 2;
  Assert.IsTrue(FTable.Note = TAtlasOwnTileNote.Team, 'nur lesbar');
  LoadNotes(TAtlasOwnTiles.cMaxTiles);
  Assert.IsTrue(FTable.Note = TAtlasOwnTileNote.TooManyShown, 'mit der .atlas dreizehn');
  FTable.Show(TAtlasOwnTiles.cMaxTiles, False);
  Assert.IsTrue(FTable.Note = TAtlasOwnTileNote.Full, 'keine weitere');
end;

procedure TAtlasOwnTileTableTests.ChangesKeepWhatAtlasDoesNotKnow;
var
  mTile: TAtlasOwnTile;
begin
  FTable.Load(cForeign, cTeam, '');
  FTable.Show(1, False);
  Assert.AreEqual(cForeign.Replace('com"}]}', 'com"}],"enabled":false}'), FTable.PersonalJson, 'ausgeblendet');
  FTable.Show(1, True);
  mTile := FTable.Rows[0];
  mTile.Title := 'Neu';
  FTable.Replace(mTile);
  Assert.AreEqual(cForeign.Replace('"title":"Q"', '"title":"Neu"'), FTable.PersonalJson, 'bearbeitet');
  FTable.Remove;
  Assert.AreEqual('[{"id":"neu","type":"chart"},{"id":"l"', FTable.PersonalJson.Substring(0, 38), 'entfernt');
  FTable.Selected := 1;
  FTable.Remove;
  FTable.Selected := 0;
  FTable.Remove;
  Assert.AreEqual('links*', Ids);
  Assert.AreEqual('[{"id":"neu","type":"chart"}]', FTable.PersonalJson, 'nur das Unverstandene bleibt');
end;

procedure TAtlasOwnTileTableTests.UnreadableTextLocksTheTable;
begin
  FTable.Load(cBroken, cTeam, '');
  Assert.AreEqual('links*', Ids);
  Assert.IsTrue(FTable.Note = TAtlasOwnTileNote.Unreadable, 'vor dem Hinweis zur .atlas');
  Assert.IsFalse(FTable.CanAdd);
  Assert.IsFalse(FTable.Add(TAtlasOwnTileTable.NewTile(TAtlasOwnTileKind.Note, 'Notiz')), 'Anlegen');
  Assert.IsFalse(FTable.Duplicate('Kopie'), 'Kopieren');
  Assert.AreEqual(cBroken, FTable.PersonalJson);
  FTable.Show(0, False);
  Assert.AreEqual('atlas.widget.team.links', FTable.Hidden, 'Kacheln der .atlas lassen sich weiter ausblenden');
  Assert.AreEqual(cBroken, FTable.PersonalJson);
  FTable.Load('', '', '');
  Assert.IsTrue(FTable.CanAdd, 'noch nichts gespeichert');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileTableTests);

end.
