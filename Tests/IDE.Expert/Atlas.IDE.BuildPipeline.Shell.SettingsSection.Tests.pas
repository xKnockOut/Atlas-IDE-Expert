unit Atlas.IDE.BuildPipeline.Shell.SettingsSection.Tests;

// Abschnitte des Moduls Build-Pipeline (#1456): Compiler (#261, #529, #530) und Reiter „Release-Build“ (#533);
// Laden und Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.BuildPipeline.Shell.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TBuildPipelineSettingsSectionTests = class
  private
    FRelease: TAtlasBuildPipelineReleaseSection;
    FReleaseRef: IAtlasSettingsSection;
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Builds für Claude Code, 0 Hinweise, Zusammenfassung, build.gate samt Zeitlimit (untere Grenze) und
    /// Warnungen als Fehler in einheitlicher Form.</summary>
    [Test]
    procedure CompilerRoundTrip;
    /// <summary>Wächter, Konfigurationen und Prüfungen samt Sollwert; alle Prüfungen teilen build.releaseChecks.
    /// </summary>
    [Test]
    procedure ReleaseRoundTrip;
    /// <summary>Vorgaben der Seite des Wächters.</summary>
    procedure CheckReleaseDefaults(APage: TAtlasSettingsPage);
    /// <summary>Gespeicherte Werte nach den Änderungen von ReleaseRoundTrip.</summary>
    procedure CheckReleaseSaved(const ASaved: TAtlasPluginSettings);
    /// <summary>Seite nach dem Laden der gespeicherten Werte.</summary>
    procedure CheckReleaseReloaded(APage: TAtlasSettingsPage);
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport;

{ TBuildPipelineSettingsSectionTests }

procedure TBuildPipelineSettingsSectionTests.Setup;
begin
  FRelease := TAtlasBuildPipelineReleaseSection.Create;
  FReleaseRef := FRelease;
  FRegistrations := ProvideSections([TAtlasBuildPipelineCompilerSection]) + [ProvideSection(FReleaseRef)];
end;

procedure TBuildPipelineSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
  FRelease := nil;
  FReleaseRef := nil;
end;

procedure TBuildPipelineSettingsSectionTests.CompilerRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'BuildPipelineEnabled').Checked, 'Modulschalter');
    Assert.IsFalse(CheckOf(mPage, 'BuildZeroHints').Checked);
    Assert.IsTrue(CheckOf(mPage, 'BuildSummary').Checked);
    Assert.IsTrue(CheckOf(mPage, 'BuildSummaryCompare').Checked, 'Vergleich mit dem letzten Build');
    Assert.AreEqual('10', EditOf(mPage, 'BuildSummarySizePercent').Text);
    Assert.AreEqual('50', EditOf(mPage, 'BuildSummaryDurationPercent').Text);
    Assert.AreEqual(0, ChoiceOf(mPage, 'BuildGate').Choice, 'build.gate off');
    Assert.AreEqual('300', EditOf(mPage, 'BuildGateTimeoutMs').Text);
    Assert.AreEqual('', EditOf(mPage, 'BuildWarningsAsErrors').Text);
    Assert.AreEqual('', EditOf(mPage, 'BuildGateByBranch').Text, 'ohne Zuordnung gilt build.gate');
    Assert.IsTrue(CheckOf(mPage, 'BuildGateOverride').Checked, 'Übersteuern anbieten (#2639)');
    CheckOf(mPage, 'BuildZeroHints').Checked := True;
    CheckOf(mPage, 'BuildSummary').Checked := False;
    CheckOf(mPage, 'BuildSummaryCompare').Checked := False;
    EditOf(mPage, 'BuildSummarySizePercent').Text := '0';
    EditOf(mPage, 'BuildSummaryDurationPercent').Text := '75';
    ChoiceOf(mPage, 'BuildGate').Choice := 2;
    EditOf(mPage, 'BuildGateTimeoutMs').Text := '20';
    EditOf(mPage, 'BuildWarningsAsErrors').Text := 'w1035 h2164';
    EditOf(mPage, 'BuildGateByBranch').Text := 'main = BLOCK ; x=streng; claude/*=off';
    mSaved := TAtlasPluginSettings.Defaults;
    CheckOf(mPage, 'BuildGateOverride').Checked := False;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.BuildGateOverride);
    Assert.IsTrue(mSaved.BuildZeroHints);
    Assert.IsFalse(mSaved.BuildSummary);
    Assert.IsFalse(mSaved.BuildSummaryCompare);
    Assert.AreEqual(1, mSaved.BuildSummarySizePercent, 'auf die untere Grenze gehoben');
    Assert.AreEqual(75, mSaved.BuildSummaryDurationPercent);
    Assert.AreEqual('block', mSaved.BuildGate);
    Assert.AreEqual(50, mSaved.BuildGateTimeoutMs, 'auf die untere Grenze gehoben');
    Assert.AreEqual('W1035, H2164', mSaved.BuildWarningsAsErrors);
    Assert.AreEqual('main=block; claude/*=off', mSaved.BuildGateByBranch, 'ungültige Zeile entfällt');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(2, ChoiceOf(mPage, 'BuildGate').Choice);
    Assert.AreEqual('W1035, H2164', EditOf(mPage, 'BuildWarningsAsErrors').Text);
    Assert.AreEqual('main=block; claude/*=off', EditOf(mPage, 'BuildGateByBranch').Text);
  finally
    mPage.Free;
  end;
