unit Atlas.Plugin.Settings.Values.Editor.StickyScroll.Tests;

// Einstellungen der Brotkrumen (editor.breadcrumbs*): Vorgaben. Sticky Scroll prüft
// Atlas.IDE.Editor.Structure.Hosting.Settings.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasStickyScrollSettingsTests = class
  public
    [Test]
    procedure DefaultsShowBreadcrumbs;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values.Editor.StickyScroll;

{ TAtlasStickyScrollSettingsTests }

procedure TAtlasStickyScrollSettingsTests.DefaultsShowBreadcrumbs;
var
  mSettings: TAtlasPluginStickyScrollSettings;
begin
  mSettings := TAtlasPluginStickyScrollSettings.Defaults;
  Assert.IsTrue(mSettings.Breadcrumbs);
  Assert.IsFalse(mSettings.BreadcrumbsShowUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStickyScrollSettingsTests);

end.
