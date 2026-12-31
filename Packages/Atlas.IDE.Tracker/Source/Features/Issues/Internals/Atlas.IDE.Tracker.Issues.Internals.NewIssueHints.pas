/// <summary>Hinweise zu einem Fehlerbericht im Dialog „Issue anlegen“: welche es gibt und was ihre Knöpfe
/// tun.</summary>
/// <remarks>
/// Hinweise zu einem Fehlerbericht im Dialog „Issue anlegen“ (#2646), ohne VCL und Open Tools API. Die Prüfungen am
/// Text macht Atlas.Text.IssueDraft.BugCheck; hier steht, was der Tracker dazu weiß:
/// - Hinweise nur bei Fehlern: Typ bzw. Label im Dialog oder Name, Typ und Labels der Vorlage (TAtlasBugDrafts.IsBug).
/// - Version zum Einfügen: die des aktiven Projekts („Kunden Version 1.4.0.0“); die von Atlas nur im Repository von
///   Atlas oder wenn einem Feld der Vorlage {version} zugeordnet ist. Ohne bekannte Version gibt es den Hinweis,
///   aber keinen Knopf.
/// - Formular (#2137): leere Pflichtfelder statt fehlender Abschnitte, denn die Abschnitte gibt das Formular vor. Die
///   Version kommt in das Feld, das nach ihr fragt, sonst in das erste mehrzeilige; anonymisiert wird jedes Textfeld.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.NewIssueHints;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints;

type
  /// <summary>IAtlasNewIssueHintRules über TBugChecks und TAtlasIssueForms.</summary>
  TAtlasNewIssueHintRules = class(TInterfacedObject, IAtlasNewIssueHintRules)
  public
    /// <inheritdoc/>
    function Hints(const AInput: TAtlasNewIssueHintInput): TArray<TAtlasNewIssueHint>;
    /// <inheritdoc/>
    function Fixed(const AInput: TAtlasNewIssueHintInput; AKind: TAtlasNewIssueHintKind): TAtlasNewIssueHintInput;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.IssueDraft,
  Atlas.Text.IssueDraft.BugCheck,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.BugDraft,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub;

const
  /// <summary>Repository von Atlas: Dort gehört die Version von Atlas in den Bericht.</summary>
  cAtlasRepository = 'xKnockOut/Atlas-IDE-Expert';
  cVersionPlaceholder = '{version}';
  cVersionWord = 'version';
  cAtlasVersion = 'Atlas %s';
  /// <summary>Mit dem Wort Version, damit die Prüfung sie erkennt; deutsch und englisch gleich.</summary>
  cProjectVersion = '%s Version %s';
  cHintKinds: array[TBugCheckKind] of TAtlasNewIssueHintKind = (TAtlasNewIssueHintKind.VersionMissing,
    TAtlasNewIssueHintKind.StepsMissing, TAtlasNewIssueHintKind.StepsUnnumbered,
    TAtlasNewIssueHintKind.ExpectedMissing, TAtlasNewIssueHintKind.ActualMissing,
    TAtlasNewIssueHintKind.PrivateData);

/// <summary>Ist einem Feld der Vorlage {version} zugeordnet? Die Vorgabe der Zuordnung nennt „version“, ohne Vorlage
/// mit diesem Feld sagt sie nichts.</summary>
function MapsVersion(const AInput: TAtlasNewIssueHintInput): Boolean;
var
  mMapping: TAtlasIssueFormMapping;
  mField: TAtlasIssueFormField;
begin
  Result := False;
  for mMapping in AInput.Mappings do
  begin
    for mField in AInput.Form.Fields do
    begin
      Result := Result or (ContainsText(mMapping.Value, cVersionPlaceholder) and SameText(mMapping.Id, mField.Id));
    end;
  end;
end;

/// <summary>Gehört die Version von Atlas in den Bericht?</summary>
function WantsAtlasVersion(const AInput: TAtlasNewIssueHintInput): Boolean;
begin
  Result := (SameText(AInput.Target.Provider, TAtlasTrackerTarget.cGitHub) and
    SameText(AInput.Target.Project, cAtlasRepository)) or (AInput.UsesForm and MapsVersion(AInput));
end;

/// <summary>Textfeld (ein- oder mehrzeilig), dessen Text nicht als Codeblock erscheint? Im Codeblock zählt eine Version
/// nicht.</summary>
function IsText(const AField: TAtlasIssueFormField): Boolean;
begin
  Result := (AField.Kind in [TAtlasIssueFormKind.Input, TAtlasIssueFormKind.Textarea]) and (AField.Render = '');
