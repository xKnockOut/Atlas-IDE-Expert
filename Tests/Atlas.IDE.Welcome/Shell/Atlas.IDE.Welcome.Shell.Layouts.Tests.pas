unit Atlas.IDE.Welcome.Shell.Layouts.Tests;

// Tests zu TAtlasIdeWelcomeLayouts mit eigenen Kacheln (#3807): Sie bekommen ihren Platz im gespeicherten Layout wie
// jeder neue Bereich, aber ohne „Neu in Atlas“; „Bereich hinzufügen“, Auge und „Ausblenden“ wirken auf sie, obwohl
// sie keine Einstellung je Kachel haben.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Shell.Layouts,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdeWelcomeLayoutsTests = class
  private
    FLayouts: TAtlasIdeWelcomeLayouts;
    FLife: IInterface;
    FSource: TAtlasSettingsSource;
    FSettings: TAtlasPluginSettings;
    FAnnounced: string;
    FShown: string;
    FHidden: Integer;
    FNotice: string;
    /// <summary>Quelle der Einstellungen, die FSettings liest und schreibt.</summary>
    function Settings: TAtlasSettingsSource;
    /// <summary>Tafel nach ihrem Layout fragen und Aufgeschobenes ausführen.</summary>
    procedure Board;
    /// <summary>ACount weitere eigene Kacheln anmelden, die die Seite zeigt.</summary>
    procedure FillWithTiles(ACount: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Neue eigene Kachel: Platz im gespeicherten Layout, keine Ankündigung. Ein anderer neuer Bereich wird
    /// weiter gemeldet.</summary>
    [Test]
    procedure OwnTileGetsPlaceWithoutNews;
    /// <summary>Nur eigene Kacheln neu: gespeichert, aber gar nichts gemeldet.</summary>
    [Test]
    procedure OnlyOwnTilesAreNotAnnounced;
    /// <summary>Eigene Kacheln stehen hinter den eingebauten in „Bereich hinzufügen“, auch ausgeblendete.</summary>
    [Test]
    procedure CatalogOffersOwnTiles;
    /// <summary>Angeschaltet, aber jenseits der Höchstzahl: Die Seite zeigt sie nicht, also bietet der Katalog sie an.
    /// </summary>
    [Test]
    procedure CatalogFollowsThePage;
    [Test]
    procedure HideAndShowOwnTile;
    /// <summary>Zwölf eigene Kacheln stehen schon da: Hinweis statt einer Kachel, die nicht erscheint.</summary>
    [Test]
    procedure ShowBeyondTheLimitTellsAndSavesNothing;
    /// <summary>Eine der zwölf gezeigten verschieben: keine Kachel mehr als vorher.</summary>
    [Test]
    procedure MoveAtTheLimitWorks;
    /// <summary>„Ausblenden“ im Kontextmenü: ohne Einstellung je Kachel direkt, nicht über den Weg von #628.</summary>
    [Test]
    procedure HideAtOwnTileSkipsSettingPath;
    /// <summary>„Einstellungen dazu …“ öffnet die Optionsseite mit den eigenen Kacheln.</summary>
    [Test]
    procedure SettingsOfOwnTileOpenWidgets;
    /// <summary>Kontextmenü der Tafel: Die Quelle reicht die Befehle eigener Kacheln durch; ohne Verwaltung gibt es
    /// keine.</summary>
    [Test]
    procedure ArrangeForwardsTileMenu;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.IDE.Welcome.Shell.Layouts.Arrange,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Shell.LayoutSettings,
  Atlas.IDE.Welcome.Shell.PageAccess;

type
  /// <summary>Merkt sich, was das Kontextmenü verlangt.</summary>
  TMenuSpy = class(TInterfacedObject, IAtlasOwnTileMenu)
  private
    FLast: string;
  public
    /// <inheritdoc/>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <inheritdoc/>
    procedure EditTile(const AId: string);
    /// <inheritdoc/>
    procedure RefreshTile(const AId: string);
  end;

const
  cNote = 'atlas.widget.w1';
  cItems = '[{"id":"w1","type":"note","title":"Release","text":"- [ ] Test"}]';

/// <summary>Bereich AId mit dem Titel ATitle, immer an.</summary>
function NewSection(const AId, ATitle: string; AOrder: Integer): TAtlasWelcomeSection;
begin
  Result := Default(TAtlasWelcomeSection);
  Result.Id := AId;
  Result.Title := ATitle;
  Result.Description := ATitle + ' kurz';
  Result.Order := AOrder;
end;

/// <summary>Eigene Kachel AId, die die Seite zeigt, wenn AShown das sagt.</summary>
function NewTile(const AId: string; AShown: TFunc<Boolean>): TAtlasWelcomeSection;
begin
  Result := NewSection(AId, 'Release', 1000);
  Result.Enabled := AShown;
end;

/// <summary>Hat das aktive Layout aus ASettings einen Platz für AId?</summary>
function HasPlace(const ASettings: TAtlasPluginSettings; const AId: string): Boolean;
var
  mSlot: TAtlasWelcomeSlot;
begin
  Result := False;
  for mSlot in TAtlasWelcomeCustomizing.Load(ASettings).Current.Slots do
  begin
    Result := Result or SameText(mSlot.Id, AId);
  end;
end;

{ TMenuSpy }

function TMenuSpy.ActionsOf(const AId: string): TAtlasOwnTileActions;
begin
  FLast := 'actions ' + AId;
  Result := [TAtlasOwnTileAction.Refresh];
end;

procedure TMenuSpy.EditTile(const AId: string);
begin
  FLast := 'edit ' + AId;
end;

procedure TMenuSpy.RefreshTile(const AId: string);
begin
  FLast := 'refresh ' + AId;
end;

{ TAtlasIdeWelcomeLayoutsTests }

procedure TAtlasIdeWelcomeLayoutsTests.Setup;
var
  mStored: TAtlasPluginSettings;
begin
  FSource := TAtlasSettings.Source;
  TAtlasWelcomeSections.ReleaseDefault;
  TAtlasWelcomeSections.Default.Add(NewSection(TAtlasWelcomeIds.cProjects, 'Projekte', 10));
  TAtlasWelcomeSections.Default.Add(NewTile(cNote,
    function: Boolean
    begin
      Result := TAtlasWelcomeCustomizing.IsOn(FSettings, cNote);
    end));
  mStored := TAtlasPluginSettings.Defaults;
  PutSetting(mStored, 'WelcomePageWidgetsItems', cItems);
  // Ein eigenes Layout ist gespeichert: eins mit zwei Namen, damit es nicht als Vorgabe gilt.
  PutSetting(mStored, 'WelcomePageLayouts', '[{"name":"A","columns":2,"slots":[{"id":"atlas.projects","column":0}]},' +
    '{"name":"B","columns":1,"slots":[]}]');
  PutSetting(mStored, 'WelcomePageActiveLayout', 'A');
  FSettings := mStored;
  FAnnounced := '';
  FShown := '';
  FHidden := 0;
  FNotice := '';
  TAtlasSettings.Use(Settings);
  FLayouts := TAtlasIdeWelcomeLayouts.Create(nil);
  FLife := FLayouts;
  FLayouts.OnAnnounce :=
    procedure(AIds: TArray<string>)
    begin
      FAnnounced := FAnnounced + string.Join(',', AIds) + ';';
    end;
  FLayouts.OnHideSetting :=
    function(AKey: string; AWhere: TPoint): Boolean
    begin
      Inc(FHidden);
      Result := True;
    end;
  FLayouts.OnShowSetting :=
    procedure(AKey: string)
    begin
      FShown := AKey;
    end;
  FLayouts.OnNotice :=
    procedure(AText: string)
    begin
      FNotice := FNotice + AText;
    end;
end;

procedure TAtlasIdeWelcomeLayoutsTests.TearDown;
begin
  FLayouts.OnAnnounce := nil;
  FLayouts.OnHideSetting := nil;
  FLayouts.OnShowSetting := nil;
  FLayouts.OnNotice := nil;
  FLayouts := nil;
  FLife := nil;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FSettings := Default(TAtlasPluginSettings);
  FAnnounced := '';
  FShown := '';
  FNotice := '';
  TAtlasWelcomeSections.ReleaseDefault;
end;

function TAtlasIdeWelcomeLayoutsTests.Settings: TAtlasSettingsSource;
begin
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := FSettings;
    end;
  Result.Stored := Result.Current;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      FSettings := ASettings;
    end;
end;

procedure TAtlasIdeWelcomeLayoutsTests.Board;
begin
  FLayouts.BoardLayout(nil);
  CheckSynchronize;
end;

procedure TAtlasIdeWelcomeLayoutsTests.FillWithTiles(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    TAtlasWelcomeSections.Default.Add(NewTile('atlas.widget.voll' + IntToStr(mIndex), nil));
  end;
end;

procedure TAtlasIdeWelcomeLayoutsTests.OwnTileGetsPlaceWithoutNews;
begin
  TAtlasWelcomeSections.Default.Add(NewSection('acme.build', 'Build', 50));
  Board;
  Assert.IsTrue(HasPlace(FSettings, cNote), 'Platz der eigenen Kachel');
  Assert.IsTrue(HasPlace(FSettings, 'acme.build'), 'Platz der fremden Kachel');
  Assert.AreEqual('acme.build;', FAnnounced);
  Board;
  Assert.AreEqual('acme.build;', FAnnounced, 'nur einmal');
end;

procedure TAtlasIdeWelcomeLayoutsTests.OnlyOwnTilesAreNotAnnounced;
begin
  Board;
  Assert.IsTrue(HasPlace(FSettings, cNote), 'gespeichert');
  Assert.AreEqual('', FAnnounced);
end;

procedure TAtlasIdeWelcomeLayoutsTests.CatalogOffersOwnTiles;
var
  mEntries: TArray<TAtlasWelcomeCatalogEntry>;
begin
  mEntries := FLayouts.Catalog;
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual(TAtlasWelcomeIds.cProjects, mEntries[0].Id);
  Assert.AreEqual(cNote, mEntries[1].Id);
  Assert.AreEqual('Release', mEntries[1].Title);
  Assert.AreEqual('Release kurz', mEntries[1].Description);
  Assert.IsTrue(mEntries[1].Shown);
  FLayouts.HideSection(cNote);
  Assert.IsFalse(FLayouts.Catalog[1].Shown, 'ausgeblendet');
end;

procedure TAtlasIdeWelcomeLayoutsTests.CatalogFollowsThePage;
begin
  TAtlasWelcomeSections.Default.Add(NewTile(cNote,
    function: Boolean
    begin
      Result := False;
    end));
  Assert.IsTrue(TAtlasWelcomeCustomizing.IsOn(FSettings, cNote), 'angeschaltet');
  Assert.IsFalse(FLayouts.Catalog[1].Shown, 'aber nicht auf der Seite');
end;

procedure TAtlasIdeWelcomeLayoutsTests.ShowBeyondTheLimitTellsAndSavesNothing;
var
  mBefore: TAtlasPluginSettings;
begin
  Board;
  FLayouts.HideSection(cNote);
  FillWithTiles(TAtlasOwnTiles.cMaxTiles - 1);
  FLayouts.ShowSection(cNote, 0, '');
  Assert.IsTrue(TAtlasWelcomeCustomizing.IsOn(FSettings, cNote), 'die zwölfte passt noch');
  Assert.AreEqual('', FNotice);
  FLayouts.HideSection(cNote);
  FillWithTiles(TAtlasOwnTiles.cMaxTiles);
  mBefore := FSettings;
  FLayouts.ShowSection(cNote, 1, '');
  Assert.AreEqual(TAtlasWelcomeSettings.From(mBefore).WelcomePageWidgetsItems,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageWidgetsItems);
  Assert.AreEqual(TAtlasWelcomeSettings.From(mBefore).WelcomePageLayouts,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageLayouts);
  Assert.AreEqual(TAtlasOwnTileEditTexts.NoRoom, FNotice);
  FNotice := '';
  FLayouts.ShowSection(TAtlasWelcomeIds.cProjects, 1, '');
  Assert.AreEqual('', FNotice, 'eingebaute Bereiche zählen nicht');
end;

procedure TAtlasIdeWelcomeLayoutsTests.MoveAtTheLimitWorks;
begin
  Board;
  FillWithTiles(TAtlasOwnTiles.cMaxTiles - 1);
  FLayouts.ShowSection(cNote, 0, TAtlasWelcomeIds.cProjects);
  Assert.AreEqual('', FNotice);
  Assert.AreEqual(cNote, TAtlasWelcomeCustomizing.Load(FSettings).Current.Slots[0].Id);
end;

procedure TAtlasIdeWelcomeLayoutsTests.HideAndShowOwnTile;
begin
  Board;
  FLayouts.HideSection(cNote);
  Assert.IsFalse(TAtlasWelcomeCustomizing.IsOn(FSettings, cNote));
  Assert.IsTrue(HasPlace(FSettings, cNote), 'Platz bleibt');
  FLayouts.ShowSection(cNote, 0, TAtlasWelcomeIds.cProjects);
  Assert.IsTrue(TAtlasWelcomeCustomizing.IsOn(FSettings, cNote));
  Assert.AreEqual(cNote, TAtlasWelcomeCustomizing.Load(FSettings).Current.Slots[0].Id, 'an der Einfügelinie');
end;

procedure TAtlasIdeWelcomeLayoutsTests.HideAtOwnTileSkipsSettingPath;
begin
  FLayouts.HideSectionAt(cNote, TPoint.Create(10, 10));
  Assert.AreEqual(0, FHidden, 'keine Einstellung je Kachel');
  Assert.IsFalse(TAtlasWelcomeCustomizing.IsOn(FSettings, cNote));
  FLayouts.HideSectionAt(TAtlasWelcomeIds.cProjects, TPoint.Create(10, 10));
  Assert.AreEqual(1, FHidden, 'eingebaute wie bisher');
end;

procedure TAtlasIdeWelcomeLayoutsTests.SettingsOfOwnTileOpenWidgets;
begin
  FLayouts.ShowSectionSettings(cNote);
  Assert.AreEqual('WelcomePageWidgets', FShown);
  FShown := '';
  FLayouts.ShowSectionSettings('acme.build');
  Assert.AreEqual('', FShown, 'fremde Kachel: nichts');
end;

procedure TAtlasIdeWelcomeLayoutsTests.ArrangeForwardsTileMenu;
var
  mSource: IAtlasWelcomeArrangeSource;
  mMenu: IAtlasOwnTileMenu;
  mSpy: TMenuSpy;
begin
  mSource := TAtlasIdeWelcomeArrange.Create(FLayouts);
  Assert.IsTrue(Supports(mSource, IAtlasOwnTileMenu, mMenu), 'Quelle bietet das Menü');
  Assert.IsTrue(mMenu.ActionsOf(cNote) = [], 'ohne Verwaltung');
  mMenu.EditTile(cNote);
  mMenu.RefreshTile(cNote);
  mSpy := TMenuSpy.Create;
  FLayouts.OwnTiles := mSpy;
  Assert.IsTrue(mMenu.ActionsOf(cNote) = [TAtlasOwnTileAction.Refresh], 'mit Verwaltung');
  mMenu.EditTile(cNote);
  Assert.AreEqual('edit ' + cNote, mSpy.FLast);
  mMenu.RefreshTile(cNote);
  Assert.AreEqual('refresh ' + cNote, mSpy.FLast);
  FLayouts.OwnTiles := nil;
  Assert.IsTrue(mMenu.ActionsOf(cNote) = [], 'nach dem Ende');
end;

end.
