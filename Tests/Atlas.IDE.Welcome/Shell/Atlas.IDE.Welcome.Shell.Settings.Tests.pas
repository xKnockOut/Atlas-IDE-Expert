unit Atlas.IDE.Welcome.Shell.Settings.Tests;

// Einstellungen der Willkommensseite, die nur ihr Modul liest (A-01): dieselben Namen und Vorgaben wie im Schema;
// Vorgaben, Grenzen, Laden und Speichern der ganzen Seite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TWelcomePageSettingsTests = class
  public
    /// <summary>Jede mitgetragene Einstellung der Seite hat genau ein Feld und umgekehrt.</summary>
    [Test]
    procedure FieldsMatchCatalogNames;
    /// <summary>Die Vorgaben der Unit sind die des Schemas.</summary>
    [Test]
    procedure DefaultsMatchCatalog;
    /// <summary>StoreIn legt begrenzte Werte ab und lässt die übrigen Einstellungen stehen.</summary>
    [Test]
    procedure StoreInKeepsOtherSettings;
    /// <summary>Die angemeldete Prüfung begrenzt gespeicherte Werte, auch wenn sie niemand über From liest.</summary>
    [Test]
    procedure RegisteredRuleLimitsValues;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSettingsTests = class
  public
    [Test]
    procedure DefaultsOpenWindowOnlyOnRequest;
    [Test]
    procedure DefaultsShowSectionsOnIdePage;
    [Test]
    procedure NormalizeMapsUnknownValues;
    [Test]
    procedure SaveAndLoadRoundTrip;
    /// <summary>Ein neues Layout wird gespeichert, das geltende nicht noch einmal.</summary>
    [Test]
    procedure ChangeLayoutStoresOnlyNewValues;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.ModuleValues,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Foundation.Settings,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.Tests.FixedSettings;

const
  cOwnTilesJson = '[{"id":"a","title":"A","type":"note","text":""}]';

/// <summary>Schreibt jeden Wert als Text nach AInto; ein Name darf nur einmal vorkommen.</summary>
function Recorder(AInto: TDictionary<string, string>): TAtlasSettingsExchange;
var
  mStore: TAtlasSettingsIo;
begin
  mStore := Default(TAtlasSettingsIo);
  mStore.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    begin
      AInto.Add(AName, IntToStr(AValue));
    end;
  mStore.WriteString :=
    procedure(const AName, AValue: string)
    begin
      AInto.Add(AName, AValue);
    end;
  Result := TAtlasSettingsExchange.Writer(mStore);
end;

/// <summary>Gehört die mitgetragene Einstellung AName der Willkommensseite? Testergebnisse, Sprint und Versionen
/// liest nur der Tracker (Atlas.IDE.Tracker.Issues.Internals.Settings).</summary>
function IsOwn(const AName: string): Boolean;
begin
  Result := (AName = 'WhatsNewSeen') or (StartsStr('WelcomePage', AName) and
    not StartsStr('WelcomePageTests', AName) and (AName <> 'WelcomePageSprint') and (AName <> 'WelcomePageVersions'));
end;

{ TWelcomePageSettingsTests }

procedure TWelcomePageSettingsTests.FieldsMatchCatalogNames;
var
  mFields: TDictionary<string, string>;
  mWelcome: TAtlasWelcomeValues;
  mName: string;
  mCount: Integer;
begin
  mCount := 0;
  mFields := TDictionary<string, string>.Create;
  try
    mWelcome := TAtlasWelcomeSettings.Defaults;
    TAtlasWelcomeSettings.Exchange(mWelcome, Recorder(mFields));
    for mName in TAtlasModuleValues.Names do
    begin
      if IsOwn(mName) then
      begin
        Inc(mCount);
        Assert.IsTrue(mFields.ContainsKey(mName), mName + ' ohne Feld');
      end;
    end;
    Assert.AreEqual(mCount, Integer(mFields.Count), 'Feld ohne Eintrag im Schema');
  finally
    mFields.Free;
  end;
end;

procedure TWelcomePageSettingsTests.DefaultsMatchCatalog;
var
  mFields, mCatalog: TDictionary<string, string>;
  mWelcome: TAtlasWelcomeValues;
  mPair: TPair<string, string>;
