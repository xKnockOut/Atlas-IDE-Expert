unit Atlas.Plugin.Settings.Memory.Tests;

// Tests für Einstellungen im Arbeitsspeicher (#722, #2929): Namen ohne Groß-/Kleinschreibung, Reihenfolge des
// ersten Schreibens, Text für Vergleiche, JSON hin und zurück und Austausch mit TAtlasPluginSettings über Io.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsMemoryTests = class
  public
    /// <summary>Lesen ohne Groß-/Kleinschreibung; Names in der Reihenfolge des ersten Schreibens.</summary>
    [Test]
    procedure ValuesIgnoreCaseNamesKeepOrder;
    /// <summary>Text liefert Zahlen und Texte, '' ohne Wert; Remove löscht Wert und Namen.</summary>
    [Test]
    procedure TextAndRemove;
    /// <summary>ToJson und FromJson geben dieselben Werte.</summary>
    [Test]
    procedure JsonRoundTrip;
    /// <summary>FromSettings und LoadFrom(Io) tauschen die Werte mit TAtlasPluginSettings.</summary>
    [Test]
    procedure ExchangesWithPluginSettings;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Memory;

procedure TAtlasSettingsMemoryTests.ValuesIgnoreCaseNamesKeepOrder;
var
  mMemory: TAtlasSettingsMemory;
begin
  mMemory := TAtlasSettingsMemory.Create;
  try
    mMemory.WriteString('Beta', 'x');
    mMemory.WriteInteger('Alpha', 3);
    mMemory.WriteInteger('Alpha', 4);
    Assert.AreEqual(4, mMemory.ReadInteger('alpha', 0));
    Assert.AreEqual('x', mMemory.ReadString('BETA', ''));
    Assert.AreEqual(2, Integer(Length(mMemory.Names)));
    Assert.AreEqual('Beta', mMemory.Names[0]);
    Assert.AreEqual('Alpha', mMemory.Names[1]);
    Assert.IsTrue(mMemory.HasInteger('alpha'));
    Assert.IsFalse(mMemory.HasInteger('beta'));
  finally
    mMemory.Free;
  end;
end;

procedure TAtlasSettingsMemoryTests.TextAndRemove;
var
  mMemory: TAtlasSettingsMemory;
begin
  mMemory := TAtlasSettingsMemory.Create;
  try
    mMemory.WriteInteger('Zahl', 7);
    mMemory.WriteString('Wort', 'an');
    Assert.AreEqual('7', mMemory.Text('zahl'));
    Assert.AreEqual('an', mMemory.Text('wort'));
    Assert.AreEqual('', mMemory.Text('fehlt'));
    mMemory.Remove('ZAHL');
    Assert.IsFalse(mMemory.Contains('Zahl'));
    Assert.IsTrue(mMemory.Contains('Wort'));
    Assert.AreEqual(1, Integer(Length(mMemory.Names)));
  finally
    mMemory.Free;
  end;
end;

procedure TAtlasSettingsMemoryTests.JsonRoundTrip;
var
  mMemory, mCopy: TAtlasSettingsMemory;
  mJson: TJSONObject;
begin
  mCopy := nil;
  mJson := nil;
  mMemory := TAtlasSettingsMemory.Create;
  try
    mMemory.WriteInteger('Zahl', 12);
    mMemory.WriteString('Wort', 'aus');
    mJson := mMemory.ToJson;
    mCopy := TAtlasSettingsMemory.Create;
    mCopy.FromJson(mJson);
    Assert.AreEqual(12, mCopy.ReadInteger('Zahl', 0));
    Assert.AreEqual('aus', mCopy.ReadString('Wort', ''));
  finally
    mJson.Free;
    mCopy.Free;
    mMemory.Free;
  end;
end;

procedure TAtlasSettingsMemoryTests.ExchangesWithPluginSettings;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mMemory: TAtlasSettingsMemory;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.VisibleRows := mSettings.VisibleRows + 2;
  mMemory := TAtlasSettingsMemory.FromSettings(mSettings);
  try
    Assert.IsTrue(Length(mMemory.Names) > 0);
    mLoaded.LoadFrom(mMemory.Io);
    Assert.AreEqual(mSettings.VisibleRows, mLoaded.VisibleRows);
  finally
    mMemory.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsMemoryTests);

end.
