/// <summary>Vorlagen, Eingaben und Antworten für die Tests zu „Issue anlegen“.</summary>
unit Atlas.IDE.Tracker.Issues.NewIssue.TestSupport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

/// <summary>Formular „Fehler“ mit einem Pflichtfeld und einem mehrzeiligen Feld.</summary>
function BugForm: TAtlasIssueForm;
/// <summary>Markdown-Vorlage „Wunsch“.</summary>
function WishForm: TAtlasIssueForm;
/// <summary>Eintrag mit dem Titel ATitle und der Vorlage AForm.</summary>
function EntryOf(const ATitle: string; const AForm: TAtlasIssueForm): TAtlasNewIssueInput;
/// <summary>Antworten auf das Formular „Fehler“.</summary>
function AnswersOf(const AVersion, ASteps: string): TAtlasIssueFormAnswers;

implementation

function BugForm: TAtlasIssueForm;
begin
  Result := TAtlasIssueForm.Empty;
  Result.FileName := '1-fehler.yml';
  Result.Name := 'Fehler';
  Result.TitlePrefix := 'Fehler: ';
  Result.Labels := TArray<string>.Create('bug');
  Result.IssueType := 'Bug';
  Result.Fields := [TAtlasIssueFormField.Create(TAtlasIssueFormKind.Input),
    TAtlasIssueFormField.Create(TAtlasIssueFormKind.Textarea)];
  Result.Fields[0].Id := 'version';
  Result.Fields[0].Caption := 'Version';
  Result.Fields[0].Required := True;
  Result.Fields[1].Id := 'steps';
  Result.Fields[1].Caption := 'Schritte';
  Result.Fields[1].Required := True;
end;

function WishForm: TAtlasIssueForm;
begin
  Result := TAtlasIssueForm.Empty;
  Result.FileName := '2-wunsch.md';
  Result.Name := 'Wunsch';
  Result.IsMarkdown := True;
  Result.Body := '## Was fehlt?';
end;

function EntryOf(const ATitle: string; const AForm: TAtlasIssueForm): TAtlasNewIssueInput;
begin
  Result := Default(TAtlasNewIssueInput);
  Result.Title := ATitle;
  Result.Description := 'Es hakt.';
  Result.HasForm := True;
  Result.Form := AForm;
end;

function AnswersOf(const AVersion, ASteps: string): TAtlasIssueFormAnswers;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0].Text := AVersion;
  Result[1].Text := ASteps;
end;

end.
