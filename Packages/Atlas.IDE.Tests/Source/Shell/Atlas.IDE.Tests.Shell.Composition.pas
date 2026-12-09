unit Atlas.IDE.Tests.Shell.Composition;

// Modul Tests (#1455): einzige Unit, die den Testläufer für DUnitX
// (#69), „Test am Cursor ausführen bzw. debuggen“ (#585), die Code Lens der
// Tests und „Betroffene Tests ausführen“ (#1353) erzeugt. Sie meldet in ihrer
// Initialisierung das Modul „atlas.tests“ (Modulschalter tests, #1454) bei
// der Registry von Base an und stellt über dessen Scope bereit:
// - den Teil Tests der Feature-Tabelle,
// - Befehle (Palette), die Einträge „Betroffene Tests ausführen“,
//   „Veraltete Tests ausführen“ (#1770), „Erwartet und erhalten
//   vergleichen“ (#1779), „Langsamste Tests zeigen“ (#1772), „Wackelnde
//   Tests zeigen“ (#1773, Atlas.IDE.Tests.Testing.FlakyRuns) und
//   „Liegengebliebene .received-Dateien löschen“ (#1881) im Atlas-Menü,
//   „TestCase-Tabelle bearbeiten …“ (#1879) in der Palette und im
//   Kontextmenü einer Testunit, das Fenster „Atlas-Tests“ (#1776, Ansicht,
//   Atlas-Menü, Palette; Atlas.IDE.Tests.Testing.ExplorerController) mit Testlisten (#2167,
//   Atlas.IDE.Tests.Testing.ListCommands; „Testliste ausführen: <Name>“ in der Palette, Taste
//   tests.lists.runKey für die zuletzt benutzte), der Teststand in der
//   Statusleiste (#1777, Atlas.IDE.Tests.Testing.StatusItem), „Test ausführen“/„Test debuggen“ im
//   Kontextmenü und „Tests dieser Unit ausführen“ im Kontextmenü der
//   Projektverwaltung (#1817: Testunits der gewählten Units nach Namen in der
//   Projektgruppe, nur solche
//   mit Fixtures; ohne eine meldet das Modul es in der Meldungsansicht) und
//   den Assistenten „DUnitX-Testunit zu Unit …“ in Datei › Neu › Weitere
//   (#1821: Unit der Projektgruppe wählen, die Unit im Editor vorgewählt;
//   angelegt wie „Zur Testunit wechseln“ von Base), „Leckprüfung
//   einrichten …“ im Kontextmenü der Projektverwaltung und in der Palette
//   (#1880, Atlas.IDE.Tests.Testing.LeakSetupCommand über Composition.Hooks) und „Test aus
//   dem Debug-Halt anlegen …“ (#1873, über Atlas.IDE.Tests.Shell.Cases; Palette,
//   Kontextmenü beim Debuggen, Knopf der Exception-Leiste über die Kennung),
//   „Test am Cursor N-mal ausführen …“, „Tests der Klasse in zufälliger
//   Reihenfolge ausführen“, „Mit dieser Reihenfolge erneut ausführen“ und
//   „Testserie abbrechen“ (#1782, Atlas.IDE.Tests.Testing.SeriesRun; Kontextmenü einer
//   Testunit und Palette; der Prozessläufer fragt den Abbruch der Serie ab) und „Benchmark messen“ (#2622,
//   Atlas.IDE.Tests.Testing.BenchmarkRun; nur mit einem Benchmark am Cursor, dazu der Knopf der Testlinse und der
//   Eintrag im Fenster „Atlas-Tests“) und „Tests mit Spurensuche ausführen“ (#2625,
//   Atlas.IDE.Tests.Testing.TracesRun; Dateien und Registry vor und nach jedem Test, Fenster mit Spuren und Aufräumen),
// - die Marke „getestet von“ an Methoden normaler Units (#1778),
// - die Ablage des letzten Testlaufs für KI-Assistenten (#2409, tests.lastRun; Atlas.IDE.Tests.Testing.LastRunStore),
// - die Schicht der Testabdeckung in der Rinne (#275, IAtlasGutterLayer) mit den Befehlen „Testabdeckung laden …“
//   und „Testabdeckung ausblenden“; ihr Zustand ist ein eigener Teil der Feature-Tabelle (läuft auch ohne
//   tests.run, solange tests.coverage an ist),
// - den Mutationslauf (#1460, tests.mutation; Atlas.IDE.Tests.Testing.MutationRun) mit den Befehlen „Mutationen der
//   Methode prüfen“, „… der Unit“, „… geänderter Methoden“ und „Mutationslauf abbrechen“ (Palette, Atlas-Menü,
//   Kontextmenü normaler Units) und seine Schicht in der Rinne (Atlas.IDE.Tests.Testing.MutationMarks),
// - Hörer für Einstellungen und bewertete Builds (Tests nach dem Build) und für
//   gespeicherte Dateien (betroffene Tests im Hintergrund, #1775),
// - IAtlasTestRunner (Base: Auswirkungsanalyse #1120, Willkommensseite) und
//   IAtlasTestsSource (Atlas.IDE.Base.Foundation.Tests, Willkommensseite); das Ende eines
//   Laufs schreibt das Modul in die Projekt-Zusammenfassung von Base
//   (TAtlasIdeProjectSummaries, #69) und meldet es jedem IAtlasTestsListener,
// - IAtlasTestValues (#1779): „Vergleichen“ im Befund-Hover von Base und auf
//   der Kachel „Testergebnisse“ der Willkommensseite,
// - den Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor (#2654, IAtlasUnitProfileSection,
//   Atlas.IDE.Tests.Shell.Profile).
// Gebaut wird über den Läufer der Builds auf Auftrag der Build-Pipeline
// (IAtlasBuildJobs aus Atlas.IDE.Base.Foundation.BuildPipeline, ohne Modul nicht), die
// Probleme gehen an das Problemfenster von Base; die fehlgeschlagenen Tests des
// letzten Laufs liest das Modul aus den Projektdateien (TAtlasProjectSummaries),
// auch ohne Willkommensseite.
// Diese Haken stehen in Atlas.IDE.Tests.Shell.Hooks. Die Modulklasse (Adapters.Module), die Läufe
// (Adapters.Runs) und die Werte für „Vergleichen“ (Adapters.Values) erzeugt die Unit nur.
// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Tests.Shell.SettingsSection,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Output,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.OnSaveRuns,
  Atlas.IDE.Tests.Shell.Hooks,
  Atlas.IDE.Tests.Shell.Services,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Shell.Lenses,
  Atlas.IDE.Tests.Shell.Profile,
  Atlas.IDE.Tests.Shell.Cases,
  Atlas.IDE.Tests.Testing.Affected,
  Atlas.IDE.Tests.Shell.Explorer,
  Atlas.IDE.Tests.Testing.SeriesRun,
  Atlas.IDE.Tests.Testing.BenchmarkRun,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Providers.TraceRegistry,
  Atlas.IDE.Tests.Testing.Traces,
  Atlas.IDE.Tests.Testing.TracesRun,
  Atlas.IDE.Tests.Shell.Coverage,
  Atlas.IDE.Tests.Shell.Results,
  Atlas.IDE.Tests.Adapters.Module,
  Atlas.IDE.Tests.Shell.Runs,
  Atlas.IDE.Tests.Shell.Menus,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Shell.Texts;