end;

procedure TBuildPipelineSettingsSectionTests.ReleaseRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    CheckReleaseDefaults(mPage);
    CheckOf(mPage, 'ReleaseGuard').Checked := False;
    FRelease.ConfigsEdit.Text := 'Release; Ship ,ship';
    FRelease.CheckBox(TAtlasReleaseCheck.OutputFolder).Checked := False;
    FRelease.CheckChoice(TAtlasReleaseCheck.Assertions).Choice := 0;
    FRelease.CheckChoice(TAtlasReleaseCheck.StackFrames).Choice := 2;
    FRelease.CheckChoice(TAtlasReleaseCheck.Optimization).Choice := 1;
    FRelease.CheckChoice(TAtlasReleaseCheck.RuntimePackages).Choice := 3;
    FRelease.CheckBox(TAtlasReleaseCheck.DebugUnits).Checked := False;
    FRelease.DebugUnitsEdit.Text := 'TestInsight.*; FastMM4Debug';
    FRelease.CheckBox(TAtlasReleaseCheck.DpiAware).Checked := False;
    FRelease.CheckChoice(TAtlasReleaseCheck.MapFile).Choice := 1;
    FRelease.VersionSourceEdit.Text := ' TAG ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    CheckReleaseSaved(mSaved);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(2, ChoiceOf(mPage, 'BuildGate').Choice);
    Assert.AreEqual('W1035, H2164', EditOf(mPage, 'BuildWarningsAsErrors').Text);
    Assert.AreEqual('main=block; claude/*=off', EditOf(mPage, 'BuildGateByBranch').Text);
  finally
    mPage.Free;
  end;
end;

procedure TBuildPipelineSettingsSectionTests.ReleaseRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    CheckReleaseDefaults(mPage);
    CheckOf(mPage, 'ReleaseGuard').Checked := False;
    FRelease.ConfigsEdit.Text := 'Release; Ship ,ship';
    FRelease.CheckBox(TAtlasReleaseCheck.OutputFolder).Checked := False;
    FRelease.CheckChoice(TAtlasReleaseCheck.Assertions).Choice := 0;
    FRelease.CheckChoice(TAtlasReleaseCheck.StackFrames).Choice := 2;
    FRelease.CheckChoice(TAtlasReleaseCheck.Optimization).Choice := 1;
    FRelease.CheckChoice(TAtlasReleaseCheck.RuntimePackages).Choice := 3;
    FRelease.CheckBox(TAtlasReleaseCheck.DebugUnits).Checked := False;
    FRelease.DebugUnitsEdit.Text := 'TestInsight.*; FastMM4Debug';
    FRelease.CheckBox(TAtlasReleaseCheck.DpiAware).Checked := False;
    FRelease.CheckChoice(TAtlasReleaseCheck.MapFile).Choice := 1;
    FRelease.VersionSourceEdit.Text := ' TAG ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.ReleaseGuard);
    Assert.AreEqual('Release, Ship', mSaved.ReleaseConfigs);
    mChecks := TAtlasReleaseChecks.Parse(mSaved.ReleaseChecks);
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.OutputFolder].Enabled);
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.Assertions].Enabled);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.StackFrames].Enabled);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.StackFrames].Expected);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.DebugDefine].Enabled);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.Optimization].Enabled);
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.Optimization].Expected, 'Soll aus');
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.RuntimePackages].FollowsDebug);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.RuntimePackages].Expected, 'Soll an');
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.DebugUnits].Enabled);
    Assert.AreEqual('TestInsight.*, FastMM4Debug', mSaved.ReleaseDebugUnits);
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.DpiAware].Enabled);
    Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.MapFile].Enabled);
    Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.MapFile].Expected, 'Publics genügen');
    Assert.AreEqual('tag', mSaved.ReleaseVersionSource);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    CheckReleaseReloaded(mPage);
  finally
    mPage.Free;
  end;
