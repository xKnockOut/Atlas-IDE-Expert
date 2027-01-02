unit Atlas.IDE.Base.Framework.SettingsTools.Search.Tests;

// Suche über die Einstellungen (#1884): Rangfolge, Synonyme, beide Sprachen, Tippfehler, Module, Zustand und die
// Einstellungen mit „@“ in der Befehlspalette.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups;

type
  [Category('Atlas.IDE.Base')]
  [TestFixture]
  TAtlasSettingsSearchTests = class
  private
    FCatalog: TAtlasSettingsCatalog;
    FGroups: TAtlasSettingsGroups;
    /// <summary>Position der Einstellung AName in den Treffern zu AText; -1 ohne.</summary>
    function RankOf(const AText, AName: string): Integer; overload;
    function RankOf(const AText, AName: string; AEnglish: Boolean): Integer; overload;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ModuleCaptionFallsBack;
    [Test]
    procedure EmptyTextFindsNothing;
    [Test]
    procedure KeepsLimit;
    [Test]
    procedure KeyFindsSettingFirst;
    [Test]
    procedure CaptionRanksMainSwitchFirst;
    [Test]
    procedure SynonymFindsHoverAndChildren;
    [Test]
    procedure GermanWordsFindInEnglish;
    [Test]
    procedure ToleratesTypo;
    [Test]
    procedure AllWordsMustMatch;
    [Test]
    procedure ShortcutFindsKeys;
    [Test]
    procedure MissingModuleIsHidden;
    [Test]
    procedure LabelOfPageCounts;
    [Test]
    procedure AnnotateMarksModifiedAndLocked;
    [Test]
    procedure AnnotateMarksModuleOff;
    [Test]
    procedure StateTextNamesTeamPath;
    [Test]
    procedure CatalogReadsKeywordsAndQuickToggle;
    /// <summary>Globale Server-Einstellungen (smartIndent.afterEnter) nur mit WithGlobal, mit Ort im Dialog.</summary>
    [Test]
    procedure GlobalSettingsOnlyWithHook;
    /// <summary>„Einrückung“ findet die Einrückung beim Tippen über die Beschreibung des Objekts.</summary>
    [Test]
    procedure IndentationFindsSmartIndent;
    /// <summary>Pfade, die die IDE selbst bestimmt (delphiVersion), fehlen wie im Dialog.</summary>
    [Test]
    procedure IdeManagedPathIsHidden;
    /// <summary>Jede Einstellung, die die Suche findet, hat einen sichtbaren Ort: Plugin-Einstellungen einen Bereich
    /// der Optionsseite, globale ein Feld auf einer Seite des Dialogs „Weitere globale Einstellungen“.</summary>
    [Test]
    procedure EverySettingHasVisiblePlace;
    /// <summary>#4614: Unterpunkt und Seite zählen mit ihrem deutschen und englischen Namen.</summary>
    [Test]
    procedure PlaceCountsInBothLanguages;
  end;

  [Category('Atlas.IDE.Base')]
  [TestFixture]
  TAtlasSettingsPaletteSearchTests = class
  public
    [Test]
    procedure PrefixIsRecognized;
    [Test]
    procedure ShowsSettingsAfterPrefix;
    [Test]
    procedure WithoutPrefixShowsNothing;
    [Test]
    procedure AltEnterTogglesQuickToggle;
    [Test]
    procedure EnterOpensOptions;
    [Test]
    procedure SourcesRouteByPrefix;
    [Test]
    procedure AltEnterIsToggleAction;
    /// <summary>Mit Settings steht der Zustand (gesperrt durch den Hauptschalter) in der Beschreibung; ein
    /// ausgeschalteter Schnellschalter trägt das Abzeichen „aus“.</summary>
    [Test]
    procedure SettingsGiveStateAndOffBadge;
    /// <summary>Ohne Treffer meldet die Gruppe das in der Statuszeile; ein unbekannter Eintrag und Kopieren lösen
    /// weder Öffnen noch Umschalten aus.</summary>
    [Test]
    procedure NoHitsAndUnknownItemsDoNothing;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Settings.Schema,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.Plugin.Settings.PageNames,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Framework.SettingsTools.Search,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Adapters.SettingsPalette,
  Atlas.Plugin.Commands.Contract;

