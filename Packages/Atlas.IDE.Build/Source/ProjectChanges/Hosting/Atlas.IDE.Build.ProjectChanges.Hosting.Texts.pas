/// <summary>Oberflächentexte des Fensters „Projektänderungen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Projektänderungen“ (#561) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasProjectChangesTextId = (
    Command, Title, ColumnChange, ColumnState, Undo, Close, SourceCommit, SourceOpened, Summary, NoChanges, Reading,
    Unsaved, Undone, NotUndoable, UndoneNote, UndoPartial, UndoUnavailable, NoProject, NoServer, NoAnswer,
    NoBaseline);

  TAtlasProjectChangesStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasProjectChangesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasProjectChangesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasProjectChangesTextId] of string = (
    ('Projektänderungen anzeigen …',
     'Projektänderungen: %s',
     'Änderung',
     'Status',
     'Rückgängig',
     'Schließen',
     'Vergleich mit dem letzten Commit.',
     'Vergleich mit dem Stand beim Öffnen des Projekts (keine Versionsverwaltung gefunden).',
     '%d Änderungen.',
     'Keine Änderungen mit Wirkung.',
     'Lese die Projektänderungen …',
     'Das Projekt hat ungespeicherte Änderungen; sie erscheinen nach dem Speichern.',
     'zurückgenommen',
     'nicht zurücknehmbar',
     'Zurückgenommen. Das Projekt ist noch nicht gespeichert.',
     'Nur teilweise zurückgenommen: Nicht alle Ebenen oder Einträge wurden in den Projektoptionen gefunden.',
     'Nicht zurückzunehmen: Ebene oder Eintrag wurden in den Projektoptionen nicht gefunden.',
     'Projektänderungen: Es ist kein Projekt geöffnet.',
     'Projektänderungen: Der Server läuft nicht.',
     'Projektänderungen: Keine Antwort vom Server (Projektdatei nicht lesbar?).',
     'Projektänderungen: Es gibt keinen früheren Stand der Projektdatei (nicht eingecheckt, Projekt nicht geöffnet).'),
    ('Show project changes…',
     'Project changes: %s',
     'Change',
     'State',
     'Undo',
     'Close',
     'Compared with the last commit.',
     'Compared with the state when the project was opened (no version control found).',
     '%d changes.',
     'No changes with an effect.',
     'Reading the project changes…',
     'The project has unsaved changes; they appear after saving.',
     'undone',
     'cannot be undone',
     'Undone. The project is not saved yet.',
     'Only partly undone: not every level or entry was found in the project options.',
     'Cannot be undone: level or entry not found in the project options.',
     'Project changes: no project is open.',
     'Project changes: the server is not running.',
     'Project changes: no answer from the server (project file not readable?).',
     'Project changes: there is no earlier version of the project file (not committed, project not opened).'));

class function TAtlasProjectChangesStrings.Text(AId: TAtlasProjectChangesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasProjectChangesStrings.Fmt(AId: TAtlasProjectChangesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
