/// <summary>Modul Tests: einzige Unit, die den Testläufer und seine Teile erzeugt und das Modul bei Base
/// anmeldet.</summary>
/// <remarks>
/// Modul Tests (#1455): einzige Unit, die den Testläufer für DUnitX
/// (#69), „Test am Cursor ausführen bzw. debuggen“ (#585), die Code Lens der
/// Tests und „Betroffene Tests ausführen“ (#1353) erzeugt: als Provider des Features Testing
/// (Atlas.IDE.Tests.Testing.Providers.Service). Sie meldet in ihrer
/// Initialisierung das Modul „atlas.tests“ (Modulschalter tests, #1454) bei
/// der Registry von Base an und stellt über dessen Scope bereit:
/// - den Teil Tests der Feature-Tabelle,
/// - Befehle (Palette), die Einträge „Betroffene Tests ausführen“,
///   „Veraltete Tests ausführen“ (#1770), „Erwartet und erhalten
///   vergleichen“ (#1779), „Langsamste Tests zeigen“ (#1772), „Wackelnde
///   Tests zeigen“ (#1773, Atlas.IDE.Tests.Testing.Internals.FlakyRuns) und
///   „Liegengebliebene .received-Dateien löschen“ (#1881) im Atlas-Menü,
///   „TestCase-Tabelle bearbeiten …“ (#1879) in der Palette und im
///   Kontextmenü einer Testunit, das Fenster „Atlas-Tests“ (#1776, Ansicht,
///   Atlas-Menü, Palette; Atlas.IDE.Tests.Testing.Internals.ExplorerController) mit Testlisten (#2167,
///   Atlas.IDE.Tests.Testing.Internals.ListCommands; „Testliste ausführen: &lt;Name&gt;“ in der Palette, Taste
///   tests.lists.runKey für die zuletzt benutzte), der Teststand in der
///   Statusleiste (#1777, Atlas.IDE.Tests.Testing.Internals.StatusItem), „Test ausführen“/„Test debuggen“ im
///   Kontextmenü und „Tests dieser Unit ausführen“ im Kontextmenü der
///   Projektverwaltung (#1817: Testunits der gewählten Units nach Namen in der
///   Projektgruppe, nur solche
///   mit Fixtures; ohne eine meldet das Modul es in der Meldungsansicht) und
///   den Assistenten „DUnitX-Testunit zu Unit …“ in Datei › Neu › Weitere
///   (#1821: Unit der Projektgruppe wählen, die Unit im Editor vorgewählt;
///   angelegt wie „Zur Testunit wechseln“ von Base), „Leckprüfung
///   einrichten …“ im Kontextmenü der Projektverwaltung und in der Palette
///   (#1880, Atlas.IDE.Tests.Testing.Internals.LeakSetupCommand) und „Test aus
///   dem Debug-Halt anlegen …“ (#1873, über Atlas.IDE.Tests.Testing.Internals.CasesPart; Palette,
///   Kontextmenü beim Debuggen, Knopf der Exception-Leiste über die Kennung),
///   „Test am Cursor N-mal ausführen …“, „Tests der Klasse in zufälliger
///   Reihenfolge ausführen“, „Mit dieser Reihenfolge erneut ausführen“ und
///   „Testserie abbrechen“ (#1782, Atlas.IDE.Tests.Testing.Internals.SeriesRun; Kontextmenü einer
///   Testunit und Palette; der Prozessläufer fragt den Abbruch der Serie ab) und „Benchmark messen“ (#2622,
///   Testing.Internals.BenchmarkRun; nur mit einem Benchmark am Cursor, dazu der Knopf der Testlinse und der
///   Eintrag im Fenster „Atlas-Tests“) und „Tests mit Spurensuche ausführen“ (#2625,
///   Testing.Internals.TracesRun; Dateien und Registry vor und nach jedem Test, Fenster mit Spuren und Aufräumen)
///   und „Verursacher des Fehlschlags suchen …“ (#2400, Testing.Internals.BisectRun; stille Läufe, tests.bisect;
///   derselbe Abbruch),
/// - die Marke „getestet von“ an Methoden normaler Units (#1778),
/// - die Ablage des letzten Testlaufs für KI-Assistenten (#2409, tests.lastRun; Testing.Internals.LastRunStore),
/// - die Schicht der Testabdeckung in der Rinne (#275, IAtlasGutterLayer) mit den Befehlen „Testabdeckung laden …“
///   und „Testabdeckung ausblenden“; ihr Zustand ist ein eigener Teil der Feature-Tabelle (läuft auch ohne
///   tests.run, solange tests.coverage an ist),
/// - den Mutationslauf (#1460, tests.mutation; Testing.Internals.MutationRun) mit den Befehlen „Mutationen der
///   Methode prüfen“, „… der Unit“, „… geänderter Methoden“ und „Mutationslauf abbrechen“ (Palette, Atlas-Menü,
///   Kontextmenü normaler Units) und seine Schicht in der Rinne (Atlas.IDE.Tests.Testing.Internals.MutationMarks),
/// - Hörer für Einstellungen und bewertete Builds (Tests nach dem Build) und für
///   gespeicherte Dateien (betroffene Tests im Hintergrund, #1775),
/// - IAtlasTestRunner (Base: Auswirkungsanalyse #1120, Willkommensseite) und
///   IAtlasTestsSource (Atlas.IDE.Base.Foundation.Tests, Willkommensseite); das Ende eines
///   Laufs schreibt das Modul in die Projekt-Zusammenfassung von Base
///   (TAtlasIdeProjectSummaries, #69) und meldet es jedem IAtlasTestsListener,
/// - IAtlasTestValues (#1779): „Vergleichen“ im Befund-Hover von Base und auf
///   der Kachel „Testergebnisse“ der Willkommensseite,
/// - den Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor (#2654, IAtlasUnitProfileSection,
///   Atlas.IDE.Tests.Testing.Adapters.Profile).
/// Gebaut wird über den Läufer der Builds auf Auftrag der Build-Pipeline
/// (IAtlasBuildJobs aus Atlas.IDE.Base.Foundation.BuildPipeline, ohne Modul nicht), die
/// Probleme gehen an das Problemfenster von Base; die fehlgeschlagenen Tests des
/// letzten Laufs liest das Modul aus den Projektdateien (TAtlasProjectSummaries),
/// auch ohne Willkommensseite.
/// Diese Haken stehen in Atlas.IDE.Tests.Testing.Internals.RunHooks, Anlegen und Freigeben der Teile in
/// Atlas.IDE.Tests.Testing.Internals.Session, die Befehle in Atlas.IDE.Tests.Shell.Commands. Die Modulklasse
/// (Adapters.Module), die Läufe (Adapters.Runs) und die Werte für „Vergleichen“ (Adapters.Values) erzeugt die Unit
/// nur.
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).</remarks>
unit Atlas.IDE.Tests.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Adapters.Module,
  Atlas.IDE.Tests.Adapters.Runs,
  Atlas.IDE.Tests.Adapters.Values,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Contract.Service,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow,
  Atlas.IDE.Tests.Testing.Providers.Service,
  Atlas.IDE.Tests.Testing.Adapters.Catalog,
  Atlas.IDE.Tests.Testing.Adapters.Profile,
  Atlas.IDE.Tests.Shell.Commands,
  Atlas.IDE.Tests.Shell.Explorer,
  Atlas.IDE.Tests.Adapters.GutterMarks,
  Atlas.IDE.Tests.Shell.Menus,
  Atlas.IDE.Tests.Shell.Services,
  Atlas.IDE.Tests.Shell.SettingsParts;

