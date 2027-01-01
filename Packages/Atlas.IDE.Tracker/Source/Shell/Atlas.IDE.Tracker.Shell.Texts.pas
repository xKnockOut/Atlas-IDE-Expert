/// <summary>Befehlsnamen des Trackers auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu (#1455).</remarks>
unit Atlas.IDE.Tracker.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasCommandsTextId = (AttachCommand, BoardCommand, BoardViewMenu, FlowCommand, FlowViewMenu, BlameIssuesCommand,
    IssuePreviewCommand, TimeOpenCommand, MenuGroupTracker, ActivityIssues, ModuleName,
    MentionsCommand);

  TAtlasCommandsStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasCommandsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cCommandsTexts: array[TAtlasLanguage, TAtlasCommandsTextId] of string = (
    ('An Issue anhängen …',
     'Board',
     'Board',
     'Ablauf-Karte',
     'Ablauf',
     'Issues zu dieser Methode',
     'Issue anzeigen …',
     'Offene Zeitbuchungen …',
     'Issue-Tracker',
     'Issues',
     'Issue-Tracker',
     'Offene Issues zu dieser Unit'),
    ('Attach to issue …',
     'Board',
     'Board',
     'Flow map',
     'Flow',
     'Issues for this method',
     'Show issue…',
     'Pending time entries …',
     'Issue tracker',
     'Issues',
     'Issue tracker',
     'Open issues for this unit'));

{ TAtlasCommandsStrings }

class function TAtlasCommandsStrings.Text(AId: TAtlasCommandsTextId): string;
begin
  Result := cCommandsTexts[TAtlasStrings.Language, AId];
end;

end.