end;

/// <summary>Feld für die Version: das nach ihr fragt und leer ist, sonst das erste mehrzeilige; -1 ohne.</summary>
function VersionField(const AInput: TAtlasNewIssueHintInput): Integer;
var
  mIndex: Integer;
  mField: TAtlasIssueFormField;
begin
  Result := -1;
  for mIndex := High(AInput.Form.Fields) downto 0 do
  begin
    mField := AInput.Form.Fields[mIndex];
    if (mField.Kind = TAtlasIssueFormKind.Textarea) and IsText(mField) then
    begin
      Result := mIndex;
    end;
  end;
  for mIndex := 0 to High(AInput.Form.Fields) do
  begin
    mField := AInput.Form.Fields[mIndex];
    if IsText(mField) and (ContainsText(mField.Id, cVersionWord) or ContainsText(mField.Caption, cVersionWord)) and
      (Trim(AInput.Answers[mIndex].Text) = '') then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Version zum Einfügen; '' wenn keine bekannt ist oder das Formular keinen Platz dafür hat.</summary>
function VersionOf(const AInput: TAtlasNewIssueHintInput): string;
begin
  Result := '';
  if AInput.UsesForm and (VersionField(AInput) < 0) then
  begin
    Exit;
  end;
  if WantsAtlasVersion(AInput) then
  begin
    Result := Format(cAtlasVersion, [AInput.Facts.AtlasVersion]);
  end
  else if (AInput.Facts.ProjectName <> '') and (AInput.Facts.ProjectVersion <> '') then
  begin
    Result := Format(cProjectVersion, [AInput.Facts.ProjectName, AInput.Facts.ProjectVersion]);
  end;
end;

/// <summary>Leere Pflichtfelder der Vorlage als Hinweise.</summary>
function EmptyFields(const AInput: TAtlasNewIssueHintInput): TArray<TAtlasNewIssueHint>;
var
  mMissing: TArray<string>;
  mIndex: Integer;
begin
  mMissing := TAtlasIssueForms.Missing(AInput.Form, AInput.Answers);
  Result := nil;
  SetLength(Result, Length(mMissing));
  for mIndex := 0 to High(mMissing) do
  begin
    Result[mIndex] := TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, mMissing[mIndex]);
  end;
end;

