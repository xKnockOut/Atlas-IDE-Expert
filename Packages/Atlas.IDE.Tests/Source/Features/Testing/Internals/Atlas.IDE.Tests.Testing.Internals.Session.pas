/// <summary>Lebensdauer des Testläufers und aller Teile, die mit ihm leben, in ihrer Reihenfolge.</summary>
/// <remarks>
/// StartTests legt Ausgabe, Läufer (#69), Auswertungen, Debugger-Teil (#585), Serien, Fenster „Atlas-Tests“ (#1776),
/// Marken im Editor, Testfälle, betroffene Tests (#1353, beim Speichern #1775) und Mutationslauf (#1460) an, StopTests
/// gibt sie in der Gegenrichtung ihrer Abhängigkeiten frei. Dazu der Stand der gelesenen Testunits: Die Testliste
/// (Testing.Adapters.Catalog) braucht ihn ab der Anmeldung, Läufer und Fenster nur, solange die Tests laufen; er lebt
/// deshalb von AttachHost bis DetachHost. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Session;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.OnSaveRuns,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

/// <summary>Beim Anmelden: Dienste AServices setzen und den Stand der Testunits anlegen.</summary>
procedure AttachHost(const AServices: TAtlasTestsHostServices);
/// <summary>Beim Abmelden: Stand der Testunits und Dienste loslassen (Modulregel 3).</summary>
procedure DetachHost;
/// <summary>Testläufer und seine Teile anlegen; nach AttachHost.</summary>
procedure StartTests;
/// <summary>Teile und Testläufer freigeben; auch nach einem abgebrochenen StartTests.</summary>
procedure StopTests;
/// <summary>Testläufer; nil, solange „Tests ausführen“ aus ist.</summary>
function CurrentTests: TAtlasIdeTests;
/// <summary>Debugger-Teil (#585); nil ohne Läufer.</summary>
function CurrentDebugger: TAtlasIdeTestDebugger;
/// <summary>Tests beim Speichern (#1775); nil ohne Läufer.</summary>
function CurrentOnSave: TAtlasIdeTestsOnSave;
/// <summary>Gelesene Units der Testprojekte: Text aus dem Editor, sonst von der Platte; nil, solange das Modul nicht
/// angemeldet ist.</summary>
function CurrentScans: IAtlasTestUnitScans;
/// <summary>Scope des Moduls für Anfragen an den Server; nil, solange es nicht angemeldet ist.</summary>
function ModuleScope: IAtlasModuleScope;
/// <summary>Geänderte Einstellungen auf alle laufenden Teile anwenden.</summary>
procedure ApplySessionSettings;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Internals.Affected,
  Atlas.IDE.Tests.Testing.Internals.CasesPart,
  Atlas.IDE.Tests.Testing.Internals.CoveredByMarks,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.ExplorerPart,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.LensMarks,
  Atlas.IDE.Tests.Testing.Internals.MeasuringPart,
  Atlas.IDE.Tests.Testing.Internals.MutationPart,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.ResultsPart,
  Atlas.IDE.Tests.Testing.Internals.RunHooks,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun;

var
  GOutput: TAtlasIdeTestsOutput;
  GTests: TAtlasIdeTests;
  GOnSave: TAtlasIdeTestsOnSave;
  GDebugger: TAtlasIdeTestDebugger;
  GScans: IAtlasTestUnitScans;

procedure AttachHost(const AServices: TAtlasTestsHostServices);
begin
  TAtlasTestsHost.Use(AServices);
  GScans := TAtlasTestUnitScans.Create(TAtlasIdeFiles.LineReader(), nil);
end;

procedure DetachHost;
begin
  GScans := nil;
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
end;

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

function CurrentScans: IAtlasTestUnitScans;
begin
  Result := GScans;
end;

function ModuleScope: IAtlasModuleScope;
begin
  Result := TAtlasTestsHost.Scope;
end;

{ Prozessläufer }

/// <summary>Abbruch des Läufers (ACancelled, Entladen) oder der Serie (AStop, #1782); AKeep hält AStop am Leben,
/// solange der Thread des Laufs fragt.</summary>
function StopOrCancelled(const ACancelled: TFunc<Boolean>; AStop: TAtlasIdeTestStop;
  const AKeep: IInterface): TFunc<Boolean>;