begin
  mFields := TDictionary<string, string>.Create;
  mCatalog := TDictionary<string, string>.Create;
  try
    mWelcome := TAtlasWelcomeSettings.Defaults;
    TAtlasWelcomeSettings.Exchange(mWelcome, Recorder(mFields));
    TAtlasModuleValues.Defaults.Exchange(Recorder(mCatalog));
    for mPair in mFields do
    begin
      Assert.AreEqual(mCatalog[mPair.Key], mPair.Value, mPair.Key);
    end;
  finally
    mCatalog.Free;
    mFields.Free;
  end;
end;

procedure TWelcomePageSettingsTests.StoreInKeepsOtherSettings;
var
  mSettings: TAtlasPluginSettings;
  mWelcome: TAtlasWelcomeValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.WelcomePageTrendsPoints := 12;
  mWelcome := TAtlasWelcomeSettings.From(mSettings);
  mWelcome.WelcomePageColumns := 9;
  mWelcome.WelcomePageLayout := ' ATLAS ';
  TAtlasWelcomeSettings.StoreIn(mWelcome, mSettings);
  Assert.AreEqual(3, NumberSetting(mSettings, 'WelcomePageColumns'), 'auf 1 bis 3 begrenzt');
  Assert.AreEqual('atlas', TextSetting(mSettings, 'WelcomePageLayout'));
  Assert.IsTrue(FlagSetting(mSettings, 'WelcomePageHeader'));
  Assert.AreEqual(12, mSettings.WelcomePageTrendsPoints);
end;

procedure TWelcomePageSettingsTests.RegisteredRuleLimitsValues;
var
  mSettings: TAtlasPluginSettings;
  mRegistration: IAtlasRegistration;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'WelcomePageMaxProjects', 500);
  mSettings.Normalize;
  Assert.AreEqual(500, NumberSetting(mSettings, 'WelcomePageMaxProjects'), 'ohne das Modul unverändert');
  mRegistration := TAtlasWelcomeSettings.AddRule;
  try
    mSettings.Normalize;
  finally
    mRegistration.Revoke;
  end;
  Assert.AreEqual(30, NumberSetting(mSettings, 'WelcomePageMaxProjects'));
end;

{ TAtlasWelcomeSettingsTests }

procedure TAtlasWelcomeSettingsTests.DefaultsOpenWindowOnlyOnRequest;
var
  mWelcome: TAtlasWelcomeValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mWelcome := TAtlasWelcomeSettings.From(mSettings);
  Assert.IsTrue(mSettings.WelcomePage);
  // #1114: „Atlas-Start“ öffnet nur auf Wunsch (Menü, Palette, Desktop).
  Assert.IsFalse(mWelcome.WelcomePageOpenOnStart);
  Assert.IsTrue(mWelcome.WelcomePageHeader);
  Assert.IsTrue(mWelcome.WelcomePageGreeting);
  Assert.AreEqual('afterUpdate', mWelcome.WelcomePageWhatsNew);
  Assert.AreEqual('', mWelcome.WhatsNewSeen, 'vor dem ersten Start nichts gesehen');
  // #754: Zustandskachel an, auch bei allem grün.
  Assert.IsTrue(mWelcome.WelcomePageStatusTile);
  Assert.IsFalse(mWelcome.WelcomePageStatusTileOnlyProblems);
  // #757: Karte „Atlas entdecken“ an, Nutzung lokal zählen an.
  Assert.IsTrue(mSettings.WelcomePageDiscover);
  Assert.IsTrue(mSettings.TipsUsageTracking);
  // #766: Bereich „Hilfe und Rückmeldung“ an, Issue-Seite des Repositorys, Desktop.
  Assert.IsTrue(mWelcome.WelcomePageHelp);
  Assert.AreEqual(TAtlasPluginSettings.cDefaultHelpReportUrl, mSettings.WelcomePageHelpReportUrl);
  Assert.AreEqual('https://github.com/xKnockOut/Atlas-IDE-Expert/issues/new', mSettings.WelcomePageHelpReportUrl);
  Assert.AreEqual('', mWelcome.WelcomePageHelpReportFolder, 'leer = Desktop');
  // #759: Einrichtungskarte und „Neu mit Atlas“ an.
  Assert.IsTrue(mWelcome.WelcomePageProjectSetup);
  Assert.IsTrue(mWelcome.WelcomePageNewFromTemplate);
  // #755: Weiterarbeiten an mit 5 Arbeitsständen, eingehende Commits an, fetch aus, „Gemerkt“ an.
  Assert.IsTrue(mWelcome.WelcomePageContinue);
  Assert.AreEqual(5, mWelcome.WelcomePageContinueCount);
  Assert.IsTrue(mWelcome.WelcomePageContinueIncoming);
  Assert.IsFalse(mWelcome.WelcomePageContinueFetch, 'kein Netzzugriff ohne Zustimmung');
  // #2052: Reiter „Issues“ an mit 10 Arbeitsständen.
  Assert.IsTrue(mWelcome.WelcomePageContinueIssues);
  Assert.AreEqual(10, mWelcome.WelcomePageContinueIssuesCount);
  Assert.IsTrue(mWelcome.WelcomePageSaved);
  // #767: frei anordnen an, zwei Spalten, Vorgabe-Layout „Standard“ (leer gespeichert).
  Assert.IsTrue(mWelcome.WelcomePageCustomLayout);
  Assert.AreEqual(2, mWelcome.WelcomePageColumns);
  Assert.AreEqual('', mWelcome.WelcomePageLayouts);
  Assert.AreEqual('Standard', mWelcome.WelcomePageActiveLayout);
  // #3807: eigene Kacheln an, noch keine angelegt.
  Assert.IsTrue(mWelcome.WelcomePageWidgets);
  Assert.AreEqual('[]', mWelcome.WelcomePageWidgetsItems);
  Assert.AreEqual('', mWelcome.WelcomePageWidgetsHidden);
