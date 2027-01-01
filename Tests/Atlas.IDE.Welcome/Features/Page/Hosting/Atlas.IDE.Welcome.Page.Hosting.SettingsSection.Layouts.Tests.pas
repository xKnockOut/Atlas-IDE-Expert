unit Atlas.IDE.Welcome.Page.Hosting.SettingsSection.Layouts.Tests;

// Layoutwechsel im Optionsdialog mit eigenen Kacheln (#3807): Danach steht in den Einstellungen dasselbe wie nach
// dem Wechsel auf der Willkommensseite (TAtlasWelcomeCustomizing). Der Abschnitt steht auf der Attrappe der
// Optionsseite; Layouts mit den gebundenen Schaltern prüft SettingsSection.Tests an der echten Seite.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.StoreIo;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSettingsLayoutsTests = class
  private
    FForm: TForm;
    FHost: IAtlasSettingsSectionHost;
    FValues: IAtlasSettingsValues;
    FSection: TAtlasWelcomeSettingsSection;
    /// <summary>Einstellungen, von denen der Abschnitt ausgeht; Layout A ist aktiv.</summary>
    FSettings: TAtlasPluginSettings;
    /// <summary>Speichert den Abschnitt und vergleicht Kacheln und Layouts mit AExpected.</summary>
    procedure AssertSaved(const AExpected: TAtlasPluginSettings; const ACase: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wechsel hin und zurück: persönliche Kacheln, die der .atlas und die der .atlas eines anderen
    /// Projekts.</summary>
    [Test]
    procedure SwitchSetsTheSameAsOnThePage;
    /// <summary>Vor dem Wechsel geänderte Häkchen gehören zum bisherigen Layout.</summary>
    [Test]
    procedure OldLayoutKeepsItsCheckMarks;
    /// <summary>Nach dem Löschen gilt das nächste Layout, auch für die Kacheln.</summary>
    [Test]
    procedure DeleteSetsTheSameAsOnThePage;
    /// <summary>„OK“ ohne Änderung schaltet keine Kachel um.</summary>
    [Test]
    procedure UnchangedPageKeepsTiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection.Layouts,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Tests.SettingsValues,
  Atlas.Tests.SettingsSectionHost,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Shell.LayoutSettings;

const
  cPersonal = '[{"id":"bugs","title":"Fehler","type":"note","text":"eins"},' +
    '{"id":"todo","title":"Release","type":"note","text":"zwei","enabled":false}]';
  // „aus“ ist in der .atlas abgeschaltet.
  cTeam = '[{"id":"stand","title":"Stand","type":"numbers"},' +
    '{"id":"aus","title":"Aus","type":"numbers","enabled":false}]';
  cSlot = '{"id":"atlas.widget.%s","column":0,"width":1,"visible":%s}';

/// <summary>Layout AName mit den Plätzen der Kacheln, in deren Reihenfolge AVisible sagt, ob sie sichtbar sind.
/// </summary>
function LayoutJson(const AName: string; const AVisible: array of Boolean): string;
const
  cTiles: array[0..4] of string = ('bugs', 'todo', 'team.stand', 'team.aus', 'team.fremd');
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(cTiles) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format(cSlot, [cTiles[mIndex], LowerCase(BoolToStr(AVisible[mIndex], True))]);
  end;
  Result := Format('{"name":"%s","columns":2,"slots":[%s]}', [AName, Result]);
end;

/// <summary>Persönliche Kacheln aus AJson in einheitlicher Schreibweise: Hin und zurück geschaltet darf der Text
/// anders aussehen, etwa in der Reihenfolge der Felder.</summary>
function SameWriting(const AJson: string): string;
begin
  Result := TAtlasOwnTiles.ToJson(TAtlasOwnTiles.Read(AJson, TAtlasOwnTileSource.Personal));
end;

{ TAtlasWelcomeSettingsLayoutsTests }

procedure TAtlasWelcomeSettingsLayoutsTests.Setup;
begin
  FSettings := TAtlasPluginSettings.Defaults;
  PutSetting(FSettings, 'WelcomePageWidgetsItems', cPersonal);
  PutSetting(FSettings, 'WelcomePageLayouts', '[' + LayoutJson('A', [True, False, True, True, True]) + ',' +
    LayoutJson('B', [False, True, False, True, False]) + ']');
  PutSetting(FSettings, 'WelcomePageActiveLayout', 'A');
  PutSetting(FSettings, 'WelcomePageColumns', 2);
  FForm := TForm.CreateNew(nil);
  FHost := TFakeSettingsSectionHost.Create(FForm);
  FValues := TFakeSettingsValues.Create;
  FValues.WriteString(TAtlasWelcomeSettingsLayouts.cLayoutsKey,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageLayouts);
  FValues.WriteString(TAtlasWelcomeSettingsLayouts.cActiveKey,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageActiveLayout);
  FValues.WriteInteger(TAtlasWelcomeSettingsLayouts.cColumnsKey,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageColumns);
  FValues.WriteString(TAtlasWelcomeSettingsOwnTiles.cItemsKey,
    TAtlasWelcomeSettings.From(FSettings).WelcomePageWidgetsItems);
  FSection := TAtlasWelcomeSettingsSection.Create(TAtlasWelcomeCustomizing.SettingsRules);
  FSection.OwnTiles.OnReadTeam :=
    function: string
    begin
      Result := cTeam;
    end;
  FSection.Build(FHost);
  FForm.HandleNeeded;
  FSection.Load(FValues);
end;

procedure TAtlasWelcomeSettingsLayoutsTests.TearDown;
begin
  FreeAndNil(FSection);
  FValues := nil;
  FHost := nil;
  FreeAndNil(FForm);
  FSettings := Default(TAtlasPluginSettings);
end;

procedure TAtlasWelcomeSettingsLayoutsTests.AssertSaved(const AExpected: TAtlasPluginSettings; const ACase: string);
begin
  FSection.Save(FValues);
  Assert.AreEqual(SameWriting(TAtlasWelcomeSettings.From(AExpected).WelcomePageWidgetsItems),
    SameWriting(FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey)), ACase + ': items');
  Assert.AreEqual(TAtlasWelcomeSettings.From(AExpected).WelcomePageWidgetsHidden,
    FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cHiddenKey),
    ACase + ': hidden');
  Assert.AreEqual(TAtlasWelcomeSettings.From(AExpected).WelcomePageLayouts,
    FValues.ReadString(TAtlasWelcomeSettingsLayouts.cLayoutsKey),
    ACase + ': layouts');
  Assert.AreEqual(TAtlasWelcomeSettings.From(AExpected).WelcomePageActiveLayout,
    FValues.ReadString(TAtlasWelcomeSettingsLayouts.cActiveKey),
    ACase + ': activeLayout');
