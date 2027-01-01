/// <summary>Tests des Abschnitts „Suche im Editor“ im Optionsdialog (#878, #893, #1456).</summary>
unit Atlas.IDE.Search.Find.Hosting.SettingsSection.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Laden und Speichern über die Seite, angemeldet wie in der Composition.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TSearchBarSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    /// <summary>Meldet den Abschnitt an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ihn ab.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Schalter, Verlauf und Dateimasken der Suchleiste.</summary>
    [Test]
    procedure SearchBarRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.SettingsSection,
  Atlas.IDE.Search.Shell.Settings;

{ TSearchBarSettingsSectionTests }

procedure TSearchBarSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasSearchBarSettingsSection]);
end;

procedure TSearchBarSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

/// <summary>Jede Einstellung der Seite weg von der Vorgabe stellen (für den Rundweg).</summary>
procedure ChangeAll(APage: TAtlasSettingsPage);
begin
  EditOf(APage, 'SearchHistory').Text := '7';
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
end;

procedure TSearchBarSettingsSectionTests.SearchBarRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual('20', EditOf(mPage, 'SearchHistory').Text);
    Assert.IsTrue(CheckOf(mPage, 'SearchFileMasks').Checked, 'Dateimasken standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'SearchPreserveCase').Checked, '#2285: Schalter „AB“ standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'SearchSelectAll').Checked, '#2284: „Alle markieren“ standardmäßig an');
    Assert.AreEqual('', EditOf(mPage, 'SearchFileMasksDefault').Text);
    ChangeAll(mPage);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(7, TAtlasFindSettings.From(mSaved).SearchHistory);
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
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'SearchResultsByRoutine').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SearchFormHitsInDesigner').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SearchFileMasks').Checked);
    Assert.AreEqual('!Tests\*', EditOf(mPage, 'SearchFileMasksDefault').Text);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSearchBarSettingsSectionTests);

end.
