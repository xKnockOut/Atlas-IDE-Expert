unit Atlas.Plugin.Settings.StoreIo.BuildDebug.Tests;

// Tests der Einstellungen für Debugger und Build.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.ModuleRules.TestSupport;

type
  /// <summary>Einstellungen von Debugger und Build.</summary>
  [TestFixture]
  TAtlasBuildDebugSettingsTests = class
  private
    /// <summary>Grenzen aller Module, wie im Plugin.</summary>
    FRules: TAllModuleRules;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DebugVisualizerOptions;
    [Test]
    procedure DebugDisplayRuleOptions;
    [Test]
    procedure DebugStepIntoTargetOptions;
    [Test]
    procedure DebugBreakOnNextEventOptions;
    [Test]
    procedure DebugBreakpointOptions;
    [Test]
    procedure DebugStepFilterOptions;
    /// <summary>Release-Build-Wächter (#533): build.releaseGuard, build.gate, build.releaseConfigs und
    /// build.releaseChecks mit Vorgaben, Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure ReleaseGuardOptions;
    [Test]
    procedure TasksOptions;
    /// <summary>Prüfung vor dem Compile (#529): build.gateTimeoutMs mit Vorgabe, Grenzen, Speichern und Laden.
    /// </summary>
    [Test]
    procedure BuildGateTimeoutOption;
    /// <summary>Vergleich mit dem letzten Build (#2637): build.summary.compare an, Schwellen 10 und 50 Prozent mit
    /// Grenzen, Speichern und Laden.</summary>
    [Test]
    procedure BuildSummaryCompareOptions;
    /// <summary>Blockierten Build einmal mit Grund übersteuern (#2639, build.gateOverride) und Begleitänderungen
    /// prüfen (#3921, build.gateCoChange): Vorgabe an, Speichern und Laden.</summary>
    [Test]
    procedure BuildGateOverrideOption;
    /// <summary>SDK und Bereitstellung prüfen (#2659): buildPipeline.sdkCheck (Vorgabe an) und
    /// buildPipeline.deploymentCheck (Vorgabe warn), Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure DeliveryCheckOptions;
    /// <summary>Seite „Auslieferung“ (#2661): buildPipeline.delivery (Vorgabe an) und .checks (Vorgabe leer),
    /// Trimmen, Speichern und Laden.</summary>
    [Test]
    procedure DeliveryPageOptions;
    /// <summary>Abschnitt „Build-Ereignisse“ (#3950): buildPipeline.buildEvents (Vorgabe an), Speichern und Laden.
    /// </summary>
    [Test]
    procedure BuildEventsViewOption;
    /// <summary>Stufe der Prüfung je Branch (#2634): build.gateByBranch mit Vorgabe (leer), Normalisieren, Speichern
    /// und Laden.</summary>
    [Test]
    procedure BuildGateByBranchOption;
    /// <summary>Schranke für Hinweise und Warnungen (#530): build.summary und build.warningsAsErrors mit Vorgaben,
    /// Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure BuildSummaryOptions;
    /// <summary>Beim Öffnen bauen: build.onOpen, build.onOpenKind, build.onOpenScope, build.onOpenDelayMs und
    /// build.onOpenExclude mit Vorgaben, Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure BuildOnOpenOptions;
    /// <summary>Sauber neu bauen (#569): build.autoRebuild mit Vorgabe ask, Unbekanntes wird ask, gespeichert und
    /// geladen.</summary>
    [Test]
    procedure AutoRebuildOption;
    /// <summary>Auslöser des Bau-Zwillings (#2303): build.twin.trigger mit Vorgabe manual, Normalisieren, Speichern
    /// und Laden.</summary>
    [Test]
    procedure TwinTriggerOption;
    /// <summary>build.twin.way: Vorgabe auto, Groß-/Kleinschreibung egal, Unbekanntes = auto (#2303).</summary>
    [Test]
    procedure TwinWayOption;
    [Test]
    procedure TwinSnapshotOption;
    /// <summary>Laufendes Programm vor dem Build beenden (#551): build.stopRunningProgram mit Vorgabe ask,
    /// Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure StopRunningProgramOption;
    [Test]
    procedure VersionInfoOptions;
    /// <summary>Marken an den Editor-Reitern (#563): build.tabMarkers mit Vorgabe all, Normalisieren, Speichern und
    /// Laden.</summary>
    [Test]
    procedure TabMarkersOption;
    /// <summary>Trennzeichen des CSV-Exports im Fenster „Atlas Components“ (#3886): build.componentsCsvSeparator mit
    /// Vorgabe leer (Listentrennzeichen des Systems), Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure ComponentsCsvSeparatorOption;
    /// <summary>Ereignisprotokoll (#580): debug.eventLog an, debug.eventLogColors mit Vorgabe, Speichern und Laden.
    /// </summary>
    [Test]
    procedure EventLogOptions;
    /// <summary>Spalte „Stelle“ (#4002): debug.eventLog.findOutputSite an, debug.eventLog.outputRoutines leer,
    /// getrimmt, gespeichert und geladen.</summary>
    [Test]
    procedure EventLogSiteOptions;
    /// <summary>Logpunkte (#583): an, Präfix getrimmt, gespeichert und geladen.</summary>
    [Test]
    procedure LogpointOptions;
    /// <summary>Fenster „Kein Quelltext“ (#869): an, Liste getrimmt, gespeichert und geladen.</summary>
    [Test]
    procedure NoSourceOptions;
    /// <summary>Neu starten (#872): an, Haltepunkte wieder einschalten aus, gespeichert und geladen.</summary>
    [Test]
    procedure RestartOptions;
    /// <summary>Erneut anhängen (#2171): an, Umschalt+Alt+P, 100 ms; Abstand begrenzt, gespeichert und geladen.
    /// </summary>
    [Test]
    procedure ReattachOptions;
    /// <summary>Startverbünde (#867): an, gespeichert und geladen.</summary>
    [Test]
    procedure LaunchGroupOptions;
    /// <summary>Konsolenausgabe andocken (#581): aus, gespeichert und geladen.</summary>
    [Test]
    procedure CaptureConsoleOption;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Values.Debug,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Contract.Store;

