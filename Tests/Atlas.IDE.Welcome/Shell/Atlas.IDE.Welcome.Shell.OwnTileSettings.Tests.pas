/// <summary>Tests der eigenen Kacheln in den Einstellungen: Auswahl, Ein- und Ausblenden, Ersetzen.</summary>
unit Atlas.IDE.Welcome.Shell.OwnTileSettings.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Shell.OwnTileSettings;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileSettingsTests = class
  private
    /// <summary>Einstellungen mit zwei persönlichen Kacheln: bugs (an) und notiz (aus).</summary>
    function Settings: TAtlasPluginSettings;
    /// <summary>Einstellungen mit ACount angeschalteten persönlichen Kacheln n0, n1 …</summary>
    function SettingsWith(ACount: Integer): TAtlasPluginSettings;
    /// <summary>Kennungen von AEntries, ausgeblendete in Klammern.</summary>
    function Line(const AEntries: TArray<TAtlasOwnTileEntry>): string;
  public
    [Test]
    procedure HiddenTilesStayListed;
    [Test]
    procedure SwitchedOffMeansNoTiles;
    [Test]
    procedure TilesBeyondTheLimitAreListedAsHidden;
    /// <summary>In der .atlas ausgeschaltet: Einblenden könnte sie nicht zeigen.</summary>
    [Test]
    procedure TeamTilesSwitchedOffAreNotListed;
    /// <summary>Kein Platz mehr für die Kachel der .atlas: erst wieder da, wenn eine andere Platz macht.</summary>
    [Test]
    procedure TeamTilesBeyondTheLimitAreNotListed;
    [Test]
    procedure HidingAPersonalTileSwitchesItsEntryOff;
    [Test]
    procedure HidingATeamTileRemembersItsId;
    [Test]
    procedure UnknownTilesChangeNothing;
    [Test]
    procedure ReplacesAPersonalTileInPlace;
    [Test]
    procedure TeamTilesAreNeverReplaced;
    [Test]
    procedure TicksATaskOfTheShownText;
    [Test]
    procedure TickOnAnOldTextChangesNothing;
    /// <summary>Ausblenden, Bearbeiten und Abhaken lassen stehen, was diese Version nicht versteht.</summary>
    [Test]
    procedure ChangesKeepWhatAtlasDoesNotKnow;
    [Test]
    procedure UnreadableTextIsNeverReplaced;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.Plugin.Settings.TestSupport;

const
  cItems = '[{"id":"bugs","title":"Fehler","type":"query","query":"Bugs"},' +
    '{"id":"notiz","title":"Notiz","type":"note","text":"a","enabled":false}]';
  cTeam = '[{"id":"bugs","title":"Release","type":"note","text":"b"}]';
  // Unbekannte Art, unbekanntes Feld und ein Knopf ohne http(s): Read lässt alles drei weg.
  cForeign = '[{"id":"neu","type":"chart"},{"id":"q","title":"Q","type":"query","query":"Bugs","connection":"Firma",' +
    '"color":"red"},{"id":"l","title":"L","type":"links","links":[{"caption":"W","url":"wiki.example.com"}]},' +
    '{"id":"n","title":"N","type":"note","text":"- [ ] a"}]';
  // Abgeschnitten, also kein JSON.
  cBroken = '[{"id":"q","title":"Q","type":"query"';
  cBugs = 'atlas.widget.bugs';
  cNote = 'atlas.widget.notiz';
  cTeamBugs = 'atlas.widget.team.bugs';

{ TAtlasOwnTileSettingsTests }

function TAtlasOwnTileSettingsTests.Settings: TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  PutSetting(Result, 'WelcomePageWidgets', True);
  PutSetting(Result, 'WelcomePageWidgetsItems', cItems);
  PutSetting(Result, 'WelcomePageWidgetsHidden', '');
end;

