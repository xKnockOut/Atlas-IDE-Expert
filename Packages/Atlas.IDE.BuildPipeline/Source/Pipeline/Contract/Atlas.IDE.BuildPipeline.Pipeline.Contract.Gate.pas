/// <summary>Daten der Prüfung vor dem Kompilieren, die Root und Hosting teilen: Units, Treffer und Ergebnis.</summary>
/// <remarks>
/// Daten der Prüfung vor dem Kompilieren (#529), die Root (Atlas.IDE.BuildPipeline.Pipeline.Gate) und Hosting
/// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate) teilen: Units mit ihrem Stand, Treffer und Ergebnis.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

interface

uses
  Atlas.Plugin.Lsp.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis der Prüfung vor dem Compile.</summary>
  TAtlasGateOutcome = (Passed, Reported, Blocked, Overridden, TimedOut);
{$SCOPEDENUMS OFF}

  /// <summary>Unit des Projekts mit ihrem Stand, wie die IDE sie kennt.</summary>
  TAtlasGateUnit = record
    FileName: string;
    /// <summary>Stand der Unit: Prüfsumme des ungespeicherten Puffers bzw. Zeitstempel der Datei; gleicher Text,
    /// gleicher Stand.</summary>
    Stamp: string;
    /// <summary>Änderungszeit (Datei bzw. jetzt bei ungespeichertem Puffer); 0 = unbekannt.</summary>
    ModifiedAt: TDateTime;
  end;

  TAtlasGateUnits = TArray<TAtlasGateUnit>;

  /// <summary>Treffer der Prüfung mit Datei.</summary>
  TAtlasGateFinding = record
    FileName: string;
    Problem: TAtlasProblem;
  end;

  TAtlasGateFindings = TArray<TAtlasGateFinding>;

  /// <summary>Was die Prüfung eines Laufs ergeben hat, für die Schrittübersicht (#2302). Ran = False: keine Unit
  /// geändert, nichts geprüft.</summary>
  TAtlasGateRunInfo = record
    Ran: Boolean;
    Outcome: TAtlasGateOutcome;
    Findings: TAtlasGateFindings;
    CheckedUnits: Integer;
  end;

implementation

end.
