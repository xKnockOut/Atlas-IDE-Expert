unit Atlas.IDE.Editor.Shell.SettingsSection.Tests;

// Abschnitt des Moduls Editor (#3412): Mausrad und Rückgängig, Code-Vorlagen (#2656); Laden und Speichern über die
// Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WheelAndUndoRoundTrip;
    [Test]
    procedure TemplateScriptsRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.Shell.SettingsSection;

{ TEditorSettingsSectionTests }

procedure TEditorSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasEditorSettingsSection]);
end;

procedure TEditorSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TEditorSettingsSectionTests.WheelAndUndoRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'ShiftWheelHScroll').Checked);
    Assert.IsTrue(CheckOf(mPage, 'SelectWhileWheel').Checked);
    Assert.IsFalse(CheckOf(mPage, 'UndoSingleStep').Checked);
    CheckOf(mPage, 'ShiftWheelHScroll').Checked := False;
    CheckOf(mPage, 'SelectWhileWheel').Checked := False;
    CheckOf(mPage, 'UndoSingleStep').Checked := True;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.ShiftWheelHScroll);
    Assert.IsFalse(mSaved.SelectWhileWheel);
    Assert.IsTrue(mSaved.UndoSingleStep);
  finally
    mPage.Free;
  end;
end;

procedure TEditorSettingsSectionTests.TemplateScriptsRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'TemplateScripts').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TemplateBuiltins').Checked);
    CheckOf(mPage, 'TemplateBuiltins').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(mSaved.TemplateScripts);
    Assert.IsFalse(mSaved.TemplateBuiltins);
  finally
    mPage.Free;
  end;
end;

end.
