/// <summary>Abschnitte des Moduls Tests im Optionsdialog auf den Seiten „Compiler“, „Debuggen“ und „Editor“.</summary>
/// <remarks>
/// Abschnitte des Moduls Tests im Optionsdialog (#1456) auf den Seiten „Compiler“, „Debuggen“
/// und „Editor“: je Seite eine Klasse, weil die Einstellungen des Moduls auf drei Seiten stehen.
/// - „Compiler“: Modulschalter, DUnitX-Tests ausführen (#69), betroffene Tests (#1353) und betroffene Tests beim
///   Speichern (#1775),
///   Fenster „Atlas-Tests“ (#1776) mit Testlisten (#2167), Vorgabe für „N-mal ausführen“ (#1782), Läufe je
///   Benchmark-Messung (#2622), Mutationslauf (#1460).
/// - „Debuggen“: einzelnen Test im Debugger starten (#585).
/// - „Editor“: Code Lens an Testmethoden, veraltete Ergebnisse (#1770), Marke „getestet von“ (#1778) und
///   Testabdeckung in der Rinne (#275).</remarks>
unit Atlas.IDE.Tests.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasTestsCompilerSection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

  TAtlasTestsDebugSection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

  TAtlasTestsEditorSection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

const
  cTestsSettingsOwner = 'atlas.tests';

implementation

uses
  Atlas.IDE.Tests.Testing.BreakingTexts,
  Atlas.IDE.Tests.Testing.PatchTexts,
  Atlas.IDE.Tests.Testing.BranchTexts,
  Atlas.IDE.Tests.Testing.TestProfileTexts,
  Atlas.IDE.Tests.Testing.MutationReachTexts,
  Atlas.IDE.Tests.Testing.MutantSuggestTexts,
  Atlas.IDE.Tests.Shell.Texts;

{ TAtlasTestsCompilerSection }

procedure TAtlasTestsCompilerSection.BuildRows;
begin
  ModuleSwitch('tests.enabled');
  Switch('tests.run', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestRun));
  Switch('tests.buildFirst', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBuildFirst));
  Switch('tests.afterBuild', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsAfterBuild));
  Switch('tests.affected', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsAffected));
  Number('tests.affectedDepth', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsAffectedDepth));
  Switch('tests.affectedBeforeCommit',
    TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsAffectedBeforeCommit));
  Switch('tests.onSave', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsOnSave));
  Number('tests.onSave.max', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsOnSaveMax));
  Switch('tests.failureAtAssert', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFailureAtAssert));
  Switch('tests.failureInline', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFailureInline));
  Number('tests.testTimeoutSec', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsTestTimeout));
  Switch('tests.leaks', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsLeaks));
  Switch('tests.compare', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsCompare));
  Switch('tests.compare.format', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsCompareFormat));
  Switch('tests.approvalFiles', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsApprovalFiles));
  Switch('tests.showDuration', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsShowDuration));
  Number('tests.slowMs', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsSlowMs));
  Switch('tests.window', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsWindow));
  Switch('tests.window.openOnFailure', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsWindowOnFailure));
  Switch('tests.failedFirst', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFailedFirst));
  Switch('tests.flaky', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFlaky));
  Number('tests.flaky.runs', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFlakyRuns));
  Switch('tests.runChanges', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsRunChanges));
  Switch('tests.groupByCause', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsGroupByCause));
  Switch('tests.slowdown', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsSlowdown));
  Number('tests.slowdown.factor', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsSlowdownFactor));
  Number('tests.slowdown.minMs', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsSlowdownMinMs));
  Switch('tests.bisect', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBisect));
  Number('tests.bisect.repeats', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBisectRepeats));
  // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen.
  Switch('tests.breakingCommit', TAtlasBreakingStrings.Text(TAtlasBreakingTextId.SettingCommit));
  Switch('tests.breakingChange', TAtlasBreakingStrings.Text(TAtlasBreakingTextId.SettingChange));
  // Testlisten im Fenster „Atlas-Tests“ (#2167).
  Switch('tests.lists', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsLists));
  Key('tests.lists.runKey', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsListsRunKey));
  Switch('tests.log', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsLog));
  Number('tests.log.maxLines', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsLogMaxLines));
  Switch('tests.lastRun', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsLastRun));
  Switch('tests.testCaseTable', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsCaseTable));
  Switch('tests.boundaryCases', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBoundaryCases));
  Number('tests.boundaryCases.maxCases', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBoundaryMax));
  Switch('tests.leakSetup', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsLeakSetup));
  Number('tests.profile.wideUnits', TAtlasTestProfileStrings.Text(TAtlasTestProfileTextId.SettingsWideUnits));
  Number('tests.repeat.count', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsRepeatCount));
  Number('tests.benchmark.runs', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsBenchmarkRuns));
  Switch('tests.mutation', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsMutation));
  Switch('tests.mutation.marks', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsMutationMarks));
  Switch('tests.mutation.suggest', TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.SettingSuggest));
  Number('tests.mutation.timeoutSec', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsMutationTimeout));
  Line('tests.mutation.operators', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsMutationOperators));
  // Tests je Mutant (#2399); Reihenfolge wie die Werte (reaching, all).
  Choice('tests.mutation.tests', TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.SettingTests),
    [TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.SettingReaching),
    TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.SettingAll)], ['reaching', 'all']);
