/// <summary>Befehle des Moduls Tests für Palette, Menüs und Kontextmenüs.</summary>
/// <remarks>
/// Kennung, Name und Hinweis der Befehle; was sie tun und wann sie sichtbar sind, beantwortet das Feature Testing
/// (IAtlasTestsCommands). Die Orte in den Menüs stehen in Atlas.IDE.Tests.Shell.Menus, die Befehle der Testlisten in
/// Atlas.IDE.Tests.Shell.Explorer.</remarks>
unit Atlas.IDE.Tests.Shell.Commands;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Service;

/// <summary>Alle Befehle des Moduls über ACommands, ohne die der Testlisten.</summary>
function TestsCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Shell.SettingsParts,
  Atlas.IDE.Tests.Shell.Texts;

type
  /// <summary>Baut die Befehle zu den Aktionen des Features.</summary>
  TCommandTable = record
    /// <summary>Befehle des Features.</summary>
    Commands: IAtlasTestsCommands;
    /// <summary>Befehl AId mit dem Namen ACaption für AAction.</summary>
    function Item(const AId: string; ACaption: TAtlasTestsShellTextId;
      AAction: TAtlasTestsAction): TAtlasModuleCommand;
    /// <summary>Befehl, dessen Name auch eine Ansicht zeigt (Fenster, Kontextmenü der Serie).</summary>
    function View(const AId: string; ACaption: TAtlasTestsHostingTextId;
      AAction: TAtlasTestsAction): TAtlasModuleCommand;
  end;

/// <summary>AAction ausführen; eigene Routine, damit jeder Befehl seine Aktion fängt.</summary>
function RunOf(const ACommands: IAtlasTestsCommands; AAction: TAtlasTestsAction): TProc;
begin
  Result :=
    procedure
    begin
      ACommands.Execute(AAction);
    end;
end;

/// <summary>Sichtbarkeit von AAction; eigene Routine wie RunOf.</summary>
function VisibleOf(const ACommands: IAtlasTestsCommands; AAction: TAtlasTestsAction): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ACommands.Visible(AAction);
    end;
end;

{ TCommandTable }

function TCommandTable.Item(const AId: string; ACaption: TAtlasTestsShellTextId;
  AAction: TAtlasTestsAction): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, TAtlasTestsShellTexts.Text(ACaption), RunOf(Commands, AAction),
    VisibleOf(Commands, AAction));
end;

function TCommandTable.View(const AId: string; ACaption: TAtlasTestsHostingTextId;
  AAction: TAtlasTestsAction): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, TAtlasTestsHostingTexts.Text(ACaption),
    RunOf(Commands, AAction), VisibleOf(Commands, AAction));
end;

/// <summary>ACommand mit dem Hinweis ADescription in der Palette.</summary>
function Described(const ACommand: TAtlasModuleCommand; ADescription: TAtlasTestsShellTextId): TAtlasModuleCommand;
begin
  Result := ACommand;
  Result.Description := TAtlasTestsShellTexts.Text(ADescription);
end;

/// <summary>ACommand, gesichert über AFeature (TAtlasGuard).</summary>
function Guarded(AFeature: TAtlasFeature; const ACommand: TAtlasModuleCommand): TAtlasModuleCommand;
begin
  Result := ACommand;
  Result.Run := TAtlasGuard.Wrap(AFeature, ACommand.Run);
end;

/// <summary>Läufe, Fenster „Atlas-Tests“ und Auswertungen.</summary>
function RunCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
var
  mTable: TCommandTable;