var
  GScope: IAtlasModuleScope;
  GOutput: TAtlasIdeTestsOutput;
  GTests: TAtlasIdeTests;
  GOnSave: TAtlasIdeTestsOnSave;
  GDebugger: TAtlasIdeTestDebugger;
  /// <summary>Serien (#1782) und ihr Abbruchwunsch, den der Prozessläufer liest; GStopRef hält ihn.</summary>
  GSeries: TAtlasIdeTestSeries;
  /// <summary>Benchmark-Messungen (#2622) über die Serien.</summary>
  GBenchmark: TAtlasIdeTestBenchmark;
  /// <summary>Spuren der Tests (#2625): Schnappschüsse zwischen den Läufen einer Serie.</summary>
  GTraces: TAtlasIdeTestTraces;
  GStop: TAtlasIdeTestStop;
  GStopRef: IInterface;

{ Sichtbarkeit }

function TestsVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and (GTests <> nil);
end;

function AffectedTestsVisible: Boolean;
begin
  Result := TAtlasIdeAffectedTests.Enabled and (GTests <> nil);
end;

function TestDebugVisible: Boolean;
begin
  Result := DebugWanted and (GDebugger <> nil);
end;

{ Läufer }

procedure RunAtCursor;
begin
  if GDebugger <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GDebugger.RunAtCursor);
  end;
end;

