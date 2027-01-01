unit Atlas.IDE.Build.Settings.Hosting.SettingsSection.Tests;

// Abschnitt „Compiler“ des Moduls Build-Werkzeuge (#1456): Compiler-Schalter (#558), Startprofile (#575), Bauen
// beim Öffnen (#1293) und Projektaufgaben (#900); Laden und Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Build.Settings.Hosting.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TBuildSettingsSectionTests = class
  private
    FSection: TAtlasBuildSettingsSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwitchesAndStartProfilesRoundTrip;
    /// <summary>„Bauen beim Öffnen“ fasst build.onOpen und build.onOpenKind zusammen; „nicht bauen“ behält die
    /// Art.</summary>
    [Test]
    procedure OpenBuildRoundTrip;
    [Test]
    procedure TasksRoundTrip;
    /// <summary>build.matrix (#553): leer = alle Kombinationen, der Text wird getrimmt gespeichert.</summary>
    [Test]
    procedure MatrixRoundTrip;
    /// <summary>build.twin.* (#2303): Schalter, Skript und Ziele werden getrimmt gespeichert.</summary>
    [Test]
    procedure TwinRoundTrip;
    /// <summary>build.componentsCsvSeparator (#3886): Textfeld, leer als Vorgabe, gespeichert ohne Leerraum.</summary>
    [Test]
    procedure ComponentsCsvSeparatorRoundTrip;
  end;

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Settings,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Tasks.Internals.Settings;

{ TBuildSettingsSectionTests }

procedure TBuildSettingsSectionTests.Setup;
begin
  FSection := TAtlasBuildSettingsSection.Create;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.buildtools', FSection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TBuildSettingsSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TBuildSettingsSectionTests.SwitchesAndStartProfilesRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'BuildToolsEnabled').Checked, 'Modulschalter');
    Assert.IsTrue(CheckOf(mPage, 'BuildCompilerSwitches').Checked);
    Assert.IsTrue(CheckOf(mPage, 'DialogsProjectOptionsSearch').Checked, 'Optionssuche standardmäßig an (#792)');
    Assert.IsFalse(CheckOf(mPage, 'BuildSwitchesInStatusBar').Checked);
    Assert.IsTrue(CheckOf(mPage, 'BuildDimFollowUpErrors').Checked, 'Folgefehler abschwächen standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'BuildErrorInsightCheck').Checked, 'Error-Insight-Vergleich standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'BuildRuleGaps').Checked, 'Regellücken sammeln standardmäßig an (#3933)');
    Assert.IsTrue(CheckOf(mPage, 'BuildInternalErrorHelp').Checked, 'Hilfe bei internen Fehlern standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'BuildInterfaceChangeCost').Checked, 'Kosten einer Änderung standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'StartProfiles').Checked, 'Startprofile standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'StartProfilesStatusField').Checked, 'Statusfeld standardmäßig an');
    CheckOf(mPage, 'BuildCompilerSwitches').Checked := False;
    CheckOf(mPage, 'DialogsProjectOptionsSearch').Checked := False;
    CheckOf(mPage, 'BuildSwitchesInStatusBar').Checked := True;
    CheckOf(mPage, 'BuildDimFollowUpErrors').Checked := False;
    CheckOf(mPage, 'BuildErrorInsightCheck').Checked := False;
    CheckOf(mPage, 'BuildRuleGaps').Checked := False;
    CheckOf(mPage, 'BuildInternalErrorHelp').Checked := False;
    CheckOf(mPage, 'BuildInterfaceChangeCost').Checked := False;
    CheckOf(mPage, 'StartProfiles').Checked := False;
    CheckOf(mPage, 'StartProfilesStatusField').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasCompilerSwitchesSettings.From(mSaved).BuildCompilerSwitches);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).DialogsProjectOptionsSearch);
    Assert.IsTrue(TAtlasCompilerSwitchesSettings.From(mSaved).BuildSwitchesInStatusBar);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).BuildDimFollowUpErrors);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).BuildErrorInsightCheck);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).BuildRuleGaps);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).BuildInternalErrorHelp);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).BuildInterfaceChangeCost);
    Assert.IsFalse(mSaved.StartProfiles);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).StartProfilesStatusField);
    PutSetting(mSaved, 'StartProfilesStatusField', True);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'StartProfiles').Checked);
    Assert.IsTrue(CheckOf(mPage, 'StartProfilesStatusField').Checked);
  finally
    mPage.Free;
  end;
