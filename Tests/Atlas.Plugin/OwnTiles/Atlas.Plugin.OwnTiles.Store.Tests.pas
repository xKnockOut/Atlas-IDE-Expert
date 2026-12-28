/// <summary>Tests der eigenen Kacheln: Lesen, Schreiben, Umschreiben ohne Verlust, Zusammenführen mit der .atlas,
/// Grenzen.</summary>
unit Atlas.Plugin.OwnTiles.Store.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.OwnTiles.Contract;

type
  [TestFixture]
  TAtlasOwnTilesStoreTests = class
  private
    /// <summary>Kennungen von ATiles, durch Komma getrennt.</summary>
    function Ids(const ATiles: TArray<TAtlasOwnTile>): string;
    /// <summary>cForeign mit dem Stand ATiles; prüft auch, dass Lesen wieder ATiles ergibt.</summary>
    function Rewritten(const ATiles: TArray<TAtlasOwnTile>): string;
  public
    [Test]
    procedure ReadsEveryKind;
    [Test]
    procedure MissingValuesGetDefaults;
    [Test]
    procedure NumbersStayInTheirLimits;
    [Test]
    procedure BrokenEntriesFallAway;
    [Test]
    procedure OnlyWebAddressesAndCommandsAreTargets;
    [Test]
    procedure WritesWhatItReads;
    [Test]
    procedure EmptyListIsAnEmptyArray;
    [Test]
    procedure RewritingUnchangedTilesKeepsEverything;
    /// <summary>Unbekannte Felder und nicht verstandene Knöpfe der Kachel bleiben, solange sie dort nichts ändert.
    /// </summary>
    [Test]
    procedure RewritingChangesOnlyWhatDiffers;
    [Test]
    procedure EditedButtonsReplaceTheStoredOnes;
    [Test]
    procedure RemovedTileGoesWithItsDuplicates;
    /// <summary>Beim Verschieben rückt keine doppelte Kennung vor ihre Kachel: Read nähme sonst die falsche.</summary>
    [Test]
    procedure MovedTilesKeepTheirMeaning;
    [Test]
    procedure NewTileStandsInItsPlace;
    /// <summary>Ohne eigenen Titel nimmt Read den Namen der Abfrage; ändert sie sich, bleibt der Titel der Kachel.
    /// </summary>
    [Test]
    procedure RewrittenQueryKeepsTheTitleOfTheTile;
    [Test]
    procedure OtherKindDropsTheValuesOfTheOldOne;
    [Test]
    procedure UnreadableTextStaysAsItIs;
    [Test]
    procedure TeamTilesFollowPersonalOnes;
    [Test]
    procedure TileIdKeepsSourcesApart;
    [Test]
    procedure HiddenTilesAndSwitchedOffOnesAreNotShown;
    [Test]
    procedure NotMoreThanTheLimitIsShown;
    [Test]
    procedure HiddenListIsNormalized;
    [Test]
    procedure NewIdsDiffer;
    [Test]
    procedure SameAsComparesEveryValue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Store;

const
  cAll =
    '[{"id":"bugs","title":"Offene Fehler","type":"query","connection":"Firma","query":"Bugs 2.6","saved":"9-1",' +
    '"rows":7,"refresh":30},' +
    '{"id":"liste","title":"Release","type":"note","text":"- [ ] Tag\n- [x] Bau","enabled":false},' +
    '{"id":"team","title":"Links","type":"links","links":[{"caption":"Wiki","url":"https://wiki.example.com"},' +
    '{"caption":"Bauen","command":"Atlas.BuildAll"}]},' +
    '{"id":"zahlen","title":"Zahlen","type":"numbers"}]';
  // Drei lesbare Kacheln (a, l, b), dazwischen, was Read weglässt: unbekannte Art, unbekanntes Feld, Knopf ohne
  // http(s), doppelte Kennung, kein Objekt, Abfrage ohne Namen, ungültige Kennung.
  cChart = '{"id":"neu","type":"chart","title":"Kurve"}';
  cTileA = '{"id":"a","title":"A","type":"note","text":"x","color":"red"}';
  cBadButton = '{"caption":"Wiki","url":"wiki.example.com"}';
  cTileL = '{"id":"l","title":"L","type":"links","links":[' + cBadButton +
    ',{"caption":"gut","url":"https://a.example.com"}]}';
  cSecondA = '{"id":"a","title":"doppelt","type":"numbers"}';
  cRest = '7,{"id":"q","type":"query"},{"id":"../c","type":"note"}';
  cTileB = '{"id":"b","title":"B","type":"numbers"}';
  cForeign = '[' + cChart + ',' + cTileA + ',' + cTileL + ',' + cSecondA + ',' + cRest + ',' + cTileB + ']';