{ TAtlasBuildDebugSettingsTests }

procedure TAtlasBuildDebugSettingsTests.Setup;
begin
  FRules := TAllModuleRules.Create;
end;

procedure TAtlasBuildDebugSettingsTests.TearDown;
begin
  FreeAndNil(FRules);
end;

procedure TAtlasBuildDebugSettingsTests.DebugVisualizerOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.DebugVisualizers);
  Assert.AreEqual('lists,dictionaries,dataSets,bytes,json,colors,guid,geometry,graphics',
    mSettings.DebugVisualizerTypes);
  Assert.AreEqual('Name,Caption,Text', TextSetting(mSettings, 'DebugVisualizerNameFields'));
  Assert.AreEqual(120, mSettings.DebugVisualizerMaxLength);
  Assert.AreEqual(200, NumberSetting(mSettings, 'DebugVisualizerTimeoutMs'));
  Assert.AreEqual(4000000, NumberSetting(mSettings, 'DebugVisualizerMaxImagePixels'));
  Assert.AreEqual('properties', TextSetting(mSettings, 'DebugVisualizerEvaluation'));
  mSettings.DebugVisualizers := False;
  mSettings.DebugVisualizerTypes := 'json,lists';
  PutSetting(mSettings, 'DebugVisualizerNameFields', 'Bezeichnung');
  mSettings.DebugVisualizerMaxLength := 80;
  PutSetting(mSettings, 'DebugVisualizerTimeoutMs', 500);
  PutSetting(mSettings, 'DebugVisualizerMaxImagePixels', 100000);
  PutSetting(mSettings, 'DebugVisualizerEvaluation', 'calls');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  mLoaded.Normalize;
  Assert.IsFalse(mLoaded.DebugVisualizers);
  Assert.AreEqual('lists,json', mLoaded.DebugVisualizerTypes, 'feste Reihenfolge');
  Assert.AreEqual('Bezeichnung', TextSetting(mLoaded, 'DebugVisualizerNameFields'));
  Assert.AreEqual(80, mLoaded.DebugVisualizerMaxLength);
  Assert.AreEqual(500, NumberSetting(mLoaded, 'DebugVisualizerTimeoutMs'));
  Assert.AreEqual(100000, NumberSetting(mLoaded, 'DebugVisualizerMaxImagePixels'));
  Assert.AreEqual('calls', TextSetting(mLoaded, 'DebugVisualizerEvaluation'));
  // Grenzen und unbekannte Werte.
  mLoaded.DebugVisualizerTypes := 'gibtsnicht, Colors';
  PutSetting(mLoaded, 'DebugVisualizerNameFields', ' Name , ,Name, Text ');
  mLoaded.DebugVisualizerMaxLength := 5;
  PutSetting(mLoaded, 'DebugVisualizerTimeoutMs', 100000);
  PutSetting(mLoaded, 'DebugVisualizerMaxImagePixels', 1);
  PutSetting(mLoaded, 'DebugVisualizerEvaluation', 'alles');
  mLoaded.Normalize;
  Assert.AreEqual('colors', mLoaded.DebugVisualizerTypes);
  Assert.AreEqual('Name,Text', TextSetting(mLoaded, 'DebugVisualizerNameFields'));
  Assert.AreEqual(20, mLoaded.DebugVisualizerMaxLength);
  Assert.AreEqual(5000, NumberSetting(mLoaded, 'DebugVisualizerTimeoutMs'));
  Assert.AreEqual(10000, NumberSetting(mLoaded, 'DebugVisualizerMaxImagePixels'));
  Assert.AreEqual('fields', TextSetting(mLoaded, 'DebugVisualizerEvaluation'), 'unbekannt = erster Wert');
  mLoaded.DebugVisualizerTypes := '';
  mLoaded.Normalize;
  Assert.AreEqual('', mLoaded.DebugVisualizerTypes, 'leer = keine Art');
end;
procedure TAtlasBuildDebugSettingsTests.DebugDisplayRuleOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #854: an, Aufrufe aus; beide überleben Speichern und Laden.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugDisplayRules'));
  Assert.IsFalse(FlagSetting(mSettings, 'DebugDisplayRulesAllowCalls'));
  PutSetting(mSettings, 'DebugDisplayRules', False);
  PutSetting(mSettings, 'DebugDisplayRulesAllowCalls', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  mLoaded.Normalize;
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugDisplayRules'));
  Assert.IsTrue(FlagSetting(mLoaded, 'DebugDisplayRulesAllowCalls'));
end;

procedure TAtlasBuildDebugSettingsTests.DebugStepIntoTargetOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #836: an mit Strg+Alt+F7; Schalter und Taste überleben Speichern und Laden, 0 = keine Taste.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.DebugStepIntoTarget);
  Assert.AreEqual($C076, mSettings.DebugStepIntoTargetKey);
  mSettings.DebugStepIntoTarget := False;
  mSettings.DebugStepIntoTargetKey := 0;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  mLoaded.Normalize;
  Assert.IsFalse(mLoaded.DebugStepIntoTarget);
  Assert.AreEqual(0, mLoaded.DebugStepIntoTargetKey);
  mLoaded.DebugStepIntoTargetKey := -5;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.DebugStepIntoTargetKey);
