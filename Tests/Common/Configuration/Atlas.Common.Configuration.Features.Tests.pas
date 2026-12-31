unit Atlas.Common.Configuration.Features.Tests;

// Tests des Konfigurationsparsers für einzelne Funktionen (Aufgaben, Tracker, Compiler, Versionsverwaltung,
// Format).

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Einstellungen einzelner Funktionen: Aufgaben, Tracker, Literale, Direktiven, Compiler,
  /// Versionsverwaltung und Format.</summary>
  [TestFixture]
  TConfigurationFeatureTests = class
  public
    /// <summary>#2615: assistants.instructions.file (Vorgabe AGENTS.md) und .checks; falsche Typen gemeldet.
    /// </summary>
    [Test]
    procedure ReadsAssistantInstructions;
    /// <summary>#2608: assistants.protected mit path, reason und use; Fehler werden gemeldet.</summary>
    [Test]
    procedure ReadsAssistantProtected;
    /// <summary>#900: Abschnitt "tasks" (Projektaufgaben des Plugins) wird geprüft, nicht gemeldet.</summary>
    [Test]
    procedure ChecksTasks;
    /// <summary>#2299: "runOn" und "files" einer Aufgabe werden geprüft; Beispiel aus dem Issue ohne Meldung.</summary>
    [Test]
    procedure ChecksTaskRunOnSave;
    /// <summary>#2167: Abschnitt "testLists" (Testlisten des Plugins) wird geprüft, nicht gemeldet.</summary>
    [Test]
    procedure ChecksTestLists;
    /// <summary>#1260: issues.connections (Tracker-Verbindungen des Plugins) wird geprüft: nur https, ohne
    /// Benutzer, eindeutige Namen.</summary>
    [Test]
    procedure ChecksIssueConnections;
    /// <summary>#1261: issues.projects (Zuordnung Delphi-Projekt → Tracker-Projekt) wird geprüft: match und
    /// connection nötig, ein Pfad nur einmal (ohne Groß-/Kleinschreibung, „/“ wie „\“).</summary>
    [Test]
    procedure ChecksIssueProjects;
    /// <summary>#1262: issues.queries mit Name und Abfrage, doppelte Namen und fehlende Angaben gemeldet.</summary>
    [Test]
    procedure ChecksIssueQueries;
    /// <summary>#1266: Zustand je Verbindung (stateField, assigneeField, startState, endStates) ohne Meldung;
    /// falsche Typen werden gemeldet.</summary>
    [Test]
    procedure ChecksIssueConnectionStates;
    [Test]
    procedure ReadsCompilerSettings;
    /// <summary>#2659: deployment.required (Plattform → Dateien) geht als Text ans Plugin; Fehler werden gemeldet.
    /// </summary>
    [Test]
    procedure ReadsDeploymentRequired;
    [Test]
    procedure ReadsVcsProvider;
    /// <summary>build.gateByBranch (#2634): Objekt Branch-Muster → off, warn oder block; als Text an das Plugin.
    /// </summary>
    [Test]
    procedure ReadsBuildGateByBranch;
    /// <summary>build.sourceInfo (#2628): Objekt mit enabled, file, versionKey, incrementBuild; als Text an das
    /// Plugin.</summary>
    [Test]
    procedure ReadsBuildSourceInfo;
    /// <summary>#1285: vcs.git.path, vcs.svn.path und vcs.timeoutSeconds (1 bis 300).</summary>
    [Test]
    procedure ReadsVcsToolPathsAndTimeout;
    [Test]
    procedure ReadsFormatSettings;
    [Test]
    procedure FileOverridesEditorPerKey;
    [Test]
    procedure MergesRulesPerId;
    /// <summary>excludeTests global für alle Projekte; eine atlas.json, die den Schlüssel nennt, geht vor.</summary>
    [Test]
    procedure ExcludeTestsGlobalOrProject;
    [Test]
    procedure EditorOrFileAlone;
    [Test]
    procedure ReadsDefaultEncoding;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Severity.Contract;

{ TConfigurationFeatureTests }

