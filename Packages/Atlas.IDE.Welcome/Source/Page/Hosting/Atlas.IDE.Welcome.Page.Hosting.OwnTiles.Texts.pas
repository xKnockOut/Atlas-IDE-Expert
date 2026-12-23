/// <summary>Texte der eigenen Kacheln auf der Willkommensseite auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der eigenen Kacheln (#3807), wie sie auf der Willkommensseite erscheinen: Zustände, Zahlen, Kontextmenü und
/// Beschreibungen. Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu. Texte des Dialogs
/// und der Optionsseite stehen in Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts. Zusammengesetzt werden sie in
/// Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Kennung eines Texts.</summary>
  TAtlasOwnTileTextId = (KindQuery, KindNote, KindLinks, KindNumbers, DescriptionQuery, DescriptionNote,
    DescriptionLinks, DescriptionNumbers, DescriptionTeam, Loading, Failed, Empty, EmptyProject, CouldNotLoad,
    NoTracker, NoProject, More, MoreThan, ClickPreview, Retry, Edit, Refresh, Errors, Warnings, TestsPassed,
    OpenTodos, NumbersNoProject, NotChecked, NoTestRun, TodosNotCounted, NoButtons, UnknownCommand, EmptyNote);
{$SCOPEDENUMS OFF}

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasOwnTileStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasOwnTileTextId): string; static;
    /// <summary>Text AId mit eingesetzten Werten AArgs.</summary>
    class function Fmt(AId: TAtlasOwnTileTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOwnTileTextId] of string = (
    ('Abfrage',
     'Notiz',
     'Links',
     'Zahlen',
     'Treffer einer Abfrage des Issue-Trackers',
     'Eigene Notiz mit Kästchen zum Abhaken',
     'Eigene Links und Befehle als Knöpfe',
     'Fehler, Warnungen, Tests und TODOs des Projekts',
     '%s (aus der .atlas des Projekts)',
     'Lädt …',
     'Fehlgeschlagen',
     'Keine Issues gefunden. Die Abfrage liefert für die Verbindung „%s“ nichts.',
     'Keine Issues gefunden. Die Abfrage liefert für das aktuelle Projekt nichts.',
     'Laden gescheitert: %s',
     'Der Issue-Tracker ist nicht aktiv. Die Kachel zeigt Issues, sobald er läuft.',
     'Kein Projekt ist offen. Die Abfrage nutzt den Tracker des aktuellen Projekts.',
     '+ %d weitere',
     '+ mehr als %d weitere',
     'Klick öffnet die Vorschau',
     'Wiederholen',
     'Bearbeiten …',
     'Aktualisieren',
     'Fehler',
     'Warnungen',
     'Tests bestanden',
     'Offene TODOs',
     'Kein Projekt ist offen. Die Kachel zeigt Zahlen, sobald ein Projekt offen ist.',
     'Atlas hat noch keine Datei dieses Projekts geprüft.',
     'Für dieses Projekt gibt es noch keinen Testlauf.',
     'Die TODOs zählt Atlas beim nächsten Bauen.',
     'Noch keine Knöpfe.',
     'Diesen Befehl kennt Atlas nicht: %s',
     'Die Notiz ist leer.'),
    ('Query',
     'Note',
     'Links',
     'Numbers',
     'Issues of a tracker query',
     'Your own note with check boxes',
     'Your own links and commands as buttons',
     'Errors, warnings, tests and TODOs of the project',
     '%s (from the project''s .atlas)',
     'Loading …',
     'Failed',
     'No issues found. The query returns nothing for the connection “%s”.',
     'No issues found. The query returns nothing for the current project.',
     'Could not load: %s',
     'The issue tracker is not active. The tile shows issues as soon as it is running.',
     'No project is open. The query uses the tracker of the current project.',
     '+ %d more',
     '+ more than %d more',
     'Click opens the preview',
     'Retry',
     'Edit …',
     'Refresh',
     'Errors',
     'Warnings',
     'Tests passed',
     'Open TODOs',
     'No project is open. The tile shows numbers as soon as a project is open.',
     'Atlas has not checked a file of this project yet.',
     'There is no test run for this project yet.',
     'Atlas counts the TODOs at the next build.',
     'No buttons yet.',
     'Atlas does not know this command: %s',
     'The note is empty.'));

{ TAtlasOwnTileStrings }

class function TAtlasOwnTileStrings.Text(AId: TAtlasOwnTileTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOwnTileStrings.Fmt(AId: TAtlasOwnTileTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