{ TAtlasSettingsSearchTests }

function TAtlasSettingsSearchTests.RankOf(const AText, AName: string): Integer;
begin
  Result := RankOf(AText, AName, False);
end;

function TAtlasSettingsSearchTests.RankOf(const AText, AName: string; AEnglish: Boolean): Integer;
var
  mHits: TArray<TAtlasSettingHit>;
  mIndex: Integer;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, AText, AEnglish, 1000);
  for mIndex := 0 to High(mHits) do
  begin
    if mHits[mIndex].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasSettingsSearchTests.ModuleCaptionFallsBack;
var
  mNames: TFunc<string, string>;
begin
  mNames :=
    function(ASwitch: string): string
    begin
      Result := '';
      if ASwitch = 'modules.debug' then
      begin
        Result := 'Debug';
      end;
    end;
  Assert.AreEqual('Debug', TAtlasSettingsSearch.ModuleCaption('modules.debug', mNames));
  Assert.AreEqual('modules.tests', TAtlasSettingsSearch.ModuleCaption('modules.tests', mNames),
    'ohne Namen der Schalter');
  Assert.AreEqual('modules.tests', TAtlasSettingsSearch.ModuleCaption('modules.tests', nil));
  Assert.AreEqual('Base', TAtlasSettingsSearch.ModuleCaption('', mNames), 'ohne Schalter Base');
end;

procedure TAtlasSettingsSearchTests.Setup;
begin
  FCatalog := TAtlasSettingsCatalog.CreateDefault;
  FGroups := TAtlasSettingsGroups.Create(FCatalog);
end;

procedure TAtlasSettingsSearchTests.TearDown;
begin
  FreeAndNil(FGroups);
  FreeAndNil(FCatalog);
end;

procedure TAtlasSettingsSearchTests.EmptyTextFindsNothing;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsSearch.Find(FCatalog, FGroups, '  ', False, 10))));
end;

procedure TAtlasSettingsSearchTests.KeepsLimit;
begin
  Assert.AreEqual(2, Integer(Length(TAtlasSettingsSearch.Find(FCatalog, FGroups, 'e', False, 2))));
end;

procedure TAtlasSettingsSearchTests.KeyFindsSettingFirst;
var
  mHits: TArray<TAtlasSettingHit>;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'hover.membersMaxLines', False, 10);
  Assert.IsTrue(Length(mHits) > 0);
  Assert.AreEqual('HoverMembersMaxLines', mHits[0].Name);
  Assert.AreEqual('hover.membersMaxLines', mHits[0].Key);
  Assert.AreEqual(0, RankOf('completion.enabled', 'Enabled'));
end;

procedure TAtlasSettingsSearchTests.CaptionRanksMainSwitchFirst;
var
  mHits: TArray<TAtlasSettingHit>;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'minimap', False, 50);
  Assert.IsTrue(Length(mHits) > 3, 'Minimap und Unteroptionen');
  Assert.AreEqual('Minimap', mHits[0].Name);
  Assert.AreEqual('Editor', mHits[0].AreaCaption);
  Assert.IsTrue(RankOf('minimap', 'MinimapWidth') > 0, 'Breite über den Schlüssel');
end;

procedure TAtlasSettingsSearchTests.SynonymFindsHoverAndChildren;
var
  mHover, mChild: Integer;
begin
  mHover := RankOf('tooltip', 'HoverTooltip');
  mChild := RankOf('tooltip', 'HoverMembersMaxLines');
  Assert.AreEqual(0, mHover, 'Synonym am Hauptschalter');
  Assert.IsTrue(mChild > mHover, 'Unteroption über das geerbte Synonym, aber dahinter');
  Assert.AreEqual(0, RankOf('lint', 'RuleChecksEnabled'));
end;

