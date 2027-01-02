/// <summary>Meldungen zu einem Befehl auf mehrere Issues (#3804): was er ändert und warum er nicht gilt.</summary>
/// <remarks>
/// Für die Anbieter und die Steuerung; was YouTrack selbst zu einem Befehl
/// sagt, bleibt in der Sprache seiner Oberfläche. Die Texte des Fensters stehen
/// in Hosting.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BulkTexts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
{$SCOPEDENUMS ON}
  /// <summary>Meldungen; „%s“ ist das Wort aus dem Befehl.</summary>
  TAtlasBulkMessageId = (
    /// <summary>Der Befehl ist noch nicht zu Ende getippt.</summary>
    Incomplete,
    /// <summary>Der Befehl löscht Issues.</summary>
    Deletes,
    /// <summary>YouTrack kennt ein Wort nicht.</summary>
    UnknownToYouTrack,
    /// <summary>Welches Wort wohl gemeint war.</summary>
    DidYouMean,
    /// <summary>GitHub: Ein Wort ist kein Teil eines Befehls.</summary>
    UnknownWord,
    /// <summary>GitHub: zwei Meilensteine.</summary>
    SecondMilestone,
    /// <summary>GitHub: ein Wert wird hinzugefügt und entfernt.</summary>
    Contradiction,
    /// <summary>GitHub: Das Label gibt es nicht.</summary>
    UnknownLabel,
    /// <summary>GitHub: Dem Benutzer lassen sich keine Issues zuweisen.</summary>
    UnknownAssignee,
    /// <summary>GitHub: Es gibt keinen offenen Meilenstein mit diesem Titel.</summary>
    UnknownMilestone,
    /// <summary>GitHub: Die Antwort zeigt die Änderung nicht.</summary>
    NotApplied,
    /// <summary>GitHub: Die Antwort zeigt nur einen Teil der Änderung.</summary>
    PartlyApplied,
    /// <summary>Wirkung: Label hinzufügen.</summary>
    AddLabel,
    /// <summary>Wirkung: Label entfernen.</summary>
    RemoveLabel,
    /// <summary>Wirkung: Zuständige hinzufügen.</summary>
    AddAssignee,
    /// <summary>Wirkung: Zuständige entfernen.</summary>
    RemoveAssignee,
    /// <summary>Wirkung: Meilenstein setzen.</summary>
    SetMilestone,
    /// <summary>Wirkung: diesen Meilenstein entfernen.</summary>
    RemoveMilestone,
    /// <summary>Wirkung: jeden Meilenstein entfernen; ohne Platzhalter.</summary>
    ClearMilestone,
    /// <summary>Prüfung: Der Tracker lehnt den Zugang ab.</summary>
    CheckDenied,
    /// <summary>Prüfung: keine brauchbare Antwort.</summary>
    CheckFailed,
    /// <summary>Lauf: gesendet, aber keine brauchbare Antwort.</summary>
    NoAnswer,
    /// <summary>Alle Treffer: keine brauchbare Antwort.</summary>
    HitsFailed,
    /// <summary>Alle Treffer: Die Abfrage findet nichts mehr.</summary>
    NoHits,
    /// <summary>Auswahl: Das Projekt hat inzwischen einen anderen Tracker.</summary>
    OtherTracker,
    /// <summary>Wirkung, die YouTrack nicht beschreibt; „%s“ ist der Befehl.</summary>
    UnnamedEffect);
{$SCOPEDENUMS OFF}

  /// <summary>Meldungen in der Sprache der Oberfläche.</summary>
  TAtlasBulkMessages = class
  public
    /// <summary>Meldung AId mit ihren Platzhaltern.</summary>
    class function Text(AId: TAtlasBulkMessageId): string; static;
    /// <summary>Meldung mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBulkMessageId; const AArgs: array of const): string; static;
    /// <summary>Warum AItem abgelehnt bzw. unklar ist, möglichst in den Worten des Trackers; '' bei einem geänderten
    /// und bei einem nicht begonnenen.</summary>
    class function Reason(const AItem: TAtlasBulkItem): string; static;
    /// <summary>Warum sich ein Befehl wegen AError nicht prüfen ließ und was hilft.</summary>
    class function CheckProblem(AError: TAtlasCiFetchError): string; static;
    /// <summary>Warum sich wegen AError nicht alle Treffer holen ließen.</summary>
    class function HitsProblem(AError: TAtlasCiFetchError): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Ab diesem HTTP-Status ist der Server gestört; was er dann schreibt, hilft dem Benutzer nicht.</summary>
  cServerError = 500;
  /// <summary>Meldungen je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasBulkMessageId] of string = (
    ('Der Befehl ist noch unvollständig.',
     'Der Befehl löscht Issues. Das macht Atlas nicht.',
     '„%s“ kennt YouTrack nicht.',
     'Meintest du „%s“?',
     '„%s“ ist kein Teil eines Befehls. Es gibt label:, assignee: und milestone:, mit Minus davor zum Entfernen.',
     'Ein Issue hat nur einen Meilenstein.',
     '„%s“ wird zugleich hinzugefügt und entfernt.',
     'Das Label „%s“ gibt es in diesem Repository nicht.',
     '„%s“ lassen sich hier keine Issues zuweisen.',
     'Einen offenen Meilenstein „%s“ gibt es hier nicht.',
     'GitHub hat die Änderung nicht übernommen. Vermutlich fehlt das Recht dazu.',
     'GitHub hat nur einen Teil der Änderung übernommen.',
     'Label „%s“ dazu',
     'Label „%s“ weg',
     'Zuständig: %s dazu',
     'Zuständig: %s weg',
     'Meilenstein „%s“',
     'Meilenstein „%s“ weg',
     'Meilenstein weg',
     'Der Tracker lehnt den Zugang ab. Token prüfen; ist das Abfragelimit erreicht, etwas warten.',
     'Der Befehl ließ sich nicht prüfen: Der Tracker hat nicht brauchbar geantwortet. Strg+Leertaste prüft erneut.',
     'Der Tracker hat nicht brauchbar geantwortet. Bitte am Issue nachsehen.',
     'Die Treffer ließen sich nicht holen: Der Tracker hat nicht brauchbar geantwortet.',
     'Die Abfrage hat keine Treffer mehr.',
     'Das Projekt gehört jetzt zu einem anderen Tracker. Bitte die Issues neu auswählen.',
     'ohne Angabe der Wirkung: „%s“'),
    ('The command is not complete yet.',
     'The command deletes issues. Atlas does not do that.',
     'YouTrack does not know "%s".',
     'Did you mean "%s"?',
     '"%s" is not part of a command. There are label:, assignee: and milestone:, with a minus in front to remove.',
     'An issue has only one milestone.',
     '"%s" is both added and removed.',
     'There is no label "%s" in this repository.',
     'Issues cannot be assigned to "%s" here.',
     'There is no open milestone "%s" here.',
     'GitHub did not apply the change. The permission for it is probably missing.',
     'GitHub applied only part of the change.',
     'Add label "%s"',
     'Remove label "%s"',
     'Add assignee %s',
     'Remove assignee %s',
     'Milestone "%s"',
     'Remove milestone "%s"',
     'Remove milestone',
     'The tracker denies access. Check the token; if the rate limit is reached, wait a moment.',
     'The command could not be checked: no usable answer from the tracker. Ctrl+Space checks again.',
     'No usable answer from the tracker. Please look at the issue.',
     'The results could not be fetched: no usable answer from the tracker.',
     'The query no longer has any results.',
     'The project now belongs to a different tracker. Please select the issues again.',
     'effect not described: "%s"'));

