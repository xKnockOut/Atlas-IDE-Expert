unit Atlas.IDE.Base.Core.Settings.Tests;

// Tests zu TAtlasIdeSettings (#227, #3093) mit einer Ablage im Speicher statt der Registry und einem eigenen Ordner
// für settings.json und die Einstellungsstände (APPDATA): gespeicherte Werte, Revision, Sitzungswerte, Modulschalter
// und Inhalt der globalen Datei.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Core.Settings;

type
  [TestFixture]
  TIdeSettingsTests = class
  private
    FFolder: string;
    FAppData: string;
    FStore: IAtlasSettingsStore;
    FFactory: TAtlasSettingsStoreFactory;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UpdateKeepsStoredValues;
    [Test]
    procedure UpdateRaisesRevision;
    /// <summary>Eine zweite IDE hat inzwischen gespeichert: Ihre Werte bleiben und gelten auch hier.</summary>
    [Test]
    procedure UpdateKeepsWhatAnotherIdeSaved;
    [Test]
    procedure SessionDoesNotChangeStored;
    [Test]
    procedure UnknownModuleIsOn;
    [Test]
    procedure GlobalTextRoundTrip;
    /// <summary>settings.json lässt sich nicht schreiben: SaveGlobalText sagt es dem Aufrufer.</summary>
    [Test]
    procedure SaveGlobalTextReportsFailure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.TestSupport;

/// <summary>Fabrik, die immer dieselbe Ablage liefert (wie die Registry).</summary>
function SameStore(const AStore: IAtlasSettingsStore): TAtlasSettingsStoreFactory;
begin
  Result :=
    function(AWrite: Boolean): IAtlasSettingsStore
    begin
      Result := AStore;
    end;
end;

{ TIdeSettingsTests }

procedure TIdeSettingsTests.Setup;
begin
  FAppData := GetEnvironmentVariable('APPDATA');
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIdeSettingsTests-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
  FFactory := TAtlasIdeSettings.StoreFactory;
  FStore := TAtlasMemorySettingsStore.Create;
  TAtlasIdeSettings.StoreFactory := SameStore(FStore);
  TAtlasIdeSettings.Release;
  TAtlasIdeSettings.Reload;
end;

procedure TIdeSettingsTests.TearDown;
begin
  TAtlasIdeSettings.SetSession(Default(TAtlasToggleSession));
  TAtlasIdeSettings.StoreFactory := FFactory;
  // Erst den Ordner zurücksetzen, dann neu lesen: sonst bleibt der Stand aus der Test-settings.json geladen.
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  TAtlasIdeSettings.Release;
  TAtlasIdeSettings.Reload;
  FFactory := nil;
  FStore := nil;
  FFolder := '';
  FAppData := '';
end;

procedure TIdeSettingsTests.UpdateKeepsStoredValues;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasIdeSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  TAtlasIdeSettings.Update(mSettings);
  Assert.AreEqual(mSettings.TeamFile, TAtlasIdeSettings.Stored.TeamFile);
  // Neu gelesen aus Ablage und settings.json: der Wert bleibt.
  TAtlasIdeSettings.Reload;
  Assert.AreEqual(mSettings.TeamFile, TAtlasIdeSettings.Stored.TeamFile, 'nach dem Neulesen');
  Assert.IsTrue(TFile.Exists(TAtlasIdeSettings.GlobalFile), 'settings.json im umgelenkten Ordner');
  Assert.IsTrue(TAtlasIdeSettings.GlobalFile.StartsWith(FFolder), TAtlasIdeSettings.GlobalFile);
end;

procedure TIdeSettingsTests.UpdateRaisesRevision;
var
  mBefore: Cardinal;
  mSettings: TAtlasPluginSettings;
begin
  mBefore := TAtlasIdeSettings.Revision;
  mSettings := TAtlasIdeSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  TAtlasIdeSettings.Update(mSettings);
  Assert.IsTrue(TAtlasIdeSettings.Revision <> mBefore, 'Revision wächst mit jeder Änderung');
end;

procedure TIdeSettingsTests.UpdateKeepsWhatAnotherIdeSaved;
var
  mOwn, mForeign: TAtlasPluginSettings;
begin
  mOwn := TAtlasIdeSettings.Stored;
  mForeign := mOwn;
  PutSetting(mForeign, 'WelcomePageWidgetsItems', '[{"id":"b","type":"note"}]');
  mForeign.Save(FStore);
  mOwn.TeamFile := not mOwn.TeamFile;
  TAtlasIdeSettings.Update(mOwn);
  Assert.Contains(TextSetting(TAtlasIdeSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"');
  TAtlasIdeSettings.Reload;
  Assert.Contains(TextSetting(TAtlasIdeSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"', 'nach dem Neulesen');
  Assert.AreEqual(mOwn.TeamFile, TAtlasIdeSettings.Stored.TeamFile);
end;

procedure TIdeSettingsTests.SessionDoesNotChangeStored;
var
  mSession: TAtlasToggleSession;
  mStored: Boolean;
begin
  mStored := TAtlasIdeSettings.Stored.TeamFile;
  mSession := Default(TAtlasToggleSession);
  mSession.AllOff := True;
  TAtlasIdeSettings.SetSession(mSession);
  Assert.IsTrue(TAtlasIdeSettings.Session.AllOff);
  Assert.AreEqual(mStored, TAtlasIdeSettings.Stored.TeamFile, 'Sitzungswerte landen nie in der Ablage');
  TAtlasIdeSettings.SetSession(Default(TAtlasToggleSession));
  Assert.IsFalse(TAtlasIdeSettings.Session.AllOff);
end;

procedure TIdeSettingsTests.UnknownModuleIsOn;
begin
  Assert.IsTrue(TAtlasIdeSettings.ModuleOn('no-such-module'), 'Unbekannte Kennung gilt als an');
end;

procedure TIdeSettingsTests.GlobalTextRoundTrip;
const
  cText = '{"settings": {"probe": true}}';
begin
  Assert.AreEqual('', TAtlasIdeSettings.GlobalText, 'ohne Datei leer');
  Assert.IsTrue(TAtlasIdeSettings.SaveGlobalText(cText));
  Assert.Contains(TAtlasIdeSettings.GlobalText, '"probe"');
end;

procedure TIdeSettingsTests.SaveGlobalTextReportsFailure;
begin
  // Ein Ordner gleichen Namens: keine Datei zum Lesen da, das Schreiben scheitert.
  ForceDirectories(TAtlasIdeSettings.GlobalFile);
  Assert.IsFalse(TAtlasIdeSettings.SaveGlobalText('{"settings": {"probe": true}}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeSettingsTests);

end.
