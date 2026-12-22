/// <summary>Fähigkeiten des Anbieters YouTrack rund um Abfragen: gespeicherte Suchen, Hilfe beim Tippen, Zählen.
/// </summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker (Atlas.IDE.Tracker.Issues.Providers.YouTrack):
/// Supports findet die Schnittstellen am Anbieter, ohne dass dessen Klasse
/// weiterwächst. Die Arbeit machen TAtlasYouTrackSavedQueries (#2439),
/// TAtlasYouTrackQueryAssist (#2438) und TAtlasYouTrackCounts (#2440).</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackQueryParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

type
  /// <summary>Abfragen bei YouTrack; zustandslos.</summary>
  TAtlasYouTrackQueryParts = class(TInterfacedObject, IAtlasTrackerSavedQueries, IAtlasTrackerQueryAssist,
    IAtlasTrackerIssueCounts)
  public
    { IAtlasTrackerSavedQueries }
    /// <inheritdoc/>
    function SavedQueries(const ACall: TAtlasTrackerCall; out AQueries: TArray<TAtlasSavedQuery>;
      out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerQueryAssist }
    /// <inheritdoc/>
    function AssistQuery(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
      out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerIssueCounts }
    /// <inheritdoc/>
    function CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function CountMentions(const ACall: TAtlasTrackerCall; const AText: string; AMaxKeys: Integer;
      out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MentionText(const AText: string): string;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.YouTrackCounts,
  Atlas.IDE.Tracker.Issues.YouTrackQueryAssist,
  Atlas.IDE.Tracker.Issues.YouTrackSavedQueries;

{ TAtlasYouTrackQueryParts }

function TAtlasYouTrackQueryParts.SavedQueries(const ACall: TAtlasTrackerCall;
  out AQueries: TArray<TAtlasSavedQuery>; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackSavedQueries.Load(ACall, AQueries, AError);
end;

function TAtlasYouTrackQueryParts.AssistQuery(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
  out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackQueryAssist.Ask(ACall, AText, ACaret, AAnswer, AError);
end;

function TAtlasYouTrackQueryParts.CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackCounts.CountIssues(ACall, nil, ACount, AError);
end;

function TAtlasYouTrackQueryParts.CountMentions(const ACall: TAtlasTrackerCall; const AText: string;
  AMaxKeys: Integer; out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackCounts.CountMentions(ACall, AText, AMaxKeys, nil, ACount, AError);
end;

function TAtlasYouTrackQueryParts.MentionText(const AText: string): string;
begin
  Result := TAtlasYouTrackCounts.MentionText(AText);
end;

end.