function TAtlasOwnTileSettingsTests.SettingsWith(ACount: Integer): TAtlasPluginSettings;
var
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  SetLength(mTiles, ACount);
  for mIndex := 0 to High(mTiles) do
  begin
    mTiles[mIndex] := Default(TAtlasOwnTile);
    mTiles[mIndex].Id := 'n' + IntToStr(mIndex);
    mTiles[mIndex].Kind := TAtlasOwnTileKind.Numbers;
    mTiles[mIndex].Enabled := True;
  end;
  Result := Settings;
  PutSetting(Result, 'WelcomePageWidgetsItems', TAtlasOwnTiles.ToJson(mTiles));
end;

function TAtlasOwnTileSettingsTests.Line(const AEntries: TArray<TAtlasOwnTileEntry>): string;
var
  mEntry: TAtlasOwnTileEntry;
begin
  Result := '';
  for mEntry in AEntries do
  begin
    if mEntry.Shown then
    begin
      Result := Result + ' ' + TAtlasOwnTiles.TileId(mEntry.Tile);
    end
    else
    begin
      Result := Result + ' (' + TAtlasOwnTiles.TileId(mEntry.Tile) + ')';
    end;
  end;
  Result := Result.Trim;
end;

procedure TAtlasOwnTileSettingsTests.HiddenTilesStayListed;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Settings;
  PutSetting(mSettings, 'WelcomePageWidgetsHidden', cTeamBugs);
  Assert.AreEqual(cBugs + ' (' + cNote + ') (' + cTeamBugs + ')',
    Line(TAtlasOwnTileSettings.Entries(mSettings, cTeam)));
end;

procedure TAtlasOwnTileSettingsTests.SwitchedOffMeansNoTiles;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Settings;
  PutSetting(mSettings, 'WelcomePageWidgets', False);
  Assert.AreEqual('', Line(TAtlasOwnTileSettings.Entries(mSettings, cTeam)));
end;

procedure TAtlasOwnTileSettingsTests.TilesBeyondTheLimitAreListedAsHidden;
var
  mEntries: TArray<TAtlasOwnTileEntry>;
begin
  mEntries := TAtlasOwnTileSettings.Entries(SettingsWith(TAtlasOwnTiles.cMaxTiles + 1), '');
  Assert.AreEqual(TAtlasOwnTiles.cMaxTiles + 1, Integer(Length(mEntries)));
  Assert.IsTrue(mEntries[TAtlasOwnTiles.cMaxTiles - 1].Shown);
  Assert.IsFalse(mEntries[TAtlasOwnTiles.cMaxTiles].Shown);
end;

procedure TAtlasOwnTileSettingsTests.TeamTilesSwitchedOffAreNotListed;
const
  cOff = '[{"id":"bugs","title":"Release","type":"note","text":"b","enabled":false}]';
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Settings;
  Assert.AreEqual(cBugs + ' (' + cNote + ')', Line(TAtlasOwnTileSettings.Entries(mSettings, cOff)));
  PutSetting(mSettings, 'WelcomePageWidgetsHidden', cTeamBugs);
  Assert.AreEqual(cBugs + ' (' + cNote + ')', Line(TAtlasOwnTileSettings.Entries(mSettings, cOff)),
    'auch ausgeblendet nicht');
end;

procedure TAtlasOwnTileSettingsTests.TeamTilesBeyondTheLimitAreNotListed;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := SettingsWith(TAtlasOwnTiles.cMaxTiles);
  Assert.DoesNotContain(Line(TAtlasOwnTileSettings.Entries(mSettings, cTeam)), cTeamBugs);
  PutSetting(mSettings, 'WelcomePageWidgetsHidden', cTeamBugs);
  Assert.DoesNotContain(Line(TAtlasOwnTileSettings.Entries(mSettings, cTeam)), cTeamBugs, 'auch ausgeblendet nicht');
  mSettings := TAtlasOwnTileSettings.WithShown(mSettings, 'atlas.widget.n3', False);
  Assert.EndsWith('(' + cTeamBugs + ')', Line(TAtlasOwnTileSettings.Entries(mSettings, cTeam)), 'jetzt ist Platz');
