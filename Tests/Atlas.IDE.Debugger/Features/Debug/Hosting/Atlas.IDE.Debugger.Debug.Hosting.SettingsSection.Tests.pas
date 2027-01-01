unit Atlas.IDE.Debugger.Debug.Hosting.SettingsSection.Tests;

// Abschnitt „Debuggen“ des Moduls Debugger (#1456): Die Optionsseite holt ihn vom Anbieter des Moduls; ohne das
// Modul fehlt der Reiter. Geprüft werden Laden und Speichern aller Werte über die Seite,
// die Arten als Haken und die einheitliche Form der Listen beim Speichern.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Debugger.Debug.Hosting.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TDebugSettingsSectionTests = class
  private
    FSection: TAtlasDebugSettingsSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eigener Reiter „Debuggen“ mit dem Modulschalter, beschriftet wie die Seite im Katalog.</summary>
    [Test]
    procedure OwnSheetWithModuleSwitch;
    [Test]
    procedure DebugRoundTrip;
    /// <summary>#854: Schalter und Aufrufe in Vorlagen.</summary>
    [Test]
    procedure DisplayRulesRoundTrip;
    /// <summary>#836: Schalter und Taste.</summary>
    [Test]
    procedure StepIntoTargetRoundTrip;
    /// <summary>#856: Schalter und ausgenommene Ereignisse; die Liste wird beim Speichern bereinigt.</summary>
    [Test]
    procedure BreakOnNextEventRoundTrip;
    /// <summary>#850: Schalter, Haken je Art und Muster.</summary>
    [Test]
    procedure StepFiltersRoundTrip;
    /// <summary>#835: Hauptschalter, Haken je Art, Namensfelder, Grenzen, Auswertung als Auswahl.</summary>
    [Test]
    procedure VisualizersRoundTrip;
  end;

implementation

uses
  System.Classes,
  Vcl.Menus,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Plugin.Settings.PageNames,
  Atlas.Text.StepFilter,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Debugger.Debug.Providers.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Internals.Settings,
  Atlas.IDE.Debugger.Shell.Settings;

{ TDebugSettingsSectionTests }

procedure TDebugSettingsSectionTests.Setup;
var
  mEventLog: IAtlasDebugEventLogLogic;
begin
  mEventLog := TAtlasDebugEventLogLogic.Create;
  FSection := TAtlasDebugSettingsSection.Create(mEventLog);
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.debugger', FSection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TDebugSettingsSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TDebugSettingsSectionTests.OwnSheetWithModuleSwitch;
var
  mPage: TAtlasSettingsPage;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    Assert.IsNotNull(CheckOf(mPage, 'DebugEnabled'), 'Modulschalter im Abschnitt');
    Assert.AreEqual(TAtlasSettingsPageNames.Caption('Debuggen', TAtlasStrings.Language = TAtlasLanguage.English),
      SheetOf(CheckOf(mPage, 'DebugHoverValues')).Caption);
    Assert.AreSame(SheetOf(CheckOf(mPage, 'DebugInlineValues')), SheetOf(CheckOf(mPage, 'DebugEnabled')));
  finally
    mPage.Free;
  end;
end;

