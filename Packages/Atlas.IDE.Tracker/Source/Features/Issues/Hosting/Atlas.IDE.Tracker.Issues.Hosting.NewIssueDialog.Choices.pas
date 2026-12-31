/// <summary>Entscheidungen des Dialogs „Issue anlegen“ ohne Fenster: Ziel, Vorlage, Entwurf, Adresse und was vor dem
/// Senden fehlt.</summary>
/// <remarks>Der Dialog (Hosting.NewIssueDialog) liest seine Felder, fragt hier und zeigt die Antwort (#4382). Wie eine
/// Vorlage gelesen und der Text gebaut wird, entscheidet weiter das Feature über IAtlasNewIssueRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog.Choices;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints;

type
  /// <summary>Gewählter Tracker mit dem Projekt aus dem Feld.</summary>
  TAtlasNewIssueGoal = record
    /// <summary>Ist ein Tracker gewählt?</summary>
    Chosen: Boolean;
    /// <summary>Ziel; leer ohne Tracker.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Eintrag AIndex von ATrackers mit dem Projekt AProject, auf die übliche Schreibweise gebracht
    /// (GitHub owner/repo).</summary>
    class function Create(const ATrackers: TArray<TAtlasNewIssueTracker>; AIndex: Integer; const AProject: string):
      TAtlasNewIssueGoal; static;
    /// <summary>Sind Server und Projekt genannt?</summary>
    function Ready: Boolean;
    /// <summary>GitHub? Nur dort geht „Im Browser fortsetzen“.</summary>
    function IsGitHub: Boolean;
  end;

  /// <summary>Klappliste „Vorlage“: „Leeres Issue“ zuerst, wenn erlaubt, dann die Vorlagen des Repositorys.</summary>
  TAtlasNewIssueTemplates = record
    /// <summary>Angaben des Repositorys.</summary>
    GitHub: TAtlasGitHubIssueMeta;
    /// <summary>Klappliste zu AGitHub.</summary>
    class function Create(const AGitHub: TAtlasGitHubIssueMeta): TAtlasNewIssueTemplates; static;
    /// <summary>Einträge der Klappliste.</summary>
    function Names: TArray<string>;
    /// <summary>Zahl der Einträge vor der ersten Vorlage (1 mit „Leeres Issue“).</summary>
    function Offset: Integer;
    /// <summary>Vorgewählte Vorlage; -1 = leeres Issue. Bei einem Fehler (ABug) die dafür, außer der Benutzer hat
    /// schon geschrieben (ATyped) und darf beim leeren Issue bleiben.</summary>
    function Preset(const ARules: IAtlasNewIssueRules; ABug, ATyped: Boolean): Integer;
    /// <summary>Vorlage AIndex; False und eine leere Vorlage beim leeren Issue.</summary>
    function FormAt(AIndex: Integer; out AForm: TAtlasIssueForm): Boolean;
  end;

  /// <summary>Texte zur gewählten Vorlage.</summary>
  TAtlasNewIssueTemplateText = record
  strict private
    /// <summary>AText hat der Benutzer geschrieben und darf im Formular AForm nicht fehlen: Steht er in keiner
    /// Antwort, kommt er ins erste mehrzeilige Feld, hinter dessen Vorgabe.</summary>
    class procedure KeepText(const AForm: TAtlasIssueForm; const AText: string; var AAnswers: TAtlasIssueFormAnswers);
      static;
  public
    /// <summary>ATitle ohne das Präfix der Vorlage AForm.</summary>
    class function WithoutPrefix(const AForm: TAtlasIssueForm; const ATitle: string): string; static;
    /// <summary>Befund für Vorlagen: der des Entwurfs ASetup, sonst die Beschreibung.</summary>
    class function Finding(const ASetup: TAtlasNewIssueSetup): string; static;
    /// <summary>Beschreibung nach dem Wechsel von AOld zu ANew: Text der Markdown-Vorlage vor dem Befund, danach
    /// wieder die Beschreibung aus ASetup. False = die Beschreibung bleibt, wie sie ist.</summary>
    class function Description(const AOld, ANew: TAtlasIssueForm; const ASetup: TAtlasNewIssueSetup;
      out AText: string): Boolean; static;
    /// <summary>Vorbelegung der Felder von AForm aus ASetup; der Codeausschnitt nur mit AIncludeCode. ATyped = der
    /// Benutzer hat die Beschreibung geändert, sein Text geht nicht verloren.</summary>
    class function Prefill(const ASetup: TAtlasNewIssueSetup; const AForm: TAtlasIssueForm;
      AIncludeCode, ATyped: Boolean): TAtlasIssueFormAnswers; static;
    /// <summary>Zeile über den Formularfeldern: Labels, Zuständige und Projekte der Vorlage AForm.</summary>
    class function Note(const AForm: TAtlasIssueForm): string; static;
  end;

  /// <summary>Was im Dialog eingetragen ist.</summary>
  TAtlasNewIssueInput = record
  strict private
    /// <summary>Gewählter Meilenstein aus AGitHub; False ohne.</summary>
    function ChosenMilestone(const AGitHub: TAtlasGitHubIssueMeta; out AMilestone: TAtlasGitHubMilestone): Boolean;
  public
    /// <summary>Titel, wie er dasteht.</summary>
    Title: string;
    /// <summary>Beschreibung ohne Codeausschnitt.</summary>
    Description: string;
    /// <summary>Codeausschnitt.</summary>
    Code: string;
    /// <summary>Häkchen „Codeausschnitt mitsenden“.</summary>
    IncludeCode: Boolean;
    /// <summary>Text der Klappliste „Typ“.</summary>
    IssueType: string;
    /// <summary>Text der Klappliste „Priorität“.</summary>
    Priority: string;
    /// <summary>Text der Klappliste „Zuständig“.</summary>
    Assignee: string;
    /// <summary>Häkchen „mir zuweisen“.</summary>
    AssignToMe: Boolean;
    /// <summary>Eintrag der Klappliste „Meilenstein“; 0 = keiner.</summary>
    Milestone: Integer;
    /// <summary>Werte der Issue-Felder.</summary>
    FieldValues: TArray<TAtlasGitHubFieldValue>;
    /// <summary>Ist eine Vorlage gewählt?</summary>
    HasForm: Boolean;
    /// <summary>Gewählte Vorlage; leer beim leeren Issue.</summary>
    Form: TAtlasIssueForm;
    /// <summary>Antworten im Formular der Vorlage.</summary>
    Answers: TAtlasIssueFormAnswers;
    /// <summary>Was „Anlegen“ sendet: bei einem Formular dessen Felder als Beschreibung; mit Issue-Typen in AFields ist
    /// „Typ“ der Typ statt eines Labels.</summary>
    function Draft(const ARules: IAtlasNewIssueRules; const AFields: TAtlasNewIssueFields): TAtlasNewIssueDraft;
    /// <summary>Adresse für „Im Browser fortsetzen“; '' ohne GitHub-Tracker. Labels, Zuständige und Projekte einer
    /// Vorlage setzt GitHub selbst.</summary>
    function BrowserUrl(const ARules: IAtlasNewIssueRules; const AFields: TAtlasNewIssueFields;
      const APlace: TAtlasNewIssueGoal): string;
    /// <summary>Was vor dem Senden fehlt: Vorlage nicht darstellbar, Pflichtfeld leer, AInvalidField mit falschem Wert;
    /// '' = nichts. AFocus = Beschriftung des Pflichtfelds für den Fokus, '' ohne.</summary>
    function Problem(const ARules: IAtlasNewIssueRules; const AInvalidField: string; out AFocus: string): string;
    /// <summary>Eingabe für die Suche nach ähnlichen Issues (#3805); Eigenes ohne die Texte der Vorlage.</summary>
    function SimilarInput(const ASetup: TAtlasNewIssueSetup; const AFields: TAtlasNewIssueFields;
      const APlace: TAtlasNewIssueGoal): TAtlasNewIssueSimilarInput;
  end;

  /// <summary>Hinweise zu einem Fehlerbericht (#2646) aus Sicht des Dialogs.</summary>
  TAtlasNewIssueHintChoice = record
    /// <summary>Beschriftungen der leeren Pflichtfelder in AHints.</summary>
    class function EmptyFields(const AHints: TArray<TAtlasNewIssueHint>): TArray<string>; static;
    /// <summary>Steht AHint noch in AHints? Dann mit der Zeile von dort.</summary>
    class function Current(const AHints: TArray<TAtlasNewIssueHint>; var AHint: TAtlasNewIssueHint): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasNewIssueGoal }

