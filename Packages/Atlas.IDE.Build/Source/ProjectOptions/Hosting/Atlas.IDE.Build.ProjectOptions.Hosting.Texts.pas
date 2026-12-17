/// <summary>Oberflächentexte des Fensters „Projektoptionen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Projektoptionen“ (#525) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasProjectOptionsTextId = (
    Command, Title, ColumnGroup, ColumnOption, OnlyDifferences, WithBase, SearchLabel, ProjectLabel, CompareWith,
    CompareNone, Close, Summary, Reading, NoProject, NoServer, NoAnswer, ReadOnlyHint, HoverCell, HoverOrigin,
    HoverOnlyHere, HoverNotSet, GroupCompiler, GroupLinker, GroupSearchPaths, GroupDefines, GroupOutput,
    GroupVersionInfo, GroupOther, MenuEdit, MenuMoveToBase, MenuCopyToAll, MenuReset, MenuTakeFromOther, Save,
    Discard, PendingNote, PendingNoValue, MissingSite, WriteFailed, SaveFailed, DiscardFailed, InvalidValue,
    EditorTitle, Ok, Cancel, ChooseFolder, ListHint);

  TAtlasProjectOptionsStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasProjectOptionsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasProjectOptionsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasProjectOptionsTextId] of string = (
    ('Projektoptionen vergleichen …',
     'Projektoptionen: %s',
     'Gruppe',
     'Option',
     'Nur Abweichungen',
     'Spalte „Basis“ zeigen',
     'Suchen',
     'Projekt',
     'Vergleichen mit',
     '(keines)',
     'Schließen',
     '%d von %d Optionen, %d weichen ab.',
     'Lese die Projektoptionen …',
     'Projektoptionen: Es ist kein Projekt geöffnet.',
     'Projektoptionen: Der Server läuft nicht.',
     'Projektoptionen: Keine Antwort vom Server (Projektdatei nicht lesbar?).',
     'Nur lesend. Ändern bleibt in den Projektoptionen der IDE.',
     '%s in %s',
     'Gesetzt in: %s',
     'Nur hier: %s',
     'In dieser Spalte nicht gesetzt.',
     'Compiler',
     'Linker',
     'Suchpfade',
     'Definitionen',
     'Ausgabe',
     'Versionsinformation',
     'Sonstige',
     'Bearbeiten …',
     'Auf Basis übernehmen',
     'In alle Spalten übernehmen',
     'Zurücksetzen auf geerbten Wert',
     'Wert aus dem anderen Projekt übernehmen',
     'Speichern',
     'Verwerfen',
     'geändert, nicht gespeichert',
     '(geändert)',
     'Die Ebene %s gibt es im Projekt %s nicht.',
     'Projektoptionen: %s ließ sich nicht schreiben.',
     'Projektoptionen: Nicht alle Projekte ließen sich speichern.',
     'Projektoptionen: Nicht alle Änderungen ließen sich verwerfen.',
     '„%s“ ist hier nicht erlaubt. Erlaubt: %s',
     '%s bearbeiten',
     'OK',
     'Abbrechen',
     'Ordner wählen …',
     'Ein Eintrag je Zeile.'),
    ('Compare project options…',
     'Project options: %s',
     'Group',
     'Option',
     'Only differences',
     'Show base column',
     'Search',
     'Project',
     'Compare with',
     '(none)',
     'Close',
     '%d of %d options, %d differ.',
     'Reading the project options…',
     'Project options: no project is open.',
     'Project options: the server is not running.',
     'Project options: no answer from the server (project file not readable?).',
     'Read only. Changes stay in the IDE project options.',
     '%s in %s',
     'Set in: %s',
     'Only here: %s',
     'Not set in this column.',
     'Compiler',
     'Linker',
     'Search paths',
     'Defines',
     'Output',
     'Version info',
     'Other',
     'Edit…',
     'Move to base',
     'Copy to all columns',
     'Reset to inherited value',
     'Take value from the other project',
     'Save',
     'Discard',
     'changed, not saved',
     '(changed)',
     'The level %s does not exist in project %s.',
     'Project options: could not write %s.',
     'Project options: not all projects could be saved.',
     'Project options: not all changes could be discarded.',
     '"%s" is not allowed here. Allowed: %s',
     'Edit %s',
     'OK',
     'Cancel',
     'Choose folder…',
     'One entry per line.'));

class function TAtlasProjectOptionsStrings.Text(AId: TAtlasProjectOptionsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasProjectOptionsStrings.Fmt(AId: TAtlasProjectOptionsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
