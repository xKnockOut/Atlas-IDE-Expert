unit Atlas.IDE.Tracker.Issues.WorkflowMessages;

// Meldungen beim Beginnen und Beenden (Übergänge, Kommentare, Schreibweg) auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasWorkflowMessageId = (TrackerWriteNotConfigured, TrackerStartSynced, TrackerStartFailed, TrackerEndSent,
    TrackerCommentSent, TrackerStartNoTransition, TrackerStartNoTransitionNone, TrackerQuoted, TrackerEndPartial);

  TAtlasWorkflowMessages = class
  public
    class function Text(AId: TAtlasWorkflowMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasWorkflowMessageId] of string = (
    ('Kein Tracker oder kein Token für dieses Projekt.',
     'Atlas: %s im Tracker nachgeführt (%s).',
     'Atlas: %s im Tracker nicht nachgeführt, der Branch bleibt. %s',
     'Atlas: %s beendet (%s).',
     'Kommentar zu %s gesendet.',
     'Atlas: %s bleibt „%s“: Ab hier erlaubt sind %s.',
     'Atlas: %s bleibt „%s“: Ab hier ist kein Übergang erlaubt.',
     '„%s“',
     'Atlas: %s nur teilweise beendet (%s); der Rest ist nicht geschrieben.'),
    ('No tracker or no token for this project.',
     'Atlas: %s updated in the tracker (%s).',
     'Atlas: %s not updated in the tracker, the branch stays. %s',
     'Atlas: %s ended (%s).',
     'Comment on %s sent.',
     'Atlas: %s stays “%s”: allowed from here are %s.',
     'Atlas: %s stays “%s”: no transition is allowed from here.',
     '“%s”',
     'Atlas: %s only partly finished (%s); the rest was not written.'));

{ TAtlasWorkflowMessages }

class function TAtlasWorkflowMessages.Text(AId: TAtlasWorkflowMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasWorkflowMessages.Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