procedure DebugAtCursor;
begin
  if GDebugger <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GDebugger.DebugAtCursor);
  end;
end;

{ Betroffene Tests (#1353) }

procedure AffectedRunTests(const AFileName: string; const ATests: TArray<string>);
begin
  if GTests <> nil then
  begin
    GTests.RunTests(AFileName, ATests, False);
  end;
end;

procedure AffectedRunAll;
begin
  if GTests <> nil then
  begin
    GTests.RunAll;
  end;
end;

procedure AffectedResolveTarget(const AThen: TAtlasAffectedTargetProc);
begin
  if GTests <> nil then
  begin
    ResolveTestTarget(GTests, AThen);
  end;
end;

function AffectedHooks: TAtlasAffectedTestsHooks;
begin
  Result := Default(TAtlasAffectedTestsHooks);
  Result.RunTests := AffectedRunTests;
  Result.RunAll := AffectedRunAll;
  Result.ResolveTarget := AffectedResolveTarget;
  Result.ServerPath := ServerPath;
end;

{ Teil Tests }

/// <summary>Scope des Moduls für die Anfragen der Marke „getestet von“ (#1778).</summary>
function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
end;

/// <summary>Teile für die Marken im Editor (Shell.Lenses).</summary>
function LensParts: TAtlasTestsLensParts;
begin
  Result := Default(TAtlasTestsLensParts);
  Result.Queries := StateQueries(StaleKeys());
  // Knopf „Vergleichen“ der Testmarke (#1779); die Lens lebt kürzer als der Vergleich.
  Result.Compare := ResultCompareHooks;
  // Serie (#1782): ihr Ergebnis an der Marke.
  Result.Compare.Series := GSeries.MarkOf;
  // Benchmark (#2622): Knopf „Benchmark messen“ und sein Ergebnis an der Marke.
  Result.Compare.Measure := GBenchmark.MeasureSelection;
  Result.Compare.BenchmarkMark := GBenchmark.MarkOf;
  Result.OnTable := OpenCaseTable;
  Result.ScopeOf := ModuleScope;
  Result.StaleKeys := StaleKeys();
end;

procedure StartTests;
begin
  GOutput := TAtlasIdeTestsOutput.Create;
  GStop := TAtlasIdeTestStop.Create;
  GStopRef := GStop;
  GTests := TAtlasIdeTests.Create(TAtlasTestsShellRuns.Process(GStop), GOutput);
  GTests.OnBuild := BuildForTests;
  GTests.OnProblems := ShowProblems;
  GTests.OnFinished := AnnounceTests;
  GTests.OnLastFailed := LastFailed;
  // Auswertungen nach dem Lauf: veraltete Ergebnisse, letzter Testlauf, Vergleich, langsamste Tests.
  StartResults(GTests);
  // Einzelner Test ausführen bzw. debuggen (#585), auch aus dem Kontextmenü und der Lens.
  GDebugger := TAtlasIdeTestDebugger.Create(GTests);
  // Tests N-mal bzw. in zufälliger Reihenfolge (#1782): Läufe im Hintergrund über den Läufer.
  GSeries := TAtlasIdeTestSeries.Create(GTests, GOutput, GStop);
  // Benchmarks (#2622): Messungen über die Serien, Speicher je Testprojekt.
  GBenchmark := TAtlasIdeTestBenchmark.Create(GTests, GSeries);
  // Spuren (#2625): Dateien und Registry vor und nach jedem Test; die Registry-Quelle gibt es nur unter Windows.
  GTraces := TAtlasIdeTestTraces.Create(GTests, GSeries,
    TArray<IAtlasTraceSource>.Create(TAtlasTraceFiles.Create, TAtlasTraceRegistry.Create));
  // Wackelnde Tests (#1773), Fenster „Atlas-Tests“ (#1776), Testlisten (#2167) und Teststand (#1777); das Fenster
  // hängt sich als OnReported an, die wackelnden Tests reichen den Lauf an die langsamsten Tests weiter.
  StartExplorer(GTests, GDebugger, GSeries, GBenchmark, GTraces, StaleKeys(), ResultsReported());
  // Lauf ging schief (#2467): Fenster „Atlas-Tests“ öffnen.
  GOutput.OnEnded := ExplorerRunEnded;
  // Test-Lens mit Knopf „Tabelle“ (#1879) und Marke „getestet von“ an Methoden normaler Units (#1778).
  StartLenses(GTests, GDebugger, LensParts);
  // TestCase-Tabelle (#1879): Befehl und Marke „Tabelle“ der Lens; Grenzfälle (#2173) vorn in OnReported.
  // Ungetestete Methoden des Projekts (#1783) ebenda.
  StartCases(GScope, GTests, GDebugger, GOutput, ModuleScope);
  TAtlasIdeAffectedTests.Install(AffectedHooks);
  // Betroffene Tests beim Speichern (#1775): im Hintergrund über den Läufer.
  GOnSave := TAtlasIdeTestsOnSave.Create(GTests, GOutput);
  // Mutationslauf (#1460): Projektwahl und Ausgabe des Läufers, eigener Prozessläufer, Build des Schattenprojekts.
  StartMutation(GScope, GTests, GOutput, TAtlasTestsShellRuns.Process(GStop));
end;

procedure StopTests;
begin
  // tests.run aus (oder Modul aus): pre-commit-Hook entfernen, solange die Haken noch stehen; beim Entladen bleibt
  // er (Einstellung an).
  if not TAtlasIdeAffectedTests.Enabled then
  begin
    TAtlasIdeAffectedTests.ApplySettings;
  end;
  TAtlasIdeAffectedTests.Uninstall;
  // Mutationslauf (#1460) vor dem Läufer, dessen Projektwahl und Ausgabe er nutzt; schließt sein Schattenprojekt.
  StopMutation;
  // Tests beim Speichern (#1775) vor dem Läufer: Uninstall hat ihre offenen Anfragen schon verworfen.
  FreeAndNil(GOnSave);
  // Erst die Lens (sie zeigt auf Läufer und Debugger-Teil), dann der Debugger-Teil (stellt eine laufende Sitzung
  // zurück), dann langsamste Tests (#1772), Vergleich (#1779) und Stände der veralteten Ergebnisse (#1770), dann
  // der Läufer; seine Probleme verschwinden mit ihm.
  if GTests <> nil then
  begin
    GTests.OnReported := nil;
  end;
  // Der Teststand (#1777) liest aus dem Fenster „Atlas-Tests“ (#1776), das auf Läufer und Debugger-Teil zeigt:
  // vor allen. Vorher erreicht das Ende eines Laufs das Fenster nicht mehr (#2467).
  if GOutput <> nil then
  begin
    GOutput.OnEnded := nil;
  end;
  StopExplorer;
  StopLenses;
  // Spuren (#2625), Benchmark (#2622) und Serie (#1782) nach Fenster und Lens, die auf sie zeigen; die Messungen vor
  // der Serie, die ihr Ende meldet; beide vor dem Läufer, dessen Ende sie erwarten.
  FreeAndNil(GTraces);
  FreeAndNil(GBenchmark);
  FreeAndNil(GSeries);
  StopCases(GTests);
  FreeAndNil(GDebugger);
  // Wackelnde Tests (#1773) nach Fenster und Lens, die sie abfragen.
  StopFlakyTests;
  StopResults;
  try
    FreeAndNil(GTests);
    FreeAndNil(GOutput);
    GStop := nil;
    GStopRef := nil;
  finally
    ClearProblems;
  end;
end;

function TestsStarted: Boolean;
begin
  Result := GTests <> nil;
end;

{ Befehle }

function Command(const AId: string; ACaption: TAtlasTestsShellTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, TAtlasTestsShellTexts.Text(ACaption), ARun, AVisible);
end;

/// <summary>Befehl, dessen Name auch eine Ansicht zeigt (Fenster, Kontextmenü der Serie).</summary>
function ViewCommand(const AId: string; ACaption: TAtlasTestsHostingTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, TAtlasTestsHostingTexts.Text(ACaption), ARun, AVisible);
end;

procedure RunAll;
begin
  if GTests <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GTests.RunAll);
  end;
end;

procedure RunFailed;
begin
  if GTests <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GTests.RunFailed);
  end;