procedure TAtlasSettingsSearchTests.GermanWordsFindInEnglish;
var
  mHits: TArray<TAtlasSettingHit>;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'klammerfarben', True, 10);
  Assert.IsTrue(Length(mHits) > 0);
  Assert.AreEqual('PairColors', mHits[0].Name);
  Assert.AreEqual('Bracket colors', mHits[0].Caption, 'Beschriftung in der Sprache der IDE');
  Assert.AreEqual(0, RankOf('bracket colors', 'PairColors', False), 'englisch in deutscher IDE');
end;

procedure TAtlasSettingsSearchTests.ToleratesTypo;
var
  mHits: TArray<TAtlasSettingHit>;
  mHit: TAtlasSettingHit;
  mNames: string;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'minimpa', False, 3);
  mNames := '';
  for mHit in mHits do
  begin
    mNames := mNames + ' ' + mHit.Name + '=' + IntToStr(mHit.Score);
  end;
  Assert.AreEqual(0, RankOf('minimpa', 'Minimap'), 'Vorn:' + mNames);
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'qxzvw', False, 10);
  mNames := '';
  for mHit in mHits do
  begin
    mNames := mNames + ' ' + mHit.Name;
  end;
  Assert.AreEqual(0, Integer(Length(mHits)), 'Treffer:' + mNames);
end;

procedure TAtlasSettingsSearchTests.AllWordsMustMatch;
begin
  Assert.AreEqual(0, RankOf('minimap side', 'MinimapSide'));
  Assert.AreEqual(-1, RankOf('minimap side', 'MinimapWidth'));
end;

procedure TAtlasSettingsSearchTests.ShortcutFindsKeys;
begin
  Assert.AreEqual(0, RankOf('shortcut befehlspalette', 'PaletteKey'));
  Assert.IsTrue(RankOf('shortcut', 'PaletteKey') >= 0);
end;

procedure TAtlasSettingsSearchTests.MissingModuleIsHidden;
var
  mHits: TArray<TAtlasSettingHit>;
  mHit: TAtlasSettingHit;
  mAny: Boolean;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'debug', False, 1000);
  mAny := False;
  for mHit in mHits do
  begin
    mAny := mAny or (mHit.Module = 'debug');
  end;
  Assert.IsTrue(mAny, 'mit allen Modulen');
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'debug', False, 1000, TAtlasSettingsSearchHooks.Create(
    function(const ASwitch: string): Boolean
    begin
      Result := ASwitch <> 'debug';
    end, nil));
  for mHit in mHits do
  begin
    Assert.AreNotEqual('debug', mHit.Module, mHit.Name);
  end;
end;

procedure TAtlasSettingsSearchTests.LabelOfPageCounts;
var
  mHits: TArray<TAtlasSettingHit>;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'zebrastreifen', False, 10,
    TAtlasSettingsSearchHooks.Create(nil,
    function(const AName: string): string
    begin
      Result := '';
      if AName = 'SettingsMarkModified' then
      begin
        Result := 'Zebrastreifen markieren';
      end;
    end));
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('Zebrastreifen markieren', mHits[0].Caption);
end;

procedure TAtlasSettingsSearchTests.AnnotateMarksModifiedAndLocked;
var
  mSettings: TAtlasPluginSettings;
  mHits: TArray<TAtlasSettingHit>;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.ExperimentalEnabled := True;
  PutSetting(mSettings, 'Minimap', False);
  PutSetting(mSettings, 'MinimapWidth', 200);
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'editor.minimap.width', False, 1);
  Assert.AreEqual(1, Integer(Length(mHits)));
  TAtlasSettingsSearch.Annotate(FCatalog, FGroups, mSettings, mHits, False);
  Assert.IsTrue(mHits[0].Modified, 'Breite geändert');
  Assert.AreEqual<TAtlasLockReason>(lrMasterOff, mHits[0].LockReason, 'Minimap aus sperrt die Breite');
  Assert.AreEqual('Minimap', mHits[0].LockMaster);
  Assert.Contains(TAtlasSettingsSearch.StateText(mHits[0]), 'Minimap');
  mSettings.ExperimentalEnabled := False;
  TAtlasSettingsSearch.Annotate(FCatalog, FGroups, mSettings, mHits, False);
  Assert.AreEqual<TAtlasLockReason>(lrExperimental, mHits[0].LockReason, 'experimentell vor Hauptschalter');
  Assert.IsTrue(mHits[0].Experimental);
