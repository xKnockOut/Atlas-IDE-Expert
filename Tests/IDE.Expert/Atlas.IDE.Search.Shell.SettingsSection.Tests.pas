unit Atlas.IDE.Search.Shell.SettingsSection.Tests;

// Abschnitte des Moduls Suche (#1456): Units suchen (#786), Suchleiste (#878, #893) und Code-Abfragen (#1351);
// Laden und Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TSearchSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>#786: Alt+F11 und Umschalt+F12 auf der Seite „Units suchen“; Strg+F12 bleibt.</summary>
    [Test]
    procedure UseUnitAndFormsDialogsRoundTrip;
    /// <summary>Auswahllisten in der Reihenfolge der Werte; Verlauf der Suchleiste; Code-Abfragen.</summary>
    [Test]
    procedure ChoicesAndSearchBarRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Shell.Settings,
  Atlas.IDE.Search.Shell.SettingsSection,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings;

{ TSearchSettingsSectionTests }

procedure TSearchSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasSearchUnitSearchSection, TAtlasSearchQuerySection]);
end;

procedure TSearchSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TSearchSettingsSectionTests.UseUnitAndFormsDialogsRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'SearchEnabled').Checked, 'Modulschalter');
    Assert.IsTrue(CheckOf(mPage, 'UnitSearchReplaceUseUnitDialog').Checked, 'Alt+F11 standardmäßig übernommen');
    Assert.IsTrue(CheckOf(mPage, 'UnitSearchReplaceFormsDialog').Checked, 'Umschalt+F12 standardmäßig übernommen');
    CheckOf(mPage, 'UnitSearchReplaceUseUnitDialog').Checked := False;
    CheckOf(mPage, 'UnitSearchReplaceFormsDialog').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasUnitSearchSettings.From(mSaved).UnitSearchReplaceUseUnitDialog);
    Assert.IsFalse(TAtlasUnitSearchSettings.From(mSaved).UnitSearchReplaceFormsDialog);
    Assert.IsTrue(mSaved.UnitSearchReplaceIdeDialog, 'Strg+F12 bleibt');
    PutSetting(mSaved, 'UnitSearchReplaceFormsDialog', True);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'UnitSearchReplaceUseUnitDialog').Checked);
    Assert.IsTrue(CheckOf(mPage, 'UnitSearchReplaceFormsDialog').Checked);
  finally
    mPage.Free;
  end;
end;

/// <summary>Jede Einstellung der Seite weg von der Vorgabe stellen (für den Rundweg).</summary>
procedure ChangeAll(APage: TAtlasSettingsPage);
begin
  ChoiceOf(APage, 'UnitSearchPathStyle').Choice := 2;
  ChoiceOf(APage, 'UnitSearchGroupBy').Choice := 1;
  ChoiceOf(APage, 'UnitSearchDefaultScope').Choice := 3;
  EditOf(APage, 'SearchHistory').Text := '7';
  EditOf(APage, 'UnitSearchRecent').Text := '0';
  Assert.IsTrue(CheckOf(APage, 'SearchResultsByRoutine').Checked, '#2286: nach Routine gruppieren, Vorgabe an');
  CheckOf(APage, 'SearchRegex').Checked := False;
  CheckOf(APage, 'SearchResultsByRoutine').Checked := False;
  Assert.IsTrue(CheckOf(APage, 'SearchFormHitsInDesigner').Checked, '#2291: Vorgabe an');
  CheckOf(APage, 'SearchFormHitsInDesigner').Checked := False;
  CheckOf(APage, 'SearchFileMasks').Checked := False;
  CheckOf(APage, 'SearchPreserveCase').Checked := False;
  CheckOf(APage, 'SearchSelectAll').Checked := False;
  Assert.IsTrue(CheckOf(APage, 'SearchValue').Checked, '#2607: Schalter „Wert“, Vorgabe an');
  CheckOf(APage, 'SearchValue').Checked := False;
  Assert.IsFalse(CheckOf(APage, 'SearchValueSystemColors').Checked, '#2607: Systemfarben, Vorgabe aus');
  CheckOf(APage, 'SearchValueSystemColors').Checked := True;
  Assert.IsTrue(CheckOf(APage, 'SearchHistoryVcs').Checked, '#2289: Suche im Verlauf, Vorgabe an');
  CheckOf(APage, 'SearchHistoryVcs').Checked := False;
  Assert.IsTrue(CheckOf(APage, 'SearchMeaning').Checked, '#2294: Suche nach Bedeutung, Vorgabe an');
  CheckOf(APage, 'SearchMeaning').Checked := False;
  Assert.IsTrue(CheckOf(APage, 'SearchOutput').Checked, '#2613: Herkunft einer Ausgabe, Vorgabe an');
  CheckOf(APage, 'SearchOutput').Checked := False;
  EditOf(APage, 'SearchFileMasksDefault').Text := '!Tests\*';
  CheckOf(APage, 'QueryEnabled').Checked := False;