end;

procedure TAtlasWelcomeSettingsTests.DefaultsShowSectionsOnIdePage;
var
  mWelcome: TAtlasWelcomeValues;
begin
  mWelcome := TAtlasWelcomeSettings.Defaults;
  // #761: wieder auf der Willkommensseite der IDE, das Layout der IDE bleibt, bis man es anwendet.
  Assert.IsTrue(mWelcome.WelcomePageIdePage);
  Assert.AreEqual('off', mWelcome.WelcomePageLayout);
  // Das Fenster bleibt unabhängig davon (#1114).
  Assert.IsFalse(mWelcome.WelcomePageOpenOnStart);
  Assert.IsTrue(mWelcome.WelcomePageOpenWhenNoProject);
end;

procedure TAtlasWelcomeSettingsTests.NormalizeMapsUnknownValues;
var
  mWelcome: TAtlasWelcomeValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mWelcome := TAtlasWelcomeSettings.From(mSettings);
  mWelcome.WelcomePageLayout := ' Atlas ';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('atlas', mWelcome.WelcomePageLayout);
  mWelcome.WelcomePageLayout := 'eigen';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('off', mWelcome.WelcomePageLayout);
  mWelcome.WelcomePageWhatsNew := ' ALWAYS ';
  mWelcome.WhatsNewSeen := ' 1.1.0 ';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('always', mWelcome.WelcomePageWhatsNew);
  Assert.AreEqual('1.1.0', mWelcome.WhatsNewSeen);
  mWelcome.WelcomePageWhatsNew := 'manchmal';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('afterUpdate', mWelcome.WelcomePageWhatsNew);
  mWelcome.WelcomePageWhatsNew := 'Off';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('off', mWelcome.WelcomePageWhatsNew);
  // #766: Ziel der Issue-Seite nur als Webadresse, sonst die Vorgabe; Leerzeichen weg.
  mSettings.WelcomePageHelpReportUrl := '  https://example.org/issues/new  ';
  mWelcome.WelcomePageHelpReportFolder := '  D:\Diagnose  ';
  mSettings.Normalize;
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual('https://example.org/issues/new', mSettings.WelcomePageHelpReportUrl);
  Assert.AreEqual('D:\Diagnose', mWelcome.WelcomePageHelpReportFolder);
  mSettings.WelcomePageHelpReportUrl := 'http://intern/issues';
  mSettings.Normalize;
  Assert.AreEqual('http://intern/issues', mSettings.WelcomePageHelpReportUrl);
  mSettings.WelcomePageHelpReportUrl := 'file:///C:/Windows/System32/cmd.exe';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cDefaultHelpReportUrl, mSettings.WelcomePageHelpReportUrl, 'keine Datei');
  mSettings.WelcomePageHelpReportUrl := 'cmd.exe';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cDefaultHelpReportUrl, mSettings.WelcomePageHelpReportUrl, 'kein Programm');
  mSettings.WelcomePageHelpReportUrl := '';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cDefaultHelpReportUrl, mSettings.WelcomePageHelpReportUrl, 'leer = Vorgabe');
  // #755: Anzahl der Arbeitsstände 1–20.
  mWelcome.WelcomePageContinueCount := 0;
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual(cAtlasContinueMinCount, mWelcome.WelcomePageContinueCount);
  mWelcome.WelcomePageContinueCount := 99;
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual(cAtlasContinueMaxCount, mWelcome.WelcomePageContinueCount);
  // #767: Spalten 1–3, leeres aktives Layout = „Standard“.
  mWelcome.WelcomePageColumns := 0;
  mWelcome.WelcomePageActiveLayout := '  ';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual(1, mWelcome.WelcomePageColumns);
  Assert.AreEqual('Standard', mWelcome.WelcomePageActiveLayout);
  mWelcome.WelcomePageColumns := 9;
  mWelcome.WelcomePageActiveLayout := ' Arbeit ';
  TAtlasWelcomeSettings.Normalize(mWelcome);
  Assert.AreEqual(3, mWelcome.WelcomePageColumns);
  Assert.AreEqual('Arbeit', mWelcome.WelcomePageActiveLayout);