var
  GScope: IAtlasModuleScope;
  /// <summary>Lebensdauer des Features Testing; nil, solange das Modul nicht angemeldet ist.</summary>
  GLifetime: IAtlasTestsLifetime;

/// <summary>Scope des Moduls für die Anfragen des Features an den Server; nil vor dem Anmelden.</summary>
function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
end;

{ Haken der Modulklasse, je eine Routine: Gemeinsame Rahmen anonymer Methoden halten sich sonst fest. }

function CommandsOf(const ACommands: IAtlasTestsCommands;
  const ALists: IAtlasTestsLists): TFunc<TArray<TAtlasModuleCommand>>;
begin
  Result :=
    function: TArray<TAtlasModuleCommand>
    begin
      // Testlisten (#2167): je Liste ein Befehl, mit tests.lists.
      Result := TestsCommands(ACommands) + ListCommands(ALists);
    end;
end;

function KeysOf(const ALists: IAtlasTestsLists): TFunc<TArray<TAtlasModuleKey>>;
begin
  Result :=
    function: TArray<TAtlasModuleKey>
    begin
      Result := ListKeys(ALists);
    end;
end;

function ApplySettingsOf(const ALifetime: IAtlasTestsLifetime): TProc;
begin
  Result :=
    procedure
    begin
      ALifetime.ApplySettings;
    end;
end;