end;

procedure TAtlasBuildDebugSettingsTests.DebugBreakOnNextEventOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #856: an, ausgenommen OnPaint, OnMouseMove und OnUpdate; die Liste wird beim Normalisieren bereinigt.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugBreakOnNextEvent'));
  Assert.AreEqual('OnPaint, OnMouseMove, OnUpdate', TextSetting(mSettings, 'DebugBreakOnNextEventExcluded'));
  PutSetting(mSettings, 'DebugBreakOnNextEvent', False);
  PutSetting(mSettings, 'DebugBreakOnNextEventExcluded', 'OnPaint, OnResize');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  mLoaded.Normalize;
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugBreakOnNextEvent'));
  Assert.AreEqual('OnPaint, OnResize', TextSetting(mLoaded, 'DebugBreakOnNextEventExcluded'));
  PutSetting(mLoaded, 'DebugBreakOnNextEventExcluded', ' OnPaint ;; OnResize,');
  mLoaded.Normalize;
  Assert.AreEqual('OnPaint, OnResize', TextSetting(mLoaded, 'DebugBreakOnNextEventExcluded'));
end;

procedure TAtlasBuildDebugSettingsTests.DebugBreakpointOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #577: Haltepunkte vor dem Start prüfen ist an; der Wert überlebt Speichern und Laden.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugCheckBreakpoints'));
  PutSetting(mSettings, 'DebugCheckBreakpoints', False);
  // #586: Haltepunkt-Satz mit dem Branch wechseln ist an.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugBreakpointSetPerBranch'));
  PutSetting(mSettings, 'DebugBreakpointSetPerBranch', False);
  // #851: Bis hier ausführen per Klick ist an.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugRunToClick'));
  PutSetting(mSettings, 'DebugRunToClick', False);
  // #863: Haltepunktfenster ist an; der Wert überlebt Speichern und Laden.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugBreakpointsWindow'));
  PutSetting(mSettings, 'DebugBreakpointsWindow', False);
  // #841: Haltepunkte nachziehen ist an.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugBreakpointAnchors'));
  PutSetting(mSettings, 'DebugBreakpointAnchors', False);
  // #864: Haltepunkt-Regeln sind an.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugBreakpointRules'));
  PutSetting(mSettings, 'DebugBreakpointRules', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugCheckBreakpoints'));
  // #855: Haltepunkte auf Methoden nach Muster ist an und überlebt Speichern und Laden ebenso.
  Assert.IsTrue(FlagSetting(TAtlasPluginSettings.Defaults, 'DebugMethodBreakpoints'));
  PutSetting(mSettings, 'DebugMethodBreakpoints', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugMethodBreakpoints'));
  // #857: Haltepunkt nur für ein Objekt ist an; der Wert überlebt Speichern und Laden.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugInstanceBreakpoints'));
  PutSetting(mSettings, 'DebugInstanceBreakpoints', False);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugInstanceBreakpoints'));
  // #584: Anhalten, wenn sich ein Feld ändert, ist an; der Wert überlebt Speichern und Laden.
  Assert.IsTrue(FlagSetting(mSettings, 'DebugDataBreakpoints'));
  PutSetting(mSettings, 'DebugDataBreakpoints', False);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugDataBreakpoints'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugBreakpointSetPerBranch'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugRunToClick'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugBreakpointsWindow'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugBreakpointAnchors'));
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugBreakpointRules'));
end;

procedure TAtlasBuildDebugSettingsTests.DebugStepFilterOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #850: an, Getter und triviale Routinen, keine Muster; alles überlebt Speichern und Laden, Normalize bereinigt.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugStepFilters'));
  Assert.AreEqual('getters,trivial', TextSetting(mSettings, 'DebugStepFilterKinds'));
  Assert.AreEqual('', TextSetting(mSettings, 'DebugStepFilterPatterns'));
  PutSetting(mSettings, 'DebugStepFilters', False);
  PutSetting(mSettings, 'DebugStepFilterKinds', 'Operators, setters, quatsch');
  PutSetting(mSettings, 'DebugStepFilterPatterns', ' *.Log* ;; TBasisForm.*;*.log*');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  mLoaded.Normalize;
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugStepFilters'));
  Assert.AreEqual('setters,operators', TextSetting(mLoaded, 'DebugStepFilterKinds'));
  Assert.AreEqual('*.Log*;TBasisForm.*', TextSetting(mLoaded, 'DebugStepFilterPatterns'));
end;

procedure TAtlasBuildDebugSettingsTests.ReleaseGuardOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.ReleaseGuard, 'Release-Wächter standardmäßig an');
  Assert.AreEqual('off', TextSetting(mSettings, 'BuildGate'), 'build.gate standardmäßig off (#529)');
  Assert.AreEqual('Release', TextSetting(mSettings, 'ReleaseConfigs'));
  Assert.AreEqual('debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    'optimization=on,debugDcus=off,runtimePackages=asDebug,memoryLeaks,debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents',
    TextSetting(mSettings, 'ReleaseChecks'),
    'alle Prüfungen an, Sollwerte aus (Optimierung an, Laufzeit-Packages wie Debug)');
  Assert.AreEqual('TestInsight.*', TextSetting(mSettings, 'ReleaseDebugUnits'), 'Entwickler-Units der .dpr (#2301)');
  Assert.AreEqual('', TextSetting(mSettings, 'ReleaseVersionSource'), 'ohne Quelle keine Versionsprüfung (#2642)');
  // Leeres Speicher-Objekt: Vorgaben.
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(TextSetting(mSettings, 'ReleaseChecks'), TextSetting(mLoaded, 'ReleaseChecks'));
  // Normalisieren: unbekannter Modus = off, Liste ohne Doppelte, Prüfungen vollständig in fester Reihenfolge.
  PutSetting(mSettings, 'BuildGate', 'BLOCK');
  PutSetting(mSettings, 'ReleaseConfigs', 'Release; Ship,, ship');
  PutSetting(mSettings, 'ReleaseChecks', '-assertions, rangeChecks=on, quatsch');
  PutSetting(mSettings, 'ReleaseDebugUnits', '["TestInsight.*", "FastMM4Debug",, testinsight.*]');
  PutSetting(mSettings, 'ReleaseVersionSource', ' Atlas.Version.TAtlasVersion.cVersion ');
  mSettings.Normalize;
  Assert.AreEqual('block', TextSetting(mSettings, 'BuildGate'));
  Assert.AreEqual('Release, Ship', TextSetting(mSettings, 'ReleaseConfigs'));
  Assert.AreEqual('debugDefine,debugInfo=off,stackFrames=off,-assertions=off,rangeChecks=on,overflowChecks=off,' +
    'optimization=on,debugDcus=off,runtimePackages=asDebug,memoryLeaks,debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents',
    TextSetting(mSettings, 'ReleaseChecks'));
  Assert.AreEqual('TestInsight.*, FastMM4Debug', TextSetting(mSettings, 'ReleaseDebugUnits'));
  Assert.AreEqual('Atlas.Version.TAtlasVersion.cVersion', TextSetting(mSettings, 'ReleaseVersionSource'));
  PutSetting(mSettings, 'ReleaseVersionSource', 'TAG');
  mSettings.Normalize;
  Assert.AreEqual('tag', TextSetting(mSettings, 'ReleaseVersionSource'));
  PutSetting(mSettings, 'ReleaseVersionSource', 'nur ein Name');
  mSettings.Normalize;
  Assert.AreEqual('', TextSetting(mSettings, 'ReleaseVersionSource'), 'ungültig = keine Quelle');
  PutSetting(mSettings, 'ReleaseVersionSource', 'Atlas.Version.TAtlasVersion.cVersion');
  PutSetting(mSettings, 'BuildGate', 'streng');
  mSettings.Normalize;
  Assert.AreEqual('off', TextSetting(mSettings, 'BuildGate'));
  // Speichern und Laden.
  mSettings.ReleaseGuard := False;
  PutSetting(mSettings, 'BuildGate', 'warn');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.ReleaseGuard, 'abschaltbar');
  Assert.AreEqual('warn', TextSetting(mLoaded, 'BuildGate'));
  Assert.AreEqual('Release, Ship', TextSetting(mLoaded, 'ReleaseConfigs'));
  Assert.AreEqual(TextSetting(mSettings, 'ReleaseChecks'), TextSetting(mLoaded, 'ReleaseChecks'));
  Assert.AreEqual('TestInsight.*, FastMM4Debug', TextSetting(mLoaded, 'ReleaseDebugUnits'));
  Assert.AreEqual('Atlas.Version.TAtlasVersion.cVersion', TextSetting(mLoaded, 'ReleaseVersionSource'));
