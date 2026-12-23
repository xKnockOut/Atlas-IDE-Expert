unit Atlas.IDE.Base.Core.Diagnostics.SafeMode.Tests;

// Abgesicherter Start: Ablageordner und Verlassen im normalen Betrieb ohne Zugriff auf die Einstellungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TAtlasIdeSafeModeTests = class
  private
    FSource: TAtlasSettingsSource;
    FNoMarker: string;
    FFolder: string;
    /// <summary>Setzt die Umgebungsvariable ATLAS_NO_SESSION_MARKER auf AValue; '' nimmt sie weg.</summary>
    procedure PutNoMarker(const AValue: string);
  public
    /// <summary>Sitzungsbuch in einem eigenen Ordner; ein Absturz fragt nicht und startet normal.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Start liefert die Marken abgestürzter Sitzungen (daraus wird das Stabilitätsbuch) und schreibt die
    /// eigene mit der Version der IDE.</summary>
    [Test]
    procedure StartReturnsCrashedSessions;
    [Test]
    procedure StartWithoutCrashReturnsNothing;
    [Test]
    procedure DefaultFolderIsAtlasSession;
    [Test]
    procedure LeaveInNormalModeKeepsSettings;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.IDE.Base.Core.Diagnostics.SafeMode,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

const
  // Prozessnummer, die Windows nicht vergibt.
  cGoneProcess = 2000000000;

procedure TAtlasIdeSafeModeTests.Setup;
var
  mSettings: TAtlasPluginSettings;
begin
  FSource := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.SafeAskAfterCrash := False;
  mSettings.SafeAutoAfterRepeatedCrash := False;
  mSettings.SafeStartupKey := TAtlasSafeMode.KeyText(TAtlasStartupKey.None);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  // Eindeutig: Winapi.Windows kennt GetEnvironmentVariable auch.
  FNoMarker := System.SysUtils.GetEnvironmentVariable(TAtlasSafeMode.cNoMarkerEnvironmentName);
  PutNoMarker('');
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSafeModeStart' + IntToStr(Random(1000000)));
end;

procedure TAtlasIdeSafeModeTests.TearDown;
begin
  PutNoMarker(FNoMarker);
  FNoMarker := '';
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasIdeSafeModeTests.PutNoMarker(const AValue: string);
begin
  if AValue = '' then
  begin
    Winapi.Windows.SetEnvironmentVariable(TAtlasSafeMode.cNoMarkerEnvironmentName, nil);
  end
  else
  begin
    Winapi.Windows.SetEnvironmentVariable(TAtlasSafeMode.cNoMarkerEnvironmentName, PChar(AValue));
  end;
end;

procedure TAtlasIdeSafeModeTests.StartReturnsCrashedSessions;
var
  mCrashed: TArray<TAtlasSessionMarker>;
  mFileName: string;
  mMarker: TAtlasSessionMarker;
  mSafeMode: TAtlasIdeSafeMode;
begin
  mMarker := TAtlasSessionMarker.Create(cGoneProcess, '2.5.2', EncodeDate(2026, 12, 1));
  mMarker.Delphi := 'Delphi 12';
  TAtlasSessionFiles.WriteMarker(FFolder, mMarker);
  mFileName := TAtlasSessionFiles.MarkerFile(FFolder, GetCurrentProcessId);
  mSafeMode := TAtlasIdeSafeMode.Create(nil);
  try
    mCrashed := mSafeMode.Start(FFolder, nil);
    Assert.AreEqual(1, Integer(Length(mCrashed)));
    Assert.AreEqual<Cardinal>(cGoneProcess, mCrashed[0].ProcessId);
    Assert.AreEqual('Delphi 12', mCrashed[0].Delphi);
    Assert.IsTrue(mCrashed[0].SeenAt > mCrashed[0].StartedAt, 'letztes Lebenszeichen aus der Datei');
    Assert.IsTrue(TAtlasSessionMarker.FromJson(TFile.ReadAllText(mFileName, TEncoding.UTF8), mMarker), 'eigene Marke');
    Assert.AreNotEqual('', mMarker.Delphi, 'Version der IDE');
    mSafeMode.Stop;
    Assert.IsFalse(TFile.Exists(mFileName), 'sauberes Ende');
  finally
    mSafeMode.Free;
  end;
end;

procedure TAtlasIdeSafeModeTests.StartWithoutCrashReturnsNothing;
var
  mSafeMode: TAtlasIdeSafeMode;
begin
  mSafeMode := TAtlasIdeSafeMode.Create(nil);
  try
    Assert.AreEqual(0, Integer(Length(mSafeMode.Start(FFolder, nil))));
    mSafeMode.Stop;
  finally
    mSafeMode.Free;
  end;
end;

procedure TAtlasIdeSafeModeTests.DefaultFolderIsAtlasSession;
var
  mFolder: string;
begin
  mFolder := TAtlasIdeSafeMode.DefaultFolder;
  Assert.AreEqual('Session', TPath.GetFileName(mFolder));
  Assert.AreEqual('Atlas', TPath.GetFileName(TPath.GetDirectoryName(mFolder)));
end;

procedure TAtlasIdeSafeModeTests.LeaveInNormalModeKeepsSettings;
var
  mSafeMode: TAtlasIdeSafeMode;
  mSettings: TAtlasSafeModeSettings;
  mLeft: Boolean;
begin
  mLeft := False;
  mSettings := Default(TAtlasSafeModeSettings);
  mSettings.LeaveSafeSession :=
    procedure
    begin
      mLeft := True;
    end;
  mSafeMode := TAtlasIdeSafeMode.Create(nil);
  try
    mSafeMode.Settings := mSettings;
    Assert.IsTrue(mSafeMode.Level = TAtlasSafeLevel.Normal, 'ohne Start normaler Betrieb');
    mSafeMode.Leave;
    Assert.IsFalse(mLeft, 'im normalen Betrieb bleiben die Sitzungswerte');
  finally
    mSafeMode.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSafeModeTests);

end.
