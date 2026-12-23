/// <summary>Fähigkeiten des Anbieters GitHub rund um Abfragen: Hilfe beim Tippen und Zählen.</summary>
/// <remarks>
/// Vorfahr von TAtlasGitHubTracker (Atlas.IDE.Tracker.Issues.Providers.GitHub):
/// Supports findet die Schnittstellen am Anbieter, ohne dass dessen Klasse
/// weiterwächst. Die Arbeit machen TAtlasGitHubQueryAssist (#2438) und
/// TAtlasGitHubCounts (#2440). Gespeicherte Suchen (#2439) kennt GitHub nicht,
/// deshalb fehlt IAtlasTrackerSavedQueries.</remarks>
unit Atlas.IDE.Tracker.Issues.GitHubQueryParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Abfragen bei GitHub; zustandslos.</summary>
  TAtlasGitHubQueryParts = class(TInterfacedObject, IAtlasTrackerQueryAssist, IAtlasTrackerIssueCounts)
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
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.GitHubCounts,
  Atlas.IDE.Tracker.Issues.GitHubQueryAssist;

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

end.