end;

procedure TAtlasOwnTileSettingsTests.HidingAPersonalTileSwitchesItsEntryOff;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasOwnTileSettings.WithShown(Settings, cBugs, False);
  Assert.IsFalse(TAtlasOwnTileSettings.IsOn(mSettings, cBugs));
  Assert.AreEqual('', TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsHidden);
  mSettings := TAtlasOwnTileSettings.WithShown(mSettings, cBugs, True);
  Assert.IsTrue(TAtlasOwnTileSettings.IsOn(mSettings, cBugs));
  Assert.IsFalse(TAtlasOwnTileSettings.IsOn(mSettings, cNote));
  Assert.AreEqual(cBugs + ' (' + cNote + ')', Line(TAtlasOwnTileSettings.Entries(mSettings, '')));
end;

procedure TAtlasOwnTileSettingsTests.HidingATeamTileRemembersItsId;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasOwnTileSettings.WithShown(Settings, cTeamBugs, False);
  Assert.AreEqual(cTeamBugs, TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsHidden);
  Assert.AreEqual(cItems, TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems);
  Assert.IsFalse(TAtlasOwnTileSettings.IsOn(mSettings, cTeamBugs));
  Assert.IsTrue(TAtlasOwnTileSettings.IsOn(mSettings, cBugs), 'gleiche Kennung, andere Herkunft');
  mSettings := TAtlasOwnTileSettings.WithShown(mSettings, cTeamBugs, True);
  Assert.AreEqual('', TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsHidden);
end;

procedure TAtlasOwnTileSettingsTests.UnknownTilesChangeNothing;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasOwnTileSettings.WithShown(Settings, 'atlas.widget.weg', False);
  Assert.AreEqual(cItems, TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems);
  Assert.IsTrue(TAtlasOwnTileSettings.IsOn(mSettings, 'atlas.widget.weg'));
end;

procedure TAtlasOwnTileSettingsTests.ReplacesAPersonalTileInPlace;
var
  mSettings: TAtlasPluginSettings;
  mTile: TAtlasOwnTile;
  mTiles: TArray<TAtlasOwnTile>;
begin
  mTile := TAtlasOwnTiles.Read(cItems, TAtlasOwnTileSource.Personal)[0];
  mTile.Title := 'Neu';
  mSettings := TAtlasOwnTileSettings.WithTile(Settings, mTile);
  mTiles := TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal);
  Assert.AreEqual(2, Integer(Length(mTiles)));
  Assert.AreEqual('Neu', mTiles[0].Title);
  Assert.AreEqual('Notiz', mTiles[1].Title);
  mTile.Id := 'weg';
  Assert.AreEqual(cItems,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTile(Settings, mTile)).WelcomePageWidgetsItems,
    'eine inzwischen gelöschte Kachel kommt nicht zurück');
end;

procedure TAtlasOwnTileSettingsTests.TeamTilesAreNeverReplaced;
var
  mTile: TAtlasOwnTile;
begin
  mTile := TAtlasOwnTiles.Read(cTeam, TAtlasOwnTileSource.Team)[0];
  mTile.Title := 'Neu';
  Assert.AreEqual(cItems,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTile(Settings, mTile)).WelcomePageWidgetsItems);
end;

procedure TAtlasOwnTileSettingsTests.TicksATaskOfTheShownText;
const
  // Das Kästchen im Codeblock ist keins: Die Nummern zählen wie die Anzeige.
  cText = '```'#10'- [ ] kein Punkt'#10'```'#10'- [x] Version'#10'- [ ] Tag'#10;
var
  mSettings: TAtlasPluginSettings;
  mTile: TAtlasOwnTile;
