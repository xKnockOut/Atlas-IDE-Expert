/// <summary>Fähigkeiten des Anbieters YouTrack rund um Abfragen: gespeicherte Suchen, Hilfe beim Tippen,
/// Zählen, Tags.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackParts und damit von TAtlasYouTrackTracker:
/// Supports findet die Schnittstellen am Anbieter, ohne dass dessen Klasse
/// weiterwächst. Die Arbeit machen TAtlasYouTrackSavedQueries (#2439),
/// TAtlasYouTrackQueryAssist (#2438), TAtlasYouTrackCounts (#2440) und
/// TAtlasYouTrackTags (#3803).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.TagAccess,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

type
  /// <summary>Abfragen bei YouTrack; zustandslos.</summary>
  TAtlasYouTrackQueryParts = class(TInterfacedObject, IAtlasTrackerSavedQueries, IAtlasTrackerQueryAssist,
    IAtlasTrackerIssueCounts,
    IAtlasTrackerTags)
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
    { IAtlasTrackerTags }
    /// <inheritdoc/>
    function Tags(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function SetTag(const ACall: TAtlasTrackerCall; const AKey: string; const ATag: TAtlasIssueTag;
      ASet: Boolean): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function TagQuery(const ATag: TAtlasIssueTag): string;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackCounts,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackTags,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackSavedQueries;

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

function TAtlasYouTrackQueryParts.Tags(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackTags.Load(ACall, ATags, AError);
end;

function TAtlasYouTrackQueryParts.SetTag(const ACall: TAtlasTrackerCall; const AKey: string;
  const ATag: TAtlasIssueTag; ASet: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackTags.SetTag(ACall, AKey, ATag, ASet);
end;

function TAtlasYouTrackQueryParts.TagQuery(const ATag: TAtlasIssueTag): string;
begin
  Result := TAtlasYouTrackTags.Query(ATag);
end;

end.
