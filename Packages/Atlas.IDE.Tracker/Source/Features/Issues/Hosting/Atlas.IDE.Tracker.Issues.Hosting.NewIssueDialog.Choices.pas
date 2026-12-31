/// <summary>Entscheidungen des Dialogs „Issue anlegen“ ohne Fenster: Ziel, Vorlage und was vor dem Senden fehlt.
/// </summary>
/// <remarks>Der Dialog (Hosting.NewIssueDialog) liest seine Felder, fragt hier und zeigt die Antwort (#4382). Wie eine
/// Vorlage gelesen und der Entwurf gebaut wird, entscheidet das Feature über IAtlasNewIssueRules.</remarks>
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

  /// <summary>Prüfung vor dem Senden.</summary>
  TAtlasNewIssueCheck = record
  public
    /// <summary>Was AInput vor dem Senden fehlt: Vorlage nicht darstellbar, Pflichtfeld leer, AInvalidField mit falschem Wert;
    /// '' = nichts. AFocus = Beschriftung des Pflichtfelds für den Fokus, '' ohne.</summary>
    class function Problem(const ARules: IAtlasNewIssueRules; const AInput: TAtlasNewIssueInput;
      const AInvalidField: string; out AFocus: string): string; static;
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

{ TAtlasNewIssueCheck }

class function TAtlasNewIssueCheck.Problem(const ARules: IAtlasNewIssueRules; const AInput: TAtlasNewIssueInput;
  const AInvalidField: string; out AFocus: string): string;
var
  mMissing: TArray<string>;
begin
  AFocus := '';
  Result := '';
  mMissing := nil;
  if AInput.HasForm and AInput.Form.Unsupported then
  begin
    Exit(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueUnsupported));
  end;
  if AInput.HasForm then
  begin
    mMissing := ARules.Missing(AInput.Form, AInput.Answers);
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