end;

procedure TBuildSettingsSectionTests.OpenBuildRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual(0, FSection.OpenBuildChoice.Choice, 'standardmäßig nicht bauen');
    Assert.AreEqual(0, ChoiceOf(mPage, 'BuildOnOpenScope').Choice, 'alle Projekte');
    Assert.AreEqual('3000', EditOf(mPage, 'BuildOnOpenDelayMs').Text);
    Assert.AreEqual('', FSection.OpenBuildExcludeEdit.Text);
    Assert.AreEqual('', EditOf(mPage, 'BuildOnOpenConfig').Text);
    Assert.AreEqual(0, ChoiceOf(mPage, 'BuildOnOpenPlatform').Choice, 'wie im Projekt');
    // Erzeugen, nur das aktive Projekt, 5 s, ein Package ausgeschlossen.
    FSection.OpenBuildChoice.Choice := 3;
    ChoiceOf(mPage, 'BuildOnOpenScope').Choice := 1;
    EditOf(mPage, 'BuildOnOpenDelayMs').Text := '5000';
    FSection.OpenBuildExcludeEdit.Text := 'Atlas.IDE.Expert.dproj';
    EditOf(mPage, 'BuildOnOpenConfig').Text := ' Debug ';
    ChoiceOf(mPage, 'BuildOnOpenPlatform').Choice := 2;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpen);
    Assert.AreEqual('build', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenKind);
    Assert.AreEqual('active', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenScope);
    Assert.AreEqual(5000, TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenDelayMs);
    Assert.AreEqual('Atlas.IDE.Expert', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenExclude);
    Assert.AreEqual('Debug', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenConfig);
    Assert.AreEqual('Win64', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenPlatform);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual('Debug', EditOf(mPage, 'BuildOnOpenConfig').Text);
    Assert.AreEqual(3, FSection.OpenBuildChoice.Choice);
    Assert.AreEqual(1, ChoiceOf(mPage, 'BuildOnOpenScope').Choice);
    // Syntaxprüfung; „nicht bauen“ schaltet ab und behält die Art.
    FSection.OpenBuildChoice.Choice := 1;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('check', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenKind);
    FSection.OpenBuildChoice.Choice := 0;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpen, 'abschaltbar');
    Assert.AreEqual('check', TAtlasBuildOnOpenSettings.From(mSaved).BuildOnOpenKind);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(0, FSection.OpenBuildChoice.Choice);
  finally
    mPage.Free;
  end;
end;

procedure TBuildSettingsSectionTests.TasksRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'TasksEnabled').Checked, 'standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'TasksProblemsFromOutput').Checked);
    Assert.AreEqual(0, ChoiceOf(mPage, 'TasksBeforeBuild').Choice, 'vor dem Build: aus');
    Assert.IsTrue(CheckOf(mPage, 'TasksSaveBeforeRun').Checked);
    Assert.IsFalse(CheckOf(mPage, 'TasksRunChecksParallel').Checked);
    Assert.IsFalse(CheckOf(mPage, 'TasksOnlyFindings').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TasksSuggestSetup').Checked, 'Einrichtung vorschlagen: standardmäßig an');
    Assert.IsFalse(CheckOf(mPage, 'TasksRunOnSave').Checked, 'Aufgaben nach dem Speichern: standardmäßig aus (F-13)');
    Assert.IsTrue(CheckOf(mPage, 'TasksStartProfiles').Checked, 'Aufgaben der Startprofile: standardmäßig an (#2300)');
    CheckOf(mPage, 'TasksEnabled').Checked := False;
    CheckOf(mPage, 'TasksProblemsFromOutput').Checked := False;
    ChoiceOf(mPage, 'TasksBeforeBuild').Choice := 2;
    CheckOf(mPage, 'TasksSaveBeforeRun').Checked := False;
    CheckOf(mPage, 'TasksRunChecksParallel').Checked := True;
    CheckOf(mPage, 'TasksOnlyFindings').Checked := True;
    CheckOf(mPage, 'TasksSuggestSetup').Checked := False;
    CheckOf(mPage, 'TasksRunOnSave').Checked := True;
    CheckOf(mPage, 'TasksStartProfiles').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.TasksEnabled, 'abschaltbar');
    Assert.IsFalse(TAtlasTasksSettings.From(mSaved).TasksProblemsFromOutput);
    Assert.AreEqual('block', TAtlasTasksSettings.From(mSaved).TasksBeforeBuild);
    Assert.IsFalse(TAtlasTasksSettings.From(mSaved).TasksSaveBeforeRun);
    Assert.IsTrue(TAtlasTasksSettings.From(mSaved).TasksRunChecksParallel);
    Assert.IsTrue(TAtlasTasksSettings.From(mSaved).TasksOnlyFindings);
    Assert.IsFalse(mSaved.TasksSuggestSetup);
    Assert.IsTrue(TAtlasBuildShellSettings.From(mSaved).TasksRunOnSave);
    Assert.IsFalse(TAtlasBuildShellSettings.From(mSaved).TasksStartProfiles);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(2, ChoiceOf(mPage, 'TasksBeforeBuild').Choice);
    Assert.IsFalse(CheckOf(mPage, 'TasksEnabled').Checked);
    ChoiceOf(mPage, 'TasksBeforeBuild').Choice := 1;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('warn', TAtlasTasksSettings.From(mSaved).TasksBeforeBuild);
  finally
    mPage.Free;
  end;
