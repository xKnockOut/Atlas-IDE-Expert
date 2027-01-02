unit Atlas.IDE.Base.Core.Settings.Tests;

// Tests zu TAtlasIdeSettings (#227, #3093) mit einer Ablage im Speicher statt der Registry und einem eigenen Ordner
// für settings.json und die Einstellungsstände (APPDATA): gespeicherte Werte, Revision, Meldung nach einer Änderung,
// Sitzungswerte, Modulschalter und gemerkte Stände.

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
    FSettings: TAtlasIdeSettings;
    /// <summary>Einstellungen über derselben Ablage und Datei neu anlegen, wie nach einem Neustart der IDE.</summary>
    procedure Reopen;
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
    /// <summary>#4347: Die andere IDE speichert, während diese auf die Sperre wartet. Gelesen wird erst danach; die
    /// Meldung an Zuhörer kommt nach der Sperre.</summary>
    [Test]
    procedure UpdateReadsAndWritesUnderTheLock;
    [Test]
    procedure SessionDoesNotChangeStored;
    [Test]
    procedure UnknownModuleIsOn;
    /// <summary>Zwei Objekte teilen nur Ablage und Datei, nicht ihre Sitzungswerte.</summary>
    [Test]
    procedure InstancesDoNotShareTheirSession;
    /// <summary>OnChanged kommt nach Update und SetSession, mit schon neuen Werten.</summary>
    [Test]
    procedure ChangesAreReported;
    /// <summary>Restore holt den Stand vor der letzten Änderung zurück, auch nach einem Neustart.</summary>
    [Test]
    procedure RestoreBringsBackTheFormerValues;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Files.GlobalSettings,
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
  FStore := TAtlasMemorySettingsStore.Create;
  FSettings := TAtlasIdeSettings.Create(SameStore(FStore), nil);
end;

procedure TIdeSettingsTests.Reopen;
begin
  FreeAndNil(FSettings);
  FSettings := TAtlasIdeSettings.Create(SameStore(FStore), nil);
end;

procedure TIdeSettingsTests.TearDown;
begin
  FreeAndNil(FSettings);
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FStore := nil;
  FFolder := '';
  FAppData := '';
end;

procedure TIdeSettingsTests.UpdateKeepsStoredValues;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := FSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  FSettings.Update(mSettings);
  Assert.AreEqual(mSettings.TeamFile, FSettings.Stored.TeamFile);
  // Neu gelesen aus Ablage und settings.json: der Wert bleibt.
  Reopen;
  Assert.AreEqual(mSettings.TeamFile, FSettings.Stored.TeamFile, 'nach dem Neulesen');
  Assert.IsTrue(TFile.Exists(TAtlasGlobalSettingsFile.FileName), 'settings.json im umgelenkten Ordner');
  Assert.IsTrue(TAtlasGlobalSettingsFile.FileName.StartsWith(FFolder), TAtlasGlobalSettingsFile.FileName);
end;

procedure TIdeSettingsTests.UpdateRaisesRevision;
var
  mBefore: Cardinal;
  mSettings: TAtlasPluginSettings;
begin
  mBefore := FSettings.Revision;
  mSettings := FSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  FSettings.Update(mSettings);
  Assert.AreNotEqual<Cardinal>(mBefore, FSettings.Revision, 'Revision wächst mit jeder Änderung');
end;

procedure TIdeSettingsTests.UpdateKeepsWhatAnotherIdeSaved;
var
  mOwn, mForeign: TAtlasPluginSettings;