end;

/// <summary>Einstellungen der Willkommensseite, alle abweichend von der Vorgabe.</summary>
function ChangedWelcomeSettings: TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
begin
  Result := TAtlasPluginSettings.Defaults;
  mWelcome := TAtlasWelcomeSettings.Defaults;
  Result.WelcomePage := False;
  mWelcome.WelcomePageOpenOnStart := True;
  mWelcome.WelcomePageIdePage := False;
  mWelcome.WelcomePageLayout := 'atlas';
  mWelcome.WelcomePageHeader := False;
  mWelcome.WelcomePageGreeting := False;
  mWelcome.WelcomePageWhatsNew := 'always';
  mWelcome.WhatsNewSeen := '1.1.0';
  mWelcome.WelcomePageContinue := False;
  mWelcome.WelcomePageContinueCount := 7;
  mWelcome.WelcomePageContinueIncoming := False;
  mWelcome.WelcomePageContinueFetch := True;
  mWelcome.WelcomePageContinueIssues := False;
  mWelcome.WelcomePageContinueIssuesCount := 25;
  mWelcome.WelcomePageSaved := False;
  mWelcome.WelcomePageProjectStatus := False;
  mWelcome.WelcomePageMaxProjects := 12;
  Result.WelcomePageRefreshVcs := False;
  mWelcome.WelcomePageUnsaved := False;
  mWelcome.WelcomePageUnsavedMinAgeHours := 3;
  mWelcome.WelcomePageUnsavedWarnHours := 10;
  mWelcome.WelcomePageUnsavedAlertHours := 20;
  mWelcome.WelcomePageUnsavedHideWhenClean := True;
  mWelcome.WelcomePageStatusTile := False;
  mWelcome.WelcomePageStatusTileOnlyProblems := True;
  Result.WelcomePageDiscover := False;
  Result.TipsUsageTracking := False;
  mWelcome.WelcomePageHelp := False;
  Result.WelcomePageHelpReportUrl := 'https://example.org/issues/new';
  mWelcome.WelcomePageHelpReportFolder := 'D:\Diagnose';
  mWelcome.WelcomePageProjectSetup := False;
  mWelcome.WelcomePageNewFromTemplate := False;
  mWelcome.WelcomePageCustomLayout := False;
  mWelcome.WelcomePageColumns := 3;
  mWelcome.WelcomePageLayouts := '[{"name":"Arbeit","columns":3,"slots":[]}]';
  mWelcome.WelcomePageActiveLayout := 'Arbeit';
  mWelcome.WelcomePageWidgets := False;
  mWelcome.WelcomePageWidgetsItems := cOwnTilesJson;
  mWelcome.WelcomePageWidgetsHidden := 'atlas.widget.team.links';
  TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
