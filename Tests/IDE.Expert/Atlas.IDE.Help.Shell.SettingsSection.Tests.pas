unit Atlas.IDE.Help.Shell.SettingsSection.Tests;

// Abschnitt des Moduls Hilfe (#1886): Modulschalter help.enabled und Quelle help.source; Laden und Speichern über die
// Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  THelpSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwitchAndSourceRoundTrip;
    [Test]
    procedure DocBrowserRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.Shell.Settings,
  Atlas.IDE.Help.Shell.SettingsSection;

{ THelpSettingsSectionTests }

procedure THelpSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasHelpSettingsSection]);
end;

procedure THelpSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure THelpSettingsSectionTests.SwitchAndSourceRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'HelpEnabled').Checked, 'Modulschalter an');
    Assert.AreEqual(0, ChoiceOf(mPage, 'HelpSource').Choice, 'online');
    CheckOf(mPage, 'HelpEnabled').Checked := False;
    ChoiceOf(mPage, 'HelpSource').Choice := 1;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.HelpEnabled, 'abschaltbar');
    Assert.AreEqual(TAtlasHelpShellSettings.cHelpSourceLocal, TAtlasHelpShellSettings.From(mSaved).HelpSource);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'HelpEnabled').Checked);
    Assert.AreEqual(1, ChoiceOf(mPage, 'HelpSource').Choice);
  finally
    mPage.Free;
  end;
end;

procedure THelpSettingsSectionTests.DocBrowserRoundTrip;
var
  mBrowser: TAtlasDocBrowserValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // Fenster „Atlas-Doku“ (#2430): an, ohne Verknüpfung, alle Mitglieder; alles umstellbar.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'HelpDocBrowser').Checked, 'Fenster an');
    Assert.IsFalse(CheckOf(mPage, 'HelpDocBrowserLinkWithEditor').Checked, 'nicht verknüpft');
    Assert.AreEqual(3, ChoiceOf(mPage, 'HelpDocBrowserMembers').Choice, 'alle');
    CheckOf(mPage, 'HelpDocBrowser').Checked := False;
    CheckOf(mPage, 'HelpDocBrowserLinkWithEditor').Checked := True;
    ChoiceOf(mPage, 'HelpDocBrowserMembers').Choice := 1;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mBrowser := TAtlasDocBrowserSettings.From(mSaved);
    Assert.IsFalse(mBrowser.HelpDocBrowser, 'abschaltbar');
    Assert.IsTrue(mBrowser.HelpDocBrowserLinkWithEditor);
    Assert.AreEqual(TAtlasDocBrowserSettings.cDocVisibilityPublic, mBrowser.HelpDocBrowserVisibility);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THelpSettingsSectionTests);

end.
