unit Atlas.IDE.Base.Core.Diagnostics.Timing.Tests;

// Diagnosemodus: Ablage der letzten Daten und Umschalten über die Shell.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  TAtlasIdeDiagnosticModeTests = class
  private
    FSource: TAtlasSettingsSource;
    FLocalAppData: string;
    FFolder: string;
    /// <summary>Schaltet den Diagnosemodus mit APluginTimings ein, lässt einen Eintrag messen und schaltet ihn wieder
    /// aus. Ergebnis: die letzten Diagnosedaten; '' ohne Datei.</summary>
    function LastDataAfterSession(APluginTimings: Boolean): string;
  public
    /// <summary>Leitet die letzten Diagnosedaten in einen eigenen Ordner um.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LastDataFileIsExportFile;
    [Test]
    procedure ToggleSwitchesQuickToggle;
    [Test]
    procedure ToggleWithoutShellDoesNothing;
    /// <summary>Endet der Modus vor dem Compile, zeigt danach niemand mehr das Fenster.</summary>
    [Test]
    procedure LateIdleCallAfterTheModeIsIgnored;
    /// <summary>Beim Ausschalten kommen die Messungen noch in die letzten Diagnosedaten.</summary>
    [Test]
    procedure SwitchingOffKeepsThePluginTimes;
    [Test]
    procedure ModuleTimesAloneAreSaved;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Plugin.Diagnostics.ModuleLoadReport,
  Atlas.Vcl.Diagnostics.PluginFrame,
  Atlas.IDE.Base.Core.Diagnostics.Timing,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

procedure TAtlasIdeDiagnosticModeTests.Setup;
begin
  FSource := TAtlasSettings.Source;
  FLocalAppData := TAppData.Local;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDiagnosticMode' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  Winapi.Windows.SetEnvironmentVariable('LOCALAPPDATA', PChar(FFolder));
end;

procedure TAtlasIdeDiagnosticModeTests.TearDown;
begin
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasPluginTimings.Shared.Reset;
  Winapi.Windows.SetEnvironmentVariable('LOCALAPPDATA', PChar(FLocalAppData));
  FLocalAppData := '';
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasIdeDiagnosticModeTests.LastDataAfterSession(APluginTimings: Boolean): string;
var
  mMode: TAtlasIdeDiagnosticMode;
  mRuns: Integer;
  mSettings: TAtlasPluginSettings;
begin
  mRuns := 0;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticMode := True;
  mSettings.DiagnosticPluginTimings := APluginTimings;
  mSettings.DiagnosticsMainThreadByModule := True;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  mMode := TAtlasIdeDiagnosticMode.Create(nil, Default(TAtlasDiagnosticModeHost));
  try
    TAtlasGuard.Run(TAtlasFeature.Minimap,
      procedure
      begin
        Inc(mRuns);
      end);
    mSettings.DiagnosticMode := False;
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    mMode.ApplySettings;
  finally
    mMode.Free;
  end;
  Assert.AreEqual(1, mRuns);
  Result := '';
  if TFile.Exists(TAtlasIdeDiagnosticMode.LastDataFile) then
  begin
    Result := TFile.ReadAllText(TAtlasIdeDiagnosticMode.LastDataFile, TEncoding.UTF8);
  end;
end;

procedure TAtlasIdeDiagnosticModeTests.SwitchingOffKeepsThePluginTimes;
var
  mHeading: string;
begin
  mHeading := TAtlasPluginReport.Build(Default(TAtlasPluginSnapshot)).Split([sLineBreak])[0];
  Assert.StartsWith('## ', mHeading);
  Assert.Contains(LastDataAfterSession(True), mHeading);
end;

procedure TAtlasIdeDiagnosticModeTests.ModuleTimesAloneAreSaved;
begin
  Assert.Contains(LastDataAfterSession(False), TAtlasModuleLoadReport.TotalCaption.Split(['%'])[0]);
end;

procedure TAtlasIdeDiagnosticModeTests.LastDataFileIsExportFile;
begin
  Assert.AreEqual(TAtlasDiagnosticExport.LastDataFile, TAtlasIdeDiagnosticMode.LastDataFile);
end;

procedure TAtlasIdeDiagnosticModeTests.ToggleSwitchesQuickToggle;
var
  mKey: string;
  mHost: TAtlasDiagnosticModeHost;
  mMode: TAtlasIdeDiagnosticMode;
begin
  mKey := '';
  mHost := Default(TAtlasDiagnosticModeHost);
  mHost.Switch :=
    procedure(AKey: string)
    begin
      mKey := AKey;
    end;
  mMode := TAtlasIdeDiagnosticMode.Create(nil, mHost);
  try
    mMode.Toggle;
  finally
    mMode.Free;
  end;
  Assert.AreEqual(TAtlasIdeDiagnosticMode.cToggleKey, mKey);
end;

procedure TAtlasIdeDiagnosticModeTests.ToggleWithoutShellDoesNothing;
var
  mMode: TAtlasIdeDiagnosticMode;
begin
  mMode := TAtlasIdeDiagnosticMode.Create(nil, Default(TAtlasDiagnosticModeHost));
  try
    mMode.Toggle;
    Assert.IsFalse(mMode.Active);
  finally
    mMode.Free;
  end;
end;

procedure TAtlasIdeDiagnosticModeTests.LateIdleCallAfterTheModeIsIgnored;
var
  mHost: TAtlasDiagnosticModeHost;
  mIdle: TProc;
  mSettings: TAtlasPluginSettings;
  mShown: Integer;
begin
  mShown := 0;
  mHost := Default(TAtlasDiagnosticModeHost);
  mHost.RunWhenIdle :=
    procedure(AProc: TProc)
    begin
      mIdle := AProc;
    end;
  mHost.Window.Show :=
    function: TAtlasDiagnosticsFrame
    begin
      Inc(mShown);
      Result := nil;
    end;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DiagnosticMode := True;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  TAtlasIdeDiagnosticMode.Create(nil, mHost).Free;
  Assert.IsTrue(Assigned(mIdle), 'wartet auf das Ende des Compiles');
  mIdle();
  Assert.AreEqual(0, mShown);
  mIdle := nil;
  mHost := Default(TAtlasDiagnosticModeHost);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeDiagnosticModeTests);

end.