end;

{ Serien (#1782) }

function SeriesVisible: Boolean;
begin
  Result := TestsVisible and (GSeries <> nil);
end;

function ShuffleAgainVisible: Boolean;
begin
  Result := SeriesVisible and GSeries.CanShuffleAgain;
end;

function CancelSeriesVisible: Boolean;
begin
  Result := SeriesVisible and GSeries.Running;
end;

procedure RepeatTest;
begin
  if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.RepeatAtCursor);
  end;
end;

function BenchmarkVisible: Boolean;
begin
  Result := SeriesVisible and (GBenchmark <> nil) and not GBenchmark.Busy and GBenchmark.BenchmarkAtCursor;
end;

procedure MeasureBenchmark;
begin
  if GBenchmark <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GBenchmark.MeasureAtCursor);
  end;
end;

function TracesVisible: Boolean;
begin
  Result := SeriesVisible and (GTraces <> nil) and not GTraces.Busy;
end;

procedure TraceTests;
begin
  if GTraces <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GTraces.TraceAtCursor);
  end;
end;

procedure ShuffleTests;
begin
  if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.ShuffleAtCursor);
  end;
end;

procedure ShuffleTestsAgain;
begin
  if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.ShuffleAgain);
  end;
end;

procedure CancelSeries;
begin
  if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.Cancel);
  end;