{ TAtlasOwnTilesStoreTests }

function TAtlasOwnTilesStoreTests.Ids(const ATiles: TArray<TAtlasOwnTile>): string;
var
  mTile: TAtlasOwnTile;
begin
  Result := '';
  for mTile in ATiles do
  begin
    Result := Result + ',' + TAtlasOwnTiles.TileId(mTile);
  end;
  Delete(Result, 1, 1);
end;

procedure TAtlasOwnTilesStoreTests.ReadsEveryKind;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cAll, TAtlasOwnTileSource.Personal);
  Assert.AreEqual(4, Integer(Length(mTiles)));
  Assert.IsTrue(mTiles[0].Kind = TAtlasOwnTileKind.Query, 'Abfrage');
  Assert.AreEqual('Firma|Bugs 2.6|9-1|7|30', Format('%s|%s|%s|%d|%d', [mTiles[0].Connection, mTiles[0].Query,
    mTiles[0].SavedId, mTiles[0].Rows, mTiles[0].RefreshMinutes]));
  Assert.IsTrue(mTiles[0].Enabled, 'ohne Angabe an');
  Assert.IsTrue(mTiles[1].Kind = TAtlasOwnTileKind.Note, 'Notiz');
  Assert.AreEqual('- [ ] Tag'#10'- [x] Bau', mTiles[1].Text);
  Assert.IsFalse(mTiles[1].Enabled);
  Assert.IsTrue(mTiles[2].Kind = TAtlasOwnTileKind.Links, 'Links');
  Assert.AreEqual(2, Integer(Length(mTiles[2].Links)));
  Assert.IsTrue(mTiles[2].Links[1].Kind = TAtlasOwnTileLinkKind.Command, 'Befehl');
  Assert.AreEqual('Atlas.BuildAll', mTiles[2].Links[1].Target);
  Assert.IsTrue(mTiles[3].Kind = TAtlasOwnTileKind.Numbers, 'Zahlen');
end;

procedure TAtlasOwnTilesStoreTests.MissingValuesGetDefaults;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read('[{"id":"a","type":"query","query":"Meine"}]', TAtlasOwnTileSource.Team);
  Assert.AreEqual(1, Integer(Length(mTiles)));
  Assert.AreEqual('Meine', mTiles[0].Title, 'ohne Titel der Name der Abfrage');
  Assert.AreEqual(TAtlasOwnTiles.cDefaultRows, mTiles[0].Rows);
  Assert.AreEqual(TAtlasOwnTiles.cDefaultRefreshMinutes, mTiles[0].RefreshMinutes);
  Assert.IsTrue(mTiles[0].Source = TAtlasOwnTileSource.Team, 'Herkunft');
end;

procedure TAtlasOwnTilesStoreTests.NumbersStayInTheirLimits;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read('[{"id":"a","title":"A","type":"query","query":"Q","rows":0,"refresh":1},' +
    '{"id":"b","title":"B","type":"query","query":"Q","rows":500,"refresh":99999}]', TAtlasOwnTileSource.Personal);
  Assert.AreEqual(TAtlasOwnTiles.cMinRows, mTiles[0].Rows);
  Assert.AreEqual(TAtlasOwnTiles.cMinRefreshMinutes, mTiles[0].RefreshMinutes);
  Assert.AreEqual(TAtlasOwnTiles.cMaxRows, mTiles[1].Rows);
  Assert.AreEqual(TAtlasOwnTiles.cMaxRefreshMinutes, mTiles[1].RefreshMinutes);
end;

procedure TAtlasOwnTilesStoreTests.BrokenEntriesFallAway;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasOwnTiles.Read('kein JSON', TAtlasOwnTileSource.Personal))));
  Assert.AreEqual(0, Integer(Length(TAtlasOwnTiles.Read('{"id":"a"}', TAtlasOwnTileSource.Personal))), 'kein Array');
  Assert.AreEqual(0, Integer(Length(TAtlasOwnTiles.Read('', TAtlasOwnTileSource.Personal))));
  Assert.AreEqual('atlas.widget.a', Ids(TAtlasOwnTiles.Read('[7,{"title":"ohne Kennung","type":"note"},' +
    '{"id":"x","title":"unbekannte Art","type":"feed"},{"id":"A ","title":"A","type":"note"},' +
    '{"id":"a","title":"doppelt","type":"note"},{"id":"../b","title":"Pfad","type":"note"},' +
    '{"id":"q","title":"ohne Abfrage","type":"query"}]', TAtlasOwnTileSource.Personal)));
