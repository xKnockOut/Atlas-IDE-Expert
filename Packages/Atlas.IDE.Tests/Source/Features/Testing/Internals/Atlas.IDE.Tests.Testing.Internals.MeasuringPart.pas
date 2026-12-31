/// <summary>Serien, Benchmarks und Spuren der Tests: Lebensdauer, Kontextmenü des Testfensters und Befehle.</summary>
/// <remarks>
/// Serien (#1782), Benchmarks (#2622) und Spuren der Tests (#2625); Testing.Internals.Session startet und stoppt sie
/// mit dem Läufer:
/// - der Abbruchwunsch der Serien, den der Prozessläufer liest, und die Serien, Messungen und Spuren selbst,
/// - ihre Einträge im Kontextmenü des Fensters „Atlas-Tests“ (Atlas.IDE.Tests.Testing.Internals.ExplorerSeries),
/// - die Befehle „Test am Cursor N-mal ausführen“, „Tests der Klasse in zufälliger Reihenfolge ausführen“, „Mit dieser
///   Reihenfolge erneut ausführen“, „Testserie abbrechen“, „Benchmark messen“, „Tests mit Spurensuche ausführen“ und
///   „Verursacher des Fehlschlags suchen“ (#2400) mit ihrer Sichtbarkeit; die Suche selbst legt
///   Atlas.IDE.Tests.Testing.Internals.ResultsPart an, die nach dem verursachenden Commit und Block (#3932, #4003)
///   Atlas.IDE.Tests.Testing.Internals.BreakingPart,
/// - ihre Ergebnisse an der Testmarke der Lens (MeasuringCompareHooks).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MeasuringPart;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Tests.Testing.Internals.ExplorerSeries;

/// <summary>Abbruchwunsch der Serien für den Prozessläufer (Testing.Internals.Session); beim ersten Aufruf
/// angelegt, vor StartMeasuring. Der Läufer hält ihn, solange er lebt.</summary>
function MeasuringStop: TAtlasIdeTestStop;
/// <summary>Serien, Benchmarks, Spuren, die Suchen nach Verursacher (#2400), Commit (#3932) und Block (#4003) und ihre
/// Einträge im Fenster anlegen; AScope, ATests, AOutput und ADebugger leben länger; nach StartResults.</summary>
procedure StartMeasuring(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  ADebugger: TAtlasIdeTestDebugger);
/// <summary>Spuren, Benchmarks und Serien freigeben; nach Fenster und Lens, die auf sie zeigen, vor dem Läufer, dessen
/// Ende sie erwarten.</summary>
procedure StopMeasuring;
/// <summary>Einträge für das Kontextmenü des Fensters „Atlas-Tests“; nach StartMeasuring.</summary>
function MeasuringMenu: TAtlasIdeExplorerSeries;
/// <summary>Ergebnis der Serie (#1782) und des Benchmarks (#2622) an der Testmarke und der Knopf „Benchmark
/// messen“ in AHooks eintragen; nach StartMeasuring.</summary>
procedure MeasuringCompareHooks(var AHooks: TAtlasTestCompareHooks);
/// <summary>Sind die Befehle der Serien sichtbar (Tests ausführen an, Serien angelegt)?</summary>
function SeriesVisible: Boolean;
/// <summary>Ist „Erneut mischen“ sichtbar (eine gemischte Serie lässt sich wiederholen)?</summary>
function ShuffleAgainVisible: Boolean;
/// <summary>Ist „Serie abbrechen“ sichtbar: Serie, eine der Suchen oder Rest eines geteilten Laufs
/// läuft?</summary>
function CancelSeriesVisible: Boolean;
/// <summary>Ist „Verursacher suchen“ sichtbar (tests.bisect an)?</summary>
function FindCulpritVisible: Boolean;
/// <summary>Test an der Schreibmarke N-mal ausführen.</summary>
procedure RepeatTest;
/// <summary>Tests der Unit an der Schreibmarke in gemischter Reihenfolge ausführen.</summary>
procedure ShuffleTests;
/// <summary>Letzte gemischte Serie in neuer Reihenfolge wiederholen.</summary>
procedure ShuffleTestsAgain;
/// <summary>Abbrechen, was gerade läuft: Rest eines geteilten Laufs, eine der Suchen oder die Serie.</summary>
procedure CancelSeries;
/// <summary>Ist „Benchmark messen“ sichtbar (Benchmark an der Schreibmarke, keine Messung im Gange)?</summary>
function BenchmarkVisible: Boolean;
/// <summary>Benchmark an der Schreibmarke messen.</summary>
procedure MeasureBenchmark;
/// <summary>Ist „Spuren der Tests suchen“ sichtbar (keine Spurensuche im Gange)?</summary>
function TracesVisible: Boolean;
/// <summary>Spuren der Tests an der Schreibmarke suchen.</summary>
procedure TraceTests;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.BenchmarkRun,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Traces,
  Atlas.IDE.Tests.Testing.Internals.TracesRun,
  Atlas.IDE.Tests.Testing.Internals.BreakingPart,
  Atlas.IDE.Tests.Testing.Internals.ResultsPart;