end;

procedure TAtlasSettingsSearchTests.AnnotateMarksModuleOff;
var
  mSettings: TAtlasPluginSettings;
  mHits: TArray<TAtlasSettingHit>;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.AssistantsEnabled := False;
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'assistants.edit', False, 1);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('assistants', mHits[0].Module);
  TAtlasSettingsSearch.Annotate(FCatalog, FGroups, mSettings, mHits, False);
  Assert.IsTrue(mHits[0].ModuleOff);
  mSettings.AssistantsEnabled := True;
  TAtlasSettingsSearch.Annotate(FCatalog, FGroups, mSettings, mHits, False);
  Assert.IsFalse(mHits[0].ModuleOff);
end;

procedure TAtlasSettingsSearchTests.StateTextNamesTeamPath;
var
  mHit: TAtlasSettingHit;
begin
  mHit := Default(TAtlasSettingHit);
  Assert.AreEqual('', TAtlasSettingsSearch.StateText(mHit));
  mHit.TeamPath := 'issues.tracker';
  mHit.Modified := True;
  Assert.Contains(TAtlasSettingsSearch.StateText(mHit), '.atlas: issues.tracker');
  Assert.Contains(TAtlasSettingsSearch.StateText(mHit), '●');
end;

procedure TAtlasSettingsSearchTests.CatalogReadsKeywordsAndQuickToggle;
var
  mEntry: TAtlasCatalogEntry;
begin
  mEntry := FCatalog[FCatalog.IndexOfName('HoverTooltip')];
  Assert.IsTrue(Length(mEntry.Keywords) > 0);
  Assert.IsTrue(mEntry.QuickToggle);
  mEntry := FCatalog[FCatalog.IndexOfName('SettingsSearch')];
  Assert.AreEqual('settings.search', mEntry.Key);
  Assert.AreNotEqual('', mEntry.Description);
  Assert.IsTrue(TAtlasPluginSettings.Defaults.SettingsSearch);
  Assert.IsTrue(TAtlasPluginSettings.Defaults.PaletteSettingsPrefix);
end;

/// <summary>Haken für die Suche über die Optionen: alle Module, mit globalen Server-Einstellungen.</summary>
function GlobalHooks: TAtlasSettingsSearchHooks;
begin
  Result := TAtlasSettingsSearchHooks.Create(nil, nil);
  Result.WithGlobal := True;
end;

/// <summary>Treffer mit Schlüssel AKey in AHits; -1 ohne.</summary>
function IndexOfKey(const AHits: TArray<TAtlasSettingHit>; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AHits) do
  begin
    if SameText(AHits[mIndex].Key, AKey) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Ist APath von der IDE verwaltet (Reiter der Optionsseite oder die IDE selbst)?</summary>
function IsIdeManaged(const APath: string): Boolean;
var
  mPath: string;
begin
  Result := False;
  for mPath in TAtlasSettingsScopes.IdeManagedPaths do
  begin
    if SameText(APath, mPath) or StartsText(mPath + '.', APath) or StartsText(APath + '.', mPath) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TAtlasSettingsSearchTests.GlobalSettingsOnlyWithHook;
var
  mHits: TArray<TAtlasSettingHit>;
  mIndex: Integer;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'smartIndent', False, 1000);
  Assert.AreEqual(-1, IndexOfKey(mHits, 'smartIndent.afterEnter'), 'ohne WithGlobal nur Plugin-Einstellungen');
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'smartIndent', False, 1000, GlobalHooks);
  mIndex := IndexOfKey(mHits, 'smartIndent.afterEnter');
  Assert.IsTrue(mIndex >= 0, 'mit WithGlobal');
  Assert.IsTrue(mHits[mIndex].Global);
  Assert.AreEqual('smartIndent.afterEnter', mHits[mIndex].Name);
  Assert.AreEqual('Eingabehilfen', mHits[mIndex].Page);
  Assert.AreEqual('', mHits[mIndex].Module, 'kein Modulknoten');
  Assert.IsFalse(mHits[mIndex].QuickToggle);
  Assert.AreEqual('Server › Weitere globale Einstellungen › Eingabehilfen', mHits[mIndex].Path);
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'smartIndent', True, 1000, GlobalHooks);
  mIndex := IndexOfKey(mHits, 'smartIndent.afterEnter');
  Assert.IsTrue(mIndex >= 0, 'englisch');
  Assert.AreEqual('Server › More global settings › Typing aids', mHits[mIndex].Path);
