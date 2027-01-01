unit Atlas.IDE.Tests.Testing.Hosting.SettingsSection.Tests;

// Abschnitte des Moduls Tests (#1456) auf den Seiten „Compiler“, „Debuggen“ und „Editor“: Laden und Speichern
// über die Seite und der Platz auf den Reitern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TTestsSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>DUnitX-Tests (#69), Code Lens an Testmethoden und Test im Debugger (#585).</summary>
    [Test]
    procedure TestsDefaults;
    [Test]
    procedure TestsRoundTrip;
    /// <summary>Ein Modul, drei Seiten: Debuggen entsteht für den Abschnitt, Compiler und Editor hat Base.</summary>
    [Test]
    procedure SectionsOnTheirSheets;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Tests.Testing.Hosting.SettingsSection,
  Atlas.IDE.Tests.Testing.Internals.Settings;

{ TTestsSettingsSectionTests }

procedure TTestsSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasTestsCompilerSection, TAtlasTestsDebugSection, TAtlasTestsEditorSection]);
end;

procedure TTestsSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TTestsSettingsSectionTests.TestsDefaults;
var
  mPage: TAtlasSettingsPage;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'TestsEnabled').Checked, 'Modulschalter');
    Assert.IsTrue(CheckOf(mPage, 'CodeLensTests').Checked, 'Code Lens standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'TestRun').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TestsBuildFirst').Checked);
    Assert.IsFalse(CheckOf(mPage, 'TestsAfterBuild').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TestDebug').Checked, 'Test debuggen standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'TestBreakAtStart').Checked, 'Haltepunkt am Anfang standardmäßig an');
    Assert.IsTrue(CheckOf(mPage, 'CodeLensCoveredBy').Checked, '„getestet von“ standardmäßig an (#1778)');
    Assert.IsFalse(CheckOf(mPage, 'TestsCoveredByPrivate').Checked, 'private Methoden standardmäßig aus (#1778)');
    Assert.IsTrue(CheckOf(mPage, 'CodeLensUntested').Checked, '„Methoden getestet“ standardmäßig an (#1783)');
    Assert.IsTrue(CheckOf(mPage, 'TestsFlaky').Checked, 'wackelnde Tests standardmäßig an (#1773)');
    Assert.AreEqual('10', EditOf(mPage, 'TestsFlakyRuns').Text, 'zehn Läufe je Test (#1773)');
    Assert.AreEqual('7', EditOf(mPage, 'TestsBenchmarkRuns').Text, 'sieben Läufe je Benchmark-Messung (#2622)');
  finally
    mPage.Free;
  end;
end;

procedure TTestsSettingsSectionTests.TestsRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    CheckOf(mPage, 'CodeLensTests').Checked := False;
    CheckOf(mPage, 'TestRun').Checked := False;
    CheckOf(mPage, 'TestsBuildFirst').Checked := False;
    CheckOf(mPage, 'TestsAfterBuild').Checked := True;
    CheckOf(mPage, 'TestDebug').Checked := False;
    CheckOf(mPage, 'TestBreakAtStart').Checked := False;
    EditOf(mPage, 'TestsAffectedDepth').Text := '4';
    CheckOf(mPage, 'CodeLensCoveredBy').Checked := False;
    CheckOf(mPage, 'TestsCoveredByPrivate').Checked := True;
    EditOf(mPage, 'TestsCoveredByDepth').Text := '2';
    CheckOf(mPage, 'CodeLensUntested').Checked := False;
    EditOf(mPage, 'TestsUntestedWarnPercent').Text := '80';
    CheckOf(mPage, 'TestsFlaky').Checked := False;
    EditOf(mPage, 'TestsFlakyRuns').Text := '20';
    EditOf(mPage, 'TestsBenchmarkRuns').Text := '9';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).CodeLensTests);
    Assert.IsFalse(mSaved.TestRun);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).TestsBuildFirst);
    Assert.IsTrue(TAtlasTestingSettings.From(mSaved).TestsAfterBuild);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).TestDebug);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).TestBreakAtStart);
    Assert.AreEqual(4, mSaved.TestsAffectedDepth);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).CodeLensCoveredBy);
    Assert.IsTrue(TAtlasTestingSettings.From(mSaved).TestsCoveredByPrivate);
    Assert.AreEqual(2, TAtlasTestingSettings.From(mSaved).TestsCoveredByDepth);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).CodeLensUntested);
    Assert.AreEqual(80, TAtlasTestingSettings.From(mSaved).TestsUntestedWarnPercent);
    Assert.IsFalse(TAtlasTestingSettings.From(mSaved).TestsFlaky, 'tests.flaky (#1773)');
    Assert.AreEqual(20, TAtlasTestingSettings.From(mSaved).TestsFlakyRuns, 'tests.flaky.runs (#1773)');
    Assert.AreEqual(9, TAtlasTestingSettings.From(mSaved).TestsBenchmarkRuns, 'tests.benchmark.runs (#2622)');
    PutSetting(mSaved, 'TestBreakAtStart', True);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'CodeLensTests').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TestsAfterBuild').Checked);
    Assert.IsFalse(CheckOf(mPage, 'TestDebug').Checked);
    Assert.IsTrue(CheckOf(mPage, 'TestBreakAtStart').Checked);
  finally
    mPage.Free;
  end;
end;

procedure TTestsSettingsSectionTests.SectionsOnTheirSheets;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    // Unterpunkte (x-node) der Bereiche von Base nehmen auch die Zeilen des Moduls auf.
    Assert.AreSame(mPage.NodeSheet('compiler.tests'), SheetOf(CheckOf(mPage, 'TestRun')), 'Compiler › Tests');
    Assert.AreSame(mPage.NodeSheet('editor.codeLens'), SheetOf(CheckOf(mPage, 'CodeLensTests')), 'Editor › Code Lens');
    Assert.AreSame(SheetOf(CheckOf(mPage, 'TestBreakAtStart')), SheetOf(CheckOf(mPage, 'TestDebug')));
    Assert.AreNotSame(SheetOf(CheckOf(mPage, 'TestsEnabled')), SheetOf(CheckOf(mPage, 'TestDebug')),
      'eigener Reiter');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestsSettingsSectionTests);

end.