begin
  mTable.Commands := ACommands;
  Result := [
    // Betroffene Tests (#1353): sichtbar mit tests.affected und tests.run.
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.RunAffectedTests', TAtlasTestsShellTextId.TestsAffectedCommand,
      TAtlasTestsAction.RunAffected)),
    // Fenster „Atlas-Tests“ (#1776): sichtbar mit tests.window.
    Described(mTable.View('Atlas.TestExplorer', TAtlasTestsHostingTextId.ExplorerCommand,
      TAtlasTestsAction.ShowExplorer), TAtlasTestsShellTextId.ExplorerHint),
    // DUnitX-Tests (#69): sichtbar, solange TestRun an ist und der Läufer läuft.
    mTable.Item('Atlas.RunTests', TAtlasTestsShellTextId.TestsRunCommand, TAtlasTestsAction.RunAll),
    mTable.Item('Atlas.RunFailedTests', TAtlasTestsShellTextId.TestsRunFailedCommand, TAtlasTestsAction.RunFailed),
    // Veraltete Ergebnisse (#1770): sichtbar mit tests.stale.
    mTable.Item('Atlas.RunStaleTests', TAtlasTestsShellTextId.TestsRunStaleCommand, TAtlasTestsAction.RunStale),
    // Erwartet und erhalten eines Fehlschlags (#1779): sichtbar mit tests.compare.
    mTable.Item('Atlas.CompareTestValues', TAtlasTestsShellTextId.TestsCompareCommand,
      TAtlasTestsAction.CompareValues),
    // Wackelnde Tests (#1773): Fenster „Atlas-Tests“ mit dem Filter „wackelt“; sichtbar mit tests.flaky.
    Described(mTable.Item('Atlas.ShowFlakyTests', TAtlasTestsShellTextId.TestsFlakyCommand,
      TAtlasTestsAction.ShowFlaky), TAtlasTestsShellTextId.TestsFlakyHint),
    // Langsamste Tests (#1772): sichtbar mit tests.showDuration.
    mTable.Item('Atlas.ShowSlowestTests', TAtlasTestsShellTextId.TestsSlowestCommand, TAtlasTestsAction.ShowSlowest),
    // [TestCase]-Fälle als Tabelle (#1879): sichtbar mit tests.testCaseTable.
    mTable.Item('Atlas.EditTestCases', TAtlasTestsShellTextId.TestsCaseTableCommand, TAtlasTestsAction.EditCaseTable),
    // Grenzfälle als Testfälle (#2173): sichtbar mit tests.boundaryCases.
    mTable.Item('Atlas.SuggestBoundaryCases', TAtlasTestsShellTextId.TestsBoundaryCommand,
      TAtlasTestsAction.SuggestBoundaryCases),
    // Vergleichsdateien (#1881): sichtbar mit tests.approvalFiles.
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.CleanApprovalFiles',
      TAtlasTestsShellTextId.TestsApprovalCleanCommand, TAtlasTestsAction.CleanApprovalFiles)),
    // Ungetestete Methoden des Projekts (#1783): sichtbar mit TestRun.
    Described(mTable.Item('Atlas.ListUntestedMethods', TAtlasTestsShellTextId.UntestedProjectCommand,
      TAtlasTestsAction.ListUntested), TAtlasTestsShellTextId.UntestedProjectHint)];
end;

/// <summary>Test am Cursor: ausführen, debuggen, Serien, Messungen und Suche nach dem Verursacher.</summary>
function CursorCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
var
  mTable: TCommandTable;
begin
  mTable.Commands := ACommands;
  Result := [
    // Einzelner Test am Cursor (#585): ausführen (mit TestRun) und im Debugger (mit TestDebug).
    mTable.Item('Atlas.RunTest', TAtlasTestsShellTextId.TestsRunHereCommand, TAtlasTestsAction.RunAtCursor),
    mTable.Item('Atlas.DebugTest', TAtlasTestsShellTextId.TestsDebugCommand, TAtlasTestsAction.DebugAtCursor),
    // Serien (#1782): N-mal, zufällige Reihenfolge, gleiche Reihenfolge erneut, abbrechen.
    mTable.Item('Atlas.RepeatTest', TAtlasTestsShellTextId.SeriesRepeatCommand, TAtlasTestsAction.RepeatTest),
    mTable.Item('Atlas.ShuffleTests', TAtlasTestsShellTextId.SeriesShuffleCommand, TAtlasTestsAction.ShuffleTests),
    mTable.View('Atlas.ShuffleTestsAgain', TAtlasTestsHostingTextId.SeriesShuffleAgainCommand,
      TAtlasTestsAction.ShuffleAgain),
    // Benchmark messen (#2622): nur mit einem Test oder einer Fixture mit der Kategorie aus
    // tests.benchmark.category am Cursor.
    mTable.Item('Atlas.MeasureBenchmark', TAtlasTestsShellTextId.BenchmarkCommand, TAtlasTestsAction.MeasureBenchmark),
    // Spuren (#2625): Tests laufen einzeln, vor und nach jedem Test werden Dateien und Registry verglichen.
    mTable.Item('Atlas.TraceTests', TAtlasTestsShellTextId.TracesCommand, TAtlasTestsAction.TraceTests),
    mTable.View('Atlas.CancelTestSeries', TAtlasTestsHostingTextId.SeriesCancelCommand,
      TAtlasTestsAction.CancelSeries),
    // Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400): sichtbar mit tests.bisect.
    mTable.View('Atlas.FindTestCulprit', TAtlasTestsHostingTextId.BisectCommand, TAtlasTestsAction.FindCulprit)];
end;

/// <summary>Projektverwaltung, neue Testunits und Leckprüfung.</summary>
function ProjectCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
var
  mTable: TCommandTable;
  mLeakSetup: TAtlasModuleCommand;
