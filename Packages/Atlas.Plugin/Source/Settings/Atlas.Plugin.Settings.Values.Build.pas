/// <summary>Einstellungen des Plugins, Bereich Build (build.*, tests.*, taskRunner.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Build (build.*, tests.*, taskRunner.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Build;

interface

uses
  Atlas.Plugin.Settings.KeyCodes,
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>build.snapshots (#555): Vorgabe und Obergrenze der gemerkten Builds.</summary>
  cDefaultSnapshots = 5;
  cMaxSnapshots = 50;
  cMinCheckDelay = 500;
  cMaxCheckDelay = 10000;
  cMinCheckMax = 200;
  cMaxCheckMax = 20000;
  /// <summary>Vorgaben für die Prüfung beim Speichern: Wartezeit und Zeitgrenze in ms.</summary>
  cDefaultCheckDelay = 2000;
  cDefaultCheckMax = 1500;
  /// <summary>Grenzen für tests.affectedDepth (#1353).</summary>
  cMinTestsAffectedDepth = 1;
  cMaxTestsAffectedDepth = 5;
  cDefaultTestsAffectedDepth = 3;
  /// <summary>Taste „Zuletzt benutzte Testliste ausführen“ (#2167): Strg+Alt+R.</summary>
  cDefaultTestsListsRunKey = cKeyCtrl + cKeyAlt + Ord('R');
  /// <summary>Strg+Umschalt+Alt+K (TShortCut).</summary>
  cDefaultAssistantsLinkMentionKey = $E000 + Ord('K');

type
  /// <summary>Plugin-Einstellungen: Compiler, Build, Tests und Aufgaben.</summary>
  TAtlasPluginBuildSettings = record
    /// <summary>Syntaxprüfung des Compilers nach dem Speichern (#548). Schließt CompileOnSave aus: Die
    /// Optionsseite bietet eine Auswahl „Nach dem Speichern“ (aus, Syntaxprüfung, Kompilieren).</summary>
    CheckOnSave: Boolean;
    /// <summary>Der Server kompiliert nach dem Speichern im Hintergrund (compiler.onSave, #40).</summary>
    CompileOnSave: Boolean;
    /// <summary>Wartezeit nach dem letzten Speichern.</summary>
    CheckOnSaveDelayMs: Integer;
    /// <summary>Höchstdauer einer Prüfung; darüber nur noch von Hand (Strg+Alt+F9).</summary>
    CheckOnSaveMaxMs: Integer;
    /// <summary>Modul-Schalter assistants.enabled (#1888): KI-Assistenten nehmen Aufträge in der IDE an (Builds,
    /// Schreiben in offene Dateien); aus = kein Eingang, der MCP-Server meldet „nicht angenommen“.</summary>
    AssistantsEnabled: Boolean;
    /// <summary>assistants.link (#2377): RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (WebSocket
    /// nur auf 127.0.0.1, Lock-Datei, Werkzeuge der IDE); aus = kein Port, keine Lock-Datei.</summary>
    AssistantsLink: Boolean;
    /// <summary>assistants.link.mentionKey (#2377): Taste „Auswahl an den Assistenten“ (TShortCut, 0 = keine;
    /// Vorgabe Strg+Umschalt+Alt+K).</summary>
    AssistantsLinkMentionKey: Integer;
    /// <summary>Befehle „Tests ausführen“ und „Fehlgeschlagene Tests erneut ausführen“ (#69, Atlas.RunTests,
    /// Atlas.RunFailedTests); aus = Befehle, Code Lens und Lauf nach dem Build verschwinden.</summary>
    TestRun: Boolean;
    /// <summary>Ebenen von der Änderung bis zum Test (#1353, tests.affectedDepth), MinTestsAffectedDepth bis
    /// MaxTestsAffectedDepth.</summary>
    TestsAffectedDepth: Integer;
    /// <summary>Dauer an den Marken der Testlinse, langsame Tests gelb, die langsamsten auf der Willkommensseite
    /// (#1772, tests.showDuration).</summary>
    TestsShowDuration: Boolean;
    /// <summary>Testlisten im Fenster „Atlas-Tests“ (#2167, tests.lists).</summary>
    TestsLists: Boolean;
    /// <summary>Taste für die zuletzt benutzte Testliste (#2167, tests.lists.runKey; TShortCut, 0 = keine).</summary>
    TestsListsRunKey: Integer;
    /// <summary>Release-Build-Wächter (#533, build.releaseGuard): vor make und build in einer Release-Konfiguration
    /// die Projektoptionen prüfen, dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) mit Tipp. Aus = keine
    /// Prüfung, Befehl und Tipp verschwinden.</summary>
    ReleaseGuard: Boolean;
    /// <summary>Projektaufgaben (#900, tasks.enabled): Aufgaben aus dem Abschnitt „tasks“ von atlas.json mit Befehlen,
    /// Menü Atlas › Aufgaben, Tasten je Aufgabe, Statusfeld und Schnellaktion. Aus = keine Befehle, kein Menü, keine
    /// Tasten und kein Lauf vor dem Build.</summary>
    TasksEnabled: Boolean;
    /// <summary>Die Schnellaktion „Aufgaben einrichten …“ der Willkommensseite schlägt vor, Projektaufgaben aus
    /// vorhandenen Skripten anzulegen, wenn das Projekt Kandidaten, aber keine Aufgaben hat
    /// (taskRunner.suggestSetup, #2298).</summary>
    TasksSuggestSetup: Boolean;
    /// <summary>Ein Build des Benutzers, der länger dauert (Sekunden), meldet sein Ende außerhalb der IDE, wenn sie
    /// nicht im Vordergrund ist (build.notifyAfterSeconds, #535); 0 = aus.</summary>
    BuildNotifyAfterSeconds: Integer;
    /// <summary>So viele erfolgreiche Builds merkt sich Atlas für „Was hat den Build kaputt gemacht?“
    /// (build.snapshots, #555); 0 = aus.</summary>
    BuildSnapshots: Integer;
    /// <summary>Stufe der Prüfung je Branch (build.gateByBranch, #2634): „Muster=Stufe“ durch Semikolon getrennt,
    /// z. B. "main=block; release/*=block; claude/*=off"; leer = es gilt build.gate. atlas.json des Projekts
    /// überdeckt sie.</summary>
    BuildGateByBranch: string;
    /// <summary>Quelltextstand vor dem Build in eine Include-Datei schreiben (build.sourceInfo, #2628, #532): Commit,
    /// Branch, geänderte Dateien, Datum, Konfiguration und Plattform als Konstanten für {$I Projekt.BuildInfo.inc}.
    /// </summary>
    BuildSourceInfo: Boolean;
    /// <summary>Name der Include-Datei (build.sourceInfo.file), relativ zur .dproj; leer =
    /// &lt;Projekt&gt;.BuildInfo.inc.</summary>
    BuildSourceInfoFile: string;
    /// <summary>Format der Stückliste (build.sbomFormat, #3617): cyclonedx (CycloneDX 1.6) oder spdx (SPDX 3.0.1).
    /// </summary>
    ReleaseSbomFormat: string;
    /// <summary>Modul-Schalter tests.enabled (#1454): DUnitX-Tests; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    TestsEnabled: Boolean;
    /// <summary>Modul-Schalter buildTools.enabled (#1454): Build-Werkzeuge; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    BuildToolsEnabled: Boolean;
    /// <summary>Modul-Schalter buildPipeline.enabled (#1455): Build-Pipeline; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    BuildPipelineEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginBuildSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Teil von Normalize: Release-Wächter und Stückliste (build.release*, build.sbom*).</summary>
    procedure NormalizeRelease;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Tests (tests.*).</summary>
    procedure DefaultTests;
    /// <summary>Einstellungen der Tests (tests.*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeTests(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Projektaufgaben (tasks.*).</summary>
    procedure DefaultTasks;
    /// <summary>Einstellungen der Projektaufgaben (tasks.*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeTasks(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Schalter für MCP und KI-Assistenten (aus Defaults ausgelagert, Längengrenze).</summary>
    procedure DefaultAssistants;
    /// <summary>Schalter für MCP und KI-Assistenten über AIo lesen bzw. schreiben (aus Exchange ausgelagert).</summary>
    procedure ExchangeAssistants(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Prüfung von SDK und Bereitstellung (buildPipeline.sdkCheck, .deploymentCheck).</summary>
    procedure DefaultDelivery;
    /// <summary>Einstellungen der Prüfung von SDK und Bereitstellung über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeDelivery(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben des Release-Wächters (build.release*).</summary>
    procedure DefaultRelease;
    /// <summary>Einstellungen des Release-Wächters (build.release*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeRelease(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.LongBuild,
  Atlas.Plugin.Build.PipelineSettings;

{ TAtlasPluginBuildSettings }

class function TAtlasPluginBuildSettings.Defaults: TAtlasPluginBuildSettings;
begin
  // Die Prüfung in der IDE zeigt deren Fortschritt; Standard ist die Prüfung des Servers mit dcc (compiler.onSave).
  Result.CheckOnSave := False;
  Result.CompileOnSave := False;
  Result.CheckOnSaveDelayMs := cDefaultCheckDelay;
  Result.CheckOnSaveMaxMs := cDefaultCheckMax;
  Result.DefaultAssistants;
  Result.DefaultTests;
  Result.ReleaseGuard := True;
  Result.DefaultTasks;
  Result.BuildNotifyAfterSeconds := TAtlasLongBuild.cDefaultSeconds;
  Result.BuildSnapshots := cDefaultSnapshots;
  Result.BuildGateByBranch := '';
  Result.DefaultDelivery;
  Result.DefaultRelease;
  Result.TestsEnabled := True;
  Result.BuildToolsEnabled := True;
  Result.BuildPipelineEnabled := True;
end;

procedure TAtlasPluginBuildSettings.NormalizeRelease;
begin
  ReleaseSbomFormat := TAtlasBuildPipelineSettings.NormalizedSbomFormat(ReleaseSbomFormat);
end;

procedure TAtlasPluginBuildSettings.Normalize;
begin
  CheckOnSaveDelayMs := EnsureRange(CheckOnSaveDelayMs, cMinCheckDelay, cMaxCheckDelay);
  CheckOnSaveMaxMs := EnsureRange(CheckOnSaveMaxMs, cMinCheckMax, cMaxCheckMax);
  // Nach dem Speichern genau eins von beiden: Die Syntaxprüfung der IDE gewinnt.
  if CheckOnSave then
  begin
    CompileOnSave := False;
  end;
  BuildGateByBranch := TAtlasGateBranches.Normalized(BuildGateByBranch);
  BuildSnapshots := EnsureRange(BuildSnapshots, 0, cMaxSnapshots);
  BuildNotifyAfterSeconds := EnsureRange(BuildNotifyAfterSeconds, 0, TAtlasLongBuild.cMaxSeconds);
  BuildSourceInfoFile := Trim(BuildSourceInfoFile);
  NormalizeRelease;
  AssistantsLinkMentionKey := EnsureRange(AssistantsLinkMentionKey, 0, $FFFF);
  TestsAffectedDepth := EnsureRange(TestsAffectedDepth, cMinTestsAffectedDepth, cMaxTestsAffectedDepth);
  TestsListsRunKey := EnsureRange(TestsListsRunKey, 0, $FFFF);
end;

procedure TAtlasPluginBuildSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('CheckOnSave', CheckOnSave);
  AIo.Flag('CompileOnSave', CompileOnSave);
  AIo.Number('CheckOnSaveDelayMs', CheckOnSaveDelayMs);
  AIo.Number('CheckOnSaveMaxMs', CheckOnSaveMaxMs);
  ExchangeAssistants(AIo);
  ExchangeTests(AIo);
  AIo.Flag('ReleaseGuard', ReleaseGuard);
  ExchangeTasks(AIo);
  AIo.Number('BuildNotifyAfterSeconds', BuildNotifyAfterSeconds);
  AIo.Number('BuildSnapshots', BuildSnapshots);
  AIo.Text('BuildGateByBranch', BuildGateByBranch);
  ExchangeDelivery(AIo);
  ExchangeRelease(AIo);
  AIo.Flag('TestsEnabled', TestsEnabled);
  AIo.Flag('BuildToolsEnabled', BuildToolsEnabled);
  AIo.Flag('BuildPipelineEnabled', BuildPipelineEnabled);
end;

procedure TAtlasPluginBuildSettings.DefaultTasks;
begin
  TasksEnabled := True;
  TasksSuggestSetup := True;
end;

procedure TAtlasPluginBuildSettings.ExchangeTasks(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TasksEnabled', TasksEnabled);
  AIo.Flag('TasksSuggestSetup', TasksSuggestSetup);
end;

procedure TAtlasPluginBuildSettings.DefaultAssistants;
begin
  AssistantsEnabled := True;
  AssistantsLink := False;
  AssistantsLinkMentionKey := cDefaultAssistantsLinkMentionKey;
end;

procedure TAtlasPluginBuildSettings.ExchangeAssistants(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('AssistantsEnabled', AssistantsEnabled);
  AIo.Flag('AssistantsLink', AssistantsLink);
  AIo.Number('AssistantsLinkMentionKey', AssistantsLinkMentionKey);
end;

procedure TAtlasPluginBuildSettings.DefaultDelivery;
begin
  BuildSourceInfo := False;
  BuildSourceInfoFile := '';
end;

procedure TAtlasPluginBuildSettings.ExchangeDelivery(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildSourceInfo', BuildSourceInfo);
  AIo.Text('BuildSourceInfoFile', BuildSourceInfoFile);
end;

procedure TAtlasPluginBuildSettings.DefaultRelease;
begin
  ReleaseSbomFormat := TAtlasBuildPipelineSettings.cSbomCycloneDx;
end;

procedure TAtlasPluginBuildSettings.ExchangeRelease(const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('ReleaseSbomFormat', ReleaseSbomFormat);
end;

procedure TAtlasPluginBuildSettings.DefaultTests;
begin
  TestRun := True;
  TestsAffectedDepth := cDefaultTestsAffectedDepth;
  TestsShowDuration := True;
  TestsLists := True;
  TestsListsRunKey := cDefaultTestsListsRunKey;
end;

procedure TAtlasPluginBuildSettings.ExchangeTests(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestRun', TestRun);
  AIo.Number('TestsAffectedDepth', TestsAffectedDepth);
  AIo.Flag('TestsShowDuration', TestsShowDuration);
  AIo.Flag('TestsLists', TestsLists);
  AIo.Number('TestsListsRunKey', TestsListsRunKey);
end;

end.
