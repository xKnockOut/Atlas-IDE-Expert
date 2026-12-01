unit Atlas.IDE.Tracker.Issues.Texts;

// Texte, die die Logik des Trackers selbst meldet (Board, Ablauf-Karte, Issue, Workflow, Meine Issues,
// Testergebnisse), auf Deutsch und Englisch (#1455). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder
// Aufruf liest sie neu. Texte der Fenster stehen in Atlas.IDE.Tracker.Issues.Hosting.Texts.

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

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

  TAtlasFlowMessageId = (FlowOffline, FlowNoTracker);

  TAtlasFlowMessages = class
  public
    class function Text(AId: TAtlasFlowMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string; static;
  end;

  TAtlasIssueMessageId = (IssuePreviewStale, IssuePreviewStaleOffline, IssueLinkWorking, IssueSubtaskCreated,
    IssueSubtaskNotLinked, IssueSubtaskFailed, IssueLinkAdded, IssueLinkFailed, IssuePreviewErrorToken,
    IssuePreviewErrorNetwork, IssuePreviewErrorTimeout, IssuePreviewErrorInvalid);

  TAtlasIssueMessages = class
  public
    class function Text(AId: TAtlasIssueMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string; static;
  end;

  TAtlasWorkflowMessageId = (TrackerWriteNotConfigured, TrackerStartSynced, TrackerStartFailed, TrackerEndSent,
    TrackerCommentSent, TrackerStartNoTransition, TrackerStartNoTransitionNone, TrackerQuoted, TrackerEndPartial,
    TrackerWriteForbidden, TrackerWriteInvalid, TrackerWriteNetwork, TrackerWriteNotFound, TrackerWriteReason,
    TrackerWriteServer, TrackerWriteTimeout, TrackerWriteUnauthorized, TrackerWriteUnsupported,
    ProjectMissingOption);

  TAtlasWorkflowMessages = class
  public
    class function Text(AId: TAtlasWorkflowMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string; static;
    /// <summary>Grund eines Fehlers beim Schreiben von AKey mit dem Text des Trackers; '' bei Erfolg.</summary>
    class function WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string; static;
  end;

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

  TAtlasTestResultsMessageId = (WelcomeTestsTitle, CiLoginNoServer, NotificationsBuildServerRed, CiLoginSaved,
    CiLoginRemoved, CiLoginFailed, CiLoginIncomplete);

  TAtlasTestResultsMessages = class
  public
    class function Text(AId: TAtlasTestResultsMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string; static;
  end;

  TAtlasTimeMessageId = (TimeStatusPaused, TimeStatusHint, TimeMenuPause, TimeMenuResume, TimeMenuReset,
    TimeMenuCorrect, TimeMenuBook, TimeMenuOpen, TimeResetConfirm, TimeCorrectCaption, TimeCorrectPrompt,
    TimeCorrectInvalid, TimeBookComment, TimeBookDone, TimeFileFailed);

  TAtlasTimeMessages = class
  public
    class function Text(AId: TAtlasTimeMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTimeMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Localization.Strings;

const
  cBoardMessages: array[TAtlasLanguage, TAtlasBoardMessageId] of string = (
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
  Result := cBoardMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasBoardMessages.Fmt(AId: TAtlasBoardMessageId; const AArgs: array of const): string;
begin
  Result := Format(cBoardMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cFlowMessages: array[TAtlasLanguage, TAtlasFlowMessageId] of string = (
    ('Stand vom %s · %s',
     'Die Ablauf-Karte gibt es für YouTrack mit eingetragenem Projektkürzel.'),
    ('As of %s · %s',
     'The flow map needs YouTrack with a project key.'));

{ TAtlasFlowMessages }

class function TAtlasFlowMessages.Text(AId: TAtlasFlowMessageId): string;
begin
  Result := cFlowMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasFlowMessages.Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cFlowMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cIssueMessages: array[TAtlasLanguage, TAtlasIssueMessageId] of string = (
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
  Result := cIssueMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasIssueMessages.Fmt(AId: TAtlasIssueMessageId; const AArgs: array of const): string;
begin
  Result := Format(cIssueMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cWorkflowMessages: array[TAtlasLanguage, TAtlasWorkflowMessageId] of string = (
    ('Kein Tracker oder kein Token für dieses Projekt.',
     'Atlas: %s im Tracker nachgeführt (%s).',
     'Atlas: %s im Tracker nicht nachgeführt, der Branch bleibt. %s',
     'Atlas: %s beendet (%s).',
     'Kommentar zu %s gesendet.',
     'Atlas: %s bleibt „%s“: Ab hier erlaubt sind %s.',
     'Atlas: %s bleibt „%s“: Ab hier ist kein Übergang erlaubt.',
     '„%s“',
     'Atlas: %s nur teilweise beendet (%s); der Rest ist nicht geschrieben.',
     'Keine Schreibrechte für %s (%d).',
     'Der Tracker lehnt die Änderung an %s ab (%d).',
     'Tracker nicht erreichbar.',
     '%s nicht gefunden (%d).',
     '%s Antwort des Trackers: %s',
     'Fehler beim Tracker für %s (%d).',
     'Der Tracker antwortet nicht (Zeitlimit).',
     'Zugang für %s abgelehnt (%d): Token prüfen.',
     'Dieser Tracker kann aus Atlas nicht schreiben.',
     '%s: Das Statusfeld im Projekt „%s“ hat keine Option „%s“; nichts geändert.'),
    ('No tracker or no token for this project.',
     'Atlas: %s updated in the tracker (%s).',
     'Atlas: %s not updated in the tracker, the branch stays. %s',
     'Atlas: %s ended (%s).',
     'Comment on %s sent.',
     'Atlas: %s stays “%s”: allowed from here are %s.',
     'Atlas: %s stays “%s”: no transition is allowed from here.',
     '“%s”',
     'Atlas: %s only partly finished (%s); the rest was not written.',
     'No write permission for %s (%d).',
     'The tracker rejects the change to %s (%d).',
     'Tracker not reachable.',
     '%s not found (%d).',
     '%s Tracker answer: %s',
     'Tracker error for %s (%d).',
     'The tracker does not answer (timeout).',
     'Access for %s denied (%d): check the token.',
     'Atlas cannot write to this tracker.',
     '%s: The status field in project "%s" has no option "%s"; nothing changed.'));

{ TAtlasWorkflowMessages }

class function TAtlasWorkflowMessages.Text(AId: TAtlasWorkflowMessageId): string;
begin
  Result := cWorkflowMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasWorkflowMessages.Fmt(AId: TAtlasWorkflowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cWorkflowMessages[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasWorkflowMessages.WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
begin
  // Zustand ohne Option im Statusfeld des Projekts (#2134): der Grund statt „ungültige Antwort“.
  if AResult.Project.MissingOption <> '' then
  begin
    Exit(Fmt(TAtlasWorkflowMessageId.ProjectMissingOption, [AKey, AResult.Project.Project,
      AResult.Project.MissingOption]));
  end;
  case AResult.Error of
    TAtlasCiFetchError.None:
      Exit('');
    TAtlasCiFetchError.Unauthorized:
      if AResult.Status = TAtlasHttpStatus.cForbidden then
      begin
        Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteForbidden, [AKey, AResult.Status]);
      end
      else
      begin
        Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteUnauthorized, [AKey, AResult.Status]);
      end;
    TAtlasCiFetchError.NotFound:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteNotFound, [AKey, AResult.Status]);
    TAtlasCiFetchError.Invalid:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteInvalid, [AKey, AResult.Status]);
    TAtlasCiFetchError.Server:
      Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteServer, [AKey, AResult.Status]);
    TAtlasCiFetchError.Timeout:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteTimeout);
    TAtlasCiFetchError.NotConfigured:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured);
    TAtlasCiFetchError.UnknownProvider:
      Result := Text(TAtlasWorkflowMessageId.TrackerWriteUnsupported);
  else
    Result := Text(TAtlasWorkflowMessageId.TrackerWriteNetwork);
  end;
  if AResult.Message <> '' then
  begin
    Result := Fmt(TAtlasWorkflowMessageId.TrackerWriteReason, [Result, AResult.Message]);
  end;
end;

const
  cMyIssuesMessages: array[TAtlasLanguage, TAtlasMyIssuesMessageId] of string = (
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
  Result := cMyIssuesMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasMyIssuesMessages.Fmt(AId: TAtlasMyIssuesMessageId; const AArgs: array of const): string;
begin
  Result := Format(cMyIssuesMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cTestResultsMessages: array[TAtlasLanguage, TAtlasTestResultsMessageId] of string = (
    ('Testergebnisse',
     'Build-Server: Das aktive Projekt nennt in seiner .atlas keinen Server (Abschnitt „ci“, „url“).',
     '%s #%d rot: %s',
     'Build-Server: Zugang im Anmeldespeicher von Windows gespeichert.',
     'Build-Server: Zugang aus dem Anmeldespeicher von Windows entfernt.',
     'Build-Server: Der Anmeldespeicher von Windows hat den Zugang nicht übernommen.',
     'Build-Server: Benutzer und API-Token angeben (beide leer entfernt den Zugang).'),
    ('Test results',
     'Build server: the active project names no server in its .atlas (section “ci”, “url”).',
     '%s #%d red: %s',
     'Build server: access stored in the Windows Credential Manager.',
     'Build server: access removed from the Windows Credential Manager.',
     'Build server: the Windows Credential Manager did not accept the access.',
     'Build server: enter user and API token (both empty removes the access).'));

{ TAtlasTestResultsMessages }

class function TAtlasTestResultsMessages.Text(AId: TAtlasTestResultsMessageId): string;
begin
  Result := cTestResultsMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasTestResultsMessages.Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTestResultsMessages[TAtlasStrings.Language, AId], AArgs);
end;

const
  cTimeMessages: array[TAtlasLanguage, TAtlasTimeMessageId] of string = (
    ('%s (Pause)',
     'Erfasste Zeit für %s: %s. Klick: Pause, Zurücksetzen, Korrigieren, Buchen',
     'Pause',
     'Weiter',
     'Zurücksetzen …',
     'Zeit korrigieren …',
     'Jetzt buchen …',
     'Offene Zeitbuchungen …',
     'Erfasste Zeit für %s (%s) verwerfen?',
     'Zeit korrigieren',
     'Zeit für %s (z. B. 1:25 oder 85 min):',
     '„%s“ ist keine gültige Dauer.',
     'Aufwand: %s',
     'Atlas: %s auf %s gebucht.',
     'Atlas: Zeiterfassung nicht gespeichert (%s gesperrt oder unlesbar).'),
    ('%s (paused)',
     'Tracked time for %s: %s. Click: pause, reset, correct, log',
     'Pause',
     'Resume',
     'Reset …',
     'Correct time …',
     'Log now …',
     'Pending time entries …',
     'Discard the tracked time for %s (%s)?',
     'Correct time',
     'Time for %s (e.g. 1:25 or 85 min):',
     '"%s" is not a valid duration.',
     'Effort: %s',
     'Atlas: logged %s on %s.',
     'Atlas: time not saved (%s is locked or unreadable).'));

{ TAtlasTimeMessages }

class function TAtlasTimeMessages.Text(AId: TAtlasTimeMessageId): string;
begin
  Result := cTimeMessages[TAtlasStrings.Language, AId];
end;

class function TAtlasTimeMessages.Fmt(AId: TAtlasTimeMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTimeMessages[TAtlasStrings.Language, AId], AArgs);
end;

end.
