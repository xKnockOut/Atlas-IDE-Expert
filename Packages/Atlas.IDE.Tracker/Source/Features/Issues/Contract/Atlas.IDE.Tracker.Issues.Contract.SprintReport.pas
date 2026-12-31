/// <summary>Vertrag des Sprint-Berichts: der Burndown, wie ihn der Tracker berechnet hat.</summary>
/// <remarks>
/// Ein Tracker, der zu seinen Sprints einen Bericht führt (YouTrack), bietet ihn über IAtlasTrackerSprintReports an.
/// Er kennt den Verlauf: Sein Rest sinkt auch, wenn Issues aus dem Sprint genommen oder Schätzungen kleiner werden. Die
/// eigene Rechnung (Atlas.IDE.Tracker.Issues.Internals.Sprint) kennt nur die heutigen Karten und ist der Ersatz, wenn
/// es keinen
/// lesbaren Bericht gibt. Den Grund dafür nennt der Vertrag nicht, denn der Aufrufer meldet nichts. Er sagt nur, ob
/// ein früherer Bericht weiter gilt.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SprintReport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  /// <summary>Rest an einem Tag aus dem Bericht des Trackers.</summary>
  TAtlasSprintReportPoint = record
    /// <summary>Tag als ganze Zahl (Trunc des Datums).</summary>
    Day: Integer;
    /// <summary>Rest an diesem Tag in der Einheit des Berichts.</summary>
    Value: Double;
  end;

  /// <summary>Burndown eines Sprints, wie ihn der Tracker berechnet hat.</summary>
  TAtlasSprintReport = record
    /// <summary>Board des Sprints.</summary>
    BoardId: string;
    /// <summary>Sprint, zu dem der Bericht gehört.</summary>
    SprintId: string;
    /// <summary>Tage aufsteigend; leer = kein Bericht.</summary>
    Points: TArray<TAtlasSprintReportPoint>;
    /// <summary>Werte sind Stunden (Zeitschätzung), sonst Anzahl oder Punkte.</summary>
    Hours: Boolean;
    /// <summary>Der Tracker hält den Bericht für überholt: Der letzte Tag zählt nicht.</summary>
    Outdated: Boolean;
    /// <summary>Gehört der Bericht zu diesem Board und Sprint und hat er Werte?</summary>
    function Fits(const ABoardId, ASprintId: string): Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Antwort auf die Frage nach einem Bericht. Missing: Es gibt keinen lesbaren (kein Bericht, kein Recht,
  /// anderes Diagramm, fremder Aufbau); auch ein früherer gilt nicht mehr. Pending: gerade nicht zu haben, der Tracker
  /// rechnet noch oder antwortet nicht; ein früherer gilt weiter. Ready: gelesen.</summary>
  TAtlasSprintReportAnswer = (Missing, Pending, Ready);
{$SCOPEDENUMS OFF}

  /// <summary>Burndown aus einem Bericht des Trackers; optional neben IAtlasTrackerBoards, im Hintergrund.</summary>
  IAtlasTrackerSprintReports = interface
    ['{6FAEE425-D1BA-4BD5-AF3A-F5CC79322A0C}']
    /// <summary>Bericht des Sprints ARequest.SprintId auf dem Board ARequest.BoardId, insgesamt höchstens
    /// ARequest.TimeoutMs. AReport hat nur bei Ready Werte; sonst rechnet der Aufrufer selbst, solange ihm kein
    /// früherer hilft.</summary>
    function SprintReport(const ARequest: TAtlasBoardRequest;
      out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasSprintReport }

function TAtlasSprintReport.Fits(const ABoardId, ASprintId: string): Boolean;
begin
  Result := (Length(Points) > 0) and SameText(BoardId, ABoardId) and SameText(SprintId, ASprintId);
end;

end.
