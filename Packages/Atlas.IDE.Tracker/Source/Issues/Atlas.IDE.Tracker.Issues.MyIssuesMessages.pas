unit Atlas.IDE.Tracker.Issues.MyIssuesMessages;

// Meldungen zu „Meine Issues“ (Benachrichtigungen, Anmeldung, Kachel) auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasMyIssuesMessageId = (IssueNotifyComment, IssueNotifyComments, IssueNotifyAssignedMe,
    IssueNotifyAssignedOther, IssueNotifyState, IssueNotifyChanged, IssueNotifyStateOpen, IssueNotifyStateClosed,
    IssueNotifyMore, IssueNotifyErrorToken, IssueNotifyErrorNetwork, IssueNotifyErrorOther, IssueNotifyErrorText,
    IssueNotifyErrorQuery, IssueNotifyErrorUnreadable, IssueNotifyErrorStatus, IssueNotifyErrorReason,
    TrackerLoginNoTracker, WelcomeIssuesFilterOpen, WelcomeIssuesFilterDone, IssueReopenedNotice,
    IssueReopenedNoticePlain);

  TAtlasMyIssuesMessages = class
  public
    class function Text(AId: TAtlasMyIssuesMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMyIssuesMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMyIssuesMessageId] of string = (
    ('neuer Kommentar von %s',
     '%d neue Kommentare (%s)',
     'dir zugewiesen',
     'zugewiesen an %s',
     'Zustand → %s',
     'geändert',
     'offen',
     'geschlossen',
     '%d weitere Issues geändert',
     'Issue-Meldungen: Token für %s abgelehnt',
     'Issue-Meldungen: %s nicht erreichbar',
     'Issue-Meldungen: unerwartete Antwort von %s',
     'Atlas fragt jetzt seltener (bis alle 60 Minuten) und meldet diesen Fehler erst nach der nächsten '
       + 'erfolgreichen Abfrage wieder.',
     'Issue-Meldungen: %s lehnt die Abfrage ab (HTTP %d)',
     'Issue-Meldungen: Antwort von %s nicht lesbar (kein JSON)',
     'Issue-Meldungen: unerwartete Antwort von %s (HTTP %d)',
     'Meldung des Trackers: %s',
     'Issue-Tracker: Das aktive Projekt nennt in seiner .atlas keinen Tracker (Abschnitt „tracker“).',
     '„%s“, meine offen',
     '„%s“, meine erledigt',
     '%s ist wieder offen: „%s“ (%s)',
     '%s ist wieder offen · Zustand → %s'),
    ('new comment from %s',
     '%d new comments (%s)',
     'assigned to you',
     'assigned to %s',
     'state → %s',
     'changed',
     'open',
     'closed',
     '%d more issues changed',
     'Issue notifications: token for %s rejected',
     'Issue notifications: %s not reachable',
     'Issue notifications: unexpected answer from %s',
     'Atlas now asks less often (up to every 60 minutes) and reports this error again only after the next '
       + 'successful query.',
     'Issue notifications: %s rejected the query (HTTP %d)',
     'Issue notifications: answer from %s not readable (no JSON)',
     'Issue notifications: unexpected answer from %s (HTTP %d)',
     'Tracker says: %s',
     'Issue tracker: the active project names no tracker in its .atlas (section “tracker”).',
     '“%s”, my open',
     '“%s”, my done',
     '%s is open again: “%s” (%s)',
     '%s is open again · state → %s'));

{ TAtlasMyIssuesMessages }

class function TAtlasMyIssuesMessages.Text(AId: TAtlasMyIssuesMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMyIssuesMessages.Fmt(AId: TAtlasMyIssuesMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
