unit Atlas.IDE.Base.Settings.Hosting.Page.Build.Tests;

// Tests der Einstellungsseite: Reiter „Compiler“ von Base. Die Einstellungen der Module zum Compiler testen deren
// Abschnitte (#1456); den Listenmodus der Vervollständigung testet das Modul Editor
// (Atlas.IDE.Editor.Completion.Hosting.SettingsSection.Tests).

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Reiter „Compiler“ von Base.</summary>
  [TestFixture]
  TAtlasSettingsPageBuildTests = class
  public
    /// <summary>Aktion nach dem Speichern (#398, #548): nichts, Syntaxprüfung oder Kompilieren, nie beides; Kosten
    /// einer interface-Änderung (#554).</summary>
    [Test]
    procedure AfterSaveRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page.Build;

{ TAtlasSettingsPageBuildTests }

procedure TAtlasSettingsPageBuildTests.AfterSaveRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mSaved := TAtlasPluginSettings.Defaults;
    mSaved.CheckOnSave := False;
    mSaved.CompileOnSave := False;
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(0, mPage.Part<TAtlasSettingsBuildPart>.AfterSaveChoice.Choice, 'nichts');
    Assert.IsTrue(CheckOf(mPage, 'ShowInterfaceCost').Checked, 'Kosten einer interface-Änderung standardmäßig an');
    mPage.Part<TAtlasSettingsBuildPart>.AfterSaveChoice.Choice := 2;
    CheckOf(mPage, 'ShowInterfaceCost').Checked := False;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.CheckOnSave);
    Assert.IsTrue(mSaved.CompileOnSave, 'Kompilieren');
    Assert.IsFalse(FlagSetting(mSaved, 'ShowInterfaceCost'));
    mPage.Part<TAtlasSettingsBuildPart>.AfterSaveChoice.Choice := 1;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(mSaved.CheckOnSave, 'Syntaxprüfung');
    Assert.IsFalse(mSaved.CompileOnSave, 'nie beides');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(1, mPage.Part<TAtlasSettingsBuildPart>.AfterSaveChoice.Choice);
    Assert.IsFalse(CheckOf(mPage, 'ShowInterfaceCost').Checked);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPageBuildTests);

end.