/// <summary>Schalter des Abschnitts mit den Vorgaben.</summary>
procedure AssertDefaults(APage: TAtlasSettingsPage);
begin
  Assert.IsTrue(CheckOf(APage, 'DebugHoverValues').Checked, 'Werte im Hover standardmäßig an (#891)');
  Assert.IsTrue(CheckOf(APage, 'DebugExplainUnavailable').Checked, 'debug.explainUnavailable (#840)');
  Assert.IsTrue(CheckOf(APage, 'DebugCompletionInDialogs').Checked, 'debug.completionInDialogs (#538)');
  Assert.IsTrue(CheckOf(APage, 'DebugEvaluateWindow').Checked, 'debug.evaluateWindow (#784)');
  Assert.IsTrue(CheckOf(APage, 'DebugEvaluateReplaceCtrlF7').Checked, 'debug.evaluateWindow.replaceCtrlF7 (#784)');
  Assert.IsTrue(CheckOf(APage, 'DebugEvaluateQualifyWith').Checked, 'debug.evaluateWindow.qualifyWith (#3491)');
  Assert.IsTrue(CheckOf(APage, 'DebugEvaluateDataSetTable').Checked, 'debug.evaluateWindow.dataSetTable (#3024)');
  Assert.AreEqual('50', EditOf(APage, 'DebugEvaluateDataSetTablePageSize').Text, 'dataSetTable.pageSize (#3024)');
  Assert.AreEqual(1, ChoiceOf(APage, 'DebugEvaluateDataSetTableMoveCursor').Choice, 'dataSetTable.moveCursor (#3024)');
  Assert.IsTrue(CheckOf(APage, 'DebugExplainAccessViolation').Checked, 'debug.explainAccessViolation (#865)');
  Assert.IsFalse(CheckOf(APage, 'DebugExplainAccessViolationAllowCalls').Checked, 'allowCalls (#865)');
  Assert.AreEqual('64', EditOf(APage, 'DebugParallelStacksMaxThreads').Text, 'debug.parallelStacks.maxThreads (#837)');
  Assert.IsFalse(CheckOf(APage, 'DebugThreadFreeze').Checked, 'debug.threadFreeze (#852)');
  Assert.IsFalse(CheckOf(APage, 'DebugAsyncOrigin').Checked, 'debug.asyncOrigin (#859)');
  Assert.AreEqual('20', EditOf(APage, 'DebugAsyncOriginMaxPerSite').Text, 'debug.asyncOrigin.maxPerSite (#859)');
  Assert.IsTrue(CheckOf(APage, 'DebugThreadsInSource').Checked, 'debug.threadsInSource (#852)');
  Assert.IsTrue(CheckOf(APage, 'DebugParallelStacks').Checked, 'debug.parallelStacks (#837)');
  Assert.IsTrue(CheckOf(APage, 'DebugCallStackWindow').Checked, 'debug.callStackWindow (#843)');
  Assert.IsTrue(CheckOf(APage, 'DebugCallStackWindowEvaluateParams').Checked, 'debug.callStackWindow.evaluateParams');
  Assert.IsTrue(CheckOf(APage, 'DebugDeadlocks').Checked, 'debug.deadlocks (#587)');
  Assert.IsTrue(CheckOf(APage, 'DebugLeakReport').Checked, 'debug.leakReport (#1875)');
  Assert.IsTrue(CheckOf(APage, 'DebugLeakReportWindow').Checked, 'debug.leakReport.window (#1875)');
  Assert.IsTrue(CheckOf(APage, 'DebugModuleOfAddress').Checked, 'debug.moduleOfAddress (#1820)');
  Assert.IsTrue(CheckOf(APage, 'DebugExceptionHistory').Checked, 'debug.exceptionHistory (#517)');
  Assert.IsTrue(CheckOf(APage, 'DebugJustMyCode').Checked, 'debug.justMyCode (#578)');
  Assert.IsFalse(CheckOf(APage, 'DebugExceptionBanner').Checked, 'debug.exceptionBanner (#783)');
  Assert.IsTrue(CheckOf(APage, 'DebugExceptionBannerIgnoreAtLocation').Checked, 'ignoreAtLocation (#783)');
  Assert.IsTrue(CheckOf(APage, 'DebugInlineValues').Checked, 'debug.inlineValues (#508)');
  Assert.AreEqual('5', EditOf(APage, 'DebugInlineValuesPerLine').Text, 'debug.inlineValuesPerLine (#508)');
  Assert.IsTrue(CheckOf(APage, 'DebugMemoryTimeline').Checked, 'debug.memoryTimeline (#858)');
  Assert.AreEqual('1000', EditOf(APage, 'DebugMemoryTimelineIntervalMs').Text, 'intervalMs (#858)');
  Assert.IsFalse(CheckOf(APage, 'DebugProfiler').Checked, 'debug.profiler (#2057)');
  Assert.AreEqual('10', EditOf(APage, 'DebugProfilerIntervalMs').Text, 'debug.profiler.intervalMs (#2057)');
  Assert.IsFalse(CheckOf(APage, 'DebugMemoryTimelineObjectCount').Checked, 'objectCount (#858)');
  Assert.IsTrue(CheckOf(APage, 'DebugVariablesScopedWatches').Checked, 'debug.variablesWindow.scopedWatches (#2550)');
  Assert.IsTrue(CheckOf(APage, 'DebugParallelWatch').Checked, 'debug.parallelWatch (#866)');
  Assert.IsTrue(CheckOf(APage, 'DebugNote').Checked, 'debug.note (#582)');
  Assert.IsTrue(CheckOf(APage, 'DebugNoteSaveFile').Checked, 'debug.note.saveFile (#582)');
  Assert.IsTrue(CheckOf(APage, 'DebugObjectMarks').Checked, 'debug.objectMarks (#839)');
  Assert.AreEqual(1, ChoiceOf(APage, 'DebugCloseOpenedFiles').Choice, 'debug.closeOpenedFiles (#842)');
  Assert.IsFalse(CheckOf(APage, 'DebugPreviewTab').Checked, 'debug.previewTab (#842)');
  Assert.IsTrue(CheckOf(APage, 'DebugEventLogFindOutputSite').Checked, 'debug.eventLog.findOutputSite (#4002)');
  Assert.AreEqual('', EditOf(APage, 'DebugEventLogOutputRoutines').Text, 'debug.eventLog.outputRoutines (#4002)');
  Assert.IsTrue(CheckOf(APage, 'DebugLogpointsRecordValues').Checked, 'debug.logpoints.recordValues (#2552)');
  Assert.AreEqual('10000', EditOf(APage, 'DebugLogpointsRecordLimit').Text, 'debug.logpoints.recordLimit (#2552)');
