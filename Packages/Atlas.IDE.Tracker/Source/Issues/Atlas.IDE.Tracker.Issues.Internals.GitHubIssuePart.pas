/// <summary>Feldleiste und Verlauf eines GitHub-Issues als Teil des Anbieters.</summary>
/// <remarks>Teil von Atlas.IDE.Tracker.Issues.Providers.GitHub (implements), damit der Anbieter klein bleibt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubIssuePart;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History;

type
  /// <summary>Setzt Felder (#2434) und Verlauf (#2451) für den Anbieter um, dem er gehört.</summary>
  TAtlasGitHubIssuePart = class(TAggregatedObject, IAtlasTrackerIssueFields, IAtlasTrackerHistory)
  public
    { IAtlasTrackerIssueFields: über TAtlasGitHubFields }
    /// <inheritdoc/>
    function ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function WriteField(const ACall: TAtlasTrackerCall; const AKey: string; const AChange: TAtlasIssueFieldChange;
      out ANewKey: string): TAtlasTrackerWriteResult;
    { IAtlasTrackerHistory: über TAtlasGitHubHistory }
    /// <inheritdoc/>
    function ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubFields,
  Atlas.IDE.Tracker.Issues.Internals.GitHubHistory;

{ TAtlasGitHubIssuePart }

function TAtlasGitHubIssuePart.ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubFields.Read(ACall, AKey, ASheet);
end;

function TAtlasGitHubIssuePart.ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubFields.Choices(ACall, AField, AValues);
end;

function TAtlasGitHubIssuePart.WriteField(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange; out ANewKey: string): TAtlasTrackerWriteResult;
begin
  // Keins der Felder verschiebt das Issue.
  ANewKey := AKey;
  Result := TAtlasGitHubFields.Write(ACall, AKey, AChange);
end;

function TAtlasGitHubIssuePart.ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
  out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubHistory.Read(ACall, AKey, ACursor, APage);
end;

end.