begin
  mTile := TAtlasOwnTiles.Read(cItems, TAtlasOwnTileSource.Personal)[1];
  mTile.Text := cText;
  mSettings := TAtlasOwnTileSettings.WithTile(Settings, mTile);
  mTile := TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal)[1];
  mSettings := TAtlasOwnTileSettings.WithTask(mSettings, cNote, 1, mTile.Text);
  Assert.AreEqual(mTile.Text.Replace('- [ ] Tag', '- [x] Tag'),
    TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal)[1].Text);
  mTile := TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal)[1];
  mSettings := TAtlasOwnTileSettings.WithTask(mSettings, cNote, 0, mTile.Text);
  Assert.Contains(TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems, '- [ ] Version');
end;

procedure TAtlasOwnTileSettingsTests.TickOnAnOldTextChangesNothing;
var
  mSettings: TAtlasPluginSettings;
  mTile: TAtlasOwnTile;
  mBefore: string;
begin
  mTile := TAtlasOwnTiles.Read(cItems, TAtlasOwnTileSource.Personal)[1];
  mTile.Text := '- [ ] a';
  mSettings := TAtlasOwnTileSettings.WithTile(Settings, mTile);
  mBefore := TAtlasWelcomeSettings.From(mSettings).WelcomePageWidgetsItems;
  Assert.AreEqual(mBefore,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, cNote, 0,
    '- [ ] alt')).WelcomePageWidgetsItems);
  Assert.AreEqual(mBefore,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, cNote, 7, '- [ ] a')).WelcomePageWidgetsItems);
  Assert.AreEqual(mBefore,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, cTeamBugs, 0,
    '- [ ] a')).WelcomePageWidgetsItems,
    'die .atlas gehört dem Team');
  Assert.AreEqual(mBefore,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, cBugs, 0, '')).WelcomePageWidgetsItems);
end;

procedure TAtlasOwnTileSettingsTests.ChangesKeepWhatAtlasDoesNotKnow;
var
  mSettings: TAtlasPluginSettings;
  mTile: TAtlasOwnTile;
begin
  mSettings := Settings;
  PutSetting(mSettings, 'WelcomePageWidgetsItems', cForeign);
  Assert.AreEqual(cForeign.Replace('com"}]}', 'com"}],"enabled":false}'),
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithShown(mSettings, 'atlas.widget.l',
    False)).WelcomePageWidgetsItems, 'ausgeblendet');
  mTile := TAtlasOwnTiles.Read(cForeign, TAtlasOwnTileSource.Personal)[0];
  mTile.Query := 'Reviews';
  Assert.AreEqual(cForeign.Replace('"Bugs"', '"Reviews"'),
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTile(mSettings, mTile)).WelcomePageWidgetsItems, 'bearbeitet');
  Assert.AreEqual(cForeign.Replace('- [ ] a', '- [x] a'),
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, 'atlas.widget.n', 0,
    '- [ ] a')).WelcomePageWidgetsItems, 'abgehakt');
end;

procedure TAtlasOwnTileSettingsTests.UnreadableTextIsNeverReplaced;
var
  mSettings: TAtlasPluginSettings;
  mTile: TAtlasOwnTile;
begin
  mSettings := Settings;
  PutSetting(mSettings, 'WelcomePageWidgetsItems', cBroken);
  mTile := TAtlasOwnTiles.Read(cItems, TAtlasOwnTileSource.Personal)[0];
  mTile.Title := 'Neu';
  Assert.AreEqual(cBroken,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithShown(mSettings, cBugs, False)).WelcomePageWidgetsItems);
  Assert.AreEqual(cBroken,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTile(mSettings, mTile)).WelcomePageWidgetsItems);
  Assert.AreEqual(cBroken,
    TAtlasWelcomeSettings.From(TAtlasOwnTileSettings.WithTask(mSettings, cNote, 0, 'a')).WelcomePageWidgetsItems);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileSettingsTests);

end.