end;

procedure TAtlasBuildDebugSettingsTests.TasksOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
  mMode: TAtlasTaskBeforeBuild;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.TasksEnabled, 'tasks.enabled standardmäßig an (#900)');
  Assert.IsTrue(FlagSetting(mSettings, 'TasksProblemsFromOutput'));
  Assert.AreEqual('off', TextSetting(mSettings, 'TasksBeforeBuild'));
  Assert.IsTrue(FlagSetting(mSettings, 'TasksSaveBeforeRun'));
  Assert.IsFalse(FlagSetting(mSettings, 'TasksRunChecksParallel'));
  Assert.IsFalse(FlagSetting(mSettings, 'TasksOnlyFindings'));
  Assert.IsTrue(mSettings.TasksSuggestSetup, 'Einrichtung vorschlagen standardmäßig an (#2298)');
  Assert.IsFalse(FlagSetting(mSettings, 'TasksRunOnSave'), 'Aufgaben nach dem Speichern standardmäßig aus (F-13)');
  Assert.IsTrue(FlagSetting(mSettings, 'TasksStartProfiles'), 'Aufgaben der Startprofile standardmäßig an (#2300)');
  // Normalisieren: Groß-/Kleinschreibung egal, Unbekanntes = off.
  PutSetting(mSettings, 'TasksBeforeBuild', ' Block ');
  mSettings.Normalize;
  Assert.AreEqual('block', TextSetting(mSettings, 'TasksBeforeBuild'));
  PutSetting(mSettings, 'TasksBeforeBuild', 'immer');
  mSettings.Normalize;
  Assert.AreEqual('off', TextSetting(mSettings, 'TasksBeforeBuild'));
  // Die Einstellungen kennen die Projektaufgaben nicht: dieselben Werte wie dort.
  for mMode := Low(TAtlasTaskBeforeBuild) to High(TAtlasTaskBeforeBuild) do
  begin
    PutSetting(mSettings, 'TasksBeforeBuild', UpperCase(TAtlasTasks.cBeforeBuildNames[mMode]));
    mSettings.Normalize;
    Assert.AreEqual(TAtlasTasks.cBeforeBuildNames[mMode], TextSetting(mSettings, 'TasksBeforeBuild'));
  end;
  // Speichern und Laden, jede Einstellung abweichend von der Vorgabe.
  mSettings.TasksEnabled := False;
  PutSetting(mSettings, 'TasksProblemsFromOutput', False);
  PutSetting(mSettings, 'TasksBeforeBuild', 'warn');
  PutSetting(mSettings, 'TasksSaveBeforeRun', False);
  PutSetting(mSettings, 'TasksRunChecksParallel', True);
  PutSetting(mSettings, 'TasksOnlyFindings', True);
  mSettings.TasksSuggestSetup := False;
  PutSetting(mSettings, 'TasksRunOnSave', True);
  PutSetting(mSettings, 'TasksStartProfiles', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.TasksEnabled, 'abschaltbar');
  Assert.IsFalse(FlagSetting(mLoaded, 'TasksProblemsFromOutput'));
  Assert.AreEqual('warn', TextSetting(mLoaded, 'TasksBeforeBuild'));
  Assert.IsFalse(FlagSetting(mLoaded, 'TasksSaveBeforeRun'));
  Assert.IsTrue(FlagSetting(mLoaded, 'TasksRunChecksParallel'));
  Assert.IsTrue(FlagSetting(mLoaded, 'TasksOnlyFindings'));
  Assert.IsFalse(mLoaded.TasksSuggestSetup);
  Assert.IsTrue(FlagSetting(mLoaded, 'TasksRunOnSave'));
  Assert.IsFalse(FlagSetting(mLoaded, 'TasksStartProfiles'));
