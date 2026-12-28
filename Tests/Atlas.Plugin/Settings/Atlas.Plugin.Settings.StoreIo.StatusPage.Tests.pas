/// <summary>Tests für die Einstellung server.statusPort (#1902) im Plugin.</summary>
/// <remarks>Port der Statusseite: Vorgabe 0 (aus), steht in settings.json statt in der Registry, wird auf 0 bis 65535
/// begrenzt und erscheint nur auf dem Reiter „Robustheit“, nicht noch einmal unter den weiteren globalen
/// Einstellungen.</remarks>
unit Atlas.Plugin.Settings.StoreIo.StatusPage.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests für server.statusPort als Plugin-Einstellung.</summary>
  [TestFixture]
  TAtlasStatusPageSettingsTests = class
  public
    /// <summary>Ohne Eintrag ist die Seite aus.</summary>
    [Test]
    procedure DefaultIsOff;
    /// <summary>Der Port steht in settings.json, die übrigen Schlüssel von server bleiben.</summary>
    [Test]
    procedure PortGoesToGlobalFile;
    /// <summary>Werte außerhalb von 0 bis 65535 werden begrenzt.</summary>
    [Test]
    procedure PortIsClamped;
    /// <summary>Der Dialog der weiteren globalen Einstellungen zeigt den Port nicht zusätzlich.</summary>
    [Test]
    procedure PortIsManagedByThePage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.TestSupport;

{ TAtlasStatusPageSettingsTests }

procedure TAtlasStatusPageSettingsTests.DefaultIsOff;
var
  mStore: IAtlasSettingsStore;
  mSettings: TAtlasPluginSettings;
begin
  mStore := TMemoryStore.Create;
  mSettings := Default(TAtlasPluginSettings);
  mSettings.Load(mStore);
  Assert.AreEqual(0, mSettings.ServerStatusPort);
end;

procedure TAtlasStatusPageSettingsTests.PortGoesToGlobalFile;
var
  mRegistry, mKeep: IAtlasSettingsStore;
  mStore: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mRegistry := TMemoryStore.Create;
  mStore := TAtlasRoutedSettingsStore.Create(mRegistry, '{"server": {"crashCases": false}}');
  mKeep := mStore;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.ServerStatusPort := 18902;
  mSettings.Save(mStore);
  Assert.AreEqual(-1, mRegistry.ReadInteger('ServerStatusPort', -1), 'nicht in der Registry');
  Assert.Contains(mStore.Text, '"statusPort": 18902', mStore.Text);
  Assert.Contains(mStore.Text, '"crashCases": false', mStore.Text);
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.AreEqual(18902, mLoaded.ServerStatusPort);
end;

procedure TAtlasStatusPageSettingsTests.PortIsClamped;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.ServerStatusPort := -1;
  mSettings.Normalize;
  Assert.AreEqual(0, mSettings.ServerStatusPort);
  mSettings.ServerStatusPort := 70000;
  mSettings.Normalize;
  Assert.AreEqual(65535, mSettings.ServerStatusPort);
end;

procedure TAtlasStatusPageSettingsTests.PortIsManagedByThePage;
begin
  Assert.Contains(string.Join(',', TAtlasSettingsScopes.IdeManagedPaths) + ',', 'server.statusPort,');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStatusPageSettingsTests);

end.