/// <summary>Warum eine Anfrage an AError gescheitert ist; AOther, wenn der Zugang nicht schuld ist.</summary>
function ProblemOf(AError: TAtlasCiFetchError; AOther: TAtlasBulkMessageId): string;
begin
  case AError of
    TAtlasCiFetchError.NotConfigured, TAtlasCiFetchError.NoCredentials:
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured);
    TAtlasCiFetchError.UnknownProvider:
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteUnsupported);
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckDenied);
  else
    Result := TAtlasBulkMessages.Text(AOther);
  end;
end;

{ TAtlasBulkMessages }

class function TAtlasBulkMessages.Text(AId: TAtlasBulkMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBulkMessages.Fmt(AId: TAtlasBulkMessageId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasBulkMessages.Reason(const AItem: TAtlasBulkItem): string;
begin
  case AItem.Outcome of
    TAtlasBulkOutcome.Rejected:
      begin
        Result := AItem.Result.Message;
        if Result = '' then
        begin
          Result := TAtlasWorkflowMessages.WriteError(AItem.Key, AItem.Result);
        end;
      end;
    TAtlasBulkOutcome.Unclear:
      begin
        Result := '';
        if AItem.Result.Status < cServerError then
        begin
          Result := AItem.Result.Message;
        end;
        if Result = '' then
        begin
          Result := Text(TAtlasBulkMessageId.NoAnswer);
        end;
      end;
  else
    Result := '';
  end;
end;

class function TAtlasBulkMessages.CheckProblem(AError: TAtlasCiFetchError): string;
begin
  Result := ProblemOf(AError, TAtlasBulkMessageId.CheckFailed);
end;

class function TAtlasBulkMessages.HitsProblem(AError: TAtlasCiFetchError): string;
begin
  Result := ProblemOf(AError, TAtlasBulkMessageId.HitsFailed);
end;

end.