end;

procedure TBuildSettingsSectionTests.MatrixRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual('', EditOf(mPage, 'BuildMatrix').Text, 'standardmäßig alle Kombinationen');
    EditOf(mPage, 'BuildMatrix').Text := ' Debug|Win32, Release|Win64 ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('Debug|Win32, Release|Win64', TAtlasBuildShellSettings.From(mSaved).BuildMatrix);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual('Debug|Win32, Release|Win64', EditOf(mPage, 'BuildMatrix').Text);
  finally
    mPage.Free;
  end;
end;

procedure TBuildSettingsSectionTests.ComponentsCsvSeparatorRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual('', EditOf(mPage, 'BuildComponentsCsvSeparator').Text);
    EditOf(mPage, 'BuildComponentsCsvSeparator').Text := ' , ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(',', TAtlasBuildShellSettings.From(mSaved).BuildComponentsCsvSeparator);
  finally
    mPage.Free;
  end;
end;

procedure TBuildSettingsSectionTests.TwinRoundTrip;
var
  mBuild: TAtlasBuildShellValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'BuildTwinEnabled').Checked, 'standardmäßig an');
    Assert.AreEqual('', EditOf(mPage, 'BuildTwinTargets').Text);
    Assert.AreEqual(0, ChoiceOf(mPage, 'BuildTwinTrigger').Choice, 'standardmäßig nur auf Befehl');
    Assert.IsTrue(CheckOf(mPage, 'BuildTwinSnapshot').Checked, 'standardmäßig aus einer Kopie');
    CheckOf(mPage, 'BuildTwinEnabled').Checked := False;
    CheckOf(mPage, 'BuildTwinSnapshot').Checked := False;
    EditOf(mPage, 'BuildTwinScript').Text := ' C:\T\Build-Ide.ps1 ';
    EditOf(mPage, 'BuildTwinTargets').Text := ' Win64/Debug ';
    Assert.AreEqual('', EditOf(mPage, 'BuildTwinTests').Text, 'standardmäßig keine Tests');
    EditOf(mPage, 'BuildTwinTests').Text := ' *.Tests ';
    ChoiceOf(mPage, 'BuildTwinTrigger').Choice := 2;
    Assert.AreEqual(0, ChoiceOf(mPage, 'BuildTwinWay').Choice, 'standardmäßig der Compiler, sonst die zweite IDE');
    ChoiceOf(mPage, 'BuildTwinWay').Choice := 1;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mBuild := TAtlasBuildShellSettings.From(mSaved);
    Assert.IsFalse(mBuild.BuildTwinEnabled);
    Assert.AreEqual('C:\T\Build-Ide.ps1', mBuild.BuildTwinScript);
    Assert.AreEqual('Win64/Debug', mBuild.BuildTwinTargets);
    Assert.AreEqual('*.Tests', mBuild.BuildTwinTests);
    Assert.AreEqual('idle', mBuild.BuildTwinTrigger);
    Assert.AreEqual('compiler', mBuild.BuildTwinWay);
    Assert.IsFalse(mBuild.BuildTwinSnapshot);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TBuildSettingsSectionTests);

end.