end;

/// <summary>Alle Schalter des Abschnitts umstellen.</summary>
procedure EditPage(APage: TAtlasSettingsPage; ASection: TAtlasDebugSettingsSection);
begin
  CheckOf(APage, 'DebugHoverValues').Checked := False;
  CheckOf(APage, 'DebugExplainUnavailable').Checked := False;
  CheckOf(APage, 'DebugCompletionInDialogs').Checked := False;
  CheckOf(APage, 'DebugEvaluateWindow').Checked := False;
  CheckOf(APage, 'DebugEvaluateReplaceCtrlF7').Checked := False;
  CheckOf(APage, 'DebugEvaluateQualifyWith').Checked := False;
  CheckOf(APage, 'DebugEvaluateDataSetTable').Checked := False;
  EditOf(APage, 'DebugEvaluateDataSetTablePageSize').Text := '120';
  ChoiceOf(APage, 'DebugEvaluateDataSetTableMoveCursor').Choice := 0;
  CheckOf(APage, 'DebugExplainAccessViolation').Checked := False;
  CheckOf(APage, 'DebugExplainAccessViolationAllowCalls').Checked := True;
  CheckOf(APage, 'DebugModuleOfAddress').Checked := False;
  CheckOf(APage, 'DebugDeadlocks').Checked := False;
  CheckOf(APage, 'DebugLeakReportCompare').Checked := False;
  CheckOf(APage, 'DebugParallelStacks').Checked := False;
  CheckOf(APage, 'DebugCallStackWindow').Checked := False;
  CheckOf(APage, 'DebugCallStackWindowEvaluateParams').Checked := False;
  CheckOf(APage, 'DebugThreadsInSource').Checked := False;
  CheckOf(APage, 'DebugThreadFreeze').Checked := True;
  CheckOf(APage, 'DebugAsyncOrigin').Checked := True;
  EditOf(APage, 'DebugAsyncOriginMaxPerSite').Text := '7';
  EditOf(APage, 'DebugParallelStacksMaxThreads').Text := '32';
  CheckOf(APage, 'DebugExceptionHistory').Checked := False;
  CheckOf(APage, 'DebugJustMyCode').Checked := False;
  CheckOf(APage, 'DebugExceptionBanner').Checked := True;
  CheckOf(APage, 'DebugExceptionBannerIgnoreAtLocation').Checked := False;
  CheckOf(APage, 'DebugInlineValues').Checked := False;
  EditOf(APage, 'DebugInlineValuesPerLine').Text := '3';
  CheckOf(APage, 'DebugMemoryTimeline').Checked := False;
  EditOf(APage, 'DebugMemoryTimelineIntervalMs').Text := '2500';
  CheckOf(APage, 'DebugProfiler').Checked := True;
  EditOf(APage, 'DebugProfilerIntervalMs').Text := '25';
  CheckOf(APage, 'DebugMemoryTimelineObjectCount').Checked := True;
  CheckOf(APage, 'DebugVariablesScopedWatches').Checked := False;
  CheckOf(APage, 'DebugParallelWatch').Checked := False;
  CheckOf(APage, 'DebugNote').Checked := False;
  CheckOf(APage, 'DebugNoteSaveFile').Checked := False;
  CheckOf(APage, 'DebugObjectMarks').Checked := False;
  ChoiceOf(APage, 'DebugCloseOpenedFiles').Choice := 2;
  CheckOf(APage, 'DebugPreviewTab').Checked := True;
  EditOf(APage, 'DebugEventLogOutputRoutines').Text := 'TLogger.Warn';
  CheckOf(APage, 'DebugEventLogFindOutputSite').Checked := False;
  CheckOf(APage, 'DebugLogpointsRecordValues').Checked := False;
  EditOf(APage, 'DebugLogpointsRecordLimit').Text := '500';
  ASection.OwnCodeFoldersEdit.Text := 'C:\Komponenten\; ;c:\komponenten';
