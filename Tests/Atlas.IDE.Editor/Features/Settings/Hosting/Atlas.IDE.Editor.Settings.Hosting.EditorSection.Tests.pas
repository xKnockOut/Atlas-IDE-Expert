unit Atlas.IDE.Editor.Settings.Hosting.EditorSection.Tests;

// Abschnitt des Moduls Editor (#3412): Mausrad und Rückgängig, Rahmen der Mehrfachmarken (#2290), Code-Vorlagen
// (#2656); Laden und Speichern über die Seite.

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
    procedure MultiCursorBoxRoundTrip;
    [Test]
    procedure TemplateScriptsRoundTrip;
  end;

implementation

uses
  System.Classes,
  Vcl.Menus,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Settings.Hosting.EditorSection,
  Atlas.IDE.Editor.Templates.Hosting.Settings,
  Atlas.IDE.Editor.Wheel.Hosting.Settings;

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
  mWheel: TAtlasWheelValues;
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
    mWheel := TAtlasWheelSettings.From(mSaved);
    Assert.IsFalse(mWheel.ShiftWheelHScroll);
    Assert.IsFalse(mWheel.SelectWhileWheel);
    Assert.IsTrue(mSaved.UndoSingleStep);
  finally
    mPage.Free;
  end;
end;

procedure TEditorSettingsSectionTests.MultiCursorBoxRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'MultiCursorBox').Checked);
    Assert.AreEqual(0, ChoiceOf(mPage, 'MultiCursorBoxShortLines').Choice, 'Vorgabe: am Zeilenende');
    Assert.AreEqual(ShortCutToText(TShortCut($E026)), EditOf(mPage, 'MultiCursorBoxUpKey').Text);
    CheckOf(mPage, 'MultiCursorBox').Checked := False;
    ChoiceOf(mPage, 'MultiCursorBoxShortLines').Choice := 1;
    EditOf(mPage, 'MultiCursorBoxRightKey').Text := ShortCutToText(TShortCut($A027));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.MultiCursorBox);
    Assert.AreEqual(TAtlasMultiCursorSettings.cMultiCursorBoxShortLinesSkip,
      TAtlasMultiCursorSettings.From(mSaved).MultiCursorBoxShortLines);
    Assert.AreEqual($A027, mSaved.MultiCursorBoxRightKey);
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
    Assert.IsFalse(TAtlasTemplatesSettings.From(mSaved).TemplateBuiltins);
  finally
    mPage.Free;
  end;
end;

end.
