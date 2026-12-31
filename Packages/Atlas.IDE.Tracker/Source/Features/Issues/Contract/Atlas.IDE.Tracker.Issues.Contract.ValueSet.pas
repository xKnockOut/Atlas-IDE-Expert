/// <summary>Vertrag der Werte vom Tracker für die Klapplisten der Seite Issue-Tracker.</summary>
/// <remarks>
/// Zustände, Felder und Projekte (#1266, #2134), ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.ValueSet;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Werte vom Tracker für die Klapplisten der Seite Issue-Tracker.</summary>
  TAtlasTrackerValueSet = record
    /// <summary>Felder für den Zustand (YouTrack: Typ state); GitHub leer.</summary>
    StateFields: TArray<string>;
    /// <summary>Felder für die Zuständigkeit (YouTrack: Typ user); GitHub leer.</summary>
    UserFields: TArray<string>;
    /// <summary>Werte des Zustandsfeldes (GitHub: Labels).</summary>
    States: TArray<string>;
    /// <summary>GitHub (#2134): Projekte des Repositorys („owner/nummer“) und Optionen des Statusfeldes.
    /// </summary>
    Projects: TArray<string>;
    ProjectStates: TArray<string>;
    /// <summary>Felder für die Version (YouTrack: Typ version); GitHub leer.</summary>
    VersionFields: TArray<string>;
    /// <summary>Ergebnis der ersten fehlgeschlagenen Abfrage, sonst Ok.</summary>
    Outcome: TAtlasTrackerWriteResult;
  end;

implementation

end.
