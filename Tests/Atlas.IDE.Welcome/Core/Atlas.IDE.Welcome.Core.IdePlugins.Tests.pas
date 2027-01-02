unit Atlas.IDE.Welcome.Core.IdePlugins.Tests;

// Atlas-Bereiche als Plugins der Willkommensseite der IDE: Kennungen, gewünschte und überzählige Plugins, gesammelte
// Meldungen (#1967).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomePluginIdsTests = class
  public
    [Test]
    procedure PluginIdsRoundTrip;
  end;

  /// <summary>Plugins auf der Willkommensseite der IDE und gesammelte Meldungen (#1967).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomePluginsTests = class
  public
    [Test]
    procedure WantedFollowsPageLayoutAndHeader;
    [Test]
    procedure StaleAreRegisteredButNotWanted;
    [Test]
    procedure MarkCollectsEachIdOnce;
    /// <summary>Zeile für atlas.log (#4720): was der Abgleich bei der IDE ab- und angemeldet hat.</summary>
    [Test]
    procedure ChangeTextNamesRemovedAndAdded;
    /// <summary>Umbenannte eigene Kacheln (#3807) bekommen als Bereich der IDE ihren neuen Titel; für die übrigen
    /// Bereiche bleibt es beim Titel vom Anmelden.</summary>
    [Test]
    procedure OnlyRenamedOwnTilesRegisterAgain;
  end;

implementation

uses
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Foundation.Ids;

{ TAtlasWelcomePluginIdsTests }

procedure TAtlasWelcomePluginIdsTests.PluginIdsRoundTrip;
begin
  Assert.AreEqual('Atlas.Welcome.state', TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cState));
  Assert.AreEqual('Atlas.Welcome.board', TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cBoard));
  Assert.AreEqual(TAtlasWelcomeIds.cHeader, TAtlasWelcomePlugins.SectionOf('Atlas.Welcome.header'));
  Assert.AreEqual(TAtlasWelcomeIds.cHeader, TAtlasWelcomePlugins.SectionOf('atlas.welcome.HEADER'));
  Assert.AreEqual('', TAtlasWelcomePlugins.SectionOf('Embarcadero.WelcomePagePlugin.OpenRecent'));
end;

{ TAtlasWelcomePluginsTests }

procedure TAtlasWelcomePluginsTests.WantedFollowsPageLayoutAndHeader;
var
  mSections, mWanted: TArray<string>;
begin
  mSections := TArray<string>.Create(TAtlasWelcomeIds.cState, TAtlasWelcomeIds.cHelp);
  Assert.AreEqual(0, Integer(Length(TAtlasWelcomePlugins.Wanted(False, False, True, mSections))), 'Seite aus');
  mWanted := TAtlasWelcomePlugins.Wanted(True, True, True, mSections);
  Assert.AreEqual(1, Integer(Length(mWanted)), 'Atlas-Layout: nur die Tafel');
  Assert.AreEqual(TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cBoard), mWanted[0]);
  mWanted := TAtlasWelcomePlugins.Wanted(True, False, True, mSections);
  Assert.AreEqual(3, Integer(Length(mWanted)));
  Assert.AreEqual(TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cHeader), mWanted[0]);
  Assert.AreEqual(TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cHelp), mWanted[2]);
  mWanted := TAtlasWelcomePlugins.Wanted(True, False, False, mSections);
  Assert.AreEqual(2, Integer(Length(mWanted)), 'ohne Kopf');
  Assert.AreEqual(TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cState), mWanted[0]);
end;

procedure TAtlasWelcomePluginsTests.StaleAreRegisteredButNotWanted;
var
  mStale: TArray<string>;
begin
  mStale := TAtlasWelcomePlugins.Stale(TArray<string>.Create('Atlas.Welcome.state', 'Atlas.Welcome.help'),
    TArray<string>.Create('ATLAS.WELCOME.STATE'));
  Assert.AreEqual(1, Integer(Length(mStale)));
  Assert.AreEqual('Atlas.Welcome.help', mStale[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasWelcomePlugins.Stale(nil, mStale))));
end;

procedure TAtlasWelcomePluginsTests.OnlyRenamedOwnTilesRegisterAgain;
begin
  Assert.IsTrue(TAtlasWelcomePlugins.NeedsNewTitle('Atlas.Welcome.widget.w1', 'Alt', 'Neu'));
  Assert.IsTrue(TAtlasWelcomePlugins.NeedsNewTitle('Atlas.Welcome.widget.w1', 'zahlen', 'Zahlen'), 'Schreibweise');
  Assert.IsFalse(TAtlasWelcomePlugins.NeedsNewTitle('Atlas.Welcome.widget.w1', 'Alt', 'Alt'));
  Assert.IsFalse(TAtlasWelcomePlugins.NeedsNewTitle('Atlas.Welcome.state', 'Alt', 'Neu'), 'eingebaut');
  Assert.IsFalse(TAtlasWelcomePlugins.NeedsNewTitle('Fremd.widget.w1', 'Alt', 'Neu'), 'fremd');
end;

procedure TAtlasWelcomePluginsTests.MarkCollectsEachIdOnce;
var
  mIds: TArray<string>;
begin
  mIds := nil;
  Assert.IsTrue(TAtlasWelcomePlugins.Mark(mIds, TAtlasWelcomeIds.cState));
  Assert.IsFalse(TAtlasWelcomePlugins.Mark(mIds, 'ATLAS.STATE'), 'schon vorgemerkt');
  Assert.IsFalse(TAtlasWelcomePlugins.NeedsSync(mIds));
  Assert.IsTrue(TAtlasWelcomePlugins.Mark(mIds, ''));
  Assert.IsTrue(TAtlasWelcomePlugins.NeedsSync(mIds), 'Meldung für alle');
  Assert.AreEqual(2, Integer(Length(mIds)));
  mIds := nil;
end;

procedure TAtlasWelcomePluginsTests.ChangeTextNamesRemovedAndAdded;
begin
  Assert.AreEqual('', TAtlasWelcomePlugins.ChangeText(nil, nil), 'nichts geändert');
  Assert.AreEqual('removed 1 (a), added 2 (b, c)', TAtlasWelcomePlugins.ChangeText(['a'], ['b', 'c']));
  Assert.AreEqual('removed 0, added 1 (b)', TAtlasWelcomePlugins.ChangeText(nil, ['b']));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomePluginIdsTests);
  TDUnitX.RegisterTestFixture(TAtlasWelcomePluginsTests);

end.
