unit Atlas.IDE.Tracker.Issues.IssueMessages;

// Meldungen der Issue-Ansicht (Laden, Verknüpfen, Unteraufgaben, Fehler beim Abruf) auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasIssueMessageId = (IssuePreviewStale, IssuePreviewStaleOffline, IssueLinkWorking, IssueSubtaskCreated,
    IssueSubtaskNotLinked, IssueSubtaskFailed, IssueLinkAdded, IssueLinkFailed, IssuePreviewErrorToken,
    IssuePreviewErrorNetwork, IssuePreviewErrorTimeout, IssuePreviewErrorInvalid);

  TAtlasIssueMessages = class
  public
    class function Text(AId: TAtlasIssueMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasIssueMessageId] of string = (
    ('Stand vom %s',
     'Stand vom %s · %s',
     'Wird an den Tracker gesendet …',
     'Unteraufgabe %s angelegt.',
     '%s angelegt, aber nicht als Unteraufgabe verknüpft: %s',
     'Unteraufgabe nicht angelegt: %s',
     '%s mit %s verknüpft.',
     'Nicht verknüpft: %s',
     'Kein Zugang zum Tracker oder Token abgelehnt.',
     'Tracker nicht erreichbar.',
     'Keine Antwort innerhalb von 10 s.',
     'Unerwartete Antwort des Trackers.'),
    ('As of %s',
     'As of %s · %s',
     'Sending to the tracker…',
     'Subtask %s created.',
     '%s created but not linked as a subtask: %s',
     'Subtask not created: %s',
     '%s linked with %s.',
     'Not linked: %s',
     'No access to the tracker or token rejected.',
     'Tracker unreachable.',
     'No answer within 10 s.',
     'Unexpected answer from the tracker.'));

{ TAtlasIssueMessages }

class function TAtlasIssueMessages.Text(AId: TAtlasIssueMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueMessages.Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
