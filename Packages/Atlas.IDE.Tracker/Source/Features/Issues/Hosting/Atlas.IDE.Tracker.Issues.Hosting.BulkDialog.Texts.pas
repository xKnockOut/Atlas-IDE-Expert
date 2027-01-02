/// <summary>Texte des Dialogs „Befehl auf mehrere Issues“ (#3804).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Texte des Dialogs und seiner Rückfrage.</summary>
  TAtlasBulkDialogTextId = (Title, HeadOne, HeadMany, HeadOneFrom, HeadManyFrom, HeadLimit, Command, HintYouTrack,
    HintGitHub, Checking, ColumnKey, ColumnTitle, ColumnResult, Changed, Rejected, RejectedPlain, Unclear, UnclearPlain,
    ApplyOne, ApplyMany, Cancel, Halt, Halting, Close, Progress, CountChanged, CountRejected, CountUnclear, CountOpen,
    KeepsRejectedOne, KeepsRejectedMany, KeepsOne, KeepsMany, AskOne, AskMany, AskMoreOne, AskMoreMany, AskUnclearOne,
    AskUnclearMany, AskNoUndo, AppliesToAll, Unchanged, CountUnchanged);

  /// <summary>Liest die Texte des Dialogs in der Sprache der Oberfläche.</summary>
  TAtlasBulkDialogStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasBulkDialogTextId): string; static;
    /// <summary>Text AId mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBulkDialogTextId; const AArgs: array of const): string; static;
    /// <summary>AOne bei genau einem, sonst AMany mit ACount als Zahl.</summary>
    class function Count(AOne, AMany: TAtlasBulkDialogTextId; ACount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasBulkDialogTextId] of string = (
    ('Befehl auf mehrere Issues',
     '1 Issue',
     '%d Issues',
     '1 Issue aus „%s“',
     '%d Issues aus „%s“',
     '%d von %d Issues: mehr ändert Atlas in einem Lauf nicht. Für den Rest den Befehl danach erneut ausführen.',
     'Befehl:',
     'z. B. Zustand Zurückgestellt',
     'z. B. label:bug -label:doku assignee:@me milestone:"v2.6.0"',
     'Der Befehl wird geprüft …',
     'Issue',
     'Titel',
     'Ergebnis',
     'geändert',
     'abgelehnt: %s',
     'abgelehnt',
     'unklar: %s',
     'unklar',
     'Auf 1 Issue anwenden …',
     'Auf %d Issues anwenden …',
     'Abbrechen',
     'Anhalten',
     'Hält an …',
     'Schließen',
     '%d von %d',
     '%d geändert',
     '%d abgelehnt',
     '%d unklar',
     '%d nicht begonnen',
     'Das abgelehnte bleibt ausgewählt.',
     'Die abgelehnten bleiben ausgewählt.',
     'Das übrige bleibt ausgewählt.',
     'Die übrigen bleiben ausgewählt.',
     '„%s“ auf 1 Issue anwenden?',
     '„%s“ auf %d Issues anwenden?',
     'und 1 weiteres',
     'und %d weitere',
     'Bei einem davon ist unklar, ob ein Befehl schon gewirkt hat.',
     'Bei %d davon ist unklar, ob ein Befehl schon gewirkt hat.',
     'Atlas kann das nicht rückgängig machen.',
     'Der Befehl gilt für alle, auch ohne Markierung.',
     'war schon so',
     '%d unverändert'),
    ('Command on several issues',
     '1 issue',
     '%d issues',
     '1 issue from “%s”',
     '%d issues from “%s”',
     '%d of %d issues: Atlas changes no more in one run. Run the command again afterwards for the rest.',
     'Command:',
     'e.g. State In Progress',
     'e.g. label:bug -label:docs assignee:@me milestone:"v2.6.0"',
     'Checking the command …',
     'Issue',
     'Title',
     'Result',
     'changed',
     'rejected: %s',
     'rejected',
     'unclear: %s',
     'unclear',
     'Apply to 1 issue …',
     'Apply to %d issues …',
     'Cancel',
     'Stop',
     'Stopping …',
     'Close',
     '%d of %d',
     '%d changed',
     '%d rejected',
     '%d unclear',
     '%d not started',
     'The rejected one stays selected.',
     'The rejected ones stay selected.',
     'The remaining one stays selected.',
     'The remaining ones stay selected.',
     'Apply “%s” to 1 issue?',
     'Apply “%s” to %d issues?',
     'and 1 more',
     'and %d more',
     'For one of them it is unclear whether a command has already taken effect.',
     'For %d of them it is unclear whether a command has already taken effect.',
     'Atlas cannot undo this.',
     'The command applies to all of them, selected or not.',
     'already so',
     '%d unchanged'));

{ TAtlasBulkDialogStrings }

class function TAtlasBulkDialogStrings.Text(AId: TAtlasBulkDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBulkDialogStrings.Fmt(AId: TAtlasBulkDialogTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasBulkDialogStrings.Count(AOne, AMany: TAtlasBulkDialogTextId; ACount: Integer): string;
begin
  Result := TAtlasStrings.Counted(Text(AOne), Text(AMany), ACount);
end;

end.