end;

/// <summary>Umgestellte Schalter gespeichert.</summary>
procedure AssertSaved(const ASaved: TAtlasPluginSettings);
begin
  Assert.IsFalse(ASaved.DebugHoverValues);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugExplainUnavailable);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugCompletionInDialogs);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugEvaluateWindow);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugEvaluateReplaceCtrlF7);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugEvaluateQualifyWith);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugEvaluateDataSetTable);
  Assert.AreEqual(120, TAtlasDebuggerSettings.From(ASaved).DebugEvaluateDataSetTablePageSize);
  Assert.AreEqual('never', TAtlasDebuggerSettings.From(ASaved).DebugEvaluateDataSetTableMoveCursor);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugExplainAccessViolation);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugExplainAccessViolationAllowCalls);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugModuleOfAddress);
  Assert.IsFalse(TAtlasDebuggerShellSettings.From(ASaved).DebugDeadlocks);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugLeakReportCompare);
  Assert.IsFalse(TAtlasDebuggerShellSettings.From(ASaved).DebugParallelStacks);
  Assert.IsFalse(TAtlasDebuggerShellSettings.From(ASaved).DebugCallStackWindow);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugCallStackWindowEvaluateParams);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugThreadsInSource);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugThreadFreeze);
  Assert.IsTrue(TAtlasDebuggerShellSettings.From(ASaved).DebugAsyncOrigin);
  Assert.AreEqual(7, TAtlasDebuggerSettings.From(ASaved).DebugAsyncOriginMaxPerSite);
  Assert.AreEqual(32, TAtlasDebuggerSettings.From(ASaved).DebugParallelStacksMaxThreads);

  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugExceptionHistory);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugJustMyCode);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugExceptionBanner);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugExceptionBannerIgnoreAtLocation);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugInlineValues);
  Assert.AreEqual(3, TAtlasDebuggerSettings.From(ASaved).DebugInlineValuesPerLine);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugMemoryTimeline);
  Assert.AreEqual(2500, TAtlasDebuggerSettings.From(ASaved).DebugMemoryTimelineIntervalMs);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugProfiler);
  Assert.AreEqual(25, TAtlasDebuggerSettings.From(ASaved).DebugProfilerIntervalMs);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugMemoryTimelineObjectCount);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugVariablesScopedWatches,
    'debug.variablesWindow.scopedWatches (#2550)');
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugParallelWatch, 'debug.parallelWatch (#866)');
  Assert.IsFalse(ASaved.DebugNote);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugNoteSaveFile);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugObjectMarks, 'debug.objectMarks (#839)');
  Assert.AreEqual('auto', TAtlasDebuggerSettings.From(ASaved).DebugCloseOpenedFiles);
  Assert.IsTrue(TAtlasDebuggerSettings.From(ASaved).DebugPreviewTab);
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugEventLogFindOutputSite,
    'debug.eventLog.findOutputSite (#4002)');
  Assert.AreEqual('TLogger.Warn', TAtlasDebuggerSettings.From(ASaved).DebugEventLogOutputRoutines,
    'debug.eventLog.outputRoutines (#4002)');
  Assert.IsFalse(TAtlasDebuggerSettings.From(ASaved).DebugLogpointsRecordValues);
  Assert.AreEqual(500, TAtlasDebuggerSettings.From(ASaved).DebugLogpointsRecordLimit);
  Assert.AreEqual('C:\Komponenten', TAtlasDebuggerSettings.From(ASaved).DebugOwnCodeFolders, 'bereinigt (#578)');