end;

function TAtlasTestsCompilerSection.OwnerId: string;
begin
  Result := cTestsSettingsOwner;
end;

function TAtlasTestsCompilerSection.AreaId: string;
begin
  Result := 'Compiler';
end;

{ TAtlasTestsDebugSection }

procedure TAtlasTestsDebugSection.BuildRows;
begin
  Switch('tests.debug', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestDebug));
  Switch('debug.testBreakAtStart', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestBreakAtStart));
  Switch('tests.fromDebugStop', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFromDebugStop));
  Switch('tests.fromDebugStop.fields',
    TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFromDebugStopFields));
  Switch('tests.fromDebugStop.properties',
    TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFromDebugStopProperties));
  Number('tests.fromDebugStop.maxArray',
    TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsFromDebugStopMaxArray));
end;

function TAtlasTestsDebugSection.OwnerId: string;
begin
  Result := cTestsSettingsOwner;
end;

function TAtlasTestsDebugSection.AreaId: string;
begin
  Result := 'Debuggen';
end;

{ TAtlasTestsEditorSection }

procedure TAtlasTestsEditorSection.BuildRows;
begin
  Switch('codeLens.tests', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsCodeLensTests));
  Switch('tests.stale', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsStale));
  Switch('tests.stale.units', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsStaleUnits));
  Switch('codeLens.coveredBy', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsCodeLensCoveredBy));
  Number('tests.coveredBy.depth', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsCoveredByDepth));
  Switch('tests.coveredBy.private', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsCoveredByPrivate));
  Switch('codeLens.untested', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsCodeLensUntested));
  Number('tests.untested.warnPercent',
    TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestsUntestedWarnPercent));
  Switch('tests.coverage', TAtlasTestsShellTexts.Text(TAtlasTestsShellTextId.SettingsTestCoverage));
  Switch('tests.coverage.branches', TAtlasBranchStrings.Text(TAtlasBranchTextId.SettingsBranches));
  // Basis für „Geänderter Code ohne Test“ (#2405); Reihenfolge wie die Werte (branch, uncommitted, days).
  Choice('problems.newCode.base', TAtlasPatchStrings.Text(TAtlasPatchTextId.SettingsBase),
    [TAtlasPatchStrings.Text(TAtlasPatchTextId.SettingsBaseBranch),
    TAtlasPatchStrings.Text(TAtlasPatchTextId.SettingsBaseUncommitted),
    TAtlasPatchStrings.Text(TAtlasPatchTextId.SettingsBaseDays)], ['branch', 'uncommitted', 'days']);
  Number('problems.newCode.days', TAtlasPatchStrings.Text(TAtlasPatchTextId.SettingsDays));
end;

function TAtlasTestsEditorSection.OwnerId: string;
begin
  Result := cTestsSettingsOwner;
end;

function TAtlasTestsEditorSection.AreaId: string;
begin
  Result := 'Editor';
end;

end.
