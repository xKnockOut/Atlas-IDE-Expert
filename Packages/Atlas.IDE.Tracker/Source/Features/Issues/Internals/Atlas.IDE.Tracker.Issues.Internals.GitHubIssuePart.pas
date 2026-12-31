/// <summary>Feldleiste, Verlauf, Stimmen und Reaktionen eines GitHub-Issues als Teil des Anbieters.</summary>
/// <remarks>Teil von Atlas.IDE.Tracker.Issues.Providers.GitHub (implements), damit der Anbieter klein bleibt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubIssuePart;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

type
  /// <summary>Setzt Felder (#2434), Verlauf (#2451) sowie Stimmen und Reaktionen (#2457) für den Anbieter um, dem er
  /// gehört.</summary>
  TAtlasGitHubIssuePart = class(TAggregatedObject, IAtlasTrackerIssueFields, IAtlasTrackerHistory,
    IAtlasTrackerReactions)
  strict private
    /// <summary>Liest die Personen der Felder und des Verlaufs samt Bild.</summary>
    FUserOf: TAtlasGitHubUserReader;
  public
    /// <summary>Teil des Anbieters AController; AUserOf liest die Personen der Felder und des Verlaufs.
    /// </summary>
    constructor Create(const AController: IInterface; const AUserOf: TAtlasGitHubUserReader);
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
    { IAtlasTrackerReactions: über TAtlasGitHubReactions }
    /// <inheritdoc/>
    function ReactionNames: TArray<string>;
    /// <inheritdoc/>
    function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubFields,
  Atlas.IDE.Tracker.Issues.Internals.GitHubHistory,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReactions;

{ TAtlasGitHubIssuePart }

constructor TAtlasGitHubIssuePart.Create(const AController: IInterface; const AUserOf: TAtlasGitHubUserReader);
begin
  inherited Create(AController);
  FUserOf := AUserOf;
end;

function TAtlasGitHubIssuePart.ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubFields.Read(ACall, AKey, FUserOf, ASheet);
end;

function TAtlasGitHubIssuePart.ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubFields.Choices(ACall, AField, FUserOf, AValues);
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
  Result := TAtlasGitHubHistory.Read(ACall, AKey, ACursor, FUserOf, APage);
end;

function TAtlasGitHubIssuePart.ReactionNames: TArray<string>;
begin
  Result := TAtlasGitHubReactions.Names;
end;

function TAtlasGitHubIssuePart.Vote(const ACall: TAtlasTrackerCall; const AKey: string;
  AOn: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubReactions.Vote(ACall, AKey, AOn);
end;

function TAtlasGitHubIssuePart.React(const ACall: TAtlasTrackerCall; const AKey: string;
  const AComment: TAtlasTrackerComment; const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
begin
  // Kommentare haben bei GitHub eine Adresse ohne ihr Issue.
  Result := TAtlasGitHubReactions.React(ACall, AComment, AReaction, AOn);
end;

end.