end;

procedure TAtlasWelcomeSettingsLayoutsTests.SwitchSetsTheSameAsOnThePage;
var
  mExpected: TAtlasPluginSettings;
begin
  FSection.Layouts.Select(1);
  mExpected := TAtlasWelcomeCustomizing.Switched(FSettings, 'B');
  Assert.IsFalse(TAtlasWelcomeCustomizing.IsOn(mExpected, 'atlas.widget.bugs'), 'B blendet die Kachel aus');
  AssertSaved(mExpected, 'nach B');
  Assert.IsFalse(FSection.OwnTiles.List.Items[0].Checked, 'Häkchen folgt dem Layout');
  Assert.IsTrue(FSection.OwnTiles.List.Items[1].Checked);
  FSection.Layouts.Select(0);
  AssertSaved(TAtlasWelcomeCustomizing.Switched(mExpected, 'A'), 'zurück nach A');
end;

procedure TAtlasWelcomeSettingsLayoutsTests.OldLayoutKeepsItsCheckMarks;
var
  mExpected: TAtlasPluginSettings;
begin
  FSection.OwnTiles.List.Items[0].Checked := False;
  FSection.OwnTiles.List.Items[2].Checked := False;
  FSection.Layouts.Select(1);
  mExpected := TAtlasWelcomeCustomizing.WithSection(FSettings, 'atlas.widget.bugs', False);
  mExpected := TAtlasWelcomeCustomizing.WithSection(mExpected, 'atlas.widget.team.stand', False);
  mExpected := TAtlasWelcomeCustomizing.Switched(mExpected, 'B');
  AssertSaved(mExpected, 'nach B');
  FSection.Layouts.Select(0);
  Assert.IsFalse(FSection.OwnTiles.List.Items[0].Checked, 'in A ausgeblendet');
  AssertSaved(TAtlasWelcomeCustomizing.Switched(mExpected, 'A'), 'zurück nach A');
end;

procedure TAtlasWelcomeSettingsLayoutsTests.DeleteSetsTheSameAsOnThePage;
var
  mNext: TAtlasWelcomeLayouts;
begin
  FSection.Layouts.OnConfirm :=
    function(const AText: string; AQuestion: Boolean): Boolean
    begin
      Result := True;
    end;
  Assert.IsTrue(TAtlasWelcomeCustomizing.Load(FSettings).Deleted(mNext));
  FSection.Layouts.DeleteButton.Click;
  AssertSaved(TAtlasWelcomeCustomizing.Applied(FSettings, mNext), 'nur noch B');
  mNext := Default(TAtlasWelcomeLayouts);
end;

procedure TAtlasWelcomeSettingsLayoutsTests.UnchangedPageKeepsTiles;
begin
  AssertSaved(TAtlasWelcomeCustomizing.Stored(FSettings, TAtlasWelcomeCustomizing.Load(FSettings)), 'nur OK');
  Assert.AreEqual(cPersonal, FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey), 'auch der Text bleibt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSettingsLayoutsTests);

end.