class function TAtlasNewIssueGoal.Create(const ATrackers: TArray<TAtlasNewIssueTracker>; AIndex: Integer;
  const AProject: string): TAtlasNewIssueGoal;
var
  mFound: TAtlasTrackerTarget;
begin
  Result.Chosen := (AIndex >= 0) and (AIndex <= High(ATrackers));
  if not Result.Chosen then
  begin
    Result.Target := TAtlasTrackerTarget.Create('', '', '', '');
    Exit;
  end;
  mFound := ATrackers[AIndex].Target;
  // Create normiert das Projekt (GitHub owner/repo, Schrägstriche), kennt die Sprache aber nicht.
  Result.Target := TAtlasTrackerTarget.Create(mFound.Provider, mFound.Url, AProject, mFound.Query);
  Result.Target.Language := mFound.Language;
end;

function TAtlasNewIssueGoal.Ready: Boolean;
begin
  Result := Chosen and Target.Configured;
end;

function TAtlasNewIssueGoal.IsGitHub: Boolean;
begin
  Result := Chosen and SameText(Target.Provider, TAtlasTrackerTarget.cGitHub);
end;

{ TAtlasNewIssueTemplates }

class function TAtlasNewIssueTemplates.Create(const AGitHub: TAtlasGitHubIssueMeta): TAtlasNewIssueTemplates;
begin
  Result.GitHub := AGitHub;