begin
  mTable.Commands := ACommands;
  mLeakSetup := Described(Guarded(TAtlasFeature.Build, mTable.Item('Atlas.LeakSetup',
    TAtlasTestsShellTextId.LeakSetupCommand, TAtlasTestsAction.SetUpLeakCheck)), TAtlasTestsShellTextId.LeakSetupHint);
  mLeakSetup.Visible := LeakSetupWanted;
  Result := [
    // Kontextmenü der Projektverwaltung (#1817); außerhalb unsichtbar.
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.ProjectRunUnitTests', TAtlasTestsShellTextId.TestsProjectRunUnit,
      TAtlasTestsAction.RunProjectUnits)),
    // Assistent in Datei › Neu › Weitere (#1821); auch in der Palette, immer sichtbar.
    Described(Guarded(TAtlasFeature.Generate, mTable.View('Atlas.NewTestUnitFor',
      TAtlasTestsHostingTextId.TestsGalleryTestUnit, TAtlasTestsAction.NewTestUnitFor)),
      TAtlasTestsShellTextId.TestsGalleryTestUnitHint),
    // Test aus dem Debug-Halt (#1873): sichtbar mit tests.fromDebugStop und einem Modul, das den Halt liefert.
    Guarded(TAtlasFeature.Generate, mTable.Item(cAtlasTestFromDebugStopCommand,
      TAtlasTestsShellTextId.TestsFromDebugCommand, TAtlasTestsAction.TestFromDebugStop)),
    // Leckprüfung einrichten (#1880): Projektverwaltung und Palette, mit tests.leakSetup.
    mLeakSetup];
end;

/// <summary>Testabdeckung und Mutationslauf.</summary>
function CoverageCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
var
  mTable: TCommandTable;
begin
  mTable.Commands := ACommands;
  Result := [
    // Testabdeckung (#275): sichtbar mit tests.coverage; ausblenden nur mit geladenem Bericht.
    Guarded(TAtlasFeature.Build, mTable.View('Atlas.LoadTestCoverage', TAtlasTestsHostingTextId.CoverageLoadCommand,
      TAtlasTestsAction.LoadCoverage)),
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.ClearTestCoverage', TAtlasTestsShellTextId.CoverageClearCommand,
      TAtlasTestsAction.ClearCoverage)),
    // Mutationslauf (#1460): sichtbar mit tests.mutation und tests.run; abbrechen nur, solange er läuft.
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.MutateMethod', TAtlasTestsShellTextId.MutationMethodCommand,
      TAtlasTestsAction.MutateMethod)),
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.MutateUnit', TAtlasTestsShellTextId.MutationUnitCommand,
      TAtlasTestsAction.MutateUnit)),
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.MutateChanged', TAtlasTestsShellTextId.MutationChangedCommand,
      TAtlasTestsAction.MutateChanged)),
    Guarded(TAtlasFeature.Build, mTable.Item('Atlas.CancelMutation', TAtlasTestsShellTextId.MutationCancelCommand,
      TAtlasTestsAction.CancelMutation))];
end;

/// <summary>Verursachender Commit bzw. Block und die Auswertungen einzelner Tests und Mutanten.</summary>
function SearchCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
var
  mTable: TCommandTable;
begin
  mTable.Commands := ACommands;
  Result := [
    // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen: sichtbar mit
    // tests.breakingCommit bzw. tests.breakingChange.
    mTable.View('Atlas.FindBreakingCommit', TAtlasTestsHostingTextId.BreakingCommitCommand,
      TAtlasTestsAction.FindBreakingCommit),
    mTable.View('Atlas.FindBreakingChange', TAtlasTestsHostingTextId.BreakingChangeCommand,
      TAtlasTestsAction.FindBreakingChange),
    // „Was läuft durch diesen Test?“ (#2627), Abdeckung nur der geänderten Zeilen (#2405), Test für eine überlebende
    // Mutante (#2406).
    Described(mTable.Item('Atlas.ShowTestProfile', TAtlasTestsShellTextId.TestProfileCommand,
      TAtlasTestsAction.ShowTestProfile), TAtlasTestsShellTextId.TestProfileHint),
    Described(mTable.Item('Atlas.ShowPatchCoverage', TAtlasTestsShellTextId.PatchCommand,
      TAtlasTestsAction.ShowPatchCoverage), TAtlasTestsShellTextId.PatchHint),
    Described(mTable.Item('Atlas.SuggestMutantTest', TAtlasTestsShellTextId.MutantSuggestCommand,
      TAtlasTestsAction.SuggestMutantTest), TAtlasTestsShellTextId.MutantSuggestHint)];
end;

function TestsCommands(const ACommands: IAtlasTestsCommands): TArray<TAtlasModuleCommand>;
begin
  Result := RunCommands(ACommands) + CursorCommands(ACommands) + ProjectCommands(ACommands) +
    CoverageCommands(ACommands) + SearchCommands(ACommands);
end;

end.