var
  mCancelled: TFunc<Boolean>;
  mStop: TAtlasIdeTestStop;
  mKeep: IInterface;
begin
  mCancelled := ACancelled;
  mStop := AStop;
  mKeep := AKeep;
  Result :=
    function: Boolean
    begin
      Result := ((mKeep <> nil) and mStop.Requested) or (Assigned(mCancelled) and mCancelled());
    end;
end;

/// <summary>Prozessläufer des Hosts für das Testprogramm; bricht auch ab, wenn eine Serie abgebrochen wird (AStop,
/// #1782).</summary>
function ProcessRunner(AStop: TAtlasIdeTestStop): TAtlasTestsRunnerFactory;
var
  mFactory: TAtlasTestsRunnerFactory;
  mStop: TAtlasIdeTestStop;
  mKeep: IInterface;
begin
  // Die Fabrik jetzt merken: Läufe fragen sie aus ihrem Thread.
  mFactory := TAtlasTestsRunHost.RunnerFactory();
  mStop := AStop;
  mKeep := AStop;
  Result :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := mFactory(StopOrCancelled(ACancelled, mStop, mKeep));
    end;
end;

{ Betroffene Tests (#1353) }

/// <summary>Tests ATests aus AFileName ausführen, solange es den Läufer gibt.</summary>
procedure AffectedRunTests(const AFileName: string; const ATests: TArray<string>);
begin
  if GTests <> nil then
  begin
    GTests.RunTests(AFileName, ATests, False);
  end;
end;

/// <summary>Alle Tests ausführen, solange es den Läufer gibt.</summary>
procedure AffectedRunAll;
begin
  if GTests <> nil then
  begin
    GTests.RunAll;
  end;
end;

/// <summary>Testprojekt für den Hook bestimmen und an AThen geben.</summary>
procedure AffectedResolveTarget(const AThen: TAtlasAffectedTargetProc);
begin
  if GTests <> nil then
  begin
    ResolveTestTarget(GTests, AThen);
  end;
end;

/// <summary>Frage nach dem Pfad des Servers.</summary>
function ServerPathOf: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := TAtlasTestsHost.ServerPath;
    end;
end;

/// <summary>Haken der betroffenen Tests: Läufe, Ziel des Hooks und Pfad des Servers.</summary>
function AffectedHooks: TAtlasAffectedTestsHooks;
begin
  Result := Default(TAtlasAffectedTestsHooks);
  Result.RunTests := AffectedRunTests;
  Result.RunAll := AffectedRunAll;
  Result.ResolveTarget := AffectedResolveTarget;
  Result.ServerPath := ServerPathOf();
end;

{ Marken im Editor }

/// <summary>Den oberen Editor neu zeichnen lassen.</summary>
function Repainter: TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeEditorRefresh.RepaintTop;
    end;
end;

/// <summary>Vergleich, Serie und Benchmark an der Testmarke.</summary>
function LensCompare: TAtlasTestCompareHooks;
begin
  // Knopf „Vergleichen“ der Testmarke (#1779); die Lens lebt kürzer als der Vergleich.
  Result := ResultCompareHooks;
  // Serie (#1782) und Benchmark (#2622): ihr Ergebnis an der Marke und der Knopf „Benchmark messen“.
  MeasuringCompareHooks(Result);
end;

/// <summary>Test-Lens mit Knopf „Tabelle“ (#1879), „getestet von“ (#1778) und „n von m“ (#1783) anlegen und vom Host
/// zeichnen lassen.</summary>
procedure ShowLenses;
var
  mModels: TAtlasTestsLensModels;
  mCoveredBy: TAtlasTestsCoveredByMarks;
begin
  mModels := Default(TAtlasTestsLensModels);
  mModels.Tests := TAtlasTestsLensMarks.Create(GTests, GDebugger, StateQueries(StaleKeys()), LensCompare,
    OpenCaseTable, Repainter());
  // „getestet von“ und „n von m“ aus derselben Antwort.
  mCoveredBy := TAtlasTestsCoveredByMarks.Create(GTests, ModuleScope, StaleKeys(), Repainter());
  mModels.CoveredBy := mCoveredBy;
  mModels.Untested := mCoveredBy.UntestedModel;
  TAtlasTestsRunHost.ShowLenses(mModels);
end;

{ Lebensdauer }

procedure StartTests;
var
  mScope: IAtlasModuleScope;
begin
  mScope := TAtlasTestsHost.Scope;
  GOutput := TAtlasIdeTestsOutput.Create;
  GTests := TAtlasIdeTests.Create(ProcessRunner(MeasuringStop), GOutput, GScans);
  GTests.OnBuild := BuildForTests;
  GTests.Report.OnProblems := ShowProblems;
  GTests.Report.OnFinished := AnnounceTests;
  GTests.Report.OnLastFailed := LastFailed;
  // Auswertungen nach dem Lauf: veraltete Ergebnisse, letzter Testlauf, Vergleich, langsamste Tests.
  StartResults(GTests);
  // Einzelner Test ausführen bzw. debuggen (#585), auch aus dem Kontextmenü und der Lens.
  GDebugger := TAtlasIdeTestDebugger.Create(GTests);
  // Serien (#1782), Benchmarks (#2622) und Spuren (#2625): Läufe im Hintergrund über den Läufer.
  StartMeasuring(mScope, GTests, GOutput, GDebugger);
  // Wackelnde Tests (#1773), Fenster „Atlas-Tests“ (#1776), Testlisten (#2167) und Teststand (#1777); das Fenster
  // hängt sich als OnReported an, die wackelnden Tests reichen den Lauf an die langsamsten Tests weiter.
  StartExplorer(mScope, GTests, GDebugger, MeasuringMenu, StaleKeys(), ResultsReported());
  // Lauf ging schief (#2467): Fenster „Atlas-Tests“ öffnen.
  GOutput.OnEnded := ExplorerRunEnded;
  // Test-Lens mit Knopf „Tabelle“ (#1879) und Marke „getestet von“ an Methoden normaler Units (#1778).
  ShowLenses;
  // TestCase-Tabelle (#1879): Befehl und Marke „Tabelle“ der Lens; Grenzfälle (#2173) vorn in OnReported.
  // Ungetestete Methoden des Projekts (#1783) ebenda.
  StartCases(mScope, GTests, GDebugger, GOutput, ModuleScope);
  TAtlasIdeAffectedTests.Install(AffectedHooks);
  // Betroffene Tests beim Speichern (#1775): im Hintergrund über den Läufer.
  GOnSave := TAtlasIdeTestsOnSave.Create(GTests, GOutput);
  // Mutationslauf (#1460): Projektwahl und Ausgabe des Läufers, eigener Prozessläufer, Build des Schattenprojekts.
  StartMutation(mScope, GTests, GOutput, ProcessRunner(MeasuringStop));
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
    GTests.Report.OnReported := nil;
  end;
  // Der Teststand (#1777) liest aus dem Fenster „Atlas-Tests“ (#1776), das auf Läufer und Debugger-Teil zeigt:
  // vor allen. Vorher erreicht das Ende eines Laufs das Fenster nicht mehr (#2467).
  if GOutput <> nil then
  begin
    GOutput.OnEnded := nil;
  end;
  StopExplorer;
  TAtlasTestsRunHost.HideLenses;
  // Spuren (#2625), Benchmark (#2622) und Serie (#1782) nach Fenster und Lens, die auf sie zeigen; die Messungen vor
  // der Serie, die ihr Ende meldet; beide vor dem Läufer, dessen Ende sie erwarten.
  StopMeasuring;
  StopCases(GTests);
  FreeAndNil(GDebugger);
  // Wackelnde Tests (#1773) nach Fenster und Lens, die sie abfragen.
  StopFlakyTests;
  StopResults;
  try
    FreeAndNil(GTests);
    FreeAndNil(GOutput);
  finally
    ClearProblems;
  end;
end;

procedure ApplySessionSettings;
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

end.