end;

procedure TBuildPipelineSettingsSectionTests.CheckReleaseDefaults(APage: TAtlasSettingsPage);
begin
  Assert.IsTrue(CheckOf(APage, 'ReleaseGuard').Checked, 'Wächter standardmäßig an');
  Assert.AreEqual('Release', FRelease.ConfigsEdit.Text);
  Assert.IsTrue(FRelease.CheckBox(TAtlasReleaseCheck.DebugDefine).Checked);
  Assert.IsNull(FRelease.CheckChoice(TAtlasReleaseCheck.DebugDefine));
  Assert.IsNull(FRelease.CheckBox(TAtlasReleaseCheck.RangeChecks));
  Assert.AreEqual(1, FRelease.CheckChoice(TAtlasReleaseCheck.RangeChecks).Choice, 'prüfen, Soll aus');
  // #2301: Optimierung prüft mit Soll an; Laufzeit-Packages haben eine Auswahl mehr („wie Debug“).
  Assert.AreEqual(2, FRelease.CheckChoice(TAtlasReleaseCheck.Optimization).Choice, 'prüfen, Soll an');
  Assert.AreEqual(1, FRelease.CheckChoice(TAtlasReleaseCheck.DebugDcus).Choice, 'prüfen, Soll aus');
  Assert.AreEqual(1, FRelease.CheckChoice(TAtlasReleaseCheck.RuntimePackages).Choice, 'prüfen, Soll wie Debug');
  Assert.IsTrue(FRelease.CheckBox(TAtlasReleaseCheck.DebugUnits).Checked);
  Assert.AreEqual('TestInsight.*', FRelease.DebugUnitsEdit.Text);
  // #2642: Versionsvergleich und DPI ohne Sollwert, Map-Datei mit Sollwert „detailliert“.
  Assert.IsTrue(FRelease.CheckBox(TAtlasReleaseCheck.VersionMatches).Checked);
  Assert.IsTrue(FRelease.CheckBox(TAtlasReleaseCheck.DpiAware).Checked);
  Assert.AreEqual(2, FRelease.CheckChoice(TAtlasReleaseCheck.MapFile).Choice, 'prüfen: detailliert');
  Assert.AreEqual('', FRelease.VersionSourceEdit.Text);
end;

procedure TBuildPipelineSettingsSectionTests.CheckReleaseSaved(const ASaved: TAtlasPluginSettings);
var
  mChecks: TAtlasReleaseChecks;
begin
end;

procedure TBuildPipelineSettingsSectionTests.CheckReleaseReloaded(APage: TAtlasSettingsPage);
begin
  Assert.IsFalse(CheckOf(APage, 'ReleaseGuard').Checked);
  Assert.AreEqual('Release, Ship', FRelease.ConfigsEdit.Text);
  Assert.AreEqual(0, FRelease.CheckChoice(TAtlasReleaseCheck.Assertions).Choice);
  Assert.AreEqual(2, FRelease.CheckChoice(TAtlasReleaseCheck.StackFrames).Choice);
  Assert.IsFalse(FRelease.CheckBox(TAtlasReleaseCheck.OutputFolder).Checked);
  Assert.AreEqual(1, FRelease.CheckChoice(TAtlasReleaseCheck.Optimization).Choice);
  Assert.AreEqual(3, FRelease.CheckChoice(TAtlasReleaseCheck.RuntimePackages).Choice);
  Assert.IsFalse(FRelease.CheckBox(TAtlasReleaseCheck.DebugUnits).Checked);
  Assert.AreEqual('TestInsight.*, FastMM4Debug', FRelease.DebugUnitsEdit.Text);
  Assert.IsFalse(FRelease.CheckBox(TAtlasReleaseCheck.DpiAware).Checked);
  Assert.AreEqual(1, FRelease.CheckChoice(TAtlasReleaseCheck.MapFile).Choice);
  Assert.AreEqual('tag', FRelease.VersionSourceEdit.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TBuildPipelineSettingsSectionTests);

end.
