/// <summary>Zusatzfähigkeiten des Anbieters YouTrack, ausgelagert aus seiner Klasse: Lesen und Textfelder.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker (Atlas.IDE.Tracker.Issues.Providers.YouTrack), selbst über den gehaltenen Teilen
/// (TAtlasYouTrackParts). Hier stehen Fähigkeiten, die eine Anfrage nur an eine eigene Unit weiterreichen: alles, was
/// nur liest, und die Textfelder (#3640), die auch schreiben; die Klasse des Anbieters bleibt so überschaubar.
/// Supports findet sie am Anbieter wie seine eigenen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackReads;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParts,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Anbieter YouTrack, weitergereichte Teile: Sprint-Bericht (TAtlasYouTrackReports), eigene Zeitbuchungen
  /// (TAtlasYouTrackWorkItems) und Textfelder (TAtlasYouTrackTextFields, #3640).</summary>
  TAtlasYouTrackReads = class(TAtlasYouTrackParts, IAtlasTrackerSprintReports, IAtlasTrackerTimeReader,
    IAtlasTrackerTextFields)
  public
    /// <inheritdoc/>
    function SprintReport(const ARequest: TAtlasBoardRequest;
      out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
    /// <inheritdoc/>
    function ReadTime(const ACall: TAtlasTrackerCall; AFirstDay, ALastDay: Integer): TAtlasTrackerTimeRead;
    /// <inheritdoc/>
    function TextField(const ACall: TAtlasTrackerCall; const AKey, AName: string; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function UpdateTextField(const ACall: TAtlasTrackerCall; const AKey, AName, AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackReports,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackTextFields,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackWorkItems;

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

function TAtlasYouTrackReads.TextField(const ACall: TAtlasTrackerCall; const AKey, AName: string; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackTextFields.Read(ACall, AKey, AName, AText, AError);
end;

function TAtlasYouTrackReads.UpdateTextField(const ACall: TAtlasTrackerCall; const AKey, AName, AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackTextFields.Write(ACall, AKey, AName, AText, AError);
end;

end.
