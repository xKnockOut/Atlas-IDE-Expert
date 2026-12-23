/// <summary>Meldungen zu einem Befehl auf mehrere Issues (#3804): was er ändert und warum er nicht gilt.</summary>
/// <remarks>
/// Für die Anbieter; was YouTrack selbst zu einem Befehl sagt, bleibt in der
/// Sprache seiner Oberfläche. Die Texte des Fensters stehen in Hosting.</remarks>
unit Atlas.IDE.Tracker.Issues.BulkTexts;

interface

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
    ClearMilestone);
{$SCOPEDENUMS OFF}

  /// <summary>Meldungen in der Sprache der Oberfläche.</summary>
  TAtlasBulkMessages = class
  public
    /// <summary>Meldung AId mit ihren Platzhaltern.</summary>
    class function Text(AId: TAtlasBulkMessageId): string; static;
    /// <summary>Meldung mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBulkMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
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
     'Meilenstein weg'),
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
     'Remove milestone'));

{ TAtlasBulkMessages }

class function TAtlasBulkMessages.Text(AId: TAtlasBulkMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBulkMessages.Fmt(AId: TAtlasBulkMessageId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
