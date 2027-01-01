/// <summary>Was find_breaking_commit vom Host braucht: den Commit suchen, der einen Test rot gemacht hat.</summary>
/// <remarks>
/// Was find_breaking_commit (#3932) vom Host braucht: den Commit suchen, der einen Test rot gemacht hat, durch
/// Halbierung über die Commits zwischen einem guten und einem schlechten Stand in einem eigenen Worktree. Der Host
/// fragt Git und baut und testet je Stand (Adapters.Mcp.BreakingCommit, Core.BreakingCommit); die MCP-Werkzeuge
/// kennen nur diese Unit.</remarks>
unit Mcp.Contract.BreakingCommit;

interface

uses
  System.SysUtils,
  Mcp.Contract.TestStates;

type
  /// <summary>Anfrage aus den Argumenten von find_breaking_commit.</summary>
  TMcpBreakingCommitQuery = record
    /// <summary>Arbeitsordner des Servers (im Repository).</summary>
    Root: string;
    /// <summary>Testnamen (Unit.Fixture.Methode oder Unit.Fixture).</summary>
    Tests: TArray<string>;
    /// <summary>Guter Stand; '' = letztes Tag.</summary>
    Good: string;
    /// <summary>Schlechter Stand; '' = HEAD.</summary>
    Bad: string;
    /// <summary>Testprojekt; '' = Vorgabe.</summary>
    Project: string;
    /// <summary>Höchstzahl der Halbierungsschritte.</summary>
    MaxSteps: Integer;
    /// <summary>Nur zählen und schätzen.</summary>
    DryRun: Boolean;
    /// <summary>Antwort als JSON statt als Text.</summary>
    Json: Boolean;
    /// <summary>Baut und testet einen Stand; nil: nur dryRun möglich.</summary>
    Probe: TMcpTestStateProbe;
    /// <summary>Abbruchwunsch des Aufrufs; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Beginn eines Baus: seine Nummer ab 1 und die geschätzte Zahl; nil = niemand hört zu.</summary>
    Progress: TProc<Integer, Integer>;
    /// <summary>Dauer eines Baus für die Schätzung; 0 = unbekannt.</summary>
    StepSeconds: Integer;
  end;

  /// <summary>Suche nach dem brechenden Commit, wie die MCP-Werkzeuge sie brauchen.</summary>
  IMcpBreakingCommits = interface
    ['{5D2A9C41-7E3B-4F86-A1C0-8B6E2D4F9A37}']
    /// <summary>Bericht der Suche; AFailed bei einem Fehler des Laufs (kein Repository, unbekannter Stand).</summary>
    function Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
  end;

implementation

end.
