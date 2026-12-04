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
    [Test]
    procedure JsonOfNamesSettings;
    /// <summary>Ein Name in anderer Schreibweise ist derselbe Name: Names führt ihn einmal, in der ersten
    /// Schreibweise.</summary>
    [Test]
    procedure NamesIgnoreCase;
    /// <summary>Viele Namen schreiben bleibt linear: 20 000 Namen in unter einer Sekunde (vorher quadratisch über
    /// IndexOf, Hänger beim Speichern der Einstellungen).</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyNamesStayLinear;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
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

procedure TAtlasSettingsMemoryTests.JsonOfNamesSettings;
var
  mSettings: TAtlasPluginSettings;
  mJson: TJSONValue;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.VisibleRows := 17;
  mJson := TJSONObject.ParseJSONValue(TAtlasSettingsMemory.JsonOf(mSettings));
  try
    Assert.IsTrue(mJson is TJSONObject, 'JSON-Objekt');
    Assert.AreEqual(17, TJSONObject(mJson).GetValue<Integer>('VisibleRows'));
  finally
    mJson.Free;
  end;
end;

procedure TAtlasSettingsMemoryTests.NamesIgnoreCase;
var
  mMemory: TAtlasSettingsMemory;
begin
  mMemory := TAtlasSettingsMemory.Create;
  try
    mMemory.WriteString('Editor.Wert', 'a');
    mMemory.WriteString('editor.wert', 'b');
    mMemory.WriteInteger('EDITOR.WERT', 1);
    Assert.AreEqual(1, Integer(Length(mMemory.Names)));
    Assert.AreEqual('Editor.Wert', mMemory.Names[0]);
    mMemory.Remove('editor.WERT');
    Assert.AreEqual(0, Integer(Length(mMemory.Names)));
    mMemory.WriteString('editor.wert', 'c');
    Assert.AreEqual(1, Integer(Length(mMemory.Names)));
    Assert.AreEqual('editor.wert', mMemory.Names[0]);
  finally
    mMemory.Free;
  end;
end;

procedure TAtlasSettingsMemoryTests.ManyNamesStayLinear;
const
  cCount = 20000;
  cLimitMs = 1000;
var
  mMemory: TAtlasSettingsMemory;
  mWatch: TStopwatch;
  mIndex: Integer;
begin
  mMemory := TAtlasSettingsMemory.Create;
  try
    mWatch := TStopwatch.StartNew;
    for mIndex := 1 to cCount do
    begin
      mMemory.WriteInteger('bereich.einstellung' + IntToStr(mIndex), mIndex);
    end;
    mWatch.Stop;
    Assert.AreEqual(cCount, Integer(Length(mMemory.Names)));
    Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
  finally
    mMemory.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsMemoryTests);

end.