end;

procedure TAtlasBuildDebugSettingsTests.BuildGateTimeoutOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(300, NumberSetting(mSettings, 'BuildGateTimeoutMs'), 'Vorgabe 300 ms');
  PutSetting(mSettings, 'BuildGateTimeoutMs', 1);
  mSettings.Normalize;
  Assert.AreEqual(50, NumberSetting(mSettings, 'BuildGateTimeoutMs'), 'untere Grenze');
  PutSetting(mSettings, 'BuildGateTimeoutMs', 100000);
  mSettings.Normalize;
  Assert.AreEqual(10000, NumberSetting(mSettings, 'BuildGateTimeoutMs'), 'obere Grenze');
  PutSetting(mSettings, 'BuildGateTimeoutMs', 750);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(750, NumberSetting(mLoaded, 'BuildGateTimeoutMs'));
end;
procedure TAtlasBuildDebugSettingsTests.BuildSummaryCompareOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildSummaryCompare'), 'Vorgabe an');
  Assert.AreEqual(10, NumberSetting(mSettings, 'BuildSummarySizePercent'), 'Vorgabe 10 Prozent');
  Assert.AreEqual(50, NumberSetting(mSettings, 'BuildSummaryDurationPercent'), 'Vorgabe 50 Prozent');
  PutSetting(mSettings, 'BuildSummarySizePercent', 0);
  PutSetting(mSettings, 'BuildSummaryDurationPercent', 100000);
  mSettings.Normalize;
  Assert.AreEqual(1, NumberSetting(mSettings, 'BuildSummarySizePercent'), 'untere Grenze');
  Assert.AreEqual(1000, NumberSetting(mSettings, 'BuildSummaryDurationPercent'), 'obere Grenze');
  PutSetting(mSettings, 'BuildSummaryCompare', False);
  PutSetting(mSettings, 'BuildSummarySizePercent', 25);
  PutSetting(mSettings, 'BuildSummaryDurationPercent', 80);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildSummaryCompare'));
  Assert.AreEqual(25, NumberSetting(mLoaded, 'BuildSummarySizePercent'));
  Assert.AreEqual(80, NumberSetting(mLoaded, 'BuildSummaryDurationPercent'));
end;

