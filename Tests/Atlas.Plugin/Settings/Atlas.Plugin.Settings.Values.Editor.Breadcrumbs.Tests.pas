unit Atlas.Plugin.Settings.Values.Editor.Breadcrumbs.Tests;

// Einstellungen der Brotkrumen (editor.breadcrumbs*): Vorgaben. Sticky Scroll prüft
// Atlas.IDE.Editor.Structure.Hosting.Settings.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasBreadcrumbsSettingsTests = class
  public
    [Test]
    procedure DefaultsShowBreadcrumbs;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values.Editor.Breadcrumbs;

{ TAtlasBreadcrumbsSettingsTests }

procedure TAtlasBreadcrumbsSettingsTests.DefaultsShowBreadcrumbs;
var
  mSettings: TAtlasPluginBreadcrumbsSettings;
begin
  mSettings := TAtlasPluginBreadcrumbsSettings.Defaults;
  Assert.IsTrue(mSettings.Breadcrumbs);
  Assert.IsFalse(mSettings.BreadcrumbsShowUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreadcrumbsSettingsTests);

end.
