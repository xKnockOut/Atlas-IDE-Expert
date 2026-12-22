/// <summary>Lesende Zusatzfähigkeiten des Anbieters YouTrack, ausgelagert aus seiner Klasse.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker (Atlas.IDE.Tracker.Issues.Providers.YouTrack), selbst über den gehaltenen Teilen
/// (TAtlasYouTrackParts). Hier stehen Fähigkeiten, die nur lesen und eine Anfrage an eine eigene Unit weiterreichen; die
/// Klasse des Anbieters bleibt so überschaubar. Supports findet sie am Anbieter wie seine eigenen.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackReads;

interface

uses
  Atlas.IDE.Tracker.Issues.YouTrackParts,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Anbieter YouTrack, Teil „nur lesen“: Sprint-Bericht (TAtlasYouTrackReports) und eigene Zeitbuchungen
  /// (TAtlasYouTrackWorkItems).</summary>
  TAtlasYouTrackReads = class(TAtlasYouTrackParts, IAtlasTrackerSprintReports, IAtlasTrackerTimeReader)
  public
    /// <inheritdoc/>
    function SprintReport(const ARequest: TAtlasBoardRequest;
      out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
    /// <inheritdoc/>
    function ReadTime(const ACall: TAtlasTrackerCall; AFirstDay, ALastDay: Integer): TAtlasTrackerTimeRead;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.YouTrackReports,
  Atlas.IDE.Tracker.Issues.YouTrackWorkItems;

{ TAtlasYouTrackReads }

function TAtlasYouTrackReads.SprintReport(const ARequest: TAtlasBoardRequest;
  out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
begin
  Result := TAtlasYouTrackReports.Load(ARequest, AReport);
end;

function TAtlasYouTrackReads.ReadTime(const ACall: TAtlasTrackerCall; AFirstDay,
  ALastDay: Integer): TAtlasTrackerTimeRead;
begin
  Result := TAtlasYouTrackWorkItems.Load(ACall, AFirstDay, ALastDay);
end;

end.