end;

/// <summary>Die geänderten Einstellungen stehen unter ihren Registry-Namen im Speicher.</summary>
procedure AssertWelcomeStored(const AStore: IAtlasSettingsStore);
begin
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageCustomLayout', 1), 'Registry-Name (#767)');
  Assert.AreEqual(3, AStore.ReadInteger('WelcomePageColumns', 0));
  Assert.AreEqual('[{"name":"Arbeit","columns":3,"slots":[]}]', AStore.ReadString('WelcomePageLayouts', ''));
  Assert.AreEqual('Arbeit', AStore.ReadString('WelcomePageActiveLayout', ''));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageWidgets', 1), 'Registry-Name (#3807)');
  Assert.AreEqual(cOwnTilesJson, AStore.ReadString('WelcomePageWidgetsItems', ''));
  Assert.AreEqual('atlas.widget.team.links', AStore.ReadString('WelcomePageWidgetsHidden', ''));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageHelp', 1), 'Registry-Name (#766)');
  Assert.AreEqual('https://example.org/issues/new', AStore.ReadString('WelcomePageHelpReportUrl', ''));
  Assert.AreEqual('D:\Diagnose', AStore.ReadString('WelcomePageHelpReportFolder', ''));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageProjectSetup', 1), 'Registry-Name (#759)');
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageNewFromTemplate', 1), 'Registry-Name (#759)');
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageDiscover', 1), 'Registry-Name (#757)');
  Assert.AreEqual(0, AStore.ReadInteger('TipsUsageTracking', 1), 'Registry-Name (#757)');
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageStatusTile', 1), 'Registry-Name (#754)');
  Assert.AreEqual(1, AStore.ReadInteger('WelcomePageStatusTileOnlyProblems', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageUnsaved', 1), 'Registry-Name (#762)');
  Assert.AreEqual(3, AStore.ReadInteger('WelcomePageUnsavedMinAgeHours', 0));
  Assert.AreEqual(10, AStore.ReadInteger('WelcomePageUnsavedWarnHours', 0));
  Assert.AreEqual(20, AStore.ReadInteger('WelcomePageUnsavedAlertHours', 0));
  Assert.AreEqual(1, AStore.ReadInteger('WelcomePageUnsavedHideWhenClean', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageContinue', 1), 'Registry-Name (#755)');
  Assert.AreEqual(7, AStore.ReadInteger('WelcomePageContinueCount', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageContinueIncoming', 1));
  Assert.AreEqual(1, AStore.ReadInteger('WelcomePageContinueFetch', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageContinueIssues', 1), 'Registry-Name (#2052)');
  Assert.AreEqual(25, AStore.ReadInteger('WelcomePageContinueIssuesCount', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageSaved', 1));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageProjectStatus', 1), 'Registry-Name (#592)');
  Assert.AreEqual(12, AStore.ReadInteger('WelcomePageMaxProjects', 0));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageRefreshVcs', 1));
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePage', 1), 'Registry-Name');
  Assert.AreEqual(1, AStore.ReadInteger('WelcomePageOpenOnStart', 0), 'Registry-Name (#1114)');
  Assert.AreEqual(0, AStore.ReadInteger('WelcomePageIdePage', 1), 'Registry-Name (#761)');
  Assert.AreEqual('atlas', AStore.ReadString('WelcomePageLayout', ''));
  Assert.AreEqual('always', AStore.ReadString('WelcomePageWhatsNew', ''));
  Assert.AreEqual('1.1.0', AStore.ReadString('WhatsNewSeen', ''));
end;

/// <summary>Geladen kommen alle geänderten Einstellungen wieder.</summary>
procedure AssertWelcomeLoaded(const ALoaded: TAtlasPluginSettings);
var
  mWelcome: TAtlasWelcomeValues;
begin
  mWelcome := TAtlasWelcomeSettings.From(ALoaded);
  Assert.IsFalse(ALoaded.WelcomePage);
  Assert.IsTrue(mWelcome.WelcomePageOpenOnStart);
  Assert.IsFalse(mWelcome.WelcomePageIdePage);
  Assert.AreEqual('atlas', mWelcome.WelcomePageLayout);
  Assert.IsFalse(mWelcome.WelcomePageHeader);
  Assert.IsFalse(mWelcome.WelcomePageGreeting);
  Assert.AreEqual('always', mWelcome.WelcomePageWhatsNew);
  Assert.AreEqual('1.1.0', mWelcome.WhatsNewSeen);
  Assert.IsFalse(mWelcome.WelcomePageContinue);
  Assert.AreEqual(7, mWelcome.WelcomePageContinueCount);
  Assert.IsFalse(mWelcome.WelcomePageContinueIncoming);
  Assert.IsTrue(mWelcome.WelcomePageContinueFetch);
  Assert.IsFalse(mWelcome.WelcomePageContinueIssues);
  Assert.AreEqual(25, mWelcome.WelcomePageContinueIssuesCount);
  Assert.IsFalse(mWelcome.WelcomePageSaved);
  Assert.IsFalse(mWelcome.WelcomePageCustomLayout);
  Assert.AreEqual(3, mWelcome.WelcomePageColumns);
  Assert.AreEqual('[{"name":"Arbeit","columns":3,"slots":[]}]', mWelcome.WelcomePageLayouts);
  Assert.AreEqual('Arbeit', mWelcome.WelcomePageActiveLayout);
  Assert.IsFalse(mWelcome.WelcomePageWidgets);
  Assert.AreEqual(cOwnTilesJson, mWelcome.WelcomePageWidgetsItems);
  Assert.AreEqual('atlas.widget.team.links', mWelcome.WelcomePageWidgetsHidden);
  Assert.IsFalse(mWelcome.WelcomePageProjectStatus);
  Assert.AreEqual(12, mWelcome.WelcomePageMaxProjects);
  Assert.IsFalse(ALoaded.WelcomePageRefreshVcs);
  Assert.IsFalse(mWelcome.WelcomePageUnsaved);
  Assert.AreEqual(3, mWelcome.WelcomePageUnsavedMinAgeHours);
  Assert.AreEqual(10, mWelcome.WelcomePageUnsavedWarnHours);
  Assert.AreEqual(20, mWelcome.WelcomePageUnsavedAlertHours);
  Assert.IsTrue(mWelcome.WelcomePageUnsavedHideWhenClean);
  Assert.IsFalse(mWelcome.WelcomePageStatusTile);
  Assert.IsTrue(mWelcome.WelcomePageStatusTileOnlyProblems);
  Assert.IsFalse(ALoaded.WelcomePageDiscover);
  Assert.IsFalse(ALoaded.TipsUsageTracking);
  Assert.IsFalse(mWelcome.WelcomePageHelp);
  Assert.AreEqual('https://example.org/issues/new', ALoaded.WelcomePageHelpReportUrl);
  Assert.AreEqual('D:\Diagnose', mWelcome.WelcomePageHelpReportFolder);
  Assert.IsFalse(mWelcome.WelcomePageProjectSetup);
  Assert.IsFalse(mWelcome.WelcomePageNewFromTemplate);
end;

procedure TAtlasWelcomeSettingsTests.SaveAndLoadRoundTrip;
var
  mStore: IAtlasSettingsStore;
  mSaved, mLoaded: TAtlasPluginSettings;
begin
  mStore := TTextStore.Create;
  mSaved := ChangedWelcomeSettings;
  mSaved.Save(mStore);
  AssertWelcomeStored(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  AssertWelcomeLoaded(mLoaded);
end;

procedure TAtlasWelcomeSettingsTests.ChangeLayoutStoresOnlyNewValues;
var
  mSource: TAtlasSettingsSource;
begin
  mSource := TAtlasSettings.Source;
  try
    TAtlasSettings.Use(TTestSettings.Fixed(Default(TAtlasPluginSettings)));
    Assert.IsTrue(TAtlasWelcomeSettings.ChangeLayout('atlas'));
    Assert.AreEqual('atlas', TAtlasWelcomeSettings.Stored.WelcomePageLayout);
    Assert.IsFalse(TAtlasWelcomeSettings.ChangeLayout('Atlas'));
  finally
    TAtlasSettings.Use(mSource);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TWelcomePageSettingsTests);
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSettingsTests);

end.
