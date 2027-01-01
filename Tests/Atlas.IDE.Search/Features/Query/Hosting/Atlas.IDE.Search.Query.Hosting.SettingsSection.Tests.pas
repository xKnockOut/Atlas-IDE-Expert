/// <summary>Tests des Abschnitts „Code-Abfragen“ im Optionsdialog (#1351, #1456).</summary>
unit Atlas.IDE.Search.Query.Hosting.SettingsSection.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Laden und Speichern über die Seite, angemeldet wie in der Composition.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TQuerySettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    /// <summary>Meldet den Abschnitt an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ihn ab.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Code-Abfragen sind standardmäßig an und abschaltbar.</summary>
    [Test]
    procedure QueryRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Search.Query.Hosting.SettingsSection;

{ TQuerySettingsSectionTests }

procedure TQuerySettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasQuerySettingsSection]);
end;

procedure TQuerySettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TQuerySettingsSectionTests.QueryRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'QueryEnabled').Checked, 'Code-Abfragen standardmäßig an');
    CheckOf(mPage, 'QueryEnabled').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.QueryEnabled, 'abschaltbar');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'QueryEnabled').Checked);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TQuerySettingsSectionTests);

end.
