unit Atlas.IDE.Tracker.Issues.BoardMessages;

// Meldungen des Boards (Laden, Verschieben, Zuweisen) auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasBoardMessageId = (BoardOffline, BoardNoTracker, BoardNoBoard, BoardMoving, BoardMoved, BoardMoveFailed,
    BoardMoveLocked, BoardAssigned, BoardAssignFailed, BoardErrorScopes, BoardMoveNoTransition, BoardMoveNotAllowed,
    BoardMoveTransitions, BoardMoveStale);

  TAtlasBoardMessages = class
  public
    class function Text(AId: TAtlasBoardMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBoardMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBoardMessageId] of string = (
    ('Stand vom %s · %s · Ziehen ist gesperrt',
     'Für dieses Projekt ist kein Issue-Tracker eingerichtet.',
     'Kein Board gefunden (YouTrack: Agile Board mit diesem Projekt).',
     '%s wird verschoben …',
     '%s → %s',
     '%s nicht verschoben: %s',
     'Ohne Verbindung zum Tracker lassen sich Karten nicht verschieben.',
     '%s ist dir zugewiesen.',
     '%s nicht zugewiesen: %s',
     'Der Token darf Projekte nicht lesen bzw. ändern (GitHub: Berechtigung „project“).',
     '%s bleibt in „%s“: Der Workflow von YouTrack erlaubt von hier aus keinen Wechsel.',
     '%s nicht nach „%s“ verschoben: Der Workflow von YouTrack erlaubt von „%s“ aus nur: %s.',
     '%s Von „%s“ aus erlaubt der Workflow von YouTrack: %s.',
     '%s nicht verschoben: Das Board wurde inzwischen neu geladen.'),
    ('As of %s · %s · moving is disabled',
     'No issue tracker is set up for this project.',
     'No board found (YouTrack: agile board with this project).',
     'Moving %s…',
     '%s → %s',
     '%s not moved: %s',
     'Cards cannot be moved without a connection to the tracker.',
     '%s is assigned to you.',
     '%s not assigned: %s',
     'The token may not read or change projects (GitHub: scope “project”).',
     '%s stays in “%s”: the YouTrack workflow allows no transition from here.',
     '%s not moved to “%s”: from “%s” the YouTrack workflow only allows: %s.',
     '%s From “%s” the YouTrack workflow allows: %s.',
     '%s not moved: the board was reloaded in the meantime.'));

{ TAtlasBoardMessages }

class function TAtlasBoardMessages.Text(AId: TAtlasBoardMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBoardMessages.Fmt(AId: TAtlasBoardMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