var
  /// <summary>Serien und ihr Abbruchwunsch, den der Prozessläufer liest; GStopRef hält ihn.</summary>
  GStop: TAtlasIdeTestStop;
  GStopRef: IInterface;
  GTests: TAtlasIdeTests;
  GSeries: TAtlasIdeTestSeries;
  /// <summary>Benchmark-Messungen (#2622) über die Serien.</summary>
  GBenchmark: TAtlasIdeTestBenchmark;
  /// <summary>Spuren der Tests (#2625): Schnappschüsse zwischen den Läufen einer Serie.</summary>
  GTraces: TAtlasIdeTestTraces;
  GMenu: TAtlasIdeExplorerSeries;

function MeasuringStop: TAtlasIdeTestStop;
begin
  if GStop = nil then
  begin
    GStop := TAtlasIdeTestStop.Create;
    GStopRef := GStop;
  end;
  Result := GStop;
end;

procedure StartMeasuring(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  ADebugger: TAtlasIdeTestDebugger);
begin
  GTests := ATests;
  // Tests N-mal bzw. in zufälliger Reihenfolge (#1782): Läufe im Hintergrund über den Läufer.
  GSeries := TAtlasIdeTestSeries.Create(ATests, AOutput, MeasuringStop);
  // Benchmarks (#2622): Messungen über die Serien, Speicher je Testprojekt.
  GBenchmark := TAtlasIdeTestBenchmark.Create(ATests, GSeries);
  // Spuren (#2625): Dateien und Registry vor und nach jedem Test; die Registry-Quelle gibt es nur unter Windows.
  GTraces := TAtlasIdeTestTraces.Create(ATests, GSeries,
    TArray<IAtlasTraceSource>.Create(TAtlasTraceFiles.Create, TAtlasTestsRunHost.NewRegistryTraces));
  // Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400): stille Läufe mit demselben Abbruchwunsch.
  StartBisect(ATests, AOutput, MeasuringStop, ADebugger);
  // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen: in einem Serverprozess.
  StartBreaking(AScope, ATests, ADebugger);
  GMenu := TAtlasIdeExplorerSeries.Create(ATests, GSeries, GBenchmark, GTraces, Bisect(), BreakingSearch());
end;

procedure StopMeasuring;
begin
  // Einträge, Spuren, Messungen, dann die Serie, die ihr Ende meldet; der Läufer hält den Abbruchwunsch selbst weiter.
  FreeAndNil(GMenu);
  StopBreaking;
  StopBisect;
  FreeAndNil(GTraces);
  FreeAndNil(GBenchmark);
  FreeAndNil(GSeries);
  GTests := nil;
  GStop := nil;
  GStopRef := nil;
end;

function MeasuringMenu: TAtlasIdeExplorerSeries;
begin
  Result := GMenu;
end;

procedure MeasuringCompareHooks(var AHooks: TAtlasTestCompareHooks);
begin
  // Serie (#1782): ihr Ergebnis an der Marke.
  AHooks.Series := GSeries.MarkOf;
  // Benchmark (#2622): Knopf „Benchmark messen“ und sein Ergebnis an der Marke.
  AHooks.Measure := GBenchmark.MeasureSelection;
  AHooks.BenchmarkMark := GBenchmark.MarkOf;
end;

{ Serien (#1782) }

function SeriesVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and (GSeries <> nil);
end;

function ShuffleAgainVisible: Boolean;
begin
  Result := SeriesVisible and GSeries.CanShuffleAgain;
end;

function CancelSeriesVisible: Boolean;
begin
  // Der Rest eines geteilten Laufs (#2401) lässt sich über denselben Befehl abbrechen.
  Result := SeriesVisible and (GSeries.Running or BisectRunning or BreakingRunning or
    GTests.Report.RestPending);
end;

function FindCulpritVisible: Boolean;
begin
  Result := SeriesVisible and TAtlasTestingSettings.Current.TestsBisect;
end;

procedure RepeatTest;
begin
  if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.RepeatAtCursor);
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
  if (GTests <> nil) and GTests.Report.RestPending then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GTests.Report.CancelRest);
  end
  else if BisectRunning then
  begin
    CancelBisect;
  end
  else if BreakingRunning then
  begin
    CancelBreaking;
  end
  else if GSeries <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSeries.Cancel);
  end;
end;

{ Benchmark (#2622) und Spuren (#2625) }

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

end.