end;

procedure TAtlasSettingsSearchTests.IndentationFindsSmartIndent;
var
  mHits: TArray<TAtlasSettingHit>;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'Einrückung', False, 1000, GlobalHooks);
  Assert.IsTrue(IndexOfKey(mHits, 'smartIndent.enabled') >= 0, 'Hauptschalter');
  Assert.IsTrue(IndexOfKey(mHits, 'smartIndent.afterEnter') >= 0, 'nach Enter einrücken');
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, 'indentation typing', True, 1000, GlobalHooks);
  Assert.IsTrue(IndexOfKey(mHits, 'smartIndent.afterEnter') >= 0, 'englisch');
end;

procedure TAtlasSettingsSearchTests.IdeManagedPathIsHidden;
var
  mHits: TArray<TAtlasSettingHit>;
  mHit: TAtlasSettingHit;
begin
  mHits := TAtlasSettingsSearch.Find(FCatalog, FGroups, TAtlasSettingsScopes.cDelphiVersionPath, False, 1000,
    GlobalHooks);
  for mHit in mHits do
  begin
    Assert.IsFalse(mHit.Global and IsIdeManaged(mHit.Key), mHit.Key);
  end;
end;

procedure TAtlasSettingsSearchTests.EverySettingHasVisiblePlace;
var
  mFields: TArray<TAtlasSettingField>;
  mField: TAtlasSettingField;
  mEntry: TAtlasCatalogEntry;
  mIndex, mGlobals: Integer;
  mFound: Boolean;
begin
  // Dieselben Felder wie der Dialog „Weitere globale Einstellungen“ (TAtlasSettingsFileEdit.Fields).
  mFields := TAtlasSettingsSchema.ForScope(TAtlasSettingsSchema.Fields(AtlasSchemaJson), True,
    TAtlasSettingsScopes.IdeManagedPaths);
  mGlobals := 0;
  for mIndex := 0 to FCatalog.Count - 1 do
  begin
    mEntry := FCatalog[mIndex];
    if mEntry.State or (mEntry.Source <> asGlobal) or IsIdeManaged(mEntry.Name) then
    begin
      Continue;
    end;
    Inc(mGlobals);
    Assert.AreNotEqual('', mEntry.Page, mEntry.Name + ': ohne Seite');
    Assert.IsTrue(TAtlasSettingsPageNames.Known(mEntry.Page), mEntry.Name + ': Seite ' + mEntry.Page);
    mFound := False;
    for mField in mFields do
    begin
      if SameText(mField.Path, mEntry.Name) or StartsText(mField.Path + '.', mEntry.Name) then
      begin
        mFound := mField.Page <> '';
        Break;
      end;
    end;
    Assert.IsTrue(mFound, mEntry.Name + ': kein Feld im Dialog');
  end;
  Assert.IsTrue(mGlobals > 20, 'globale Einstellungen im Katalog');
end;

{ TAtlasSettingsPaletteSearchTests }

/// <summary>Quelle mit eingebautem Katalog; ALast bekommt die zuletzt gezeigte Gruppe.</summary>
function NewSource(var ALast: TAtlasPaletteGroup): TAtlasSettingsPaletteSource;
var
  mLast: ^TAtlasPaletteGroup;
begin
  mLast := @ALast;
  Result := TAtlasSettingsPaletteSource.Create(
    function: TAtlasSettingsCatalog
    begin
      Result := TAtlasSettingsCatalog.CreateDefault;
    end, False);
  Result.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mLast^ := AGroup;
    end);
end;

