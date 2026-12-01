unit Atlas.IDE.Tracker.Issues.Hosting.Board.Strings;

// Oberflächentexte des Trackers für Atlas-Board: Spalten, Swimlanes, Verschieben und Zuweisen, auf Deutsch
// und Englisch (#1455). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasBoardTextId = (BoardCaption, BoardBoardHint, BoardSprintHint, BoardOnlyMine, BoardAll, BoardSearchHint,
    BoardRefresh, BoardLoading, BoardEmpty, BoardEmptyMine, BoardNoColumn, BoardColumnOpen, BoardColumnClosed,
    BoardColumnCount, BoardLaneNone, BoardMoveTitle, BoardMoveQuestion, BoardMoveComment, BoardMoveOk,
    BoardMoveDontAsk, BoardMenuStart, BoardMenuPreview, BoardMenuBrowse, BoardMenuCopy, BoardMenuAssign);

  TAtlasBoardStrings = class
  public
    class function Text(AId: TAtlasBoardTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBoardTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBoardTextId] of string = (
    ('Atlas-Board',
     'Board bzw. Projekt',
     'Sprint bzw. Iteration',
     'Nur meine',
     'Alle',
     'Suchen (Kennung, Titel, Zuständig)',
     'Aktualisieren',
     'Wird geladen …',
     'Keine Karten in diesem Sprint.',
     'Keine Karten für dich. „Alle“ zeigt das ganze Board.',
     'Ohne Spalte',
     'Offen',
     'Geschlossen',
     '%s (%d)',
     'Ohne Zuordnung',
     'Karte verschieben',
     '%s → %s?',
     'Kommentar (optional, Markdown):',
     'Verschieben',
     'Nicht mehr fragen',
     'Beginnen',
     'Vorschau',
     'Im Browser öffnen',
     'Kennung kopieren',
     'Mir zuweisen'),
    ('Atlas board',
     'Board or project',
     'Sprint or iteration',
     'Mine only',
     'All',
     'Search (key, title, assignee)',
     'Refresh',
     'Loading…',
     'No cards in this sprint.',
     'No cards for you. “All” shows the whole board.',
     'No column',
     'Open',
     'Closed',
     '%s (%d)',
     'Uncategorized',
     'Move card',
     '%s → %s?',
     'Comment (optional, Markdown):',
     'Move',
     'Don''t ask again',
     'Start',
     'Preview',
     'Open in browser',
     'Copy key',
     'Assign to me'));

{ TAtlasBoardStrings }

class function TAtlasBoardStrings.Text(AId: TAtlasBoardTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBoardStrings.Fmt(AId: TAtlasBoardTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
