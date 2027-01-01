/// <summary>Contract von Mcp: Ursache eines roten Tests unter den lokalen Änderungen suchen.</summary>
/// <remarks>
/// Hosted-Feature Mcp, Rolle Contract: find_breaking_change (#4003) fragt über IMcpBreakingChanges; ein Host-Adapter
/// führt die Suche mit Git, dem Symbolindex und der Probe der Anfrage aus.</remarks>
unit Mcp.Contract.BreakingChange;

interface

uses
  System.SysUtils,
  Mcp.Contract.TestStates;

type
  /// <summary>Anfrage aus den Argumenten von find_breaking_change.</summary>
  TMcpBreakingChangeQuery = record
    /// <summary>Arbeitsordner des Servers (im Repository).</summary>
    Root: string;
    /// <summary>Testnamen (Unit.Fixture.Methode oder Unit.Fixture).</summary>
    Tests: TArray<string>;
    /// <summary>Ausgangsstand, auf dem der Test grün ist; '' = HEAD.</summary>
    Base: string;
    /// <summary>Höchstzahl der Läufe.</summary>
    MaxRuns: Integer;
    /// <summary>Nur zählen und schätzen.</summary>
    DryRun: Boolean;
    /// <summary>Antwort als JSON statt als Text.</summary>
    Json: Boolean;
    /// <summary>Baut und testet eine Auswahl der Änderungen; nil: nur dryRun möglich.</summary>
    Probe: TMcpTestStateProbe;
    /// <summary>Abbruchwunsch des Aufrufs; nil = kein Abbruch.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Beginn eines Baus: seine Nummer ab 1 und die geschätzte Zahl; nil = niemand hört zu.</summary>
    Progress: TProc<Integer, Integer>;
    /// <summary>Dauer eines Baus für die Schätzung; 0 = unbekannt.</summary>
    StepSeconds: Integer;
  end;

  /// <summary>Suche nach der Ursache unter den lokalen Änderungen.</summary>
  IMcpBreakingChanges = interface
    ['{8E1B6D72-3C94-4A05-B7F8-2D6A9E0C5B14}']
    /// <summary>Bericht der Suche; AFailed bei einem Fehler des Laufs (kein Repository, unbekannter Stand).</summary>
    function Run(const AQuery: TMcpBreakingChangeQuery; out AFailed: Boolean): string;
  end;

implementation

end.