procedure TConfigurationFeatureTests.ReadsAssistantInstructions;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(1, Integer(Length(mSettings.AssistantsInstructionFiles)));
  Assert.AreEqual('AGENTS.md', mSettings.AssistantsInstructionFiles[0]);
  Assert.AreEqual(0, Integer(Length(mSettings.AssistantsInstructionChecks)));
  mSettings := Parse('{"assistants": {"instructions": {"file": ["AGENTS.md", "docs/Assistenten.md"], ' +
    '"checks": ["pwsh Tools/Check-Delphi12.ps1"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(mSettings.AssistantsInstructionFiles)));
  Assert.AreEqual('docs/Assistenten.md', mSettings.AssistantsInstructionFiles[1]);
  Assert.AreEqual(1, Integer(Length(mSettings.AssistantsInstructionChecks)));
  Assert.AreEqual('pwsh Tools/Check-Delphi12.ps1', mSettings.AssistantsInstructionChecks[0]);
  mSettings := Parse('{"assistants": {"instructions": {"file": "AGENTS.md", "checks": [1]}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'keine Liste von Texten');
  Assert.AreEqual('AGENTS.md', mSettings.AssistantsInstructionFiles[0], 'Vorgabe bleibt');
  Parse('{"assistants": {"wetter": true}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannter Schlüssel');
  mSettings := Default(TServerSettings);
end;
procedure TConfigurationFeatureTests.ReadsAssistantProtected;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(mSettings.AssistantProtected)), 'Vorgabe: nichts geschützt');
  mSettings := Parse('{"assistants": {"protected": [{"path": "CHANGELOG.md", "reason": "Fragmente", ' +
    '"use": "changelog.d"}, {"path": "**/*SchemaData.pas"}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(2, Integer(Length(mSettings.AssistantProtected)));
  Assert.AreEqual('CHANGELOG.md', mSettings.AssistantProtected[0].Path);
  Assert.AreEqual('Fragmente', mSettings.AssistantProtected[0].Reason);
  Assert.AreEqual('changelog.d', mSettings.AssistantProtected[0].Use);
  Assert.AreEqual('', mSettings.AssistantProtected[1].Reason, 'Grund ist freiwillig');
  Parse('{"assistants": {"protected": "CHANGELOG.md"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  Parse('{"assistants": {"geschützt": []}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannte Einstellung');
  // Kein Objekt, ohne path, unbekannte Angabe (nur Warnung, der Eintrag gilt).
  mSettings := Parse('{"assistants": {"protected": ["a.pas", {"reason": "x"}, {"path": "b.pas", "grund": "y"}]}}',
    mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[2].IsError, 'unbekannte Angabe ist eine Warnung');
  Assert.AreEqual(1, Integer(Length(mSettings.AssistantProtected)), 'nur b.pas');
  Assert.AreEqual('b.pas', mSettings.AssistantProtected[0].Path);
end;
procedure TConfigurationFeatureTests.ChecksTasks;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"tasks": [{"name": "Delphi-12-Prüfung", "command": "pwsh", "args": ["Tools/Check-Delphi12.ps1"],' +
    ' "cwd": "${projectDir}", "group": "check", "matcher": "pwsh", "key": "Ctrl+Alt+1", "timeoutSec": 300,' +
    ' "beforeBuild": "block", "env": {"NO_COLOR": "1"}},' +
    ' {"name": "Fremd", "command": "lint.exe", "matcher": {"regex": "^(?<file>[^:]+):(?<line>\\d+) (?<message>.*)$",' +
    ' "severity": "warning", "severityMap": {"SCHLIMM": "error"}}}]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Beispiel aus dem Issue ohne Meldung');
  Assert.IsTrue(mSettings.Tasks.StartsWith('['), mSettings.Tasks);
  Parse('{"tasks": [{"name": "A", "command": "x", "group": "lint", "matcher": "eslint", "timeoutSec": -1,' +
    ' "beforeBuild": "stop", "foo": 1}, {"name": "a", "command": ""}, {"command": "y"}, 3,' +
    ' {"name": "M", "command": "z", "matcher": {"severityMap": {"X": "fatal"}}}]}', mIssues);
  // group, matcher, timeoutSec, beforeBuild, foo; Doppelname a und leerer command; ohne name; 3; Muster ohne regex
  // und severityMap-Wert.
  Assert.AreEqual(11, Integer(Length(mIssues)));
  Parse('{"tasks": {"name": "A"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  mSettings := TConfigurationParser.ParseLayered('{"tasks": []}', '{"tasks": [{"name": "B", "command": "b"}]}',
    mIssues);
  Assert.IsTrue(mSettings.Tasks.Contains('"B"'), 'Datei vor Editor');
end;
procedure TConfigurationFeatureTests.ChecksTaskRunOnSave;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"tasks": [{"name": "Check-PackageDependencies", "command": "pwsh",' +
    ' "args": ["Tools/Check-PackageDependencies.ps1"], "group": "check", "matcher": "pwsh", "runOn": "save",' +
    ' "files": ["Packages/**/*.dpk", "Packages/**/*.pas", "!**/Tests/**"]}, {"name": "Von Hand", "command": "x",' +
    ' "runOn": "manual"}]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Beispiel ohne Meldung');
  Parse('{"tasks": [{"name": "A", "command": "x", "runOn": "watch"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'runOn unbekannt');
  Parse('{"tasks": [{"name": "A", "command": "x", "runOn": "save", "files": "**/*.pas"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'files keine Liste');
  Parse('{"tasks": [{"name": "A", "command": "x", "runOn": "save", "files": ["**/*.pas", 3]}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Maske kein Text');
end;
procedure TConfigurationFeatureTests.ChecksTestLists;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"testLists": [{"name": "Vor dem Commit", "rules": [{"category": "Benchmark", "exclude": true},' +
    ' {"unit": "*.Slow.*", "exclude": true}, {"state": "failed"}]}, {"name": "Parser",' +
    ' "tests": ["Atlas.Common.Pascal.Tests"]}]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Beispiel aus dem Issue ohne Meldung');
  Parse('{"testLists": [{"name": "A", "rules": [{"state": "gelb"}, {"category": "K", "unit": "U"}, {},' +
    ' {"category": 3, "exclude": "ja", "foo": 1}, 7], "tests": [1], "bar": true}, {"name": "a"}, {"tests": []},' +
    ' 3]}', mIssues);
  // state; zwei Arten; keine Art; category kein Text, exclude kein Wahrheitswert, foo unbekannt; 7; tests mit Zahl;
  // bar unbekannt; Doppelname a; ohne name; 3.
  Assert.AreEqual(12, Integer(Length(mIssues)));
  Parse('{"testLists": {"name": "A"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
end;
/// <summary>Schalter usesCommand (#254) und seine Schichtung.</summary>
procedure ReadsUsesCommand;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Alias usesCommand aus #254: Vorgabe an, false schaltet /uses ab, atlas.json überdeckt den Editor.
  Assert.IsTrue(Parse('{}', mIssues).UsesCommand);
  mSettings := Parse('{"usesCommand": false}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.UsesCommand);
  Parse('{"usesCommand": "nein"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"usesCommand": true}', '{"usesCommand": false}', mIssues);
  Assert.IsFalse(mSettings.UsesCommand, 'atlas.json gilt vor den Editor-Einstellungen');
end;
/// <summary>Einstellungen ab „Gerüst des Dokumentationskommentars (#88)“.</summary>
procedure ReadsDocComment;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Gerüst des Dokumentationskommentars (#88)
  Assert.IsTrue(Parse('{}', mIssues).CompleteBlocksDocComment);
  mSettings := Parse('{"completeBlocks": {"docComment": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.CompleteBlocksDocComment);
  Parse('{"completeBlocks": {"docComment": 1, "x": true}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Parse('{"completeBlocks": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"completeBlocks": {"docComment": false}}', '{}', mIssues);
  Assert.IsFalse(mSettings.CompleteBlocksDocComment);
end;
/// <summary>check.cache (#3957): Befund-Cache, Vorgabe an; anderer Typ ist ein Fehler, die obere Schicht gewinnt.
/// </summary>
procedure ReadsCheckCache;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsTrue(Parse('{}', mIssues).CheckFindingsCache, 'Vorgabe an');
  Assert.IsFalse(Parse('{"check": {"cache": false}}', mIssues).CheckFindingsCache);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(Parse('{"check": {"cache": 0}}', mIssues).CheckFindingsCache);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"check": {"other": true}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekanntes Glied');
  Assert.IsFalse(TConfigurationParser.ParseLayered('{"check": {"cache": true}}', '{"check": {"cache": false}}',
    mIssues).CheckFindingsCache, 'Die obere Schicht gewinnt');
end;
/// <summary>server.statusPort (#1902): Vorgabe 0 = aus, 1 bis 65535; anderes ist ein Fehler, die obere Schicht gewinnt.
/// </summary>
procedure ReadsServerStatusPort;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual(0, Parse('{}', mIssues).ServerStatusPort, 'Vorgabe aus');
  Assert.AreEqual(8765, Parse('{"server": {"statusPort": 8765}}', mIssues).ServerStatusPort);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(0, Parse('{"server": {"statusPort": 70000}}', mIssues).ServerStatusPort);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Port über 65535');
  Assert.AreEqual(0, TConfigurationParser.ParseLayered('{"server": {"statusPort": 8765}}',
    '{"server": {"statusPort": 0}}', mIssues).ServerStatusPort, 'Die obere Schicht gewinnt');
end;
/// <summary>Einstellungen ab „Speicherbudget (#185)“.</summary>
procedure ReadsBudgetAndTimeLimits;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Speicherbudget (#185)
  Assert.AreEqual(768, Parse('{}', mIssues).MemoryBudgetMb, 'Vorgabe 768 MB (Rückmeldung 15.10.2026)');
  Assert.AreEqual(0, Parse('{"memoryBudgetMb": 0}', mIssues).MemoryBudgetMb, '0 = unbegrenzt');
  Assert.AreEqual(512, Parse('{"memoryBudgetMb": 512}', mIssues).MemoryBudgetMb);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(768, Parse('{"memoryBudgetMb": -1}', mIssues).MemoryBudgetMb);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"memoryBudgetMb": 100}', '{"memoryBudgetMb": 200}', mIssues);
  Assert.AreEqual(200, mSettings.MemoryBudgetMb);
  // Prüfthreads (#2952): Vorgabe 1, 0 = automatisch, höchstens 64
  Assert.AreEqual(1, Parse('{}', mIssues).CheckThreads, 'Vorgabe ein Thread wie bisher');
  Assert.AreEqual(0, Parse('{"checkThreads": 0}', mIssues).CheckThreads, '0 = automatisch');
  Assert.AreEqual(8, Parse('{"checkThreads": 8}', mIssues).CheckThreads);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(1, Parse('{"checkThreads": 65}', mIssues).CheckThreads, 'Über 64 gilt die Vorgabe');
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual(1, Parse('{"checkThreads": -1}', mIssues).CheckThreads);
  Assert.AreEqual(4, TConfigurationParser.ParseLayered('{"checkThreads": 2}', '{"checkThreads": 4}',
    mIssues).CheckThreads, 'Die obere Schicht gewinnt');
  // Zeitlimit für Anfragen (#283)
  Assert.AreEqual(10000, Parse('{}', mIssues).RequestTimeoutMs);
  Assert.AreEqual(30000, Parse('{"requestTimeoutMs": 30000}', mIssues).RequestTimeoutMs);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(10000, Parse('{"requestTimeoutMs": 10}', mIssues).RequestTimeoutMs);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Absturzfälle und Sicherheitsnetz (#1355)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.ServerCrashCases and mSettings.ServerCrashSkip);
  mSettings := Parse('{"server": {"crashCases": false, "crashSkip": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.ServerCrashCases or mSettings.ServerCrashSkip);
  mSettings := Parse('{"server": {"crashSkip": 1, "gibts": true}}', mIssues);
  Assert.IsTrue(mSettings.ServerCrashSkip);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'kein Wahrheitswert und unbekannter Schlüssel');
  // Statusdatei je Server (#1901)
  Assert.IsTrue(Parse('{}', mIssues).ServerStatusFile);
  Assert.IsFalse(Parse('{"server": {"statusFile": false}}', mIssues).ServerStatusFile);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Diagnoselog (#647)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.DiagnosticsLog);
  Assert.AreEqual(7, mSettings.DiagnosticsLogDays);
  Assert.IsFalse(mSettings.DiagnosticsLogMapFile);
  mSettings := Parse('{"diagnostics": {"log": false, "logDays": 3, "logMapFile": true}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.DiagnosticsLog);
  Assert.AreEqual(3, mSettings.DiagnosticsLogDays);
  Assert.IsTrue(mSettings.DiagnosticsLogMapFile);
  Assert.AreEqual(7, Parse('{"diagnostics": {"logDays": 0, "x": 1}}', mIssues).DiagnosticsLogDays);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"diagnostics": {"log": false}}', '{"diagnostics": {"logDays": 2}}', mIssues);
  Assert.IsTrue(mSettings.DiagnosticsLog, 'atlas.json ersetzt den ganzen Abschnitt');
  Assert.AreEqual(2, mSettings.DiagnosticsLogDays);
  // Fremde Quellen im Editor (diagnostics.librarySources)
  Assert.IsFalse(Parse('{}', mIssues).DiagnosticsLibrarySources);
  Assert.IsTrue(Parse('{"diagnostics": {"librarySources": true}}', mIssues).DiagnosticsLibrarySources);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(Parse('{"diagnostics": {"librarySources": "ja"}}', mIssues).DiagnosticsLibrarySources);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
/// <summary>Namensindex der Bibliothek (#4020): Vorgabe an, abschaltbar, ungültiger Wert gemeldet.</summary>
procedure ReadsIndexLibraryNames;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsTrue(Parse('{}', mIssues).IndexLibraryNames, 'Namensindex der Bibliothek standardmäßig an (#4020)');
  Assert.IsFalse(Parse('{"index": {"libraryNames": false}}', mIssues).IndexLibraryNames);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(Parse('{"index": {"libraryNames": "nein"}}', mIssues).IndexLibraryNames);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
/// <summary>Einstellungen ab „Umfang des Index (#648)“.</summary>
procedure ReadsIndexScope;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Umfang des Index (#648)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.IndexProjectGroup and mSettings.IndexSearchPaths);
  Assert.IsFalse(mSettings.IndexLibraryPaths, 'Bibliothekspfade nur auf Wunsch (Dauer)');
  Assert.IsTrue(mSettings.IndexUsages, 'Verwendungen standardmäßig an (#492)');
  Assert.IsTrue(mSettings.IndexCoverage, 'Lücken im Index standardmäßig auswerten (#2993)');
  mSettings := Parse('{"index": {"coverage": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.IndexCoverage);
  mSettings := Parse('{"index": {"coverage": "nein"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mSettings.IndexCoverage, 'ungültiger Wert: Vorgabe bleibt');
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual<NativeInt>(0, Length(mSettings.IndexExclude));
  mSettings := Parse('{"index": {"projectGroup": false, "searchPaths": false, "libraryPaths": false, ' +
    '"usages": false, "exclude": ["**/Demos/**"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.IndexProjectGroup or mSettings.IndexSearchPaths or mSettings.IndexLibraryPaths);
  Assert.IsFalse(mSettings.IndexUsages);
  Parse('{"index": {"usages": "ja"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(TExclusions.Contains(mSettings.IndexExclude, 'C:\Komponenten\Demos\Main.pas'));
  Assert.IsFalse(TExclusions.Contains(mSettings.IndexExclude, 'C:\Komponenten\Source\Main.pas'));
  Parse('{"index": {"exclude": "Demos", "x": true}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"index": {"searchPaths": false}}', '{"index": {"exclude": []}}', mIssues);
  Assert.IsTrue(mSettings.IndexSearchPaths, 'atlas.json ersetzt den ganzen Abschnitt');
  // Aufräumen des Cache-Ordners (#905)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.IndexRemoveOrphans, 'verwaiste Caches standardmäßig löschen');
  Assert.AreEqual(14, mSettings.IndexCacheMaxAgeDays);
  Assert.AreEqual(1024, mSettings.IndexCacheMaxMb);
  mSettings := Parse('{"index": {"removeOrphans": false, "cacheMaxAgeDays": 0, "cacheMaxMb": 2048}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.IndexRemoveOrphans);
  Assert.AreEqual(0, mSettings.IndexCacheMaxAgeDays);
  Assert.AreEqual(2048, mSettings.IndexCacheMaxMb);
  mSettings := Parse('{"index": {"removeOrphans": 1, "cacheMaxAgeDays": -1, "cacheMaxMb": "viel"}}', mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(mSettings.IndexRemoveOrphans);
  Assert.AreEqual(14, mSettings.IndexCacheMaxAgeDays);
  Assert.AreEqual(1024, mSettings.IndexCacheMaxMb);
  mSettings := TConfigurationParser.ParseLayered('{"index": {"cacheMaxAgeDays": 30}}', '{}', mIssues);
  Assert.AreEqual(30, mSettings.IndexCacheMaxAgeDays);
end;
/// <summary>Einstellungen ab „Protokoll (#265)“.</summary>
procedure ReadsProtocolSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Protokoll (#265)
  Assert.AreEqual('info', Parse('{}', mIssues).LogLevel);
  mSettings := Parse('{"logLevel": "debug", "logFile": "C:\\Log\\lsp.log", "traceFile": "t.json"}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('debug', mSettings.LogLevel);
  Assert.AreEqual('C:\Log\lsp.log', mSettings.LogFile);
  Assert.AreEqual('t.json', mSettings.TraceFile);
  Assert.AreEqual('info', Parse('{"logLevel": "laut"}', mIssues).LogLevel);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"logLevel": "error"}', '{"logLevel": "warning"}', mIssues);
  Assert.AreEqual('warning', mSettings.LogLevel);
end;

procedure TConfigurationFeatureTests.ChecksIssueConnections;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"issues": {"connections": [{"name": "Firma", "provider": "youtrack",' +
    ' "url": "https://youtrack.firma.local"}, {"name": "GitHub", "provider": "github", "url": "https://github.com"}]}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Beispiel aus dem Issue ohne Meldung');
  Assert.IsTrue(mSettings.IssueConnections.StartsWith('['), mSettings.IssueConnections);
  Assert.IsTrue(mSettings.IssueConnections.Contains('"Firma"'), mSettings.IssueConnections);
  Parse('{"issues": {"connections": [{"name": "A", "provider": "youtrack", "url": "http://yt.local"},' +
    ' {"name": "a", "provider": "github", "url": "https://user@github.com"}, {"provider": "", "url": 3, "token": "x"},' +
    ' 3], "queries": []}}', mIssues);
  // http; Doppelname a und Benutzer in der Adresse; url kein String, token unbekannt, ohne name, ohne provider (leer)
  // und ohne url; 3. queries ist seit #1262 bekannt.
  Assert.AreEqual(9, Integer(Length(mIssues)));
  // Sprache der Oberfläche (#1263): de oder en.
  Parse('{"issues": {"connections": [{"name": "A", "provider": "youtrack", "url": "https://yt.local",' +
    ' "language": "de"}, {"name": "B", "provider": "youtrack", "url": "https://yt2.local", "language": "fr"}]}}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'nur "fr"');
  Parse('{"issues": {"connections": {"name": "A"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  Parse('{"issues": []}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'kein Objekt');
  mSettings := TConfigurationParser.ParseLayered('{}', '{"issues": {"connections": [{"name": "B", "provider": "github",' +
    ' "url": "https://github.com"}]}}', mIssues);
  Assert.IsTrue(mSettings.IssueConnections.Contains('"B"'), 'Datei vor Editor');
end;

procedure TConfigurationFeatureTests.ChecksIssueProjects;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"issues": {"projects": [{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", ' +
    '"connection": "Firma", "project": "KASSE"}, {"match": "C:\\Projekte\\Atlas", "connection": "GitHub"}]}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Beispiel aus dem Issue ohne Meldung; project darf fehlen');
  Assert.IsTrue(mSettings.IssueProjects.StartsWith('['), mSettings.IssueProjects);
  Assert.IsTrue(mSettings.IssueProjects.Contains('"KASSE"'), mSettings.IssueProjects);
  Parse('{"issues": {"projects": [{"match": "C:\\A", "connection": "Firma"}, ' +
    '{"match": "c:/a/", "connection": "GitHub"}, {"connection": 3, "project": 4, "x": 1}, 3]}}', mIssues);
  // Pfad doppelt; connection kein String, project kein String, x unbekannt, ohne match, ohne connection; 3.
  Assert.AreEqual(7, Integer(Length(mIssues)));
  Parse('{"issues": {"projects": {"match": "C:\\A"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  // Arbeitskopien (#1926): Liste von Ordnern; anderes meldet der Server einmal.
  Parse('{"issues": {"projects": [{"match": "C:\\A", "connection": "Firma", ' +
    '"paths": ["D:\\SVN\\A\\trunk", "D:\\SVN\\B"]}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'paths als Liste ohne Meldung');
  Parse('{"issues": {"projects": [{"match": "C:\\A", "connection": "Firma", "paths": "D:\\SVN"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'paths keine Liste');
  // Sichtbarkeit neuer Kommentare (#2436): Name einer Gruppe.
  Parse('{"issues": {"projects": [{"match": "C:\\A", "connection": "Firma", "commentVisibility": "Support"}, ' +
    '{"match": "C:\\B", "connection": "Firma", "commentVisibility": 3}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'commentVisibility kein Text');
  // Versionsfeld des Tracker-Projekts: ein Name; anderes meldet der Server einmal.
  Parse('{"issues": {"projects": [{"match": "C:\\A", "connection": "Firma", "versionField": "Fix versions"}, ' +
    '{"match": "C:\\B", "connection": "Firma", "versionField": ["Fix versions"]}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'versionField als Text ohne Meldung, als Liste gemeldet');
  mSettings := TConfigurationParser.ParseLayered('{}', '{"issues": {"projects": [{"match": "C:\\B", ' +
    '"connection": "Firma"}]}}', mIssues);
  Assert.IsTrue(mSettings.IssueProjects.Contains('Firma'), 'Datei vor Editor');
end;
procedure TConfigurationFeatureTests.ChecksIssueQueries;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"issues": {"queries": [{"name": "Mir zugewiesen", "query": "assignee: meine #Ungelöst"}, ' +
    '{"name": "Sprint", "query": "#{Aktueller Sprint}", "connection": "Firma", "project": "KASSE"}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'connection und project dürfen fehlen');
  Assert.IsTrue(mSettings.IssueQueries.StartsWith('['), mSettings.IssueQueries);
  Assert.IsTrue(mSettings.IssueQueries.Contains('"Sprint"'), mSettings.IssueQueries);
  Parse('{"issues": {"queries": [{"name": "A", "query": "x"}, {"name": "a", "query": ""}, ' +
    '{"connection": 3, "x": 1}, 3]}}', mIssues);
  // Name doppelt, query leer; connection kein String, x unbekannt, ohne name, ohne query; 3.
  Assert.AreEqual(7, Integer(Length(mIssues)));
  Parse('{"issues": {"queries": {"name": "A"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
  mSettings := TConfigurationParser.ParseLayered('{}', '{"issues": {"queries": [{"name": "B", "query": "y"}]}}',
    mIssues);
  Assert.IsTrue(mSettings.IssueQueries.Contains('"B"'), 'Datei vor Editor');
end;
procedure TConfigurationFeatureTests.ChecksIssueConnectionStates;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"issues": {"connections": [{"name": "Firma", "provider": "youtrack",' +
    ' "url": "https://youtrack.firma.local", "stateField": "Status", "assigneeField": "Zuständig",' +
    ' "startState": "In Arbeit", "endStates": ["Zur Prüfung", "Erledigt"]}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Felder aus #1266 ohne Meldung');
  Assert.IsTrue(mSettings.IssueConnections.Contains('"endStates"'), mSettings.IssueConnections);
  Parse('{"issues": {"connections": [{"name": "Firma", "provider": "youtrack", "url": "https://yt.local",' +
    ' "stateField": 3, "endStates": "Erledigt"}, {"name": "B", "provider": "github", "url": "https://github.com",' +
    ' "endStates": ["Erledigt", 4]}]}}', mIssues);
  // stateField keine Zeichenkette, endStates keine Liste, 4 kein Text.
  Assert.AreEqual(3, Integer(Length(mIssues)));
  // #2126: reviewStates wie endStates.
  Parse('{"issues": {"connections": [{"name": "Firma", "provider": "youtrack", "url": "https://yt.local",' +
    ' "reviewStates": ["Zur Prüfung"]}, {"name": "B", "provider": "github", "url": "https://github.com",' +
    ' "reviewStates": "QA"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].Message.Contains('reviewStates'), mIssues[0].Message);
  // #2134: githubStateTarget nur project oder label, githubProject ein Text.
  Parse('{"issues": {"connections": [{"name": "A", "provider": "github", "url": "https://github.com",' +
    ' "githubStateTarget": "label", "githubProject": "beispiel/4"}, {"name": "B", "provider": "github",' +
    ' "url": "https://github.example.com", "githubStateTarget": "beides", "githubProject": 4}]}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].Message.Contains('githubStateTarget'), mIssues[0].Message);
end;
procedure TConfigurationFeatureTests.ReadsCompilerSettings;
begin
  ReadsUsesCommand;
  ReadsDocComment;
  ReadsBudgetAndTimeLimits;
  ReadsCheckCache;
  ReadsServerStatusPort;
  ReadsIndexScope;
  ReadsIndexLibraryNames;
  ReadsProtocolSettings;
end;
procedure TConfigurationFeatureTests.ReadsDeploymentRequired;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('', mSettings.DeploymentRequired, 'Vorgabe: keine Pflichtdateien');
  mSettings := Parse('{"deployment": {"required": {"Win64": ["sqlite3.dll"], "*": ["license.dat"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(mSettings.DeploymentRequired.Contains('"Win64"'), mSettings.DeploymentRequired);
  Assert.IsTrue(mSettings.DeploymentRequired.Contains('license.dat'), mSettings.DeploymentRequired);
  Parse('{"deployment": {"required": {"Win64": "sqlite3.dll"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Dateien müssen eine Liste sein');
  Parse('{"deployment": {"required": ["sqlite3.dll"]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'required muss ein Objekt sein');
  Parse('{"deployment": {"other": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannter Schlüssel');
  mSettings := TConfigurationParser.ParseLayered('{"deployment": {"required": {"*": ["editor.dat"]}}}',
    '{"deployment": {"required": {"*": ["datei.dat"]}}}', mIssues);
  Assert.IsTrue(mSettings.DeploymentRequired.Contains('datei.dat'), 'Datei vor Editor');
  Assert.IsFalse(mSettings.DeploymentRequired.Contains('editor.dat'), 'Datei vor Editor');
end;
procedure TConfigurationFeatureTests.ReadsVcsProvider;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Versionsverwaltung (#571): Vorgabe auto.
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('auto', mSettings.VcsProvider);
  mSettings := Parse('{"vcs": {"provider": "svn"}}', mIssues);
  Assert.AreEqual('svn', mSettings.VcsProvider);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"vcs": {"provider": "cvs", "x": 1}}', mIssues);
  Assert.AreEqual('auto', mSettings.VcsProvider, 'unbekannter Wert bleibt bei der Vorgabe');
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Parse('{"vcs": "git"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'vcs muss ein Objekt sein');
  mSettings := TConfigurationParser.ParseLayered('{"vcs": {"provider": "git"}}', '{"vcs": {"provider": "off"}}',
    mIssues);
  Assert.AreEqual('off', mSettings.VcsProvider, 'Datei vor Editor');
  mSettings := TConfigurationParser.ParseLayered('', '{"vcs": {"provider": "git"}}', mIssues);
  Assert.AreEqual('git', mSettings.VcsProvider);
end;
procedure TConfigurationFeatureTests.ReadsBuildSourceInfo;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('', mSettings.BuildSourceInfo, 'Vorgabe: nichts');
  mSettings := Parse('{"build": {"sourceInfo": {"enabled": true, "file": "Info.inc", "versionKey": "Comments",' +
    ' "incrementBuild": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(mSettings.BuildSourceInfo.Contains('"versionKey": "Comments"'), 'Text für das Plugin');
  Parse('{"build": {"sourceInfo": {"enabled": "ja"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'enabled muss true oder false sein');
  Parse('{"build": {"sourceInfo": {"file": true}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'file muss ein Text sein');
  Parse('{"build": {"sourceInfo": {"datei": "x"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannter Schlüssel');
  Parse('{"build": {"sourceInfo": true}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'muss ein Objekt sein');
end;

procedure TConfigurationFeatureTests.ReadsBuildGateByBranch;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('', mSettings.BuildGateByBranch, 'Vorgabe: keine Zuordnung');
  mSettings := Parse('{"build": {"gateByBranch": {"main": "block", "claude/*": "off"}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('{"main": "block", "claude/*": "off"}', mSettings.BuildGateByBranch);
  Parse('{"build": {"gateByBranch": {"main": "streng"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannte Stufe');
  Parse('{"build": {"gateByBranch": ["main"]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'muss ein Objekt sein');
  Parse('{"build": {"gate": "block"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'build.gate steht nicht in atlas.json');
  Parse('{"build": "x"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'build muss ein Objekt sein');
end;
procedure TConfigurationFeatureTests.ReadsVcsToolPathsAndTimeout;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('', mSettings.VcsGitPath, 'leer = automatisch suchen');
  Assert.AreEqual('', mSettings.VcsSvnPath);
  Assert.AreEqual(15, mSettings.VcsTimeoutSeconds);
  mSettings := Parse('{"vcs": {"git": {"path": "D:\\Portable\\Git\\cmd\\git.exe"}, ' +
    '"svn": {"path": "C:\\Programme\\TortoiseSVN\\bin\\svn.exe"}, "timeoutSeconds": 60}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('D:\Portable\Git\cmd\git.exe', mSettings.VcsGitPath);
  Assert.AreEqual('C:\Programme\TortoiseSVN\bin\svn.exe', mSettings.VcsSvnPath);
  Assert.AreEqual(60, mSettings.VcsTimeoutSeconds);
  mSettings := Parse('{"vcs": {"timeoutSeconds": 0}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unter 1');
  Assert.AreEqual(15, mSettings.VcsTimeoutSeconds, 'ungültig: Vorgabe');
  Parse('{"vcs": {"timeoutSeconds": 301}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'über 300');
  Parse('{"vcs": {"timeoutSeconds": "30"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Text statt Zahl');
  mSettings := Parse('{"vcs": {"git": "git.exe", "svn": {"pfad": "svn.exe"}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'git muss ein Objekt sein, svn.pfad unbekannt');
  Assert.AreEqual('', mSettings.VcsGitPath);
  Assert.AreEqual('', mSettings.VcsSvnPath);
  mSettings := TConfigurationParser.ParseLayered('{"vcs": {"timeoutSeconds": 30}}',
    '{"vcs": {"provider": "svn", "svn": {"path": "s.exe"}}}', mIssues);
  Assert.AreEqual('svn', mSettings.VcsProvider, 'Datei vor Editor');
  Assert.AreEqual('s.exe', mSettings.VcsSvnPath);
  Assert.AreEqual(15, mSettings.VcsTimeoutSeconds, 'die Datei bestimmt den ganzen Abschnitt vcs');
  // #1286: vcs.projects wird geprüft und als Text weitergegeben.
  mSettings := Parse('{"vcs": {"projects": [{"match": "C:\\Kasse", "provider": "svn"}, ' +
    '{"match": "C:\\Kasse\\Lib", "provider": "git", "mainBranch": "develop"}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.Contains(mSettings.VcsProjects, '"develop"');
  Parse('{"vcs": {"projects": [{"match": "c:/kasse/"}, {"match": "C:\\Kasse"}, {"provider": "cvs"}, 3, ' +
    '{"match": "C:\\X", "mainBranch": "mein branch", "y": 1}]}}', mIssues);
  Assert.AreEqual(6, Integer(Length(mIssues)),
    'doppelter Pfad, unbekannte Art, ohne match, kein Objekt, Leerzeichen im Branch, unbekannte Angabe');
  Parse('{"vcs": {"projects": [{"match": "C:\\Kasse\\Lib"}, {"match": "C:\\\\Kasse\\Lib"}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'doppelter Trenner, derselbe Ordner wie im Plugin');
  Parse('{"vcs": {"projects": {}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'keine Liste');
end;

procedure TConfigurationFeatureTests.ReadsFormatSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(2, mSettings.Formatting.IndentSize);
  Assert.AreEqual<TFormatKeys>([], mSettings.Formatting.Given);
  mSettings := Parse('{"format": {"useTabs": true, "keywordCase": "lower", "endOfLine": "crlf", ' +
    '"spaceAfterComma": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(mSettings.Formatting.UseTabs);
  Assert.AreEqual<TKeywordCase>(TKeywordCase.Lower, mSettings.Formatting.KeywordCase);
  Assert.AreEqual(#13#10, mSettings.Formatting.EndOfLine);
  Assert.IsFalse(mSettings.Formatting.SpaceAfterComma);
  Assert.AreEqual<TFormatKeys>([TFormatKey.UseTabs, TFormatKey.KeywordCase, TFormatKey.EndOfLine,
    TFormatKey.SpaceAfterComma], mSettings.Formatting.Given);
  mSettings := Parse('{"format": {"indentSize": 0, "keywordCase": "camel", "x": 1}}', mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.AreEqual<TFormatKeys>([], mSettings.Formatting.Given);
  // Blockstruktur, Stellung, Umbruch und Ausrichtung (#43).
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(mSettings.Formatting.Reindent);
  Assert.AreEqual<TBlockPlacement>(TBlockPlacement.Preserve, mSettings.Formatting.BeginPlacement);
  Assert.AreEqual(0, mSettings.Formatting.MaxLineLength);
  Assert.IsFalse(mSettings.Formatting.SortUses);
  mSettings := Parse('{"format": {"reindent": false, "beginPlacement": "newLine", "elsePlacement": "sameLine", ' +
    '"maxLineLength": 100, "alignAssignments": true, "alignDeclarations": true, "alignComments": true, ' +
    '"sortUses": true}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(mSettings.Formatting.Reindent);
  Assert.AreEqual<TBlockPlacement>(TBlockPlacement.NewLine, mSettings.Formatting.BeginPlacement);
  Assert.AreEqual<TBlockPlacement>(TBlockPlacement.SameLine, mSettings.Formatting.ElsePlacement);
  Assert.AreEqual(100, mSettings.Formatting.MaxLineLength);
  Assert.IsTrue(mSettings.Formatting.AlignAssignments);
  Assert.IsTrue(mSettings.Formatting.AlignDeclarations);
  Assert.IsTrue(mSettings.Formatting.AlignComments);
  Assert.IsTrue(mSettings.Formatting.SortUses);
  Assert.AreEqual<TFormatKeys>([TFormatKey.MaxLineLength], mSettings.Formatting.Given);
  Parse('{"format": {"beginPlacement": "below", "maxLineLength": -1}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;
procedure TConfigurationFeatureTests.FileOverridesEditorPerKey;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered(
    '{"serverPath": "C:\\Bin\\AtlasServer.exe", "platform": "Win32", "config": "Release", "language": "en"}',
    '{ // Datei gewinnt'#10' "platform": "Win64", "language": "de" }', mIssues);
  Assert.AreEqual('Win64', mSettings.Platform);
  Assert.AreEqual('de', mSettings.Language);
  Assert.AreEqual('Release', mSettings.Config);
  // Unbekannte Editor-Schlüssel wie serverPath erzeugen keine Meldung.
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;
procedure TConfigurationFeatureTests.MergesRulesPerId;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered(
    '{"rules": {"with-statement": "error", "unused-variable": "hint"}}',
    '{"rules": {"with-statement": "off"}}', mIssues);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Off, mSettings.RuleSeverity('with-statement', TRuleSeverity.Warning));
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Hint, mSettings.RuleSeverity('unused-variable', TRuleSeverity.Warning));
end;
procedure TConfigurationFeatureTests.ExcludeTestsGlobalOrProject;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsTrue(TConfigurationParser.ParseLayered('{"excludeTests": true}', '{"platform": "Win64"}',
    mIssues).ExcludeTests);
  Assert.IsFalse(TConfigurationParser.ParseLayered('{"excludeTests": true}', '{"excludeTests": false}',
    mIssues).ExcludeTests);
  Assert.IsTrue(TConfigurationParser.ParseLayered('', '{"excludeTests": true}', mIssues).ExcludeTests);
  Assert.IsFalse(TConfigurationParser.ParseLayered('{"platform": "Win32"}', '', mIssues).ExcludeTests);
end;
procedure TConfigurationFeatureTests.EditorOrFileAlone;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual('Win32', TConfigurationParser.ParseLayered('{"platform": "Win32"}', '', mIssues).Platform);
  Assert.AreEqual('Win64', TConfigurationParser.ParseLayered('', '{"platform": "Win64"}', mIssues).Platform);
  // Ohne Angabe entscheidet der Client (#1458).
  Assert.AreEqual('', TConfigurationParser.ParseLayered('', '', mIssues).Language);
  // Meldungen gelten nur der Datei.
  TConfigurationParser.ParseLayered('{"language": "fr"}', '{"language": "xx"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;
procedure TConfigurationFeatureTests.ReadsDefaultEncoding;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual(65001, Parse('{}', mIssues).DefaultEncoding);
  Assert.AreEqual(1250, Parse('{"encoding": "windows-1250"}', mIssues).DefaultEncoding);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(65001, Parse('{"encoding": "utf-8"}', mIssues).DefaultEncoding);
  // Unbekannte Kodierung: Meldung, es bleibt UTF-8.
  Assert.AreEqual(65001, Parse('{"encoding": "klingonisch"}', mIssues).DefaultEncoding);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // atlas.json hat Vorrang vor dem Editor.
  Assert.AreEqual(1252, TConfigurationParser.ParseLayered('{"encoding": "1250"}', '{"encoding": "cp1252"}',
    mIssues).DefaultEncoding);
  Assert.AreEqual(1250, TConfigurationParser.ParseLayered('{"encoding": "1250"}', '{}', mIssues).DefaultEncoding);
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationFeatureTests);

end.