procedure TAtlasBuildDebugSettingsTests.BuildGateOverrideOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildGateOverride'), 'Vorgabe an');
  Assert.IsTrue(FlagSetting(mSettings, 'BuildGateCoChange'), 'Begleitänderungen: Vorgabe an (#3921)');
  PutSetting(mSettings, 'BuildGateOverride', False);
  PutSetting(mSettings, 'BuildGateCoChange', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildGateOverride'));
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildGateCoChange'));
end;

procedure TAtlasBuildDebugSettingsTests.DeliveryCheckOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildSdkCheck'), 'Vorgabe an');
  Assert.AreEqual('warn', TextSetting(mSettings, 'BuildDeploymentCheck'), 'Vorgabe warn');
  PutSetting(mSettings, 'BuildDeploymentCheck', ' BLOCK ');
  mSettings.Normalize;
  Assert.AreEqual('block', TextSetting(mSettings, 'BuildDeploymentCheck'));
  PutSetting(mSettings, 'BuildSdkCheck', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildSdkCheck'));
  Assert.AreEqual('block', TextSetting(mLoaded, 'BuildDeploymentCheck'));
  PutSetting(mSettings, 'BuildDeploymentCheck', 'unbekannt');
  mSettings.Normalize;
  Assert.AreEqual('off', TextSetting(mSettings, 'BuildDeploymentCheck'), 'unbekannte Stufe gilt wie off');
end;

procedure TAtlasBuildDebugSettingsTests.BuildGateByBranchOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('', mSettings.BuildGateByBranch, 'Vorgabe leer: es gilt build.gate');
  mSettings.BuildGateByBranch := ' main = BLOCK ;x=streng, claude/*=off ;;ohne';
  mSettings.Normalize;
  Assert.AreEqual('main=block; claude/*=off', mSettings.BuildGateByBranch, 'ungültige Zeilen entfallen');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('main=block; claude/*=off', mLoaded.BuildGateByBranch);
end;

procedure TAtlasBuildDebugSettingsTests.BuildSummaryOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildSummary'), 'Zusammenfassung standardmäßig an');
  Assert.AreEqual('', TextSetting(mSettings, 'BuildWarningsAsErrors'));
  PutSetting(mSettings, 'BuildSummary', False);
  PutSetting(mSettings, 'BuildWarningsAsErrors', 'w1035; H2164 x123 W1035');
  mSettings.Normalize;
  Assert.AreEqual('W1035, H2164', TextSetting(mSettings, 'BuildWarningsAsErrors'),
    'groß, ohne Doppelte und Ungültiges');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildSummary'));
  Assert.AreEqual('W1035, H2164', TextSetting(mLoaded, 'BuildWarningsAsErrors'));
end;
procedure TAtlasBuildDebugSettingsTests.BuildOnOpenOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'BuildOnOpen'), 'standardmäßig aus');
  Assert.AreEqual('make', TextSetting(mSettings, 'BuildOnOpenKind'));
  Assert.AreEqual('all', TextSetting(mSettings, 'BuildOnOpenScope'));
  Assert.AreEqual(3000, NumberSetting(mSettings, 'BuildOnOpenDelayMs'));
  Assert.AreEqual('', TextSetting(mSettings, 'BuildOnOpenExclude'));
  Assert.AreEqual('', TextSetting(mSettings, 'BuildOnOpenConfig'), 'wie im Projekt (#1293)');
  Assert.AreEqual('', TextSetting(mSettings, 'BuildOnOpenPlatform'), 'wie im Projekt (#1293)');
  // Normalisieren: unbekannte Art = make, unbekannter Umfang = all, Wartezeit in den Grenzen, Liste ohne Endung
  // und Doppelte.
  PutSetting(mSettings, 'BuildOnOpenKind', 'BUILD');
  PutSetting(mSettings, 'BuildOnOpenScope', 'Active');
  PutSetting(mSettings, 'BuildOnOpenDelayMs', 10);
  PutSetting(mSettings, 'BuildOnOpenExclude', ' Atlas.IDE.Expert.dproj; atlas.ide.expert,, Demo ');
  PutSetting(mSettings, 'BuildOnOpenConfig', ' Debug ');
  PutSetting(mSettings, 'BuildOnOpenPlatform', ' Win64 ');
  mSettings.Normalize;
  Assert.AreEqual('Debug', TextSetting(mSettings, 'BuildOnOpenConfig'));
  Assert.AreEqual('Win64', TextSetting(mSettings, 'BuildOnOpenPlatform'));
  Assert.AreEqual('build', TextSetting(mSettings, 'BuildOnOpenKind'));
  Assert.AreEqual('active', TextSetting(mSettings, 'BuildOnOpenScope'));
  Assert.AreEqual(500, NumberSetting(mSettings, 'BuildOnOpenDelayMs'));
  Assert.AreEqual('Atlas.IDE.Expert, Demo', TextSetting(mSettings, 'BuildOnOpenExclude'));
  PutSetting(mSettings, 'BuildOnOpenKind', 'erzeugen');
  PutSetting(mSettings, 'BuildOnOpenScope', 'keins');
  PutSetting(mSettings, 'BuildOnOpenDelayMs', 999999);
  mSettings.Normalize;
  Assert.AreEqual('make', TextSetting(mSettings, 'BuildOnOpenKind'));
  Assert.AreEqual('all', TextSetting(mSettings, 'BuildOnOpenScope'));
  Assert.AreEqual(60000, NumberSetting(mSettings, 'BuildOnOpenDelayMs'));
  // Speichern und Laden.
  PutSetting(mSettings, 'BuildOnOpen', True);
  PutSetting(mSettings, 'BuildOnOpenKind', 'check');
  PutSetting(mSettings, 'BuildOnOpenScope', 'active');
  PutSetting(mSettings, 'BuildOnOpenDelayMs', 5000);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'BuildOnOpen'));
  Assert.AreEqual('check', TextSetting(mLoaded, 'BuildOnOpenKind'));
  Assert.AreEqual('active', TextSetting(mLoaded, 'BuildOnOpenScope'));
  Assert.AreEqual(5000, NumberSetting(mLoaded, 'BuildOnOpenDelayMs'));
  Assert.AreEqual('Atlas.IDE.Expert, Demo', TextSetting(mLoaded, 'BuildOnOpenExclude'));
  Assert.AreEqual('Debug', TextSetting(mLoaded, 'BuildOnOpenConfig'));
  Assert.AreEqual('Win64', TextSetting(mLoaded, 'BuildOnOpenPlatform'));
end;
procedure TAtlasBuildDebugSettingsTests.StopRunningProgramOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('ask', TextSetting(mSettings, 'BuildStopRunningProgram'), 'standardmäßig Rückfrage');
  PutSetting(mSettings, 'BuildStopRunningProgram', ' Always ');
  mSettings.Normalize;
  Assert.AreEqual('always', TextSetting(mSettings, 'BuildStopRunningProgram'));
  PutSetting(mSettings, 'BuildStopRunningProgram', 'immer');
  mSettings.Normalize;
  Assert.AreEqual('ask', TextSetting(mSettings, 'BuildStopRunningProgram'), 'Unbekanntes = ask');
  PutSetting(mSettings, 'BuildStopRunningProgram', 'never');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('never', TextSetting(mLoaded, 'BuildStopRunningProgram'));
end;