end;

{ TestCase-Tabelle (#1879), Grenzfälle (#2173) }

function CaseTableVisible: Boolean;
begin
  Result := TestsVisible and CaseTableWanted;
end;

function BoundaryCasesVisible: Boolean;
begin
  Result := TestsVisible and BoundaryCasesWanted;
end;

{ Projektverwaltung (#1817) }

function ProjectUnitTestsVisible: Boolean;
begin
  Result := TestsVisible and ProjectUnitsSelected;
end;

procedure RunProjectUnitTests;
begin
  RunSelectedUnitTests(GTests);
end;

{ Test aus dem Debug-Halt (#1873) }

procedure TestFromDebugStop;
begin
  RunTestFromDebug(GScope);
end;

{ Leckprüfung einrichten (#1880) }

function LeakSetupVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestsLeakSetup;
end;

procedure RunLeakSetup;
begin
  SetUpLeakCheck(GScope);
end;

function Described(const ACommand: TAtlasModuleCommand; ADescription: TAtlasTestsShellTextId): TAtlasModuleCommand;
begin
  Result := ACommand;
  Result.Description := TAtlasTestsShellTexts.Text(ADescription);
end;

/// <summary>Befehle des Moduls (Palette, Menüs, Kontextmenüs).</summary>
function ModuleCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Betroffene Tests (#1353): sichtbar mit tests.affected und tests.run.
    Command('Atlas.RunAffectedTests', TAtlasTestsShellTextId.TestsAffectedCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, TAtlasIdeAffectedTests.Run), AffectedTestsVisible),
    // Fenster „Atlas-Tests“ (#1776): sichtbar mit tests.window.
    Described(ViewCommand('Atlas.TestExplorer', TAtlasTestsHostingTextId.ExplorerCommand, ShowExplorer,
      ExplorerVisible),
      TAtlasTestsShellTextId.ExplorerHint),
    // DUnitX-Tests (#69): sichtbar, solange TestRun an ist und der Läufer läuft.
    Command('Atlas.RunTests', TAtlasTestsShellTextId.TestsRunCommand, RunAll, TestsVisible),
    Command('Atlas.RunFailedTests', TAtlasTestsShellTextId.TestsRunFailedCommand, RunFailed, TestsVisible),
    // Veraltete Ergebnisse (#1770): sichtbar mit tests.stale.
    Command('Atlas.RunStaleTests', TAtlasTestsShellTextId.TestsRunStaleCommand, RunStale, StaleTestsVisible),
    // Erwartet und erhalten eines Fehlschlags (#1779): sichtbar mit tests.compare.
    Command('Atlas.CompareTestValues', TAtlasTestsShellTextId.TestsCompareCommand, CompareValues, CompareVisible),
    // Wackelnde Tests (#1773): Fenster „Atlas-Tests“ mit dem Filter „wackelt“; sichtbar mit tests.flaky.
    Described(Command('Atlas.ShowFlakyTests', TAtlasTestsShellTextId.TestsFlakyCommand, ShowFlaky, FlakyVisible),
      TAtlasTestsShellTextId.TestsFlakyHint),
    // Langsamste Tests (#1772): sichtbar mit tests.showDuration.
    Command('Atlas.ShowSlowestTests', TAtlasTestsShellTextId.TestsSlowestCommand, ShowSlowest, SlowestVisible),
    // [TestCase]-Fälle als Tabelle (#1879): sichtbar mit tests.testCaseTable.
    Command('Atlas.EditTestCases', TAtlasTestsShellTextId.TestsCaseTableCommand, EditCaseTable, CaseTableVisible),
    // Grenzfälle als Testfälle (#2173): sichtbar mit tests.boundaryCases.
    Command('Atlas.SuggestBoundaryCases', TAtlasTestsShellTextId.TestsBoundaryCommand, SuggestBoundaryCases,
      BoundaryCasesVisible),
    // Vergleichsdateien (#1881): sichtbar mit tests.approvalFiles.
    Command('Atlas.CleanApprovalFiles', TAtlasTestsShellTextId.TestsApprovalCleanCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, CleanApprovalFiles), ApprovalFilesVisible),
    // Ungetestete Methoden des Projekts (#1783): sichtbar mit TestRun.
    Described(Command('Atlas.ListUntestedMethods', TAtlasTestsShellTextId.UntestedProjectCommand, ListUntested,
      TestsVisible), TAtlasTestsShellTextId.UntestedProjectHint),
    // Einzelner Test am Cursor (#585): ausführen (mit TestRun) und im Debugger (mit TestDebug).
    Command('Atlas.RunTest', TAtlasTestsShellTextId.TestsRunHereCommand, RunAtCursor, TestsVisible),
    Command('Atlas.DebugTest', TAtlasTestsShellTextId.TestsDebugCommand, DebugAtCursor, TestDebugVisible),
    // Serien (#1782): N-mal, zufällige Reihenfolge, gleiche Reihenfolge erneut, abbrechen.
    Command('Atlas.RepeatTest', TAtlasTestsShellTextId.SeriesRepeatCommand, RepeatTest, SeriesVisible),
    Command('Atlas.ShuffleTests', TAtlasTestsShellTextId.SeriesShuffleCommand, ShuffleTests, SeriesVisible),
    ViewCommand('Atlas.ShuffleTestsAgain', TAtlasTestsHostingTextId.SeriesShuffleAgainCommand, ShuffleTestsAgain,
      ShuffleAgainVisible),
    // Benchmark messen (#2622): nur mit einem Test oder einer Fixture mit der Kategorie aus
    // tests.benchmark.category am Cursor.
    Command('Atlas.MeasureBenchmark', TAtlasTestsShellTextId.BenchmarkCommand, MeasureBenchmark, BenchmarkVisible),
    // Spuren (#2625): Tests laufen einzeln, vor und nach jedem Test werden Dateien und Registry verglichen.
    Command('Atlas.TraceTests', TAtlasTestsShellTextId.TracesCommand, TraceTests, TracesVisible),
    ViewCommand('Atlas.CancelTestSeries', TAtlasTestsHostingTextId.SeriesCancelCommand, CancelSeries,
      CancelSeriesVisible),
    // Kontextmenü der Projektverwaltung (#1817); außerhalb unsichtbar.
    Command('Atlas.ProjectRunUnitTests', TAtlasTestsShellTextId.TestsProjectRunUnit,
      TAtlasGuard.Wrap(TAtlasFeature.Build, RunProjectUnitTests), ProjectUnitTestsVisible),
    // Assistent in Datei › Neu › Weitere (#1821); auch in der Palette.
    Described(ViewCommand('Atlas.NewTestUnitFor', TAtlasTestsHostingTextId.TestsGalleryTestUnit,
      TAtlasGuard.Wrap(TAtlasFeature.Generate, NewTestUnitFor), nil),
      TAtlasTestsShellTextId.TestsGalleryTestUnitHint),
    // Test aus dem Debug-Halt (#1873): sichtbar mit tests.fromDebugStop und einem Modul, das den Halt liefert.
    Command(TestFromDebugCommand, TAtlasTestsShellTextId.TestsFromDebugCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Generate, TestFromDebugStop), TestFromDebugVisible),
    // Leckprüfung einrichten (#1880): Projektverwaltung und Palette, mit tests.leakSetup.
    Described(Command('Atlas.LeakSetup', TAtlasTestsShellTextId.LeakSetupCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, RunLeakSetup), LeakSetupVisible), TAtlasTestsShellTextId.LeakSetupHint),
    // Testabdeckung (#275): sichtbar mit tests.coverage; ausblenden nur mit geladenem Bericht.
    ViewCommand('Atlas.LoadTestCoverage', TAtlasTestsHostingTextId.CoverageLoadCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, LoadCoverage), CoverageVisible),
    Command('Atlas.ClearTestCoverage', TAtlasTestsShellTextId.CoverageClearCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, ClearCoverage), CoverageClearVisible),
    // Mutationslauf (#1460): sichtbar mit tests.mutation und tests.run; abbrechen nur, solange er läuft.
    Command('Atlas.MutateMethod', TAtlasTestsShellTextId.MutationMethodCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, MutateMethod), MutationIdle),
    Command('Atlas.MutateUnit', TAtlasTestsShellTextId.MutationUnitCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, MutateUnit), MutationIdle),
    Command('Atlas.MutateChanged', TAtlasTestsShellTextId.MutationChangedCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, MutateChanged), MutationIdle),
    Command('Atlas.CancelMutation', TAtlasTestsShellTextId.MutationCancelCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Build, CancelMutation), MutationRunning)];
  // Testlisten (#2167): je Liste ein Befehl, mit tests.lists.
  Result := Result + ListCommands;
