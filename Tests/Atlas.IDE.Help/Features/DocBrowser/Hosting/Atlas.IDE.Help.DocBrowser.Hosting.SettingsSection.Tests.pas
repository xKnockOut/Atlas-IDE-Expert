unit Atlas.IDE.Help.DocBrowser.Hosting.SettingsSection.Tests;

// Einstellungen des Fensters „Atlas-Doku“ (#2430): Laden und Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TDocBrowserSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DocBrowserRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.SettingsSection;

{ TDocBrowserSettingsSectionTests }

procedure TDocBrowserSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasDocBrowserSettingsSection]);
end;

procedure TDocBrowserSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TDocBrowserSettingsSectionTests.DocBrowserRoundTrip;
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
  TDUnitX.RegisterTestFixture(TDocBrowserSettingsSectionTests);

end.