end;

procedure TDebugSettingsSectionTests.DebugRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    AssertDefaults(mPage);
    EditPage(mPage, FSection);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    AssertSaved(mSaved);
    PutSetting(mSaved, 'DebugExplainAccessViolationAllowCalls', False);
    PutSetting(mSaved, 'DebugExceptionBannerIgnoreAtLocation', True);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'DebugHoverValues').Checked);
    Assert.IsFalse(CheckOf(mPage, 'DebugExplainAccessViolationAllowCalls').Checked);
    Assert.IsTrue(CheckOf(mPage, 'DebugExceptionBannerIgnoreAtLocation').Checked);
    Assert.AreEqual('C:\Komponenten', FSection.OwnCodeFoldersEdit.Text);
  finally
    mPage.Free;
  end;
end;

procedure TDebugSettingsSectionTests.DisplayRulesRoundTrip;
var
  mDebugger: TAtlasDebuggerValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'DebugDisplayRules').Checked);
    Assert.IsFalse(CheckOf(mPage, 'DebugDisplayRulesAllowCalls').Checked);
    CheckOf(mPage, 'DebugDisplayRules').Checked := False;
    CheckOf(mPage, 'DebugDisplayRulesAllowCalls').Checked := True;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mDebugger := TAtlasDebuggerSettings.From(mSaved);
    Assert.IsFalse(mDebugger.DebugDisplayRules);
    Assert.IsTrue(mDebugger.DebugDisplayRulesAllowCalls);
  finally
    mPage.Free;
  end;
end;

procedure TDebugSettingsSectionTests.StepIntoTargetRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'DebugStepIntoTarget').Checked);
    Assert.AreEqual(ShortCutToText(TShortCut($C076)), EditOf(mPage, 'DebugStepIntoTargetKey').Text);
    CheckOf(mPage, 'DebugStepIntoTarget').Checked := False;
    EditOf(mPage, 'DebugStepIntoTargetKey').Text := ShortCutToText(TShortCut($6076));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.DebugStepIntoTarget);
    Assert.AreEqual($6076, mSaved.DebugStepIntoTargetKey);
  finally
    mPage.Free;
  end;
end;

procedure TDebugSettingsSectionTests.BreakOnNextEventRoundTrip;
var
  mDebugger: TAtlasDebuggerValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'DebugBreakOnNextEvent').Checked);
    Assert.AreEqual('OnPaint, OnMouseMove, OnUpdate', FSection.BreakOnNextEventExcludedEdit.Text);
    CheckOf(mPage, 'DebugBreakOnNextEvent').Checked := False;
    FSection.BreakOnNextEventExcludedEdit.Text := 'OnPaint;OnResize';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mDebugger := TAtlasDebuggerSettings.From(mSaved);
    Assert.IsFalse(mDebugger.DebugBreakOnNextEvent);
    Assert.AreEqual('OnPaint, OnResize', mDebugger.DebugBreakOnNextEventExcluded);
  finally
    mPage.Free;
  end;