/// <summary>Überschrift in Zeile ALine (ab 1) von AText ohne Auszeichnung: „## Schritte“, „**Schritte:**“ und
/// „Schritte: …“ ergeben „Schritte“.</summary>
function HeadingOf(const AText: string; ALine: Integer): string;
begin
  Result := TTextLines.LineAt(TTextLines.SplitLines(AText), ALine - 1).Trim([' ', #9, '#', '*']);
  Result := Copy(Result, 1, Pos(':', Result + ':') - 1).Trim([' ', '*']);
end;

/// <summary>Hinweis zum Befund AFinding im Text AText.</summary>
function HintOf(const AInput: TAtlasNewIssueHintInput; const AText: string;
  const AFinding: TBugCheckFinding): TAtlasNewIssueHint;
begin
  Result := TAtlasNewIssueHint.Create(cHintKinds[AFinding.Kind], AFinding.Detail);
  case AFinding.Kind of
    TBugCheckKind.MissingVersion:
      Result.Detail := VersionOf(AInput);
    TBugCheckKind.MissingSteps, TBugCheckKind.MissingExpected, TBugCheckKind.MissingActual:
      if AFinding.Line > 0 then
      begin
        Result := TAtlasNewIssueHint.EmptySection(Result.Kind, HeadingOf(AText, AFinding.Line), AFinding.Line);
      end;
  else
    // UnnumberedSteps, PrivateData: Art und Einzelheit genügen.
  end;
end;

/// <summary>Seite des Repositorys, in dem das Issue entsteht; Verweise dorthin sind nicht privat. '' ohne GitHub.
/// </summary>
function PageOf(const AInput: TAtlasNewIssueHintInput): string;
begin
  Result := '';
  if SameText(AInput.Target.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := TAtlasGitHubNewIssue.RepositoryPage(AInput.Target);
  end;
end;

/// <summary>AText anonymisiert mit den Wurzeln, Namen und dem Repository aus AInput.</summary>
function Anonymized(const AInput: TAtlasNewIssueHintInput; const AText: string): string;
begin
  Result := TBugChecks.Anonymized(AText, AInput.Facts.Roots, AInput.Facts.Identity, PageOf(AInput));
end;

/// <summary>Gilt der Befund auch für ein Formular? Dessen Abschnitte prüfen die Pflichtfelder.</summary>
function ForForm(AKind: TBugCheckKind): Boolean;
begin
  Result := AKind in [TBugCheckKind.MissingVersion, TBugCheckKind.PrivateData];
end;

/// <summary>Beschreibung mit der Vorlage des Abschnitts ASection.</summary>
function WithSection(const AInput: TAtlasNewIssueHintInput; ASection: TIssueDraftSection): string;
begin
  Result := TBugChecks.WithSection(AInput.Text, ASection, AInput.Facts.English);
end;

{ TAtlasNewIssueHintRules }

function TAtlasNewIssueHintRules.Hints(const AInput: TAtlasNewIssueHintInput): TArray<TAtlasNewIssueHint>;
var
  mText: string;
  mFinding: TBugCheckFinding;
  mSteps: Boolean;
begin
  Result := nil;
  if AInput.Form.Unsupported or not TAtlasBugDrafts.IsBug(AInput.IssueType, AInput.Form) then
  begin
    Exit;
  end;
  mText := AInput.Text;
  if AInput.UsesForm then
  begin
    mText := TAtlasIssueForms.Body(AInput.Form, AInput.Answers);
    Result := EmptyFields(AInput);
  end;
  mSteps := not AInput.UsesForm;
  for mFinding in TBugChecks.Check(mText, AInput.Facts.Roots, AInput.Facts.Identity, PageOf(AInput)) do
  begin
    mSteps := mSteps and not (mFinding.Kind in [TBugCheckKind.MissingSteps, TBugCheckKind.UnnumberedSteps]);
    if not AInput.UsesForm or ForForm(mFinding.Kind) then
    begin
      Result := Result + [HintOf(AInput, mText, mFinding)];
    end;
  end;
  if mSteps then
  begin
    Result := Result + [TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.StepsNumbered, '')];
  end;
end;

/// <summary>AInput mit geändertem Formular: Version in ihr Feld bzw. alle Textfelder anonymisiert.</summary>
function FixedForm(const AInput: TAtlasNewIssueHintInput; AKind: TAtlasNewIssueHintKind): TAtlasNewIssueHintInput;
var
  mIndex: Integer;
begin
  Result := AInput;
  // Eigene Kopie, damit die Eingabe des Aufrufers bleibt.
  Result.Answers := Copy(AInput.Answers);
  if (AKind = TAtlasNewIssueHintKind.VersionMissing) and (VersionOf(AInput) <> '') then
  begin
    mIndex := VersionField(AInput);
    if Trim(Result.Answers[mIndex].Text) = '' then
    begin
      Result.Answers[mIndex].Text := VersionOf(AInput);
    end
    else
    begin
      Result.Answers[mIndex].Text := TBugChecks.WithVersion(Result.Answers[mIndex].Text, VersionOf(AInput));
    end;
  end;
  if AKind = TAtlasNewIssueHintKind.PrivateData then
  begin
    for mIndex := 0 to High(Result.Answers) do
    begin
      Result.Answers[mIndex].Text := Anonymized(AInput, Result.Answers[mIndex].Text);
    end;
  end;
end;

function TAtlasNewIssueHintRules.Fixed(const AInput: TAtlasNewIssueHintInput;
  AKind: TAtlasNewIssueHintKind): TAtlasNewIssueHintInput;
begin
  if AInput.UsesForm then
  begin
    Exit(FixedForm(AInput, AKind));
  end;
  Result := AInput;
  case AKind of
    TAtlasNewIssueHintKind.VersionMissing:
      if VersionOf(AInput) <> '' then
      begin
        Result.Text := TBugChecks.WithVersion(AInput.Text, VersionOf(AInput));
      end;
    TAtlasNewIssueHintKind.StepsMissing:
      Result.Text := WithSection(AInput, TIssueDraftSection.Steps);
    TAtlasNewIssueHintKind.StepsUnnumbered:
      Result.Text := TBugChecks.WithNumberedSteps(AInput.Text);
    TAtlasNewIssueHintKind.ExpectedMissing:
      Result.Text := WithSection(AInput, TIssueDraftSection.Expected);
    TAtlasNewIssueHintKind.ActualMissing:
      Result.Text := WithSection(AInput, TIssueDraftSection.Actual);
    TAtlasNewIssueHintKind.PrivateData:
      Result.Text := Anonymized(AInput, AInput.Text);
  else
    // FieldEmpty, StepsNumbered: kein Text zum Einsetzen; das Feld füllt der Benutzer.
  end;
end;

end.
