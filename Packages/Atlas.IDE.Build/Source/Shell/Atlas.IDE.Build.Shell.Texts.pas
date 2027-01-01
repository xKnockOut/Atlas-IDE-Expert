/// <summary>Oberflächentexte der Shell des Moduls Build-Werkzeuge auf Deutsch und Englisch: Befehle und Menü (#1455).
/// </summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasBuildTextId = (
    StartProfilesCommand, TasksRunCommand, TasksRunChecksCommand, TasksRepeatCommand, TasksCancelCommand,
    TasksOutputCommand, TasksFindingsCommand, MenuGroupBuild, TasksMenuEmpty, CompilerSwitchesCommand,
    TasksSetupCommand, ModuleName, ProjectOptionsCommand, ProjectChangesCommand, MessagesCommand,
    ErrorInsightCommand, InternalErrorCommand, RuntimeFilesCommand, DeprecatedUsagesCommand, ExeSizeCommand,
    GroupOrderCommand, ComponentsCommand, ProjectOptionSearchCommand, PathEditorSearchCommand,
    PathEditorLibraryCommand, UnitSourcesCommand, ConditionalSymbolsCommand, ObsoleteBranchesCommand,
    DcuCheckCommand, GroupAffectedCommand, MatrixCommand, SnapshotsCommand, TwinCommand, TwinWindowCommand,
    MatrixGroupCommand, RuleGapsCommand);

  TAtlasBuildTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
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
     'Projektaufgaben einrichten …',
     'Build-Werkzeuge',
     'Atlas: Projektoptionen vergleichen …',
     'Atlas: Projektänderungen anzeigen …',
     'Atlas: Compilermeldungen gruppieren und vergleichen …',
     'Atlas: Error Insight mit dem Compiler vergleichen …',
     'Atlas: Hilfe bei internem Compilerfehler …',
     'Atlas: Laufzeitdateien ermitteln …',
     'Atlas: Veraltete Aufrufe ersetzen …',
     'Atlas: Größe der exe nach Units …',
     'Atlas: Projektgruppe prüfen …',
     'Atlas: Komponenten (Stückliste) …',
     'Atlas: Optionen suchen …',
     'Atlas: Suchpfad bearbeiten …',
     'Atlas: Bibliothekspfad bearbeiten …',
     'Atlas: Suchpfad-Doktor …',
     'Atlas: Bedingte Symbole …',
     'Atlas: Veraltete Versionszweige auflösen …',
     'Atlas: DCUs prüfen …',
     'Atlas: Betroffene Projekte der Gruppe bauen …',
     'Atlas: Alle Kombinationen bauen …',
     'Atlas: Was hat den Build kaputt gemacht? …',
     'Atlas: Bau-Zwilling starten …',
     'Atlas: Bau-Zwilling',
     'Atlas: Alle Kombinationen der Projektgruppe bauen …',
     'Atlas: Regellücken …'),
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
     'Set up project tasks …',
     'Build tools',
     'Atlas: Compare project options…',
     'Atlas: Show project changes…',
     'Atlas: Group and compare compiler messages…',
     'Atlas: Compare Error Insight with the compiler…',
     'Atlas: Help with an internal compiler error…',
     'Atlas: Determine runtime files…',
     'Atlas: Replace deprecated calls…',
     'Atlas: Exe size by unit…',
     'Atlas: Check project group …',
     'Atlas: Components (bill of materials) …',
     'Atlas: Search options…',
     'Atlas: Edit search path…',
     'Atlas: Edit library path…',
     'Atlas: Search path doctor…',
     'Atlas: Conditional symbols…',
     'Atlas: Resolve obsolete version branches…',
     'Atlas: Check DCUs …',
     'Atlas: Build affected projects of the group …',
     'Atlas: Build all combinations …',
     'Atlas: What broke the build? …',
     'Atlas: Start build twin …',
     'Atlas: Build twin',
     'Atlas: Build all combinations of the project group …',
     'Atlas: Rule gaps…'));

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