end;

procedure TDebugSettingsSectionTests.StepFiltersRoundTrip;
var
  mDebugger: TAtlasDebuggerValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'DebugStepFilters').Checked);
    Assert.IsTrue(FSection.StepFilterKindCheck(TStepFilterKind.Getters).Checked);
    Assert.IsFalse(FSection.StepFilterKindCheck(TStepFilterKind.Setters).Checked);
    Assert.IsTrue(FSection.StepFilterKindCheck(TStepFilterKind.Trivial).Checked);
    Assert.AreEqual('', FSection.StepFilterPatternsEdit.Text);
    CheckOf(mPage, 'DebugStepFilters').Checked := False;
    FSection.StepFilterKindCheck(TStepFilterKind.Getters).Checked := False;
    FSection.StepFilterKindCheck(TStepFilterKind.EmptyConstructors).Checked := True;
    FSection.StepFilterPatternsEdit.Text := ' *.Log* ; ;TBasisForm.*';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mDebugger := TAtlasDebuggerSettings.From(mSaved);
    Assert.IsFalse(mDebugger.DebugStepFilters);
    Assert.AreEqual('trivial,emptyConstructors', mDebugger.DebugStepFilterKinds);
    Assert.AreEqual('*.Log*;TBasisForm.*', mDebugger.DebugStepFilterPatterns, 'bereinigt');
  finally
    mPage.Free;
  end;
end;

procedure TDebugSettingsSectionTests.VisualizersRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
  mKind: TAtlasVisualizerKind;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'DebugVisualizers').Checked);
    for mKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
    begin
      Assert.IsTrue(FSection.VisualizerKindCheck(mKind).Checked);
    end;
    Assert.AreEqual('Name,Caption,Text', FSection.VisualizerNameFieldsEdit.Text);
    Assert.AreEqual('120', EditOf(mPage, 'DebugVisualizerMaxLength').Text);
    Assert.AreEqual(Ord(TAtlasVisualizerEvaluation.Properties), ChoiceOf(mPage, 'DebugVisualizerEvaluation').Choice);
    CheckOf(mPage, 'DebugVisualizers').Checked := False;
    FSection.VisualizerKindCheck(TAtlasVisualizerKind.Json).Checked := False;
    FSection.VisualizerKindCheck(TAtlasVisualizerKind.Graphics).Checked := False;
    FSection.VisualizerNameFieldsEdit.Text := 'Bezeichnung, Name';
    EditOf(mPage, 'DebugVisualizerMaxLength').Text := '99999';
    ChoiceOf(mPage, 'DebugVisualizerEvaluation').Choice := Ord(TAtlasVisualizerEvaluation.Calls);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.DebugVisualizers);
    Assert.AreEqual('lists,dictionaries,dataSets,bytes,colors,guid,geometry', mSaved.DebugVisualizerTypes);
    Assert.AreEqual('Bezeichnung,Name', TAtlasVisualizerCoreSettings.From(mSaved).DebugVisualizerNameFields);
    Assert.AreEqual(TAtlasVisualizerSettings.cMaxMaxLength, mSaved.DebugVisualizerMaxLength);
    Assert.AreEqual('calls', TAtlasVisualizerCoreSettings.From(mSaved).DebugVisualizerEvaluation);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(FSection.VisualizerKindCheck(TAtlasVisualizerKind.Json).Checked);
    Assert.IsTrue(FSection.VisualizerKindCheck(TAtlasVisualizerKind.Lists).Checked);
    Assert.AreEqual(Ord(TAtlasVisualizerEvaluation.Calls), ChoiceOf(mPage, 'DebugVisualizerEvaluation').Choice);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDebugSettingsSectionTests);

end.