function ThemeChangedOf(const ALifetime: IAtlasTestsLifetime): TProc;
begin
  Result :=
    procedure
    begin
      ALifetime.ThemeChanged;
    end;
end;

function ModuleHooks(const ALifetime: IAtlasTestsLifetime; const ACommands: IAtlasTestsCommands;
  const ALists: IAtlasTestsLists): TAtlasTestsModuleHooks;
begin
  Result := Default(TAtlasTestsModuleHooks);
  Result.Commands := CommandsOf(ACommands, ALists);
  Result.MenuEntries := TestsMenuEntries;
  Result.Keys := KeysOf(ALists);
  Result.ApplySettings := ApplySettingsOf(ALifetime);
  Result.ThemeChanged := ThemeChangedOf(ALifetime);
end;

{ Teile der Feature-Tabelle }

/// <summary>DUnitX-Tests (#69): nur im normalen Start und solange TestRun an ist.</summary>
function RunsPart(const ALifetime: IAtlasTestsLifetime): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('Tests',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.TestRun;
    end,
    function: Boolean
    begin
      Result := ALifetime.RunsStarted;
    end,
    procedure
    begin
      ALifetime.StartRuns;
    end,
    procedure
    begin
      ALifetime.StopRuns;
    end);
end;

/// <summary>Testabdeckung (#275): liest nur einen Bericht, baut und startet nichts; unabhängig von tests.run.
/// </summary>
function CoveragePart(const ALifetime: IAtlasTestsLifetime): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('TestCoverage',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasSettings.Current.TestCoverage;
    end,
    function: Boolean
    begin
      Result := ALifetime.CoverageStarted;
    end,
    procedure
    begin
      ALifetime.StartCoverage;
    end,
    procedure
    begin
      ALifetime.StopCoverage;
    end);
end;

{ Anmeldung }

/// <summary>Verträge, die der Provider AService über Adapter erfüllt.</summary>
procedure ProvideAdapters(AService: TAtlasTestsService);
var
  mRuns: IInterface;
begin
  // Läufe, Build und Speichern; Karte Tests (#763) und Schnellaktionen (#764) der Willkommensseite.
  mRuns := TAtlasTestsRuns.Create(AService) as IAtlasTestRunner;
  GScope.Provide(IAtlasBuildVerdictListener, mRuns);
  GScope.Provide(IAtlasFollowsSaves, mRuns);
  GScope.Provide(IAtlasTestRunner, mRuns);
  GScope.Provide(IAtlasTestsSource, mRuns);
  // Tests nach Namen für andere Module (#2644).
  GScope.Provide(IAtlasTestCatalog, TAtlasIdeTestCatalog.Create as IAtlasTestCatalog);
  // „Vergleichen“ (#1779) im Befund-Hover und auf der Kachel „Testergebnisse“.
  GScope.Provide(IAtlasTestValues, TAtlasTestsValues.Create(AService) as IAtlasTestValues);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mService: TAtlasTestsService;
  mModule: TAtlasTestsModule;
  mRef: IInterface;
  mWindow: IAtlasTestsExplorerWindow;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasTestsModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mService := TAtlasTestsService.Create;
  GLifetime := mService;
  // Ein Fenster „Atlas-Tests“ je Anmeldung: für das Feature und für die Aktivitätsleiste.
  mWindow := TAtlasIdeTestsExplorerWindow.Create;
  GLifetime.Attach(TestingServices(ModuleScope, mWindow));
  mModule := TAtlasTestsModule.Create(ModuleHooks(mService, mService, mService));
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Provide(IAtlasFeaturePart, RunsPart(mService));
  GScope.Provide(IAtlasFeaturePart, CoveragePart(mService));
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasActivityItem, ExplorerActivityItem(mService, mWindow));
  ProvideAdapters(mService);
  // Balken der Testabdeckung (#275) und Ergebnisse des Mutationslaufs (#1460) in der Rinne.
  ProvideGutterMarks(GScope, mService);
  ProvideSettings(GScope, mService);
  // Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor (#2654).
  GScope.Provide(IAtlasUnitProfileSection, TAtlasTestsProfileSection.OverRuns(GScope));
  Result := True;
end;

/// <summary>Dienste von Base lösen (Regel 3).</summary>
procedure ReleaseModule;
begin
  if GLifetime <> nil then
  begin
    GLifetime.Detach;
    GLifetime := nil;
  end;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasTestsModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  TAtlasModuleHost.Load(TAtlasTestsModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasTestsModule.cModuleId, HInstance, UnregisterModule);

end.
