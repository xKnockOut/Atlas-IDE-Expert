/// <summary>Lesende Zusatzfähigkeiten des Anbieters YouTrack, ausgelagert aus seiner Klasse.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker (Atlas.IDE.Tracker.Issues.Providers.YouTrack). Hier stehen Fähigkeiten, die nur
/// lesen und eine Anfrage an eine eigene Unit weiterreichen; die Klasse des Anbieters bleibt so überschaubar. Supports
/// findet sie am Anbieter wie seine eigenen.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackReads;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport;

type
  /// <summary>Anbieter YouTrack, Teil „nur lesen“: Sprint-Bericht (TAtlasYouTrackReports).</summary>
  TAtlasYouTrackReads = class(TInterfacedObject, IAtlasTrackerSprintReports)
  public
    /// <inheritdoc/>
    function SprintReport(const ARequest: TAtlasBoardRequest; out AReport: TAtlasSprintReport): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.YouTrackReports;

{ TAtlasYouTrackReads }

function TAtlasYouTrackReads.SprintReport(const ARequest: TAtlasBoardRequest;
  out AReport: TAtlasSprintReport): Boolean;
begin
  Result := TAtlasYouTrackReports.Load(ARequest, AReport);
end;

end.
