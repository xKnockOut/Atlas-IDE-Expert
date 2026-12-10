unit Atlas.IDE.Build.Shell.Texts;

// Oberflächentexte des Moduls Build-Werkzeuge: Optionsseite, Befehle und Menü,
// auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
// daher keine eigene Meldung.
// Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.

interface

{$SCOPEDENUMS ON}

type
  TAtlasBuildTextId = (
    StartProfilesCommand, TasksRunCommand, TasksRunChecksCommand, TasksRepeatCommand, TasksCancelCommand,
    TasksOutputCommand, TasksFindingsCommand, MenuGroupBuild, TasksMenuEmpty, CompilerSwitchesCommand,
    SettingsStartProfiles, SettingsStartProfilesStatusField, SettingsOpenBuildTitle, SettingsOpenBuild,
    SettingsOpenBuildNone, SettingsOpenBuildCheck, SettingsOpenBuildMake, SettingsOpenBuildBuild,
    SettingsOpenBuildScope, SettingsOpenBuildScopeAll, SettingsOpenBuildScopeActive, SettingsOpenBuildDelay,
    SettingsOpenBuildExclude, SettingsOpenBuildConfig, SettingsOpenBuildPlatform, SettingsTasksTitle,
    SettingsTasksEnabled, SettingsTasksProblemsFromOutput, SettingsTasksBeforeBuild, SettingsTasksBeforeBuildOff,
    SettingsTasksBeforeBuildWarn, SettingsTasksBeforeBuildBlock, SettingsTasksSaveBeforeRun,
    SettingsTasksRunChecksParallel, SettingsTasksOnlyFindings, SettingsBuildCompilerSwitches,
    SettingsBuildSwitchesInStatusBar, SettingsStopRunningProgram, SettingsStopRunningProgramAsk,
    SettingsStopRunningProgramAlways, SettingsStopRunningProgramNever, TasksSetupCommand,
    SettingsTasksSuggestSetup, ModuleName, ProjectOptionsCommand, ProjectChangesCommand, SettingsTasksRunOnSave,
    MessagesCommand, SettingsBuildDimFollowUpErrors, SettingsTasksStartProfiles,
    ErrorInsightCommand, SettingsBuildErrorInsightCheck,
    SettingsBuildTabMarkers, SettingsBuildTabMarkersAll, SettingsBuildTabMarkersCompiler,
    SettingsBuildTabMarkersOff, InternalErrorCommand,
    SettingsBuildInternalErrorHelp,
    RuntimeFilesCommand, SettingsRuntimeFilesAfterRelease, DeprecatedUsagesCommand, ExeSizeCommand,
    SettingsAnalyzeExeSize, SettingsBuildInterfaceChangeCost,
    GroupOrderCommand, SettingsCheckGroupOrder,
    ComponentsCommand, SettingsBuildComponentsWindow,
    ProjectOptionSearchCommand, SettingsProjectOptionsSearch, SettingsCheckOutputDirs,
    PathEditorSearchCommand, PathEditorLibraryCommand, SettingsPathEditor,
    UnitSourcesCommand, SettingsSearchPathDoctor,
    ConditionalSymbolsCommand, SettingsConditionalSymbols,
    SettingsAutoRebuild, SettingsAutoRebuildAsk, SettingsAutoRebuildAlways, SettingsAutoRebuildNever,
    DcuCheckCommand, SettingsCheckDcus);

  TAtlasBuildTexts = class
  public
    class function Text(AId: TAtlasBuildTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBuildTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBuildTextId] of string = (
    ('Startprofil: …',
     'Aufgabe ausführen …',
     'Alle Prüfungen ausführen',
     'Letzte Aufgabe wiederholen',
     'Aufgaben abbrechen',
     'Aufgaben: nur Befunde / ganze Ausgabe',
     'Aufgaben: Befunde ein- oder ausblenden …',
     'Build',
     '(keine Aufgaben in atlas.json)',
     'Atlas: Compiler-Schalter',
     'Startprofile (Befehl „Startprofil: …“, Startoptionen setzen)',
     'Startprofil in der Statusleiste anzeigen',
     'Beim Öffnen eines Projekts oder einer Projektgruppe',
     'Einmal bauen:',
     'nicht bauen',
     'Syntaxprüfung',
     'Compilieren (Make)',
     'Erzeugen (Build)',
     'In einer Projektgruppe:',
     'alle Projekte',
     'nur das aktive Projekt',
     'Warten, bis die IDE ruhig ist (ms):',
     'Nicht bauen (Projektnamen, durch Komma getrennt):',
     'Konfiguration (leer = wie im Projekt):',
     'Zielplattform (leer = wie im Projekt):',
     'Projektaufgaben',
     'Projektaufgaben aus atlas.json anbieten',
     'Fundstellen als Befunde in Problemliste und Editor',
     'Prüfungen (Gruppe check) vor dem Build',
     'nicht ausführen',
     'ausführen, der Build läuft weiter',
     'ausführen, Verstöße brechen den Build ab',
     'Geänderte Dateien vor dem Start speichern',
     'Prüfungen gleichzeitig statt nacheinander',
     'Im Register „Atlas-Aufgaben“ nur Befunde zeigen',
     'Fenster „Compiler-Schalter“ (wirksame Schalter an der Cursorposition mit Herkunft)',
     'Abweichende Schalter in der Statusleiste zeigen',
     'Läuft das Programm noch, vor dem Build:',
     'fragen',
     'beenden',
     'nichts tun',
     'Projektaufgaben einrichten …',
     'Projektaufgaben vorschlagen, wenn ein Projekt Skripte, aber keine Aufgaben hat (Schnellaktion der Willkommensseite)',
     'Build-Werkzeuge',
     'Atlas: Projektoptionen vergleichen …',
     'Atlas: Projektänderungen anzeigen …',
     'Aufgaben mit runOn „save“ nach dem Speichern starten (2 s entprellt, nicht während Build oder Debugger)',
     'Atlas: Compilermeldungen gruppieren und vergleichen …',
     'Wahrscheinliche Folgefehler abschwächen (Fenster „Compilermeldungen“)',
     'Aufgaben der Startprofile ausführen (before vor dem Start, after nach dem Ende des Programms)',
     'Atlas: Error Insight mit dem Compiler vergleichen …',
     'Error Insight nach dem Bauen mit dem Compiler vergleichen (Statusfeld)',
     'Marken an den Editor-Reitern (Fehler rot, Warnungen gelb):',
     'Compiler und Atlas',
     'nur Compiler',
     'aus',
     'Atlas: Hilfe bei internem Compilerfehler …',
     'Bei internen Compilerfehlern Hilfe anbieten (Dialog mit Schritten)',
     'Atlas: Laufzeitdateien ermitteln …',
     'Nach einem erfolgreichen Release-Build fehlende Laufzeitdateien melden (eine Zeile in der Meldungsansicht)',
     'Atlas: Veraltete Aufrufe ersetzen …',
     'Atlas: Größe der exe nach Units …',
     'Nach einem erfolgreichen Build die Größe der exe und die größte Zunahme melden (eine Zeile in der ' +
       'Meldungsansicht; braucht die detaillierte Map-Datei)',
     'Nach dem Speichern die Kosten einer Änderung im interface zeigen (Units, Zeit)',
     'Atlas: Projektgruppe prüfen …',
     'Kompilierreihenfolge der Projektgruppe vor jedem Gruppen-Build prüfen',
     'Atlas: Komponenten (Stückliste) …',
     'Fenster „Atlas Components“ (Stückliste) anbieten',
     'Atlas: Optionen suchen …',
     'Suchfenster für Projektoptionen (Befehl „Optionen suchen …“, Palette „option:“)',
     'Ausgabeordner der Projektgruppe mitprüfen (gemeinsamer DCU-Ordner, dieselbe Ausgabedatei)',
     'Atlas: Suchpfad bearbeiten …',
     'Atlas: Bibliothekspfad bearbeiten …',
     'Pfad-Editor für Such- und Bibliothekspfade (Befehle „Suchpfad bearbeiten“ und „Bibliothekspfad bearbeiten“)',
     'Atlas: Suchpfad-Doktor …',
     'Suchpfad-Doktor (Befehl „Suchpfad-Doktor“: mehrfach gefundene Units und veraltete .dcu des aktiven Projekts)',
     'Atlas: Bedingte Symbole …',
     'Bedingte Symbole (Befehl „Bedingte Symbole“: Abfragen ohne Definition und nie abgefragte Symbole des aktiven Projekts)',
     'Sauber neu bauen, wenn der Make der IDE nicht reicht',
     'Einmal fragen und den Grund nennen',
     'Ohne Rückfrage neu bauen (Hinweis im Meldungsfenster)',
     'Nie eingreifen',
     'Atlas: DCUs prüfen …',
     'Nach den Fehlern F2051, F2063 und F2084 die .dcu im Suchpfad auf veraltete, doppelte und fremde prüfen und ' +
       'melden'),
    ('Start profile: …',
     'Run task …',
     'Run all checks',
     'Repeat last task',
     'Cancel tasks',
     'Tasks: findings only / whole output',
     'Tasks: show or hide findings …',
     'Build',
     '(no tasks in atlas.json)',
     'Atlas: Compiler switches',
     'Start profiles (command “Start profile: …”, set run options)',
     'Show start profile in the status bar',
     'When opening a project or project group',
     'Build once:',
     'do not build',
     'Syntax check',
     'Compile (Make)',
     'Build',
     'In a project group:',
     'all projects',
     'only the active project',
     'Wait until the IDE is idle (ms):',
     'Do not build (project names, separated by commas):',
     'Configuration (empty = as in the project):',
     'Target platform (empty = as in the project):',
     'Project tasks',
     'Offer project tasks from atlas.json',
     'Findings in the problem list and the editor',
     'Checks (group check) before the build',
     'do not run',
     'run, the build continues',
     'run, violations cancel the build',
     'Save changed files before running',
     'Run checks in parallel',
     'Show only findings in the "Atlas tasks" tab',
     'Compiler switches window (effective switches at the cursor with their origin)',
     'Show deviating switches in the status bar',
     'If the program is still running, before the build:',
     'ask',
     'stop it',
     'do nothing',
     'Set up project tasks …',
     'Suggest project tasks when a project has scripts but no tasks (quick action of the welcome page)',
     'Build tools',
     'Atlas: Compare project options…',
     'Atlas: Show project changes…',
     'Start tasks with runOn "save" after saving (debounced by 2 s, not during a build or the debugger)',
     'Atlas: Group and compare compiler messages…',
     'Dim probable follow-up errors (window “Compiler messages”)',
     'Run the tasks of start profiles (before: before the start, after: when the program ends)',
     'Atlas: Compare Error Insight with the compiler…',
     'Compare Error Insight with the compiler after a build (status field)',
     'Marks on the editor tabs (errors red, warnings yellow):',
     'Compiler and Atlas',
     'Compiler only',
     'off',
     'Atlas: Help with an internal compiler error…',
     'Offer help for internal compiler errors (dialog with steps)',
     'Atlas: Determine runtime files…',
     'After a successful Release build, report missing runtime files (one line in the message view)',
     'Atlas: Replace deprecated calls…',
     'Atlas: Exe size by unit…',
     'After a successful build, report the exe size and the biggest growth (one line in the message view; needs ' +
       'the detailed map file)',
     'Show the cost of an interface change after saving (units, time)',
     'Atlas: Check project group …',
     'Check the compile order of the project group before every group build',
     'Atlas: Components (bill of materials) …',
     'Offer the “Atlas Components” window (bill of materials)',
     'Atlas: Search options…',
     'Project options search window (command "Search options…", palette "option:")',
     'Also check the output folders of the project group (shared DCU folder, same output file)',
     'Atlas: Edit search path…',
     'Atlas: Edit library path…',
     'Path editor for search and library paths (commands "Edit search path" and "Edit library path")',
     'Atlas: Search path doctor…',
     'Search path doctor (command "Search path doctor": units found more than once and outdated .dcu of the active project)',
     'Atlas: Conditional symbols…',
     'Conditional symbols (command "Conditional symbols": tests without a definition and symbols never tested in the active project)',
     'Rebuild cleanly when the IDE''s Make is not enough',
     'Ask once and name the reason',
     'Rebuild without asking (note in the Messages view)',
     'Never step in',
     'Atlas: Check DCUs …',
     'After the errors F2051, F2063 and F2084 check the .dcu in the search path for outdated, duplicate and ' +
       'foreign ones and report them'));

{ TAtlasBuildTexts }

class function TAtlasBuildTexts.Text(AId: TAtlasBuildTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBuildTexts.Fmt(AId: TAtlasBuildTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
