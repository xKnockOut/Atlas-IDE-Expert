/// <summary>Was suggest_commit_message vom Host braucht: den Vorschlag einer Commit-Nachricht.</summary>
/// <remarks>
/// Was suggest_commit_message (#2587) vom Host braucht: den Vorschlag einer Commit-Nachricht aus den nicht
/// übertragenen Änderungen laut Git oder SVN (Adapters.Mcp.CommitMessage), mit split eine Aufteilung in Commits
/// (#2589); die MCP-Werkzeuge kennen nur diese Unit.</remarks>
unit Mcp.Contract.CommitMessage;

interface

type
  /// <summary>Anfrage aus den Argumenten von suggest_commit_message.</summary>
  TMcpCommitMessageQuery = record
    /// <summary>Arbeitsordner; dort laufen git bzw. svn.</summary>
    Root: string;
    /// <summary>Erste Zeile (Titel des Issues samt Kennung); '' = leer zum Ausfüllen.</summary>
    Title: string;
    /// <summary>Statt einer Nachricht eine Aufteilung in Commits vorschlagen (#2589); Title gilt dann nicht.
    /// </summary>
    Split: Boolean;
  end;

  /// <summary>Vorschlag einer Commit-Nachricht durch den Host.</summary>
  IMcpCommitMessage = interface
    ['{35E40804-0FCB-457B-8222-8F701E7186FE}']
    /// <summary>Vorschlag zu AQuery in AText. False mit dem Grund in AError, wenn keine Arbeitskopie gefunden wird
    /// oder git bzw. svn scheitert.</summary>
    function Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
  end;

implementation

end.