end;

procedure TAtlasOwnTilesStoreTests.OnlyWebAddressesAndCommandsAreTargets;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read('[{"id":"a","title":"A","type":"links","links":[' +
    '{"caption":"Programm","url":"C:\\\\Windows\\\\notepad.exe"},{"caption":"Datei","url":"file:///c:/x.exe"},' +
    '{"caption":"Skript","url":"javascript:alert(1)"},{"caption":"leer","command":" "},' +
    '{"caption":"gut","url":"http://intranet/"},{"command":"Atlas.Search"}]}]', TAtlasOwnTileSource.Personal);
  Assert.AreEqual(2, Integer(Length(mTiles[0].Links)));
  Assert.AreEqual('http://intranet/', mTiles[0].Links[0].Target);
  Assert.AreEqual('Atlas.Search', mTiles[0].Links[1].Target);
  Assert.AreEqual('', mTiles[0].Links[1].Caption, 'Beschriftung setzt die Kachel');
end;

procedure TAtlasOwnTilesStoreTests.WritesWhatItReads;
var
  mFirst, mSecond: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  mFirst := TAtlasOwnTiles.Read(cAll, TAtlasOwnTileSource.Personal);
  mSecond := TAtlasOwnTiles.Read(TAtlasOwnTiles.ToJson(mFirst), TAtlasOwnTileSource.Personal);
  Assert.AreEqual(Integer(Length(mFirst)), Integer(Length(mSecond)));
  for mIndex := 0 to High(mFirst) do
  begin
    Assert.IsTrue(mFirst[mIndex].SameAs(mSecond[mIndex]), mFirst[mIndex].Id);
  end;
  Assert.DoesNotContain(TAtlasOwnTiles.ToJson([mFirst[3]]), '"rows"', 'nur die Angaben der Art');
end;

procedure TAtlasOwnTilesStoreTests.EmptyListIsAnEmptyArray;
begin
  Assert.AreEqual('[]', TAtlasOwnTiles.ToJson(nil));
end;

function TAtlasOwnTilesStoreTests.Rewritten(const ATiles: TArray<TAtlasOwnTile>): string;
var
  mRead: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  Result := TAtlasOwnTiles.Rewrite(cForeign, ATiles);
  mRead := TAtlasOwnTiles.Read(Result, TAtlasOwnTileSource.Personal);
  Assert.AreEqual(Ids(ATiles), Ids(mRead), 'Reihenfolge');
  for mIndex := 0 to High(ATiles) do
  begin
    Assert.IsTrue(ATiles[mIndex].SameAs(mRead[mIndex]), 'gelesen wie geschrieben: ' + ATiles[mIndex].Id);
  end;
end;

procedure TAtlasOwnTilesStoreTests.RewritingUnchangedTilesKeepsEverything;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  Assert.AreEqual('atlas.widget.a,atlas.widget.l,atlas.widget.b', Ids(mTiles));
  Assert.AreEqual(cForeign, Rewritten(mTiles));
end;

procedure TAtlasOwnTilesStoreTests.RewritingChangesOnlyWhatDiffers;
var
  mTiles: TArray<TAtlasOwnTile>;
  mJson: string;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  mTiles[0].Text := 'y';
  mTiles[1].Enabled := False;
  mJson := Rewritten(mTiles);
  Assert.AreEqual(cForeign.Replace('"text":"x"', '"text":"y"').Replace('com"}]}', 'com"}],"enabled":false}'), mJson);
  mTiles[0].Text := 'x';
  mTiles[1].Enabled := True;
  Assert.AreEqual(cForeign, TAtlasOwnTiles.Rewrite(mJson, mTiles), 'und zurück');
end;

procedure TAtlasOwnTilesStoreTests.EditedButtonsReplaceTheStoredOnes;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  mTiles[1].Links := mTiles[1].Links +
    [TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, 'Bauen', 'Atlas.BuildAll')];
  Assert.AreEqual(cForeign.Replace(cBadButton + ',', '').Replace('com"}]}',
    'com"},{"caption":"Bauen","command":"Atlas.BuildAll"}]}'), Rewritten(mTiles));
