/// <summary>Aus den Eingaben des Dialogs „Issue anlegen“ den Entwurf, die Adresse „Im Browser fortsetzen“ und die
/// Eingabe für die Suche nach ähnlichen Issues bilden.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.NewIssueDraft;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Entwurf aus den Eingaben des Dialogs; Vorlagen über TAtlasIssueForms (#2137).</summary>
  TAtlasNewIssueDrafts = record
  private
    /// <summary>In AInput gewählter Meilenstein aus AGitHub; leer ohne.</summary>
    class function ChosenMilestone(const AInput: TAtlasNewIssueInput; const AGitHub: TAtlasGitHubIssueMeta):
      TAtlasGitHubMilestone; static;
  public
    /// <summary>Was „Anlegen“ sendet (IAtlasNewIssueRules.Draft).</summary>
    class function Draft(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields): TAtlasNewIssueDraft;
      static;
    /// <summary>Adresse für „Im Browser fortsetzen“ (IAtlasNewIssueRules.BrowserUrl).</summary>
    class function BrowserUrl(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields;
      const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Was in der Vorlage AForm vom Entwurf und vom Benutzer kommt (#3805): bei einer Markdown-Vorlage
    /// ADescription ohne ihre Zeilen, bei einem Formular die mehrzeiligen Felder ohne Vorgaben und ohne Version und IDE
    /// aus AFacts; Befund und Code gehören dazu.</summary>
    class function OwnText(const AForm: TAtlasIssueForm; const ADescription: string;
      const AAnswers: TAtlasIssueFormAnswers; const AMappings: TAtlasIssueFormMappings;
      const AFacts: TAtlasIssueFormFacts): string; static;
    /// <summary>Eingabe für die Suche nach ähnlichen Issues (IAtlasNewIssueRules.SimilarInput).</summary>
    class function SimilarInput(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields;
      const ATarget: TAtlasTrackerTarget; const AMappings: TAtlasIssueFormMappings;
      const AFacts: TAtlasIssueFormFacts): TAtlasNewIssueSimilarInput; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub;

{ TAtlasNewIssueDrafts }

class function TAtlasNewIssueDrafts.ChosenMilestone(const AInput: TAtlasNewIssueInput;
  const AGitHub: TAtlasGitHubIssueMeta): TAtlasGitHubMilestone;
begin
  Result := Default(TAtlasGitHubMilestone);
  if (AInput.Milestone > 0) and (AInput.Milestone - 1 <= High(AGitHub.Milestones)) then
  begin
    Result := AGitHub.Milestones[AInput.Milestone - 1];
  end;
end;

class function TAtlasNewIssueDrafts.Draft(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields):
  TAtlasNewIssueDraft;
var
  mMilestone: TAtlasGitHubMilestone;
begin
  Result := TAtlasNewIssueDraft.Empty;
  Result.Title := Trim(AInput.Title);
  Result.Description := TAtlasNewIssues.Compose(AInput.Description, AInput.Code, AInput.IncludeCode);
  Result.IssueType := Trim(AInput.IssueType);
  Result.Priority := Trim(AInput.Priority);
  Result.Assignee := Trim(AInput.Assignee);
  Result.AssignToMe := AInput.AssignToMe;
  Result.TypeField := AFields.TypeField;
  Result.PriorityField := AFields.PriorityField;
  Result.AssigneeField := AFields.AssigneeField;
  // GitHub (#2137): Mit Issue-Typen ist „Typ“ der Typ statt eines Labels.
  if Length(AFields.GitHub.IssueTypes) > 0 then
  begin
    Result.GitHub.IssueType := Result.IssueType;
    Result.IssueType := '';
  end;
  mMilestone := ChosenMilestone(AInput, AFields.GitHub);
  Result.GitHub.Milestone := mMilestone.Number;
  Result.GitHub.FieldValues := AInput.FieldValues;
  if not AInput.HasForm then
  begin
    Exit;
  end;
  Result.GitHub.Labels := AInput.Form.Labels;
  Result.GitHub.Assignees := AInput.Form.Assignees;
  Result.GitHub.Projects := AInput.Form.Projects;
  if (Result.GitHub.IssueType = '') and (Length(AFields.GitHub.IssueTypes) > 0) then
  begin
    Result.GitHub.IssueType := AInput.Form.IssueType;
  end;
  if not AInput.Form.IsMarkdown then
  begin
    Result.Description := TAtlasIssueForms.Body(AInput.Form, AInput.Answers);
  end;
end;

class function TAtlasNewIssueDrafts.BrowserUrl(const AInput: TAtlasNewIssueInput; const AFields: TAtlasNewIssueFields;
  const ATarget: TAtlasTrackerTarget): string;
var
  mLink: TAtlasIssueFormLink;
  mDraft: TAtlasNewIssueDraft;
  mMilestone: TAtlasGitHubMilestone;
begin
  if not SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Exit('');
  end;
  mDraft := Draft(AInput, AFields);
  mLink := TAtlasIssueFormLink.Empty;
  mLink.Repository := TAtlasGitHubNewIssue.RepositoryPage(ATarget);
  mLink.Title := mDraft.Title;
  mLink.IssueType := mDraft.GitHub.IssueType;
  mMilestone := ChosenMilestone(AInput, AFields.GitHub);
  mLink.Milestone := mMilestone.Title;
  if AInput.HasForm then
  begin
    mLink.Template := AInput.Form.FileName;
  end
  else if mDraft.IssueType <> '' then
  begin
    mLink.Labels := [mDraft.IssueType];
  end;
  if AInput.HasForm and not AInput.Form.IsMarkdown then
  begin
    mLink.Fields := TAtlasIssueForms.LinkFields(AInput.Form, AInput.Answers);
  end
  else
  begin
    mLink.Body := mDraft.Description;
  end;
  Result := TAtlasIssueForms.BrowserUrl(mLink);
end;

class function TAtlasNewIssueDrafts.OwnText(const AForm: TAtlasIssueForm; const ADescription: string;
  const AAnswers: TAtlasIssueFormAnswers; const AMappings: TAtlasIssueFormMappings;
  const AFacts: TAtlasIssueFormFacts): string;
var
  mFacts: TAtlasIssueFormFacts;
begin
  // Vorbelegung ohne den Entwurf: Befund, Stapel und Code bleiben damit im Ergebnis.
  mFacts := AFacts;
  mFacts.Finding := '';
  mFacts.Stack := '';
  mFacts.Code := '';
  Result := TAtlasIssueForms.OwnText(AForm, ADescription, AAnswers,
    TAtlasIssueForms.Prefill(AForm, AMappings, mFacts));
end;

class function TAtlasNewIssueDrafts.SimilarInput(const AInput: TAtlasNewIssueInput;
  const AFields: TAtlasNewIssueFields; const ATarget: TAtlasTrackerTarget; const AMappings: TAtlasIssueFormMappings;
  const AFacts: TAtlasIssueFormFacts): TAtlasNewIssueSimilarInput;
var
  mDraft: TAtlasNewIssueDraft;
begin
  Result := Default(TAtlasNewIssueSimilarInput);
  Result.Target := ATarget;
  mDraft := Draft(AInput, AFields);
  Result.Title := mDraft.Title;
  Result.Description := mDraft.Description.Replace(#13#10, #10);
  Result.OwnTitle := Result.Title;
  Result.OwnText := Result.Description;
  if AInput.HasForm then
  begin
    // Der Titel des Entwurfs endet nicht mit einem Leerzeichen, das Präfix oft schon.
    Result.OwnTitle := AInput.Form.WithoutPrefix(AInput.Title);
    Result.OwnText := OwnText(AInput.Form, Result.Description, AInput.Answers, AMappings, AFacts);
  end;
end;

end.