end;

procedure ApplyModuleSettings;
begin
  // tests.affectedBeforeCommit (#1353): pre-commit-Hook anlegen bzw. entfernen.
  if GTests <> nil then
  begin
    TAtlasIdeAffectedTests.ApplySettings;
  end;
  // tests.onSave aus (#1775): Warteschlange und Statuszeile weg.
  if GOnSave <> nil then
  begin
    GOnSave.ApplySettings;
  end;
  // tests.window (#1776), tests.lists (#2167) und editor.statusBar.tests (#1777).
  ApplyExplorerSettings;
end;

procedure ModuleThemeChanged;
begin
  ExplorerThemeChanged;
end;

function ModuleHooks: TAtlasTestsModuleHooks;
begin
  Result := Default(TAtlasTestsModuleHooks);
  Result.Commands := ModuleCommands;
  Result.MenuEntries := TestsMenuEntries;
  Result.Keys := ListKeys;
  Result.ApplySettings := ApplyModuleSettings;
  Result.ThemeChanged := ModuleThemeChanged;
end;

{ Läufe }

function CurrentTests: TAtlasIdeTests;
begin
  Result := GTests;
end;

function CurrentDebugger: TAtlasIdeTestDebugger;
begin
  Result := GDebugger;
end;

function CurrentOnSave: TAtlasIdeTestsOnSave;
begin
  Result := GOnSave;