procedure TAtlasBuildDebugSettingsTests.AutoRebuildOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('ask', TextSetting(mSettings, 'BuildAutoRebuild'), 'standardmäßig Rückfrage');
  PutSetting(mSettings, 'BuildAutoRebuild', ' Always ');
  mSettings.Normalize;
  Assert.AreEqual('always', TextSetting(mSettings, 'BuildAutoRebuild'));
  PutSetting(mSettings, 'BuildAutoRebuild', 'immer');
  mSettings.Normalize;
  Assert.AreEqual('ask', TextSetting(mSettings, 'BuildAutoRebuild'), 'Unbekanntes = ask');
  PutSetting(mSettings, 'BuildAutoRebuild', 'never');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('never', TextSetting(mLoaded, 'BuildAutoRebuild'));
end;

procedure TAtlasBuildDebugSettingsTests.TwinWayOption;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('auto', TextSetting(mSettings, 'BuildTwinWay'), 'standardmäßig der Compiler, sonst die zweite IDE');
  PutSetting(mSettings, 'BuildTwinWay', ' IDE ');
  mSettings.Normalize;
  Assert.AreEqual('ide', TextSetting(mSettings, 'BuildTwinWay'));
  PutSetting(mSettings, 'BuildTwinWay', 'msbuild');
  mSettings.Normalize;
  Assert.AreEqual('auto', TextSetting(mSettings, 'BuildTwinWay'), 'Unbekanntes = auto');
end;

procedure TAtlasBuildDebugSettingsTests.TwinTriggerOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('manual', TextSetting(mSettings, 'BuildTwinTrigger'), 'standardmäßig nur auf Befehl');
  PutSetting(mSettings, 'BuildTwinTrigger', ' IDLE ');
  mSettings.Normalize;
  Assert.AreEqual('idle', TextSetting(mSettings, 'BuildTwinTrigger'));
  PutSetting(mSettings, 'BuildTwinTrigger', 'nach Commit');
  mSettings.Normalize;
  Assert.AreEqual('manual', TextSetting(mSettings, 'BuildTwinTrigger'), 'Unbekanntes = manual');
  PutSetting(mSettings, 'BuildTwinTrigger', 'commit');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('commit', TextSetting(mLoaded, 'BuildTwinTrigger'), 'gespeichert und geladen');
end;