{ TAtlasSettingsPaletteSearchTests }

procedure TAtlasSettingsPaletteSearchTests.PrefixIsRecognized;
var
  mQuery: string;
begin
  Assert.IsTrue(TAtlasSettingsPaletteSource.QueryOf('@minimap', mQuery));
  Assert.AreEqual('minimap', mQuery);
  Assert.IsTrue(TAtlasSettingsPaletteSource.QueryOf(' @ hover tooltip', mQuery));
  Assert.AreEqual('hover tooltip', mQuery);
  Assert.IsFalse(TAtlasSettingsPaletteSource.QueryOf('minimap', mQuery));
end;

procedure TAtlasSettingsPaletteSearchTests.ShowsSettingsAfterPrefix;
var
  mGroup: TAtlasPaletteGroup;
  mSource: IAtlasPaletteSource;
begin
  mGroup := TAtlasPaletteGroup.None;
  mSource := NewSource(mGroup);
  mSource.Changed('@minimap');
  Assert.IsTrue(mGroup.Visible);
  Assert.IsTrue(Length(mGroup.Items) > 0);
  Assert.AreEqual('Minimap', mGroup.Items[0].Id);
  Assert.AreEqual('minimap', mGroup.Highlight);
  mSource.Changed('@');
  Assert.IsTrue(mGroup.Visible, 'nur Präfix: Hinweis');
  Assert.AreEqual(0, Integer(Length(mGroup.Items)));
  mSource.Closed;
end;

procedure TAtlasSettingsPaletteSearchTests.WithoutPrefixShowsNothing;
var
  mGroup: TAtlasPaletteGroup;
  mSource: IAtlasPaletteSource;
begin
  mGroup := TAtlasPaletteGroup.Create('x', '', '', nil);
  mSource := NewSource(mGroup);
  mSource.Changed('minimap');
  Assert.IsFalse(mGroup.Visible);
  mSource.Closed;
end;

procedure TAtlasSettingsPaletteSearchTests.AltEnterTogglesQuickToggle;
var
  mGroup: TAtlasPaletteGroup;
  mSource: TAtlasSettingsPaletteSource;
  mKeep: IAtlasPaletteSource;
  mToggled, mOpened: string;
begin
  mGroup := TAtlasPaletteGroup.None;
  mSource := NewSource(mGroup);
  mKeep := mSource;
  mSource.OnToggle :=
    procedure(AName: string)
    begin
      mToggled := AName;
    end;
  mSource.OnOpen :=
    procedure(AName: string)
    begin
      mOpened := AName;
    end;
  mSource.IsOn :=
    function(AName: string): Boolean
    begin
      Result := True;
    end;
  mSource.Changed('@editor.hoverTooltip');
  Assert.AreEqual('HoverTooltip', mGroup.Items[0].Id);
  Assert.AreEqual('an', mGroup.Items[0].Badge);
  mSource.Execute(mGroup.Items[0], TAtlasPaletteAction.Toggle);
  Assert.AreEqual('HoverTooltip', mToggled);
  Assert.AreEqual('', mOpened);
  // Keine Schnellschalter-Einstellung: Alt+Enter öffnet die Optionen.
  mToggled := '';
  mSource.Changed('@hover.membersMaxLines');
  mSource.Execute(mGroup.Items[0], TAtlasPaletteAction.Toggle);
  Assert.AreEqual('', mToggled);
  Assert.AreEqual('HoverMembersMaxLines', mOpened);
  mSource.Closed;
end;

procedure TAtlasSettingsPaletteSearchTests.EnterOpensOptions;
var
  mGroup: TAtlasPaletteGroup;
  mSource: TAtlasSettingsPaletteSource;
  mKeep: IAtlasPaletteSource;
  mOpened: string;
begin
  mGroup := TAtlasPaletteGroup.None;
  mSource := NewSource(mGroup);
  mKeep := mSource;
  mSource.OnOpen :=
    procedure(AName: string)
    begin
      mOpened := AName;
    end;
  mSource.Changed('@minimap');
  mSource.Execute(mGroup.Items[0], TAtlasPaletteAction.Open);
  Assert.AreEqual('Minimap', mOpened);
  mSource.Closed;
