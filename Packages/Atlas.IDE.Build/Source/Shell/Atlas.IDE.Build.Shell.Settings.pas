/// <summary>Einstellungen zu Bau, Aufgaben und IDE-Dialogen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Build.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Bau, Aufgaben und IDE-Dialoge.</summary>
  TAtlasBuildShellValues = record
    /// <summary>Neu bauen, wenn der Make der IDE nicht reicht (build.autoRebuild, #569): ask (einmal fragen, Grund
    /// nennen), always (ohne Rückfrage, Hinweis im Meldungsfenster) oder never.</summary>
    BuildAutoRebuild: string;
    /// <summary>Fenster „Versionsinfo“ (dialogs.versionInfo, #790): alle Versionsoptionen der Konfigurationen und
    /// Plattformen in einer Tabelle, Befehl „Versionsinfo (Atlas)“; aus = der Befehl verschwindet und Atlas zählt
    /// die Buildnummer nicht.</summary>
    DialogsVersionInfo: Boolean;
    /// <summary>Buildnummer durch Atlas erhöhen (dialogs.versionInfo.autoIncrement, #790): off, release (nach einem
    /// gelungenen Release-Build) oder always (nach jedem gelungenen Build). Zählt die IDE selbst
    /// (VerInfo_AutoGenVersion), erhöht Atlas nicht zusätzlich.</summary>
    DialogsVersionInfoAutoIncrement: string;
    /// <summary>Nach einem erfolgreichen Release-Build des Benutzers eine Zeile in der Meldungsansicht, welche
    /// Laufzeitdateien fehlen oder nur in der Delphi-Installation liegen (#573, build.runtimeFilesAfterRelease). Der
    /// Befehl „Laufzeitdateien ermitteln“ wirkt davon unabhängig.</summary>
    BuildRuntimeFilesAfterRelease: Boolean;
    /// <summary>Nach einem erfolgreichen Build des Benutzers eine Zeile in der Meldungsansicht mit der Größe der exe
    /// und der größten Zunahme je Unit (#559, build.analyzeExeSize). Der Befehl „Größe der exe“ wirkt davon
    /// unabhängig. Braucht die detaillierte Map-Datei in den Projektoptionen.</summary>
    BuildAnalyzeExeSize: Boolean;
    /// <summary>Beim Bauen eines installierten Design-Packages dieses vorher aus der IDE entladen (offene Formulare
    /// mit Komponenten daraus nach Rückfrage schließen) und nach dem Build neu laden (#534,
    /// build.reloadPackages). Aus = die IDE verhält sich wie bisher.</summary>
    BuildReloadPackages: Boolean;
    /// <summary>Suchfenster für Projektoptionen (#792, dialogs.projectOptionsSearch, Befehl Atlas.ProjectOptionSearch
    /// und Präfix „option:“ der Befehlspalette): Option nach Name, Compiler-Schalter oder Wert finden, mit Seite und
    /// Wert je Konfiguration. Aus = kein Befehl, kein Präfix, keine Anfrage.</summary>
    DialogsProjectOptionsSearch: Boolean;
    /// <summary>Pfad-Editor für Such- und Bibliothekspfade (#781, dialogs.pathEditor, Befehle Atlas.PathEditorSearch
    /// und Atlas.PathEditorLibrary): Liste mit aufgelöstem Pfad, Zustand je Eintrag, Abgleich der Konfigurationen und
    /// Einfügen einer ;-Liste. Aus = keine Befehle, kein Fenster. Der IDE-Dialog bleibt unverändert.</summary>
    DialogsPathEditor: Boolean;
    /// <summary>Suchpfad-Doktor (#2624, build.searchPathDoctor, Befehl Atlas.UnitSources): Units, die mehrfach auf den
    /// Such- und Bibliothekspfaden liegen, und veraltete .dcu des aktiven Projekts mit Aktionen. Aus = kein Befehl,
    /// kein Fenster, keine Anfrage.</summary>
    BuildSearchPathDoctor: Boolean;
    /// <summary>Bedingte Symbole (#572, build.conditionalSymbols, Befehl Atlas.ConditionalSymbols): Abfragen von
    /// Symbolen, die nirgends gesetzt sind, und Symbole, die nie abgefragt werden, im aktiven Projekt. Aus = kein
    /// Befehl, kein Fenster, keine Anfrage. Die Regel undefined-conditional schaltet sich je Regel ab.</summary>
    BuildConditionalSymbols: Boolean;
    /// <summary>Veraltete Versionszweige (#574, build.obsoleteBranches, Befehl Atlas.ObsoleteBranches): löst die
    /// Zweige, die für alle unterstützten Delphi-Versionen gleich ausfallen, im ganzen Projekt auf (Vorschau, ein
    /// Rückgängig-Schritt je Datei). Aus = kein Befehl, keine Anfrage. Die Regel obsolete-version-branch schaltet sich
    /// je Regel ab.</summary>
    BuildObsoleteBranches: Boolean;
    /// <summary>Wahrscheinliche Folgefehler im Fenster „Compilermeldungen“ abgeschwächt zeigen
    /// (build.dimFollowUpErrors, #560); aus = alle Meldungen sehen gleich aus.</summary>
    BuildDimFollowUpErrors: Boolean;
    /// <summary>Nach einem erfolgreichen Bauen die Fehler der Error Insight mit dem Compiler vergleichen und die
    /// unbestätigten im Statusfeld zählen (#567, build.errorInsightCheck).</summary>
    BuildErrorInsightCheck: Boolean;
    /// <summary>Internes Merkmal: Das einmalige Angebot, die Error Insight abzuschalten, wurde schon gezeigt (#567,
    /// build.errorInsightOffered).</summary>
    BuildErrorInsightOffered: Boolean;
    /// <summary>Nach jedem Bau die Compilermeldungen mit den Atlas-Befunden vergleichen und sammeln, was keine Regel
    /// meldet (#3933, build.ruleGaps).</summary>
    BuildRuleGaps: Boolean;
    /// <summary>Internes Merkmal: zuletzt genutzte Größe des Dialogs „Atlas-Regellücken“, etwa „760x470“; leer =
    /// Vorgabe (#3933, build.ruleGapsSize).</summary>
    BuildRuleGapsSize: string;
    /// <summary>Marken an den Editor-Reitern für Fehler und Warnungen (#563, build.tabMarkers): all = Compiler und
    /// Atlas, compiler = nur Compilermeldungen, off = keine.</summary>
    BuildTabMarkers: string;
    /// <summary>Bei einem internen Compilerfehler (F2084, „Out of memory“ des Compilers) einen Dialog mit den
    /// Schritten zeigen, die meist helfen (#566, build.internalErrorHelp).</summary>
    BuildInternalErrorHelp: Boolean;
    /// <summary>Nach dem Speichern einer Unit im Statusfeld zeigen, wie viele Units eine Änderung im interface neu
    /// übersetzen lässt und wie lange das etwa dauert (#2636, build.interfaceChangeCost).</summary>
    BuildInterfaceChangeCost: Boolean;
    /// <summary>Aufgaben mit runOn "save" starten nach dem Speichern einer passenden Datei, 2 s entprellt
    /// (taskRunner.runOnSave, #2299). Hauptschalter; ohne ihn gelten nur die von Hand gestarteten.</summary>
    TasksRunOnSave: Boolean;
    /// <summary>Startprofile führen ihre Aufgaben before (vor dem Start) und after (nach dem Ende des Programms) aus
    /// (taskRunner.startProfiles, #2300). Aus = „Start“ und „Ohne Debugger starten“ wie ohne Atlas.</summary>
    TasksStartProfiles: Boolean;
    /// <summary>Kompilierreihenfolge der Projektgruppe vor jedem Gruppen-Build prüfen (build.checkGroupOrder, #557).
    /// </summary>
    BuildCheckGroupOrder: Boolean;
    /// <summary>Ausgabeordner der Gruppe mitprüfen (build.checkOutputDirs, #562).</summary>
    BuildCheckOutputDirs: Boolean;
    /// <summary>Nach den Compilerfehlern F2051, F2063 und F2084 die .dcu im Suchpfad auf veraltete, doppelte und
    /// fremde prüfen und melden (build.checkDcus, #552).</summary>
    BuildCheckDcus: Boolean;
    /// <summary>Kombinationen für „Alle Kombinationen bauen“ (build.matrix, #553): „Konfiguration|Plattform“ durch
    /// Komma getrennt; leer = alle, die das Projekt kennt.</summary>
    BuildMatrix: string;
    /// <summary>Ab wie viel Prozent des Medians der letzten 20 vergleichbaren Builds ein Build als langsam gemeldet
    /// wird (build.slowBuildPercent, #570); 0 = aus.</summary>
    BuildSlowBuildPercent: Integer;
    /// <summary>Bau-Zwilling anbieten (build.twin.enabled, #2303).</summary>
    BuildTwinEnabled: Boolean;
    /// <summary>Weg des Zwillings (build.twin.way): auto (MSBuild mit dem Kommandozeilen-Compiler, wo Delphi ihn
    /// erlaubt, sonst die zweite IDE), compiler oder ide.</summary>
    BuildTwinWay: string;
    /// <summary>Pfad von Tools\Build-Ide.ps1 (build.twin.script); leer = im Projektordner oder darüber
    /// suchen.</summary>
    BuildTwinScript: string;
    /// <summary>Ziele des Zwillings (build.twin.targets): „Plattform/Konfiguration“ durch Komma getrennt; leer = wie im
    /// Projekt eingestellt.</summary>
    BuildTwinTargets: string;
    /// <summary>Auslöser des Zwillings (build.twin.trigger): manual (nur der Befehl), commit (neuer Stand der
    /// Arbeitskopie) oder idle (gespeichert und Ruhe in der IDE).</summary>
    BuildTwinTrigger: string;
    /// <summary>Der Zwilling baut eine Kopie des Arbeitsstands samt ungespeicherten Puffern (build.twin.snapshot);
    /// aus = den Stand auf der Platte im Arbeitsordner.</summary>
    BuildTwinSnapshot: Boolean;
    /// <summary>Testprojekte, die nach ihrem Bau im Zwilling laufen (build.twin.tests): Namen ohne Endung, auch mit *,
    /// durch Komma getrennt; leer = keine.</summary>
    BuildTwinTests: string;
    /// <summary>Fenster „Atlas Components“ (build.componentsWindow, #3618): Stückliste des aktiven Projekts mit Befehl
    /// und Menüeintrag. Aus = weder Fenster noch Befehl.</summary>
    BuildComponentsWindow: Boolean;
    /// <summary>Trennzeichen des CSV-Exports im Fenster „Atlas Components“ (build.componentsCsvSeparator, #3886): ein
    /// Zeichen oder \t; '' = Listentrennzeichen des Systems.</summary>
    BuildComponentsCsvSeparator: string;
    /// <summary>Aktives Startprofil als Feld in der Statusleiste des Editors (#575, startProfiles.statusField);
    /// Klick öffnet die Auswahl.</summary>
    StartProfilesStatusField: Boolean;
  end;

  /// <summary>Zugang zu TAtlasBuildShellValues.</summary>
  TAtlasBuildShellSettings = class(TAtlasModuleSettings<TAtlasBuildShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBuildShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasBuildShellValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Text.Csv,
  Atlas.IDE.Build.Framework.BuildReport.Assessment;

{ TAtlasBuildShellSettings }

class procedure TAtlasBuildShellSettings.Exchange(
  var AValues: TAtlasBuildShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('BuildAutoRebuild', AValues.BuildAutoRebuild);
  AIo.Flag('DialogsVersionInfo', AValues.DialogsVersionInfo);
  AIo.Text('DialogsVersionInfoAutoIncrement', AValues.DialogsVersionInfoAutoIncrement);
  AIo.Flag('BuildRuntimeFilesAfterRelease', AValues.BuildRuntimeFilesAfterRelease);
  AIo.Flag('BuildAnalyzeExeSize', AValues.BuildAnalyzeExeSize);
  AIo.Flag('BuildReloadPackages', AValues.BuildReloadPackages);
  AIo.Flag('DialogsProjectOptionsSearch', AValues.DialogsProjectOptionsSearch);
  AIo.Flag('DialogsPathEditor', AValues.DialogsPathEditor);
  AIo.Flag('BuildSearchPathDoctor', AValues.BuildSearchPathDoctor);
  AIo.Flag('BuildConditionalSymbols', AValues.BuildConditionalSymbols);
  AIo.Flag('BuildObsoleteBranches', AValues.BuildObsoleteBranches);
  AIo.Flag('BuildDimFollowUpErrors', AValues.BuildDimFollowUpErrors);
  AIo.Flag('BuildErrorInsightCheck', AValues.BuildErrorInsightCheck);
  AIo.Flag('BuildErrorInsightOffered', AValues.BuildErrorInsightOffered);
  AIo.Flag('BuildRuleGaps', AValues.BuildRuleGaps);
  AIo.Text('BuildRuleGapsSize', AValues.BuildRuleGapsSize);
  AIo.Text('BuildTabMarkers', AValues.BuildTabMarkers);
  AIo.Flag('BuildInternalErrorHelp', AValues.BuildInternalErrorHelp);
  AIo.Flag('BuildInterfaceChangeCost', AValues.BuildInterfaceChangeCost);
  AIo.Flag('TasksRunOnSave', AValues.TasksRunOnSave);
  AIo.Flag('TasksStartProfiles', AValues.TasksStartProfiles);
  AIo.Flag('BuildCheckGroupOrder', AValues.BuildCheckGroupOrder);
  AIo.Flag('BuildCheckOutputDirs', AValues.BuildCheckOutputDirs);
  AIo.Flag('BuildCheckDcus', AValues.BuildCheckDcus);
  AIo.Text('BuildMatrix', AValues.BuildMatrix);
  AIo.Number('BuildSlowBuildPercent', AValues.BuildSlowBuildPercent);
  AIo.Flag('BuildTwinEnabled', AValues.BuildTwinEnabled);
  AIo.Text('BuildTwinWay', AValues.BuildTwinWay);
  AIo.Text('BuildTwinScript', AValues.BuildTwinScript);
  AIo.Text('BuildTwinTargets', AValues.BuildTwinTargets);
  AIo.Text('BuildTwinTrigger', AValues.BuildTwinTrigger);
  AIo.Flag('BuildTwinSnapshot', AValues.BuildTwinSnapshot);
  AIo.Text('BuildTwinTests', AValues.BuildTwinTests);
  AIo.Flag('BuildComponentsWindow', AValues.BuildComponentsWindow);
  AIo.Text('BuildComponentsCsvSeparator', AValues.BuildComponentsCsvSeparator);
  AIo.Flag('StartProfilesStatusField', AValues.StartProfilesStatusField);
end;

class procedure TAtlasBuildShellSettings.Normalize(var AValues: TAtlasBuildShellValues);
begin
  AValues.BuildAutoRebuild := Choice(AValues.BuildAutoRebuild, cAutoRebuildNames);
  AValues.BuildTwinTrigger := Choice(AValues.BuildTwinTrigger, cBuildTwinTriggerNames);
  AValues.BuildTwinWay := Choice(AValues.BuildTwinWay, cBuildTwinWayNames);
  AValues.BuildTabMarkers := Choice(AValues.BuildTabMarkers, cBuildTabMarkerNames);
  AValues.DialogsVersionInfoAutoIncrement := Choice(AValues.DialogsVersionInfoAutoIncrement,
    cVersionAutoIncrementNames);
  AValues.BuildSlowBuildPercent := EnsureRange(AValues.BuildSlowBuildPercent, 0, TAtlasSlowBuild.cMaxPercent);
  AValues.BuildComponentsCsvSeparator := TTextCsv.NormalizedSeparator(AValues.BuildComponentsCsvSeparator);
end;

end.