end;

function TAtlasNewIssueTemplates.Names: TArray<string>;
var
  mForm: TAtlasIssueForm;
begin
  Result := nil;
  if GitHub.BlankAllowed then
  begin
    Result := [TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueBlank)];
  end;
  for mForm in GitHub.Forms do
  begin
    Result := Result + [mForm.Name];
  end;
end;

function TAtlasNewIssueTemplates.Offset: Integer;
begin
  Result := Ord(GitHub.BlankAllowed);
end;

function TAtlasNewIssueTemplates.Preset(const ARules: IAtlasNewIssueRules; ABug, ATyped: Boolean): Integer;
begin
  Result := -1;
  if Length(GitHub.Forms) = 0 then
  begin
    Exit;
  end;
  Result := -Offset;
  if ABug and not (ATyped and GitHub.BlankAllowed) then
  begin
    Result := Max(Result, ARules.BugForm(GitHub.Forms));
  end;
end;

function TAtlasNewIssueTemplates.FormAt(AIndex: Integer; out AForm: TAtlasIssueForm): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(GitHub.Forms));
  if Result then
  begin
    AForm := GitHub.Forms[AIndex];
  end
  else
  begin
    AForm := TAtlasIssueForm.Empty;
  end;
end;

{ TAtlasNewIssueTemplateText }

class function TAtlasNewIssueTemplateText.WithoutPrefix(const AForm: TAtlasIssueForm; const ATitle: string): string;
begin
  Result := ATitle;
  if (Trim(AForm.TitlePrefix) <> '') and StartsText(AForm.TitlePrefix, ATitle) then
  begin
    Result := Copy(ATitle, Length(AForm.TitlePrefix) + 1, MaxInt);
  end;
end;

class function TAtlasNewIssueTemplateText.Finding(const ASetup: TAtlasNewIssueSetup): string;
begin
  Result := ASetup.Facts.Finding;
  if Result = '' then
  begin
    Result := ASetup.Description;
  end;
end;

class function TAtlasNewIssueTemplateText.Description(const AOld, ANew: TAtlasIssueForm;
  const ASetup: TAtlasNewIssueSetup; out AText: string): Boolean;