begin
  mOwn := FSettings.Stored;
  mForeign := mOwn;
  PutSetting(mForeign, 'WelcomePageWidgetsItems', '[{"id":"b","type":"note"}]');
  mForeign.Save(FStore);
  mOwn.TeamFile := not mOwn.TeamFile;
  FSettings.Update(mOwn);
  Assert.Contains(TextSetting(FSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"');
  Reopen;
  Assert.Contains(TextSetting(FSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"', 'nach dem Neulesen');
  Assert.AreEqual(mOwn.TeamFile, FSettings.Stored.TeamFile);
end;

procedure TIdeSettingsTests.UpdateReadsAndWritesUnderTheLock;
var
  mOwn, mForeign: TAtlasPluginSettings;
  mLocked, mReportedInside: Boolean;
  mRuns: Integer;
begin
  FreeAndNil(FSettings);
  mLocked := False;
  mReportedInside := False;
  mRuns := 0;
  mForeign := TAtlasPluginSettings.Defaults;
  PutSetting(mForeign, 'WelcomePageWidgetsItems', '[{"id":"b","type":"note"}]');
  FSettings := TAtlasIdeSettings.Create(SameStore(FStore),
    procedure(const AWork: TProc)
    begin
      mForeign.Save(FStore);
      mLocked := True;
      AWork();
      mLocked := False;
      Inc(mRuns);
    end);
  FSettings.OnChanged :=
    procedure
    begin
      mReportedInside := mReportedInside or mLocked;
    end;
  mOwn := FSettings.Stored;
  mOwn.TeamFile := not mOwn.TeamFile;
  FSettings.Update(mOwn);
  Assert.AreEqual(1, mRuns);
  Assert.IsFalse(mReportedInside, 'Meldung erst nach der Sperre');
  Assert.Contains(TextSetting(FSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"');
  Reopen;
  Assert.Contains(TextSetting(FSettings.Stored, 'WelcomePageWidgetsItems'), '"id":"b"', 'nach dem Neulesen');
  Assert.AreEqual(mOwn.TeamFile, FSettings.Stored.TeamFile);
end;

procedure TIdeSettingsTests.SessionDoesNotChangeStored;
var
  mSession: TAtlasToggleSession;
  mStored: Boolean;
begin
  mStored := FSettings.Stored.TeamFile;
  mSession := Default(TAtlasToggleSession);
  mSession.AllOff := True;
  FSettings.SetSession(mSession);
  Assert.IsTrue(FSettings.Session.AllOff);
  Assert.AreEqual(mStored, FSettings.Stored.TeamFile, 'Sitzungswerte landen nie in der Ablage');
  FSettings.SetSession(Default(TAtlasToggleSession));
  Assert.IsFalse(FSettings.Session.AllOff);
end;

procedure TIdeSettingsTests.UnknownModuleIsOn;
begin
  Assert.IsTrue(FSettings.ModuleOn('no-such-module'), 'Unbekannte Kennung gilt als an');
end;

procedure TIdeSettingsTests.InstancesDoNotShareTheirSession;
var
  mOther: TAtlasIdeSettings;
  mSession: TAtlasToggleSession;
begin
  mOther := TAtlasIdeSettings.Create(SameStore(FStore), nil);
  try
    mSession := Default(TAtlasToggleSession);
    mSession.AllOff := True;
    FSettings.SetSession(mSession);
    Assert.IsTrue(FSettings.Session.AllOff);
    Assert.IsFalse(mOther.Session.AllOff);
  finally
    mOther.Free;
  end;
end;

procedure TIdeSettingsTests.ChangesAreReported;
var
  mSettings: TAtlasPluginSettings;
  mCalls: Integer;
  mSeen: Boolean;
begin
  mCalls := 0;
  mSeen := False;
  mSettings := FSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  FSettings.OnChanged :=
    procedure
    begin
      Inc(mCalls);
      mSeen := FSettings.Stored.TeamFile;
    end;
  FSettings.Update(mSettings);
  Assert.AreEqual(1, mCalls, 'nach Update');
  Assert.AreEqual(mSettings.TeamFile, mSeen, 'der Empfänger liest schon den neuen Wert');
  FSettings.SetSession(Default(TAtlasToggleSession));
  Assert.AreEqual(2, mCalls, 'nach SetSession');
  FSettings.OnChanged := nil;
end;

procedure TIdeSettingsTests.RestoreBringsBackTheFormerValues;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := FSettings.Stored;
  mSettings.TeamFile := not mSettings.TeamFile;
  FSettings.Update(mSettings);
  Reopen;
  Assert.AreEqual(1, Integer(FSettings.History.Count), 'der alte Stand steht in settings-history.json');
  FSettings.Restore(0);
  Assert.AreEqual(not mSettings.TeamFile, FSettings.Stored.TeamFile);
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeSettingsTests);

end.