end;

procedure TSearchSettingsSectionTests.ChoicesAndSearchBarRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual(0, ChoiceOf(mPage, 'UnitSearchPathStyle').Choice, 'relativ');
    Assert.AreEqual(0, ChoiceOf(mPage, 'UnitSearchGroupBy').Choice, 'nach Projekt');
    Assert.AreEqual(0, ChoiceOf(mPage, 'UnitSearchDefaultScope').Choice, 'Projektgruppe');
    Assert.AreEqual('20', EditOf(mPage, 'SearchHistory').Text);
    Assert.AreEqual('10', EditOf(mPage, 'UnitSearchRecent').Text, '#2288: zehn zuletzt benutzte Units');
    Assert.IsTrue(CheckOf(mPage, 'SearchFileMasks').Checked, 'Dateimasken standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'SearchPreserveCase').Checked, '#2285: Schalter „AB“ standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'SearchSelectAll').Checked, '#2284: „Alle markieren“ standardmäßig an');
    Assert.AreEqual('', EditOf(mPage, 'SearchFileMasksDefault').Text);
    Assert.IsTrue(CheckOf(mPage, 'QueryEnabled').Checked, 'Code-Abfragen standardmäßig an');
    ChangeAll(mPage);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('absolute', TAtlasUnitSearchSettings.From(mSaved).UnitSearchPathStyle);
    Assert.AreEqual('folder', TAtlasUnitSearchSettings.From(mSaved).UnitSearchGroupBy);
    Assert.AreEqual('library', TAtlasUnitSearchSettings.From(mSaved).UnitSearchDefaultScope);
    Assert.AreEqual(7, TAtlasFindSettings.From(mSaved).SearchHistory);
    Assert.AreEqual(0, TAtlasUnitSearchSettings.From(mSaved).UnitSearchRecent, 'Gruppe „Zuletzt“ abschaltbar');
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchRegex);
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchResultsByRoutine, 'abschaltbar');
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchFormHitsInDesigner, '#2291: abschaltbar');
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchFileMasks);
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchPreserveCase, 'abschaltbar');
    Assert.IsFalse(mSaved.SearchSelectAll, '#2284 abschaltbar');
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchValue, '#2607 abschaltbar');
    Assert.IsTrue(TAtlasSearchShellSettings.From(mSaved).SearchValueSystemColors, '#2607');
    Assert.IsFalse(TAtlasFindSettings.From(mSaved).SearchHistoryVcs, '#2289 abschaltbar');
    Assert.IsFalse(TAtlasSearchShellSettings.From(mSaved).SearchMeaning, '#2294 abschaltbar');
    Assert.IsFalse(TAtlasSearchShellSettings.From(mSaved).SearchOutput, '#2613 abschaltbar');
    Assert.AreEqual('!Tests\*', TAtlasFindSettings.From(mSaved).SearchFileMasksDefault);
    Assert.IsFalse(mSaved.QueryEnabled, 'abschaltbar');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(2, ChoiceOf(mPage, 'UnitSearchPathStyle').Choice);
    Assert.AreEqual(3, ChoiceOf(mPage, 'UnitSearchDefaultScope').Choice);
    Assert.IsFalse(CheckOf(mPage, 'QueryEnabled').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SearchResultsByRoutine').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SearchFormHitsInDesigner').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SearchFileMasks').Checked);
    Assert.AreEqual('!Tests\*', EditOf(mPage, 'SearchFileMasksDefault').Text);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSearchSettingsSectionTests);

end.