end;

procedure TAtlasOwnTilesStoreTests.RemovedTileGoesWithItsDuplicates;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  Assert.AreEqual('[' + cChart + ',' + cTileL + ',' + cRest + ',' + cTileB + ']', Rewritten(Copy(mTiles, 1)));
  Assert.AreEqual('[' + cChart + ',' + cRest + ']', Rewritten(nil), 'ohne lesbare Kachel');
end;

procedure TAtlasOwnTilesStoreTests.MovedTilesKeepTheirMeaning;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  mTiles := TArray<TAtlasOwnTile>.Create(mTiles[2], mTiles[1], mTiles[0]);
  Assert.AreEqual('[' + cChart + ',' + cTileB + ',' + cTileL + ',' + cRest + ',' + cTileA + ',' + cSecondA + ']',
    Rewritten(mTiles));
end;

procedure TAtlasOwnTilesStoreTests.NewTileStandsInItsPlace;
const
  cNew = '{"id":"z","title":"Z","type":"numbers"}';
var
  mTiles, mNew: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal);
  mNew := TAtlasOwnTiles.Read('[' + cNew + ']', TAtlasOwnTileSource.Personal);
  Assert.AreEqual(cForeign.Substring(0, cForeign.Length - 1) + ',' + cNew + ']', Rewritten(mTiles + mNew), 'hinten');
  Rewritten(mNew + mTiles);
  Assert.AreEqual('[' + cNew + ']', TAtlasOwnTiles.Rewrite('[]', mNew));
  Assert.AreEqual('[' + cNew + ']', TAtlasOwnTiles.Rewrite('', mNew), 'noch nichts gespeichert');
end;

procedure TAtlasOwnTilesStoreTests.RewrittenQueryKeepsTheTitleOfTheTile;
const
  cStored = '[{"id":"q","type":"query","query":"Bugs","rows":500}]';
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read(cStored, TAtlasOwnTileSource.Personal);
  mTiles[0].Connection := 'Firma';
  Assert.AreEqual(cStored.Replace('500}', '500,"connection":"Firma"}'), TAtlasOwnTiles.Rewrite(cStored, mTiles));
  mTiles[0].Query := 'Reviews';
  mTiles := TAtlasOwnTiles.Read(TAtlasOwnTiles.Rewrite(cStored, mTiles), TAtlasOwnTileSource.Personal);
  Assert.AreEqual('Reviews', mTiles[0].Query);
  Assert.AreEqual('Bugs', mTiles[0].Title);
end;

procedure TAtlasOwnTilesStoreTests.OtherKindDropsTheValuesOfTheOldOne;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Read('[{"id":"q","title":"T","type":"query","query":"Bugs","rows":7,"color":"red"}]',
    TAtlasOwnTileSource.Personal);
  mTiles[0].Kind := TAtlasOwnTileKind.Note;
  mTiles[0].Text := 'Text';
  Assert.AreEqual('[{"id":"q","title":"T","type":"note","color":"red","text":"Text"}]',
    TAtlasOwnTiles.Rewrite('[{"id":"q","title":"T","type":"query","query":"Bugs","rows":7,"color":"red"}]', mTiles));
end;

procedure TAtlasOwnTilesStoreTests.UnreadableTextStaysAsItIs;
const
  cBroken = '[{"id":"a","title":"A","type":"note"';
var
  mNew: TArray<TAtlasOwnTile>;
begin
  mNew := TAtlasOwnTiles.Read('[{"id":"z","title":"Z","type":"numbers"}]', TAtlasOwnTileSource.Personal);
  Assert.AreEqual(cBroken, TAtlasOwnTiles.Rewrite(cBroken, mNew));
  Assert.AreEqual('{"id":"a"}', TAtlasOwnTiles.Rewrite('{"id":"a"}', mNew), 'kein Array');
  Assert.IsFalse(TAtlasOwnTiles.IsReadable(cBroken));
  Assert.IsFalse(TAtlasOwnTiles.IsReadable('{"id":"a"}'), 'kein Array');
  Assert.IsTrue(TAtlasOwnTiles.IsReadable(cForeign));
  Assert.IsTrue(TAtlasOwnTiles.IsReadable(' '), 'leer');
