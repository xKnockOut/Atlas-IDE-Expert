unit Atlas.Plugin.Settings.Values.Editor.StickyScroll.Tests;

// Einstellungen von Brotkrumen und Sticky Scroll (editor.breadcrumbs*, editor.stickyScroll*): Vorgaben und Grenzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasStickyScrollSettingsTests = class
  public
    [Test]
    procedure DefaultsShowBreadcrumbsAndStickyHead;
    [Test]
    procedure NormalizeClampsLineCounts;
    [Test]
    procedure NormalizeKeepsValuesInRange;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values.Editor.StickyScroll;

{ TAtlasStickyScrollSettingsTests }

procedure TAtlasStickyScrollSettingsTests.DefaultsShowBreadcrumbsAndStickyHead;
var
  mSettings: TAtlasPluginStickyScrollSettings;
begin
  mSettings := TAtlasPluginStickyScrollSettings.Defaults;
  Assert.IsTrue(mSettings.Breadcrumbs);
  Assert.IsFalse(mSettings.BreadcrumbsShowUnit);
  Assert.IsTrue(mSettings.StickyScroll);
  Assert.AreEqual(3, mSettings.StickyScrollMaxLines);
  Assert.AreEqual(25, mSettings.StickyScrollBlockMinLines);
  Assert.IsFalse(mSettings.StickyScrollLoops);
end;

procedure TAtlasStickyScrollSettingsTests.NormalizeClampsLineCounts;
var
  mSettings: TAtlasPluginStickyScrollSettings;
begin
  mSettings := TAtlasPluginStickyScrollSettings.Defaults;
  mSettings.StickyScrollMaxLines := 0;
  mSettings.StickyScrollBlockMinLines := 100000;
  mSettings.Normalize;
  Assert.AreEqual(cMinStickyLines, mSettings.StickyScrollMaxLines);
  Assert.AreEqual(cMaxStickyBlockLines, mSettings.StickyScrollBlockMinLines);
  mSettings.StickyScrollMaxLines := 99;
  mSettings.StickyScrollBlockMinLines := 1;
  mSettings.Normalize;
  Assert.AreEqual(cMaxStickyLines, mSettings.StickyScrollMaxLines);
  Assert.AreEqual(cMinStickyBlockLines, mSettings.StickyScrollBlockMinLines);
end;

procedure TAtlasStickyScrollSettingsTests.NormalizeKeepsValuesInRange;
var
  mSettings: TAtlasPluginStickyScrollSettings;
begin
  mSettings := TAtlasPluginStickyScrollSettings.Defaults;
  mSettings.StickyScrollMaxLines := 7;
  mSettings.StickyScrollBlockMinLines := 40;
  mSettings.Normalize;
  Assert.AreEqual(7, mSettings.StickyScrollMaxLines);
  Assert.AreEqual(40, mSettings.StickyScrollBlockMinLines);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStickyScrollSettingsTests);

end.
