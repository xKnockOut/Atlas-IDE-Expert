/// <summary>Tests des Abschnitts „Units suchen“ im Optionsdialog (#786, #1456).</summary>
unit Atlas.IDE.Search.UnitSearch.Hosting.SettingsSection.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Laden und Speichern über die Seite, angemeldet wie in der Composition.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TUnitSearchSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    /// <summary>Meldet den Abschnitt an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ihn ab.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>#786: Alt+F11 und Umschalt+F12 auf der Seite „Units suchen“; Strg+F12 bleibt.</summary>
    [Test]
    procedure UseUnitAndFormsDialogsRoundTrip;
    /// <summary>Auswahllisten in der Reihenfolge der Werte, Anzahl der zuletzt benutzten Units.</summary>
    [Test]
    procedure ChoicesRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.SettingsSection;

{ TUnitSearchSettingsSectionTests }

procedure TUnitSearchSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasUnitSearchSettingsSection]);
end;

procedure TUnitSearchSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TUnitSearchSettingsSectionTests.UseUnitAndFormsDialogsRoundTrip;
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
  EditOf(APage, 'UnitSearchRecent').Text := '0';
end;

procedure TUnitSearchSettingsSectionTests.ChoicesRoundTrip;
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
    Assert.AreEqual('10', EditOf(mPage, 'UnitSearchRecent').Text, '#2288: zehn zuletzt benutzte Units');
    ChangeAll(mPage);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('absolute', TAtlasUnitSearchSettings.From(mSaved).UnitSearchPathStyle);
    Assert.AreEqual('folder', TAtlasUnitSearchSettings.From(mSaved).UnitSearchGroupBy);
    Assert.AreEqual('library', TAtlasUnitSearchSettings.From(mSaved).UnitSearchDefaultScope);
    Assert.AreEqual(0, TAtlasUnitSearchSettings.From(mSaved).UnitSearchRecent, 'Gruppe „Zuletzt“ abschaltbar');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(2, ChoiceOf(mPage, 'UnitSearchPathStyle').Choice);
    Assert.AreEqual(3, ChoiceOf(mPage, 'UnitSearchDefaultScope').Choice);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSearchSettingsSectionTests);

end.
