/// <summary>Fähigkeiten des Anbieters GitHub rund um Abfragen: Hilfe beim Tippen, Zählen und Tags.</summary>
/// <remarks>
/// Vorfahr von TAtlasGitHubParts und damit von TAtlasGitHubTracker:
/// Supports findet die Schnittstellen am Anbieter, ohne dass dessen Klasse
/// weiterwächst. Die Arbeit machen TAtlasGitHubQueryAssist (#2438), TAtlasGitHubCounts (#2440) und TAtlasGitHubTags
/// (#3803). Gespeicherte Suchen (#2439) kennt GitHub nicht, deshalb fehlt IAtlasTrackerSavedQueries.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubQueryParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.TagAccess,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Abfragen bei GitHub; zustandslos.</summary>
  TAtlasGitHubQueryParts = class(TInterfacedObject, IAtlasTrackerQueryAssist, IAtlasTrackerIssueCounts,
    IAtlasTrackerTags)
  public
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
  Atlas.IDE.Tracker.Issues.Internals.GitHubCounts,
  Atlas.IDE.Tracker.Issues.Internals.GitHubQueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.GitHubTags;

{ TAtlasGitHubQueryParts }

function TAtlasGitHubQueryParts.AssistQuery(const ACall: TAtlasTrackerCall; const AText: string; ACaret: Integer;
  out AAnswer: TAtlasQueryAnswer; out AError: TAtlasCiFetchError): Boolean;
begin
  AAnswer := TAtlasGitHubQueryAssist.Answer(AText, ACaret);
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TAtlasGitHubQueryParts.CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCounts.CountIssues(ACall, ACount, AError);
end;

function TAtlasGitHubQueryParts.CountMentions(const ACall: TAtlasTrackerCall; const AText: string;
  AMaxKeys: Integer; out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCounts.CountMentions(ACall, AText, AMaxKeys, ACount, AError);
end;

function TAtlasGitHubQueryParts.MentionText(const AText: string): string;
begin
  Result := TAtlasGitHubCounts.MentionText(AText);
end;

function TAtlasGitHubQueryParts.Tags(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubTags.Load(ACall, ATags, AError);
end;

function TAtlasGitHubQueryParts.SetTag(const ACall: TAtlasTrackerCall; const AKey: string;
  const ATag: TAtlasIssueTag; ASet: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubTags.SetTag(ACall, AKey, ATag, ASet);
end;

function TAtlasGitHubQueryParts.TagQuery(const ATag: TAtlasIssueTag): string;
begin
  Result := TAtlasGitHubTags.Query(ATag);
end;

end.
