unit Atlas.IDE.Editor.Shell.SettingsProvider.Tests;

// Anbieter des Abschnitts „Editor“, Anzeige (#1455): „Leiste anpassen …“ (#1101) ruft den hereingereichten Dialog
// und übernimmt seine Werte auf die Seite; ohne Dialog tut der Knopf nichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorSettingsProviderTests = class
  private
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CustomizeTakesDialogValues;
    [Test]
    procedure CustomizeWithoutDialogDoesNothing;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Shell.SettingsSection.View,
  Atlas.IDE.Editor.Shell.SettingsProvider,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

{ TEditorSettingsProviderTests }

procedure TEditorSettingsProviderTests.TearDown;
begin
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TEditorSettingsProviderTests.CustomizeTakesDialogValues;
var
  mToolbar: TAtlasEditorToolbarValues;
  mCalls: Integer;
  mCustomize: TAtlasToolbarCustomizeFunc;
  mProvider: IAtlasSettingsSectionProvider;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mCalls := 0;
  mCustomize :=
    function(var ALayout: TAtlasToolbarArrangement): Boolean
    begin
      Inc(mCalls);
      ALayout.Items := 'Atlas.NavBack';
      ALayout.Position := 'inBreadcrumbs';
      Result := True;
    end;
  mProvider := TAtlasSettingsSectionSource.Create(TAtlasEditorViewSettings.Sections(mCustomize));
  FSectionRef := mProvider.CreateSection;
  FRegistration := ProvideSection(FSectionRef);
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    (FSectionRef as TAtlasEditorViewSection).ToolbarCustomizeButton.Click;
    Assert.AreEqual(1, mCalls);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mToolbar := TAtlasEditorToolbarSettings.From(mSaved);
    Assert.AreEqual('Atlas.NavBack', mToolbar.EditorToolbarItems);
    Assert.AreEqual('inBreadcrumbs', mToolbar.EditorToolbarPosition);
  finally
    mPage.Free;
  end;
end;

procedure TEditorSettingsProviderTests.CustomizeWithoutDialogDoesNothing;
var
  mProvider: IAtlasSettingsSectionProvider;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mProvider := TAtlasSettingsSectionSource.Create(TAtlasEditorViewSettings.Sections(nil));
  FSectionRef := mProvider.CreateSection;
  FRegistration := ProvideSection(FSectionRef);
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    (FSectionRef as TAtlasEditorViewSection).ToolbarCustomizeButton.Click;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(TAtlasEditorToolbarSettings.Defaults.EditorToolbarItems,
      TAtlasEditorToolbarSettings.From(mSaved).EditorToolbarItems);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorSettingsProviderTests);

end.