end;

function RunParts: TAtlasTestsRunParts;
begin
  Result := Default(TAtlasTestsRunParts);
  Result.Tests := CurrentTests;
  Result.Debugger := CurrentDebugger;
  Result.OnSave := CurrentOnSave;
  Result.MutationBusy := MutationBusy;
  Result.WarnTestsOff := WarnTestsOff;
  Result.ExplorerFileSaved := ExplorerFileSaved;
end;

{ Anmeldung }

function Parts: TArray<IAtlasFeaturePart>;
begin
  // DUnitX-Tests (#69): nur im normalen Start und solange TestRun an ist; baut über den Läufer von Base.
  Result := [
    TAtlasFeaturePart.When('Tests',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.TestRun;
      end, TestsStarted, StartTests, StopTests),
    // Testabdeckung (#275): liest nur einen Bericht, baut und startet nichts; unabhängig von tests.run.
    CoveragePart];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasTestsCompilerSection.ProvideIn(GScope);
  TAtlasTestsDebugSection.ProvideIn(GScope);
  TAtlasTestsEditorSection.ProvideIn(GScope);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasTestsModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasTestsModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  TAtlasTestsShellServices.Use;
  mModule := TAtlasTestsModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasActivityItem, ExplorerActivityItem);
  // Läufe, Build und Speichern; Karte Tests (#763) und Schnellaktionen (#764) der Willkommensseite.
  TAtlasTestsShellRuns.ProvideIn(GScope, RunParts);
  // „Vergleichen“ (#1779) im Befund-Hover und auf der Kachel „Testergebnisse“.
  ProvideValues(GScope);
  // Balken der Testabdeckung (#275) und Ergebnisse des Mutationslaufs (#1460) in der Rinne.
  ProvideGutterMarks(GScope, ModuleScope);
  ProvideSettingsSections;
  // Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor (#2654).
  ProvideUnitProfileSection(GScope, CurrentTests);
  Result := True;
end;

/// <summary>Dienste von Base lösen (Regel 3).</summary>
procedure ReleaseModule;
begin
  TAtlasTestsShellServices.Release;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasTestsModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