procedure TAtlasBuildDebugSettingsTests.TwinSnapshotOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildTwinSnapshot'), 'standardmäßig aus einer Kopie des Arbeitsstands');
  PutSetting(mSettings, 'BuildTwinSnapshot', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildTwinSnapshot'), 'gespeichert und geladen');
end;

procedure TAtlasBuildDebugSettingsTests.VersionInfoOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DialogsVersionInfo'), 'Fenster standardmäßig an');
  Assert.AreEqual('off', TextSetting(mSettings, 'DialogsVersionInfoAutoIncrement'), 'Atlas zählt standardmäßig nicht');
  PutSetting(mSettings, 'DialogsVersionInfoAutoIncrement', ' Release ');
  mSettings.Normalize;
  Assert.AreEqual('release', TextSetting(mSettings, 'DialogsVersionInfoAutoIncrement'));
  PutSetting(mSettings, 'DialogsVersionInfoAutoIncrement', 'jedes Mal');
  mSettings.Normalize;
  Assert.AreEqual('off', TextSetting(mSettings, 'DialogsVersionInfoAutoIncrement'), 'Unbekanntes = off');
  PutSetting(mSettings, 'DialogsVersionInfo', False);
  PutSetting(mSettings, 'DialogsVersionInfoAutoIncrement', 'always');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DialogsVersionInfo'));
  Assert.AreEqual('always', TextSetting(mLoaded, 'DialogsVersionInfoAutoIncrement'));
end;

procedure TAtlasBuildDebugSettingsTests.TabMarkersOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('all', TextSetting(mSettings, 'BuildTabMarkers'), 'standardmäßig Compiler und Atlas');
  PutSetting(mSettings, 'BuildTabMarkers', ' Compiler ');
  mSettings.Normalize;
  Assert.AreEqual('compiler', TextSetting(mSettings, 'BuildTabMarkers'));
  PutSetting(mSettings, 'BuildTabMarkers', 'rot');
  mSettings.Normalize;
  Assert.AreEqual('all', TextSetting(mSettings, 'BuildTabMarkers'), 'Unbekanntes = all');
  PutSetting(mSettings, 'BuildTabMarkers', 'off');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('off', TextSetting(mLoaded, 'BuildTabMarkers'));
end;

procedure TAtlasBuildDebugSettingsTests.ComponentsCsvSeparatorOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('', TextSetting(mSettings, 'BuildComponentsCsvSeparator'), 'leer = Listentrennzeichen des Systems');
  PutSetting(mSettings, 'BuildComponentsCsvSeparator', ' , ');
  mSettings.Normalize;
  Assert.AreEqual(',', TextSetting(mSettings, 'BuildComponentsCsvSeparator'));
  PutSetting(mSettings, 'BuildComponentsCsvSeparator', ';;');
  mSettings.Normalize;
  Assert.AreEqual('', TextSetting(mSettings, 'BuildComponentsCsvSeparator'), 'mehr als ein Zeichen = Vorgabe');
  PutSetting(mSettings, 'BuildComponentsCsvSeparator', '\t');
  mSettings.Normalize;
  Assert.AreEqual('\t', TextSetting(mSettings, 'BuildComponentsCsvSeparator'), 'Tabulator');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('\t', TextSetting(mLoaded, 'BuildComponentsCsvSeparator'));
end;

procedure TAtlasBuildDebugSettingsTests.EventLogOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugEventLog'), 'standardmäßig an');
  Assert.AreEqual(cDefaultEventLogColors, TextSetting(mSettings, 'DebugEventLogColors'));
  PutSetting(mSettings, 'DebugEventLog', False);
  PutSetting(mSettings, 'DebugEventLogColors', ' [X]=#00FF00 ');
  mSettings.Normalize;
  Assert.AreEqual('[X]=#00FF00', TextSetting(mSettings, 'DebugEventLogColors'));
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugEventLog'));
  Assert.AreEqual('[X]=#00FF00', TextSetting(mLoaded, 'DebugEventLogColors'));
end;

procedure TAtlasBuildDebugSettingsTests.EventLogSiteOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugEventLogFindOutputSite'), 'standardmäßig an');
  Assert.AreEqual('', TextSetting(mSettings, 'DebugEventLogOutputRoutines'));
  PutSetting(mSettings, 'DebugEventLogFindOutputSite', False);
  PutSetting(mSettings, 'DebugEventLogOutputRoutines', ' TLogger.Warn; Log ');
  mSettings.Normalize;
  Assert.AreEqual('TLogger.Warn; Log', TextSetting(mSettings, 'DebugEventLogOutputRoutines'));
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugEventLogFindOutputSite'));
  Assert.AreEqual('TLogger.Warn; Log', TextSetting(mLoaded, 'DebugEventLogOutputRoutines'));
end;

procedure TAtlasBuildDebugSettingsTests.LogpointOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugLogpoints'), 'standardmäßig an');
  Assert.AreEqual(cDefaultLogpointPrefix, TextSetting(mSettings, 'DebugLogpointPrefix'));
  PutSetting(mSettings, 'DebugLogpoints', False);
  PutSetting(mSettings, 'DebugLogpointPrefix', ' >> ');
  mSettings.Normalize;
  Assert.AreEqual('>>', TextSetting(mSettings, 'DebugLogpointPrefix'));
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugLogpoints'));
  Assert.AreEqual('>>', TextSetting(mLoaded, 'DebugLogpointPrefix'));
end;
procedure TAtlasBuildDebugSettingsTests.NoSourceOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugNoSourcePage'), 'standardmäßig an');
  Assert.AreEqual('', TextSetting(mSettings, 'DebugNoSourceIgnoredUnits'));
  PutSetting(mSettings, 'DebugNoSourcePage', False);
  PutSetting(mSettings, 'DebugNoSourceIgnoredUnits', ' Vcl.Forms; System.SysUtils ');
  mSettings.Normalize;
  Assert.AreEqual('Vcl.Forms; System.SysUtils', TextSetting(mSettings, 'DebugNoSourceIgnoredUnits'));
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugNoSourcePage'));
  Assert.AreEqual('Vcl.Forms; System.SysUtils', TextSetting(mLoaded, 'DebugNoSourceIgnoredUnits'));
end;
procedure TAtlasBuildDebugSettingsTests.RestartOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugRestart'), 'standardmäßig an');
  Assert.IsFalse(FlagSetting(mSettings, 'DebugRestartReenableBreakpoints'), 'standardmäßig aus');
  PutSetting(mSettings, 'DebugRestart', False);
  PutSetting(mSettings, 'DebugRestartReenableBreakpoints', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugRestart'));
  Assert.IsTrue(FlagSetting(mLoaded, 'DebugRestartReenableBreakpoints'));
end;
procedure TAtlasBuildDebugSettingsTests.ReattachOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.DebugReattach, 'standardmäßig an');
  Assert.AreEqual(Integer($A050), mSettings.DebugReattachKey, 'Umschalt+Alt+P');
  Assert.AreEqual(Integer(100), NumberSetting(mSettings, 'DebugReattachWaitIntervalMs'));
  mSettings.DebugReattach := False;
  mSettings.DebugReattachKey := 0;
  PutSetting(mSettings, 'DebugReattachWaitIntervalMs', 5000);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.DebugReattach);
  Assert.AreEqual(Integer(0), mLoaded.DebugReattachKey);
  Assert.AreEqual(Integer(2000), NumberSetting(mLoaded, 'DebugReattachWaitIntervalMs'), 'höchstens 2000 ms');
end;
procedure TAtlasBuildDebugSettingsTests.LaunchGroupOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'DebugLaunchGroups'), 'standardmäßig an');
  PutSetting(mSettings, 'DebugLaunchGroups', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'DebugLaunchGroups'));
end;
procedure TAtlasBuildDebugSettingsTests.CaptureConsoleOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'DebugCaptureConsole'), 'standardmäßig aus');
  PutSetting(mSettings, 'DebugCaptureConsole', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'DebugCaptureConsole'));
end;

procedure TAtlasBuildDebugSettingsTests.BuildEventsViewOption;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildEventsView'), 'Vorgabe an');
  PutSetting(mSettings, 'BuildEventsView', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildEventsView'), 'gespeichert und geladen');
end;

procedure TAtlasBuildDebugSettingsTests.DeliveryPageOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BuildDelivery'), 'Vorgabe an');
  Assert.AreEqual('', TextSetting(mSettings, 'BuildDeliveryChecks'), 'Vorgabe leer');
  PutSetting(mSettings, 'BuildDelivery', False);
  PutSetting(mSettings, 'BuildDeliveryChecks', '  icon, -manifest ');
  mSettings.Normalize;
  Assert.AreEqual('icon, -manifest', TextSetting(mSettings, 'BuildDeliveryChecks'));
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BuildDelivery'));
  Assert.AreEqual('icon, -manifest', TextSetting(mLoaded, 'BuildDeliveryChecks'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildDebugSettingsTests);

end.