begin
  Result := ANew.IsMarkdown or AOld.IsMarkdown;
  AText := '';
  if ANew.IsMarkdown then
  begin
    // Bei einem Fehler bringt die Vorlage die Abschnitte für die Schritte mit; dann genügt der Befund.
    AText := Trim(Trim(ANew.Body) + #10#10 + Finding(ASetup));
  end
  else if AOld.IsMarkdown then
  begin
    AText := Trim(ASetup.Description);
  end;
end;

class procedure TAtlasNewIssueTemplateText.KeepText(const AForm: TAtlasIssueForm; const AText: string;
  var AAnswers: TAtlasIssueFormAnswers);
var
  mIndex, mField: Integer;
begin
  mField := -1;
  for mIndex := High(AAnswers) downto 0 do
  begin
    if Pos(AText, AAnswers[mIndex].Text) > 0 then
    begin
      Exit;
    end;
    if AForm.Fields[mIndex].Kind = TAtlasIssueFormKind.Textarea then
    begin
      mField := mIndex;
    end;
  end;
  if mField >= 0 then
  begin
    AAnswers[mField].Text := Trim(AAnswers[mField].Text + #10#10 + AText);
  end;
end;

class function TAtlasNewIssueTemplateText.Prefill(const ASetup: TAtlasNewIssueSetup; const AForm: TAtlasIssueForm;
  AIncludeCode, ATyped: Boolean): TAtlasIssueFormAnswers;
var
  mFacts: TAtlasIssueFormFacts;
begin
  mFacts := ASetup.Facts;
  mFacts.Finding := Finding(ASetup);
  mFacts.Code := '';
  if AIncludeCode then
  begin
    mFacts.Code := ASetup.Code;
  end;
  Result := ASetup.Rules.Prefill(AForm, ASetup.Mappings, mFacts);
  if ATyped then
  begin
    KeepText(AForm, Trim(mFacts.Finding), Result);
  end;
end;

class function TAtlasNewIssueTemplateText.Note(const AForm: TAtlasIssueForm): string;
var
  mParts: TArray<string>;
begin
  if AForm.Unsupported then
  begin
    Exit(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueUnsupported));
  end;
  mParts := nil;
  if Length(AForm.Labels) > 0 then
  begin
    mParts := mParts + [TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueTemplateLabels,
      [string.Join(', ', AForm.Labels)])];
  end;
  if Length(AForm.Assignees) > 0 then
  begin
    mParts := mParts + [TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueTemplateAssignees,
      [string.Join(', ', AForm.Assignees)])];
  end;
  if Length(AForm.Projects) > 0 then
  begin
    mParts := mParts + [TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueTemplateProjects,
      [string.Join(', ', AForm.Projects)])];
  end;
  Result := '';
  if Length(mParts) > 0 then
  begin
    Result := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueFromTemplate, [string.Join(' · ', mParts)]);
  end;
  if AForm.About <> '' then
  begin
    Result := Trim(AForm.About + sLineBreak + Result);
  end;
end;

{ TAtlasNewIssueInput }

function TAtlasNewIssueInput.ChosenMilestone(const AGitHub: TAtlasGitHubIssueMeta;
  out AMilestone: TAtlasGitHubMilestone): Boolean;
begin
  AMilestone := Default(TAtlasGitHubMilestone);
  Result := (Milestone > 0) and (Milestone - 1 <= High(AGitHub.Milestones));
  if Result then
  begin
    AMilestone := AGitHub.Milestones[Milestone - 1];
  end;
end;

function TAtlasNewIssueInput.Draft(const ARules: IAtlasNewIssueRules; const AFields: TAtlasNewIssueFields):
  TAtlasNewIssueDraft;
var
  mMilestone: TAtlasGitHubMilestone;
begin
  Result := TAtlasNewIssueDraft.Empty;
  Result.Title := Trim(Title);
  Result.Description := ARules.Compose(Description, Code, IncludeCode);
  Result.IssueType := Trim(IssueType);
  Result.Priority := Trim(Priority);
  Result.Assignee := Trim(Assignee);
  Result.AssignToMe := AssignToMe;
  Result.TypeField := AFields.TypeField;
  Result.PriorityField := AFields.PriorityField;
  Result.AssigneeField := AFields.AssigneeField;
  // GitHub (#2137): Mit Issue-Typen ist „Typ“ der Typ statt eines Labels.
  if Length(AFields.GitHub.IssueTypes) > 0 then
  begin
    Result.GitHub.IssueType := Result.IssueType;
    Result.IssueType := '';
  end;
  ChosenMilestone(AFields.GitHub, mMilestone);
  Result.GitHub.Milestone := mMilestone.Number;
  Result.GitHub.FieldValues := FieldValues;
  if not HasForm then
  begin
    Exit;
  end;
  Result.GitHub.Labels := Form.Labels;
  Result.GitHub.Assignees := Form.Assignees;
  Result.GitHub.Projects := Form.Projects;
  if (Result.GitHub.IssueType = '') and (Length(AFields.GitHub.IssueTypes) > 0) then
  begin
    Result.GitHub.IssueType := Form.IssueType;
  end;
  if not Form.IsMarkdown then
  begin
    Result.Description := ARules.Body(Form, Answers);
  end;
end;