end;

type
  /// <summary>Zusatzquelle der Module für den Test: zeigt immer eine Gruppe „Issues“ und merkt Ausführungen.
  /// </summary>
  TFakeSource = class(TInterfacedObject, IAtlasPaletteSource)
  public
    Show: TProc<TAtlasPaletteGroup>;
    Patterns: Integer;
    Executed: string;
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    procedure Changed(const APattern: string);
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    procedure Closed;
  end;

{ TFakeSource }

procedure TFakeSource.Opened(const AShow: TProc<TAtlasPaletteGroup>);
begin
  Show := AShow;
end;

procedure TFakeSource.Changed(const APattern: string);
var
  mItem: TAtlasCommand;
begin
  Inc(Patterns);
  mItem := Default(TAtlasCommand);
  mItem.Id := 'ISSUE-1';
  if Assigned(Show) then
  begin
    Show(TAtlasPaletteGroup.Create('Issues', '', APattern, [mItem]));
  end;
end;

procedure TFakeSource.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
begin
  Executed := AItem.Id;
end;

procedure TFakeSource.Closed;
begin
  Show := nil;
end;

procedure TAtlasSettingsPaletteSearchTests.SourcesRouteByPrefix;
var
  mFake: TFakeSource;
  mFakeRef: IAtlasPaletteSource;
  mSettings: TAtlasSettingsPaletteSource;
  mSources: IAtlasPaletteSource;
  mGroup: TAtlasPaletteGroup;
  mUnused: TAtlasPaletteGroup;
  mOpened: string;
begin
  mFake := TFakeSource.Create;
  mFakeRef := mFake;
  mUnused := TAtlasPaletteGroup.None;
  mSettings := NewSource(mUnused);
  mSettings.OnOpen :=
    procedure(AName: string)
    begin
      mOpened := AName;
    end;
  mSources := TAtlasPaletteSources.Create(mSettings, mFakeRef);
  mSources.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mGroup := AGroup;
    end);
  mSources.Changed('build');
  Assert.AreEqual('Issues', mGroup.Title);
  mSources.Execute(mGroup.Items[0], TAtlasPaletteAction.Open);
  Assert.AreEqual('ISSUE-1', mFake.Executed);
  mSources.Changed('@minimap');
  Assert.AreEqual('Einstellungen', mGroup.Title);
  Assert.AreEqual(1, mFake.Patterns, 'mit @ fragt die Quelle der Module nicht');
  mSources.Execute(mGroup.Items[0], TAtlasPaletteAction.Open);
  Assert.AreEqual('Minimap', mOpened);
  mSources.Closed;
  Assert.IsFalse(Assigned(mFake.Show));
end;

procedure TAtlasSettingsPaletteSearchTests.AltEnterIsToggleAction;
begin
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Toggle, TAtlasPaletteRows.ActionOf(False, False, True));
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Toggle,
    TAtlasPaletteRows.ActionOf(True, True, True), 'Alt vor Strg');
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Start, TAtlasPaletteRows.ActionOf(True, False, False));
end;

procedure TAtlasSettingsPaletteSearchTests.SettingsGiveStateAndOffBadge;
var
  mGroup: TAtlasPaletteGroup;
  mSource: TAtlasSettingsPaletteSource;
  mKeep: IAtlasPaletteSource;
