/// <summary>Abschnitte des Moduls Tests im Optionsdialog (#1456) auf den Seiten „Compiler“, „Debuggen“ und
/// „Editor“.</summary>
/// <remarks>Je Seite eine Klasse, weil die Einstellungen des Moduls auf drei Seiten stehen.
/// - „Compiler“: Modulschalter, DUnitX-Tests ausführen (#69), betroffene Tests (#1353) und betroffene Tests beim
///   Speichern (#1775),
///   Fenster „Atlas-Tests“ (#1776) mit Testlisten (#2167), Vorgabe für „N-mal ausführen“ (#1782), Läufe je
///   Benchmark-Messung (#2622), Mutationslauf (#1460).
/// - „Debuggen“: einzelnen Test im Debugger starten (#585).
/// - „Editor“: Code Lens an Testmethoden, veraltete Ergebnisse (#1770), Marke „getestet von“ (#1778) und
///   Testabdeckung in der Rinne (#275).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  TAtlasTestsCompilerSection = class(TAtlasOptionsSection)
  private
    /// <summary>Zeilen zum Mutationslauf (#1460).</summary>
    procedure AddMutationRows;
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

  TAtlasTestsDebugSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

  TAtlasTestsEditorSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Hosting.SettingsTexts;

{ TAtlasTestsCompilerSection }

procedure TAtlasTestsCompilerSection.BuildRows;
begin
  ModuleSwitch('tests.enabled');
  Switch('tests.run', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestRun));
  Switch('tests.buildFirst', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBuildFirst));
  Switch('tests.afterBuild', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsAfterBuild));
  Switch('tests.affected', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsAffected));
  Number('tests.affectedDepth', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsAffectedDepth));
  Switch('tests.affectedBeforeCommit',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsAffectedBeforeCommit));
  Switch('tests.onSave', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsOnSave));
  Number('tests.onSave.max', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsOnSaveMax));
  Switch('tests.failureAtAssert',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFailureAtAssert));
  Switch('tests.failureInline', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFailureInline));
  Number('tests.testTimeoutSec', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsTestTimeout));
  Switch('tests.leaks', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsLeaks));
  Switch('tests.compare', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsCompare));
  Switch('tests.compare.format', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsCompareFormat));
  Switch('tests.approvalFiles', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsApprovalFiles));
  Switch('tests.showDuration', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsShowDuration));
  Number('tests.slowMs', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsSlowMs));
  Switch('tests.window', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsWindow));
  Switch('tests.window.openOnFailure',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsWindowOnFailure));
  Switch('tests.failedFirst', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFailedFirst));
  Switch('tests.flaky', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFlaky));
  Number('tests.flaky.runs', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFlakyRuns));
  Switch('tests.runChanges', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsRunChanges));
  Switch('tests.groupByCause', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsGroupByCause));
  Switch('tests.slowdown', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsSlowdown));
  Number('tests.slowdown.factor', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsSlowdownFactor));
  Number('tests.slowdown.minMs', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsSlowdownMinMs));
  Switch('tests.bisect', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBisect));
  Number('tests.bisect.repeats', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBisectRepeats));
  // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen.
  Switch('tests.breakingCommit', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsBreakingCommit));
  Switch('tests.breakingChange', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsBreakingChange));
  // Testlisten im Fenster „Atlas-Tests“ (#2167).
  Switch('tests.lists', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsLists));
  Key('tests.lists.runKey', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsListsRunKey));
  Switch('tests.log', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsLog));
  Number('tests.log.maxLines', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsLogMaxLines));
  Switch('tests.lastRun', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsLastRun));
  Switch('tests.testCaseTable', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsCaseTable));
  Switch('tests.boundaryCases', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBoundaryCases));
  Number('tests.boundaryCases.maxCases',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBoundaryMax));
  Switch('tests.leakSetup', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsLeakSetup));
  Number('tests.profile.wideUnits',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestProfileWideUnits));
  Number('tests.repeat.count', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsRepeatCount));
  Number('tests.benchmark.runs', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsBenchmarkRuns));
  AddMutationRows;
end;

procedure TAtlasTestsCompilerSection.AddMutationRows;
begin
  Switch('tests.mutation', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsMutation));
  Switch('tests.mutation.marks', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsMutationMarks));
  Switch('tests.mutation.suggest', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsMutantSuggest));
  Number('tests.mutation.timeoutSec',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsMutationTimeout));
  Line('tests.mutation.operators',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsMutationOperators));
  // Tests je Mutant (#2399); Reihenfolge wie die Werte (reaching, all).
  Choice('tests.mutation.tests', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsMutationTests),
    [TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsMutationTestsReaching),
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsMutationTestsAll)], ['reaching', 'all']);
end;

function TAtlasTestsCompilerSection.AreaId: string;
begin
  Result := 'Compiler';
end;

{ TAtlasTestsDebugSection }

procedure TAtlasTestsDebugSection.BuildRows;
begin
  Switch('tests.debug', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestDebug));
  Switch('debug.testBreakAtStart', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestBreakAtStart));
  Switch('tests.fromDebugStop', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFromDebugStop));
  Switch('tests.fromDebugStop.fields',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFromDebugStopFields));
  Switch('tests.fromDebugStop.properties',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFromDebugStopProperties));
  Number('tests.fromDebugStop.maxArray',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsFromDebugStopMaxArray));
end;

function TAtlasTestsDebugSection.AreaId: string;
begin
  Result := 'Debuggen';
end;

{ TAtlasTestsEditorSection }

procedure TAtlasTestsEditorSection.BuildRows;
begin
  Switch('codeLens.tests', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsCodeLensTests));
  Switch('tests.stale', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsStale));
  Switch('tests.stale.units', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsStaleUnits));
  Switch('codeLens.coveredBy', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsCodeLensCoveredBy));
  Number('tests.coveredBy.depth', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsCoveredByDepth));
  Switch('tests.coveredBy.private',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsCoveredByPrivate));
  Switch('codeLens.untested', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsCodeLensUntested));
  Number('tests.untested.warnPercent',
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestsUntestedWarnPercent));
  Switch('tests.coverage', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsTestCoverage));
  Switch('tests.coverage.branches', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsBranches));
  // Basis für „Geänderter Code ohne Test“ (#2405); Reihenfolge wie die Werte (branch, uncommitted, days).
  Choice('problems.newCode.base', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsNewCodeBase),
    [TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsNewCodeBaseBranch),
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsNewCodeBaseUncommitted),
    TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsNewCodeBaseDays)],
    ['branch', 'uncommitted', 'days']);
  Number('problems.newCode.days', TAtlasTestsSettingsTexts.Text(TAtlasTestsSettingsTextId.SettingsNewCodeDays));
end;

function TAtlasTestsEditorSection.AreaId: string;
begin
  Result := 'Editor';
end;

end.