function TAtlasNewIssueInput.BrowserUrl(const ARules: IAtlasNewIssueRules; const AFields: TAtlasNewIssueFields;
  const APlace: TAtlasNewIssueGoal): string;
var
  mLink: TAtlasIssueFormLink;
  mDraft: TAtlasNewIssueDraft;
  mMilestone: TAtlasGitHubMilestone;
begin
  if not APlace.IsGitHub then
  begin
    Exit('');
  end;
  mDraft := Draft(ARules, AFields);
  mLink := TAtlasIssueFormLink.Empty;
  mLink.Repository := ARules.RepositoryPage(APlace.Target);
  mLink.Title := mDraft.Title;
  mLink.IssueType := mDraft.GitHub.IssueType;
  ChosenMilestone(AFields.GitHub, mMilestone);
  mLink.Milestone := mMilestone.Title;
  if HasForm then
  begin
    mLink.Template := Form.FileName;
  end
  else if mDraft.IssueType <> '' then
  begin
    mLink.Labels := [mDraft.IssueType];
  end;
  if HasForm and not Form.IsMarkdown then
  begin
    mLink.Fields := ARules.LinkFields(Form, Answers);
  end
  else
  begin
    mLink.Body := mDraft.Description;
  end;
  Result := ARules.BrowserUrl(mLink);
end;

function TAtlasNewIssueInput.Problem(const ARules: IAtlasNewIssueRules; const AInvalidField: string;
  out AFocus: string): string;
var
  mMissing: TArray<string>;
begin
  AFocus := '';
  Result := '';
  mMissing := nil;
  if HasForm and Form.Unsupported then
  begin
    Exit(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueUnsupported));
  end;
  if HasForm then
  begin
    mMissing := ARules.Missing(Form, Answers);
  end;
  if Length(mMissing) > 0 then
  begin
    AFocus := mMissing[0];
  end;
  if Length(mMissing) = 1 then
  begin
    Result := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueRequired, [AFocus]);
  end
  else if Length(mMissing) > 1 then
  begin
    Result := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueRequiredMany, [string.Join(', ', mMissing)]);
  end
  else if AInvalidField <> '' then
  begin
    Result := TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueFieldInvalid, [AInvalidField]);
  end;
end;

function TAtlasNewIssueInput.SimilarInput(const ASetup: TAtlasNewIssueSetup; const AFields: TAtlasNewIssueFields;
  const APlace: TAtlasNewIssueGoal): TAtlasNewIssueSimilarInput;
var
  mDraft: TAtlasNewIssueDraft;
begin
  Result := Default(TAtlasNewIssueSimilarInput);
  Result.Target := APlace.Target;
  mDraft := Draft(ASetup.Rules, AFields);
  Result.Title := mDraft.Title;
  Result.Description := mDraft.Description.Replace(#13#10, #10);
  Result.OwnTitle := Result.Title;
  Result.OwnText := Result.Description;
  if HasForm then
  begin
    // Der Titel des Entwurfs endet nicht mit einem Leerzeichen, das Präfix oft schon.
    Result.OwnTitle := TAtlasNewIssueTemplateText.WithoutPrefix(Form, Title);
    Result.OwnText := ASetup.Rules.OwnText(Form, Result.Description, Answers, ASetup.Mappings, ASetup.Facts);
  end;
end;

{ TAtlasNewIssueHintChoice }

class function TAtlasNewIssueHintChoice.EmptyFields(const AHints: TArray<TAtlasNewIssueHint>): TArray<string>;
var
  mHint: TAtlasNewIssueHint;
begin
  Result := nil;
  for mHint in AHints do
  begin
    if mHint.Kind = TAtlasNewIssueHintKind.FieldEmpty then
    begin
      Result := Result + [mHint.Detail];
    end;
  end;
end;

class function TAtlasNewIssueHintChoice.Current(const AHints: TArray<TAtlasNewIssueHint>;
  var AHint: TAtlasNewIssueHint): Boolean;
var
  mHint: TAtlasNewIssueHint;
begin
  Result := False;
  for mHint in AHints do
  begin
    Result := (mHint.Kind = AHint.Kind) and
      ((mHint.Kind <> TAtlasNewIssueHintKind.FieldEmpty) or (mHint.Detail = AHint.Detail));
    if Result then
    begin
      AHint := mHint;
      Break;
    end;
  end;
end;

end.
