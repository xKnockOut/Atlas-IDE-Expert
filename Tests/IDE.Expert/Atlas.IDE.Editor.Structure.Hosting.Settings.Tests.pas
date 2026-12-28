unit Atlas.IDE.Editor.Structure.Hosting.Settings.Tests;

// Einstellungen von angehefteten Zeilen und Blocklinien, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TStructureSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Ab Werk ist der angeheftete Kopf an, mit bis zu drei Zeilen und ab 25 Zeilen Blocklänge.</summary>
    [Test]
    procedure DefaultsShowStickyHead;
    /// <summary>Zu kleine und zu große Zahlen kommen in ihre Grenzen.</summary>
    [Test]
    procedure NormalizeClampsNumbers;
    /// <summary>Gültige Zahlen bleiben, wie sie sind.</summary>
    [Test]
    procedure NormalizeKeepsValuesInRange;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Structure.Hosting.Settings;

{ TStructureSettingsTests }

procedure TStructureSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasStructureValues>.Faults(TAtlasStructureSettings.Create));
end;

procedure TStructureSettingsTests.DefaultsShowStickyHead;
var
  mValues: TAtlasStructureValues;
begin
  mValues := TAtlasStructureSettings.Defaults;
  Assert.IsTrue(mValues.StickyScroll);
  Assert.AreEqual(3, mValues.StickyScrollMaxLines);
  Assert.AreEqual(25, mValues.StickyScrollBlockMinLines);
end;

procedure TStructureSettingsTests.NormalizeClampsNumbers;
var
  mValues: TAtlasStructureValues;
begin
  mValues := TAtlasStructureSettings.Defaults;
  mValues.StickyScrollMaxLines := 0;
  mValues.StickyScrollBlockMinLines := 100000;
  mValues.PairGuideWidth := 0;
  mValues.PairGuideOpacity := 101;
  TAtlasStructureSettings.Normalize(mValues);
  Assert.AreEqual(TAtlasStructureSettings.cMinStickyLines, mValues.StickyScrollMaxLines);
  Assert.AreEqual(1000, mValues.StickyScrollBlockMinLines);
  Assert.AreEqual(1, mValues.PairGuideWidth);
  Assert.AreEqual(100, mValues.PairGuideOpacity);
  mValues.StickyScrollMaxLines := 99;
  mValues.StickyScrollBlockMinLines := 1;
  mValues.PairGuideWidth := 99;
  mValues.PairGuideOpacity := 0;
  TAtlasStructureSettings.Normalize(mValues);
  Assert.AreEqual(TAtlasStructureSettings.cMaxStickyLines, mValues.StickyScrollMaxLines);
  Assert.AreEqual(TAtlasStructureSettings.cMinStickyBlockLines, mValues.StickyScrollBlockMinLines);
  Assert.AreEqual(TAtlasStructureSettings.cMaxPairGuideWidth, mValues.PairGuideWidth);
  Assert.AreEqual(TAtlasStructureSettings.cMinPairGuideOpacity, mValues.PairGuideOpacity);
end;

procedure TStructureSettingsTests.NormalizeKeepsValuesInRange;
var
  mValues: TAtlasStructureValues;
begin
  mValues := TAtlasStructureSettings.Defaults;
  mValues.StickyScrollMaxLines := 7;
  mValues.StickyScrollBlockMinLines := 40;
  TAtlasStructureSettings.Normalize(mValues);
  Assert.AreEqual(7, mValues.StickyScrollMaxLines);
  Assert.AreEqual(40, mValues.StickyScrollBlockMinLines);
end;

initialization
  TDUnitX.RegisterTestFixture(TStructureSettingsTests);

end.