end;

procedure TAtlasOwnTilesStoreTests.TeamTilesFollowPersonalOnes;
begin
  Assert.AreEqual('atlas.widget.a,atlas.widget.team.a,atlas.widget.team.b', Ids(TAtlasOwnTiles.Merge(
    '[{"id":"a","title":"A","type":"note"}]',
    '[{"id":"a","title":"A2","type":"note"},{"id":"b","title":"B","type":"note"}]')));
end;

procedure TAtlasOwnTilesStoreTests.TileIdKeepsSourcesApart;
begin
  Assert.IsTrue(TAtlasOwnTiles.IsTileId('atlas.widget.team.a'));
  Assert.IsTrue(TAtlasOwnTiles.IsTileId('atlas.widget.a'));
  Assert.IsFalse(TAtlasOwnTiles.IsTileId('atlas.issues'));
end;

procedure TAtlasOwnTilesStoreTests.HiddenTilesAndSwitchedOffOnesAreNotShown;
var
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTiles := TAtlasOwnTiles.Merge('[{"id":"a","title":"A","type":"note"},' +
    '{"id":"b","title":"B","type":"note","enabled":false}]', '[{"id":"c","title":"C","type":"note"},' +
    '{"id":"d","title":"D","type":"note"}]');
  Assert.AreEqual('atlas.widget.a,atlas.widget.team.d', Ids(TAtlasOwnTiles.Shown(mTiles, 'atlas.widget.team.c')));
end;

procedure TAtlasOwnTilesStoreTests.NotMoreThanTheLimitIsShown;
var
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  mTiles := nil;
  for mIndex := 1 to TAtlasOwnTiles.cMaxTiles + 3 do
  begin
    mTiles := mTiles + TAtlasOwnTiles.Read(Format('[{"id":"k%d","title":"K","type":"note"}]', [mIndex]),
      TAtlasOwnTileSource.Personal);
  end;
  Assert.AreEqual(TAtlasOwnTiles.cMaxTiles, Integer(Length(TAtlasOwnTiles.Shown(mTiles, ''))));
end;

procedure TAtlasOwnTilesStoreTests.HiddenListIsNormalized;
var
  mHidden: string;
begin
  mHidden := TAtlasOwnTiles.WithHidden(' Atlas.Widget.Team.A,, atlas.issues ', 'atlas.widget.team.b', True);
  Assert.AreEqual('atlas.widget.team.a,atlas.widget.team.b', mHidden);
  Assert.AreEqual(mHidden, TAtlasOwnTiles.WithHidden(mHidden, 'atlas.widget.team.b', True), 'nicht doppelt');
  Assert.AreEqual('atlas.widget.team.b', TAtlasOwnTiles.WithHidden(mHidden, 'atlas.widget.team.a', False));
  Assert.IsTrue(TAtlasOwnTiles.IsHidden(mHidden, 'atlas.widget.team.a'));
  Assert.IsFalse(TAtlasOwnTiles.IsHidden(mHidden, 'atlas.widget.team'), 'nur ganze Kennungen');
end;

procedure TAtlasOwnTilesStoreTests.NewIdsDiffer;
var
  mFirst: string;
begin
  mFirst := TAtlasOwnTiles.NewId;
  Assert.AreNotEqual(mFirst, TAtlasOwnTiles.NewId);
  Assert.AreEqual(1, Integer(Length(TAtlasOwnTiles.Read(Format('[{"id":"%s","title":"A","type":"note"}]', [mFirst]),
    TAtlasOwnTileSource.Personal))), 'gültig beim Lesen');
end;

procedure TAtlasOwnTilesStoreTests.SameAsComparesEveryValue;
var
  mTile, mOther: TAtlasOwnTile;
begin
  mTile := TAtlasOwnTiles.Read(cAll, TAtlasOwnTileSource.Personal)[2];
  mOther := mTile;
  Assert.IsTrue(mTile.SameAs(mOther));
  mOther.Links := Copy(mTile.Links);
  mOther.Links[0].Caption := 'anders';
  Assert.IsFalse(mTile.SameAs(mOther), 'Knopf');
  Assert.IsTrue(mTile.SameHeadAs(mOther), 'Titelzeile gleich');
  mOther.Title := 'Neu';
  Assert.IsFalse(mTile.SameHeadAs(mOther), 'Titel');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTilesStoreTests);

end.