begin
  mGroup := TAtlasPaletteGroup.None;
  mSource := NewSource(mGroup);
  mKeep := mSource;
  mSource.Changed('@editor.minimap.width');
  Assert.AreEqual('MinimapWidth', mGroup.Items[0].Id);
  Assert.AreEqual('editor.minimap.width', mGroup.Items[0].ShortCut, 'Schlüssel an der Stelle des Kürzels');
  Assert.AreNotEqual('', mGroup.Items[0].Caption);
  Assert.AreEqual(mSource.Hits[0].Caption, mGroup.Items[0].Caption);
  Assert.AreNotEqual('', mGroup.Items[0].Path);
  Assert.AreEqual(mSource.Hits[0].Path, mGroup.Items[0].Path);
  Assert.DoesNotContain(mGroup.Items[0].Description, 'Minimap', 'ohne Settings keine Sperre');
  mSource.Settings :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasPluginSettings.Defaults;
      Result.ExperimentalEnabled := True;
      PutSetting(Result, 'Minimap', False);
    end;
  mSource.Changed('@editor.minimap.width');
  Assert.Contains(mGroup.Items[0].Description, 'Minimap', 'gesperrt durch den Hauptschalter');
  mSource.IsOn :=
    function(AName: string): Boolean
    begin
      Result := False;
    end;
  mSource.Changed('@editor.hoverTooltip');
  Assert.AreEqual('HoverTooltip', mGroup.Items[0].Id);
  Assert.AreEqual('aus', mGroup.Items[0].Badge);
  mSource.Closed;
end;

procedure TAtlasSettingsPaletteSearchTests.NoHitsAndUnknownItemsDoNothing;
var
  mGroup: TAtlasPaletteGroup;
  mSource: TAtlasSettingsPaletteSource;
  mKeep: IAtlasPaletteSource;
  mUnknown: TAtlasCommand;
  mCalls: Integer;
begin
  mGroup := TAtlasPaletteGroup.None;
  mSource := NewSource(mGroup);
  mKeep := mSource;
  mCalls := 0;
  mSource.OnOpen :=
    procedure(AName: string)
    begin
      Inc(mCalls);
    end;
  mSource.OnToggle := mSource.OnOpen;
  mSource.Changed('@qqxzv');
  Assert.IsTrue(mGroup.Visible);
  Assert.AreEqual(0, Integer(Length(mGroup.Items)));
  Assert.AreEqual('Keine Einstellung gefunden.', mGroup.Status);
  mSource.Changed('@');
  Assert.AreEqual('Einstellung nach @ eingeben, z. B. @minimap', mGroup.Status, 'nur Präfix');
  mSource.Changed('@minimap');
  Assert.AreEqual('Enter öffnet die Optionen · Alt+Enter schaltet einen Schnellschalter um', mGroup.Status);
  mUnknown := mGroup.Items[0];
  mUnknown.Id := 'NichtVorhanden';
  mSource.Execute(mUnknown, TAtlasPaletteAction.Open);
  mSource.Execute(mGroup.Items[0], TAtlasPaletteAction.Copy);
  Assert.AreEqual(0, mCalls, 'weder Öffnen noch Umschalten');
  mSource.Execute(mGroup.Items[0], TAtlasPaletteAction.Open);
  Assert.AreEqual(1, mCalls, 'bekannter Eintrag öffnet');
  mUnknown := mGroup.Items[0];
  mSource.Changed('minimap');
  Assert.AreEqual(0, Integer(Length(mSource.Hits)), 'ohne Präfix keine Treffer mehr');
  mSource.Execute(mUnknown, TAtlasPaletteAction.Open);
  Assert.AreEqual(1, mCalls, 'alter Treffer öffnet nichts');
  mSource.Closed;
end;

procedure TAtlasSettingsSearchTests.PlaceCountsInBothLanguages;
var
  mIndex: Integer;
  mEnglish: Boolean;
  mPlace, mMissing: string;
begin
  mMissing := '';
  for mIndex := 0 to FCatalog.Count - 1 do
  begin
    for mEnglish := False to True do
    begin
      mPlace := FGroups.NodeCaption(FGroups.NodeOf(FCatalog[mIndex].Name), mEnglish) + ' ' +
        TAtlasSettingsPageNames.Caption(FCatalog[mIndex].Page, mEnglish);
      if (Trim(mPlace) <> '') and (TAtlasSettingsSearch.Score(FCatalog, FGroups, mIndex, mPlace, '') = 0) then
      begin
        mMissing := mMissing + FCatalog[mIndex].Key + ': ' + mPlace + sLineBreak;
      end;
    end;
  end;
  Assert.AreEqual('', mMissing);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsSearchTests);
  TDUnitX.RegisterTestFixture(TAtlasSettingsPaletteSearchTests);

end.
