unit Atlas.Plugin.Settings.StoreIo.PluginTimings.Tests;

// Einstellungen des Diagnose-Fensters für die Zeiten des Plugins:
// diagnosticMode.pluginTimings (Vorgabe an) und diagnosticMode.slowThresholdMs
// (Vorgabe 16, 1 bis 1000), dazu das Stabilitätsbuch (#4016): diagnostics.stabilityLog (Vorgabe an) und
// diagnostics.stabilityDays (Vorgabe 90, 1 bis 365), mit Speichern und Laden. Eigene Testunit, weil
// TAtlasPluginSettingsTests die Grenze der Klassengröße schon überschreitet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPluginTimingsSettingsTests = class
  public
    [Test]
    procedure DefaultsOnAnd16;
    [Test]
    procedure SaveAndLoad;
    [Test]
    procedure ThresholdIsClamped;
    [Test]
    procedure StabilityLogDefaultsOnAnd90Days;
    [Test]
    procedure StabilityLogSavesAndLoads;
    [Test]
    procedure StabilityDaysAreClamped;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.TestSupport;

{ TAtlasPluginTimingsSettingsTests }

procedure TAtlasPluginTimingsSettingsTests.DefaultsOnAnd16;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Default(TAtlasPluginSettings);
  mSettings.Load(TMemoryStore.Create);
  Assert.IsTrue(mSettings.DiagnosticPluginTimings);
  Assert.AreEqual(16, mSettings.DiagnosticSlowMs);
end;

procedure TAtlasPluginTimingsSettingsTests.SaveAndLoad;
var
  mStore: IAtlasSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticPluginTimings := False;
  mSettings.DiagnosticSlowMs := 40;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.DiagnosticPluginTimings);
  Assert.AreEqual(40, mLoaded.DiagnosticSlowMs);
end;

procedure TAtlasPluginTimingsSettingsTests.ThresholdIsClamped;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticSlowMs := 0;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinSlowThreshold, mSettings.DiagnosticSlowMs);
  mSettings.DiagnosticSlowMs := 5000;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxSlowThreshold, mSettings.DiagnosticSlowMs);
end;

procedure TAtlasPluginTimingsSettingsTests.StabilityLogDefaultsOnAnd90Days;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := Default(TAtlasPluginSettings);
  mSettings.Load(TMemoryStore.Create);
  Assert.IsTrue(mSettings.DiagnosticsStabilityLog);
  Assert.AreEqual(90, mSettings.DiagnosticsStabilityDays);
end;

procedure TAtlasPluginTimingsSettingsTests.StabilityLogSavesAndLoads;
var
  mStore: IAtlasSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticsStabilityLog := False;
  mSettings.DiagnosticsStabilityDays := 30;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.DiagnosticsStabilityLog);
  Assert.AreEqual(30, mLoaded.DiagnosticsStabilityDays);
end;

procedure TAtlasPluginTimingsSettingsTests.StabilityDaysAreClamped;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticsStabilityDays := 0;
  mSettings.Normalize;
  Assert.AreEqual(1, mSettings.DiagnosticsStabilityDays);
  mSettings.DiagnosticsStabilityDays := 5000;
  mSettings.Normalize;
  Assert.AreEqual(365, mSettings.DiagnosticsStabilityDays);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPluginTimingsSettingsTests);

end.
