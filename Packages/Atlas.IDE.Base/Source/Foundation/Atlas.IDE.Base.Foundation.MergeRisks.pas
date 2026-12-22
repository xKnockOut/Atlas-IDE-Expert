/// <summary>Vertrag zwischen Modulen: Merge-Risiken nach dem Ende einer Arbeit prüfen.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#3637, Modulregeln 6 und 9): Die Versionsverwaltung prüft, ob ein Branch nach dem
/// Zusammenführen mit dem Hauptbranch noch passt, und stellt dafür über ihren Scope IAtlasMergeRisks bereit. Der
/// Tracker meldet darüber, dass ein Issue beendet wurde. Fehlt eines der Module, fragt das andere ins Leere und tut
/// nichts. Nur im Hauptthread der IDE.</remarks>
unit Atlas.IDE.Base.Foundation.MergeRisks;

interface

type
  /// <summary>Stellt die Versionsverwaltung bereit.</summary>
  IAtlasMergeRisks = interface
    ['{7D2E9B40-3C58-4F1A-9E67-A0B4D8C3512F}']
    /// <summary>Die Arbeit an einem Issue im Projekt bzw. in der Projektgruppe AProject ist beendet: den
    /// ausgecheckten Branch im Hintergrund prüfen. Kehrt sofort zurück; ohne Risiken steht nur eine Zeile in der
    /// Meldungsansicht, mit vcs.mergeRisks aus geschieht nichts.</summary>
    procedure IssueEnded(const AProject: string);
  end;

implementation

end.
