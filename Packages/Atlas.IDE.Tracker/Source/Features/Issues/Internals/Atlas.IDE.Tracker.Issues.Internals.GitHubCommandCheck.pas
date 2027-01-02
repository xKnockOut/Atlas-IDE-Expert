/// <summary>Prüft einen Befehl für GitHub-Issues gegen die Werte des Repositorys (#3804).</summary>
/// <remarks>
/// GitHub prüft Werte beim Schreiben nicht: Ein unbekanntes Label legt es neu
/// an, unbekannte Zuständige übergeht es. Deshalb liest Atlas vorher die Labels,
/// Zuständigen bzw. offenen Meilensteine, die der Befehl nennt, und lehnt
/// Tippfehler ab. Dieselben Listen sind die Vorschläge zum Wort an der
/// Einfügemarke. Gelesen wird nur, was der Befehl braucht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText;

type
  /// <summary>Werte des Repositorys je Art; Unknown bleibt leer.</summary>
  TAtlasGitHubCommandValues = array[TAtlasGitHubCommandKind] of TArray<string>;

  /// <summary>Prüfung von Befehlen für GitHub.</summary>
  TAtlasGitHubCommandCheck = class
  public const
    /// <summary>Steht für den angemeldeten Benutzer.</summary>
    cMe = '@me';
    /// <summary>Höchstens so viele Vorschläge.</summary>
    cMaxSuggestions = 50;
  public
    /// <summary>Welche Listen die Prüfung von ACommand mit Einfügemarke ACaret (ab 0) braucht.</summary>
    class function Needs(const ACommand: TAtlasGitHubCommand; ACaret: Integer): TAtlasGitHubCommandKinds; static;
    /// <summary>Prüft AText mit Einfügemarke ACaret gegen AValues, ohne Netz.</summary>
    class function Evaluate(const AText: string; ACaret: Integer; const AValues: TAtlasGitHubCommandValues):
      TAtlasCommandCheck; static;
    /// <summary>Siehe IAtlasTrackerBulkCommands.CheckCommand.</summary>
    class function Check(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Diagnostics,
  Atlas.Text.Fuzzy,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReads,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi;

const
  /// <summary>Anführungszeichen um Werte mit Leerzeichen.</summary>
  cQuote = '"';
  /// <summary>Meldung zu einem unbekannten Wert je Art.</summary>
  cUnknownValue: array[TAtlasGitHubCommandKind] of TAtlasBulkMessageId = (TAtlasBulkMessageId.UnknownWord,
    TAtlasBulkMessageId.UnknownLabel, TAtlasBulkMessageId.UnknownAssignee, TAtlasBulkMessageId.UnknownMilestone);
  /// <summary>Wirkung je Art, hinzufügen und entfernen.</summary>
  cEffects: array[TAtlasGitHubCommandKind, Boolean] of TAtlasBulkMessageId = (
    (TAtlasBulkMessageId.UnknownWord, TAtlasBulkMessageId.UnknownWord),
    (TAtlasBulkMessageId.AddLabel, TAtlasBulkMessageId.RemoveLabel),
    (TAtlasBulkMessageId.AddAssignee, TAtlasBulkMessageId.RemoveAssignee),
    (TAtlasBulkMessageId.SetMilestone, TAtlasBulkMessageId.RemoveMilestone));

/// <summary>Steht APart für den angemeldeten Benutzer?</summary>
function IsMe(const APart: TAtlasGitHubCommandPart): Boolean;
begin
  Result := (APart.Kind = TAtlasGitHubCommandKind.Assignee) and SameText(APart.Value, TAtlasGitHubCommandCheck.cMe);
end;

/// <summary>Kommt AText in AValues vor, ohne Groß/Klein?</summary>
function Contains(const AValues: TArray<string>; const AText: string): Boolean;
var
  mValue: string;
begin
  Result := False;
  for mValue in AValues do
  begin
    Result := Result or AnsiSameText(mValue, AText);
  end;
end;

/// <summary>Nennt APart einen Wert, den es nicht gibt?</summary>
function IsUnknown(const APart: TAtlasGitHubCommandPart; const AValues: TAtlasGitHubCommandValues): Boolean;
begin
  Result := (APart.Value <> '') and not IsMe(APart) and not Contains(AValues[APart.Kind], APart.Value);
end;

/// <summary>Lässt sich der Wert von APart entfernen, auch wenn die Liste ihn nicht nennt? Sie nennt nur, was sich
/// setzen lässt: keinen geschlossenen Meilenstein und niemanden, der nicht mehr mitarbeitet. Labels dagegen sind
/// vollständig gelistet.</summary>
function CanRemoveUnlisted(const APart: TAtlasGitHubCommandPart): Boolean;
begin
  Result := APart.Remove and (APart.Kind <> TAtlasGitHubCommandKind.LabelName);
end;

/// <summary>Was APart an jedem Issue ändert.</summary>
function EffectOf(const APart: TAtlasGitHubCommandPart): string;
begin
  if APart.Value = '' then
  begin
    Result := TAtlasBulkMessages.Text(TAtlasBulkMessageId.ClearMilestone);
  end
  else
  begin
    Result := TAtlasBulkMessages.Fmt(cEffects[APart.Kind, APart.Remove], [APart.Value]);
  end;
end;

/// <summary>Nimmt AOption für die Stelle APlace in AAnswer auf, so wie der Befehl sie braucht.</summary>
procedure Offer(var AAnswer: TAtlasQueryAnswer; const AOption: string; const APlace: TAtlasQueryRange);
var
  mSuggestion: TAtlasQuerySuggestion;
  mQuoted: string;
begin
  if Length(AAnswer.Suggestions) = TAtlasGitHubCommandCheck.cMaxSuggestions then
  begin
    Exit;
  end;
  mQuoted := TAtlasGitHubCommandText.Quoted(AOption);
  mSuggestion := TAtlasQuerySuggestion.Create(AOption, '', APlace);
  if mQuoted <> AOption then
  begin
    mSuggestion := TAtlasQuerySuggestion.Create(Copy(mQuoted, 2, Length(mQuoted) - 2), '', APlace);
    mSuggestion.Prefix := cQuote;
    mSuggestion.Suffix := cQuote;
  end;
  AAnswer.Suggestions := AAnswer.Suggestions + [mSuggestion];
end;

/// <summary>Qualifizierer, die mit ATyped beginnen, für die Stelle APlace.</summary>
procedure OfferKeys(var AAnswer: TAtlasQueryAnswer; const ATyped: string; const APlace: TAtlasQueryRange);
var
  mKind: TAtlasGitHubCommandKind;
begin
  for mKind := Succ(TAtlasGitHubCommandKind.Unknown) to High(TAtlasGitHubCommandKind) do
  begin
    if (ATyped = '') or StartsText(ATyped, cAtlasGitHubCommandKeys[mKind]) then
    begin
      Offer(AAnswer, cAtlasGitHubCommandKeys[mKind], APlace);
    end;
  end;
end;

/// <summary>Werte AValues, die ATyped enthalten, für den Teil APart: zuerst die, die damit beginnen. Was schon ganz
/// da steht, entfällt.</summary>
procedure OfferValues(var AAnswer: TAtlasQueryAnswer; const ATyped: string; const APart: TAtlasGitHubCommandPart;
  const AValues: TArray<string>);
var
  mValue: string;
  mAtStart: Boolean;
begin
  for mAtStart := True downto False do
  begin
    for mValue in AValues do
    begin
      if ((ATyped = '') or ContainsText(mValue, ATyped)) and (StartsText(ATyped, mValue) = mAtStart) and
        not AnsiSameText(mValue, APart.Value) then
      begin
        Offer(AAnswer, mValue, APart.ValuePlace);
      end;
    end;
  end;
end;

/// <summary>Vorschläge zum Wort an der Einfügemarke von AAnswer.</summary>
procedure Suggest(const ACommand: TAtlasGitHubCommand; const AValues: TAtlasGitHubCommandValues;
  var AAnswer: TAtlasQueryAnswer);
var
  mPart: TAtlasGitHubCommandPart;
  mValues: TArray<string>;
  mTyped: string;
  mIndex: Integer;
begin
  mIndex := ACommand.PartIndexAt(AAnswer.Caret);
  if mIndex < 0 then
  begin
    OfferKeys(AAnswer, '', TAtlasQueryRange.Create(AAnswer.Caret, 0));
    Exit;
  end;
  mPart := ACommand.Parts[mIndex];
  if AAnswer.Caret < mPart.ValuePlace.Start then
  begin
    Exit;
  end;
  mTyped := TAtlasGitHubCommandText.Unquoted(Copy(AAnswer.Text, mPart.ValuePlace.Start + 1,
    AAnswer.Caret - mPart.ValuePlace.Start));
  if mPart.Kind = TAtlasGitHubCommandKind.Unknown then
  begin
    OfferKeys(AAnswer, mTyped, mPart.ValuePlace);
    Exit;
  end;
  mValues := AValues[mPart.Kind];
  if mPart.Kind = TAtlasGitHubCommandKind.Assignee then
  begin
    mValues := TArray<string>.Create(TAtlasGitHubCommandCheck.cMe) + mValues;
  end;
  OfferValues(AAnswer, mTyped, mPart, mValues);
end;

/// <summary>Der Befehl von ACheck gilt nicht: Meldung AProblem, Fehlerstelle APlace.</summary>
procedure Refuse(var ACheck: TAtlasCommandCheck; const AProblem: string; const APlace: TAtlasQueryRange);
begin
  ACheck.Problem := AProblem;
  ACheck.Answer.Errors := TArray<TAtlasQueryRange>.Create(APlace);
end;

/// <summary>Der Befehl von ACheck ist noch nicht zu Ende getippt.</summary>
procedure RefuseIncomplete(var ACheck: TAtlasCommandCheck);
begin
  ACheck.Problem := TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete);
end;

/// <summary>Trägt den Fehler der Schreibweise von ACommand in ACheck ein; ATyping: Die Einfügemarke steht darin,
/// und es gibt Vorschläge.</summary>
procedure RefuseSyntax(const ACommand: TAtlasGitHubCommand; ATyping: Boolean; var ACheck: TAtlasCommandCheck);
var
  mWord: string;
begin
  mWord := Copy(ACheck.Answer.Text, ACommand.ProblemPlace.Start + 1, ACommand.ProblemPlace.Length);
  case ACommand.Problem of
    TAtlasGitHubCommandProblem.Empty:
      ACheck.Problem := '';
    TAtlasGitHubCommandProblem.SecondMilestone:
      Refuse(ACheck, TAtlasBulkMessages.Text(TAtlasBulkMessageId.SecondMilestone), ACommand.ProblemPlace);
    TAtlasGitHubCommandProblem.Contradiction:
      Refuse(ACheck, TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.Contradiction,
        [TAtlasGitHubCommand.Read(mWord).Parts[0].Value]), ACommand.ProblemPlace);
  else
    RefuseIncomplete(ACheck);
    if (ACommand.Problem = TAtlasGitHubCommandProblem.UnknownWord) and not ATyping then
    begin
      Refuse(ACheck, TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.UnknownWord, [mWord]), ACommand.ProblemPlace);
    end;
  end;
end;

/// <summary>Trägt den unbekannten Wert von APart in ACheck ein, mit dem ähnlichsten bekannten.</summary>
procedure RefuseValue(const APart: TAtlasGitHubCommandPart; const AValues: TArray<string>;
  var ACheck: TAtlasCommandCheck);
var
  mMeant, mProblem: string;
begin
  mProblem := TAtlasBulkMessages.Fmt(cUnknownValue[APart.Kind], [APart.Value]);
  mMeant := TTextFuzzy.Closest(APart.Value, AValues);
  if mMeant <> '' then
  begin
    mProblem := mProblem + ' ' + TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.DidYouMean, [mMeant]);
  end;
  Refuse(ACheck, mProblem, APart.ValuePlace);
end;

/// <summary>Liest die Listen ANeeds nach AValues; die erste gescheiterte beendet das Lesen.</summary>
function ReadValues(const ACall: TAtlasTrackerCall; ANeeds: TAtlasGitHubCommandKinds;
  out AValues: TAtlasGitHubCommandValues): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mMilestones: TArray<TAtlasGitHubMilestone>;
  mTitles: TArray<string>;
  mIndex: Integer;
begin
  AValues := Default(TAtlasGitHubCommandValues);
  mWatch := TStopwatch.StartNew;
  Result := TAtlasTrackerWriteResult.Ok;
  if TAtlasGitHubCommandKind.LabelName in ANeeds then
  begin
    Result := TAtlasGitHubReads.Labels(ACall, AValues[TAtlasGitHubCommandKind.LabelName]);
  end;
  if Result.Succeeded and (TAtlasGitHubCommandKind.Assignee in ANeeds) then
  begin
    Result := TAtlasGitHubReads.Assignees(TAtlasGitHubReads.InTime(ACall, mWatch),
      AValues[TAtlasGitHubCommandKind.Assignee]);
  end;
  if Result.Succeeded and (TAtlasGitHubCommandKind.Milestone in ANeeds) then
  begin
    Result := TAtlasGitHubReads.Milestones(TAtlasGitHubReads.InTime(ACall, mWatch), mMilestones);
    SetLength(mTitles, Length(mMilestones));
    for mIndex := 0 to High(mTitles) do
    begin
      mTitles[mIndex] := mMilestones[mIndex].Title;
    end;
    AValues[TAtlasGitHubCommandKind.Milestone] := mTitles;
  end;
end;

/// <summary>Ist AKeys nicht leer, und sind alles Kennungen von GitHub?</summary>
function AllKeysValid(const AKeys: TArray<string>): Boolean;
var
  mKey: string;
begin
  Result := Length(AKeys) > 0;
  for mKey in AKeys do
  begin
    Result := Result and (TAtlasGitHubApi.NumberOfKey(mKey) > 0);
  end;
end;

{ TAtlasGitHubCommandCheck }

class function TAtlasGitHubCommandCheck.Needs(const ACommand: TAtlasGitHubCommand;
  ACaret: Integer): TAtlasGitHubCommandKinds;
var
  mPart: TAtlasGitHubCommandPart;
  mIndex: Integer;
begin
  Result := [];
  for mPart in ACommand.Parts do
  begin
    if (mPart.Value <> '') and not IsMe(mPart) then
    begin
      Include(Result, mPart.Kind);
    end;
  end;
  mIndex := ACommand.PartIndexAt(ACaret);
  if (mIndex >= 0) and (ACaret >= ACommand.Parts[mIndex].ValuePlace.Start) then
  begin
    Include(Result, ACommand.Parts[mIndex].Kind);
  end;
end;

class function TAtlasGitHubCommandCheck.Evaluate(const AText: string; ACaret: Integer;
  const AValues: TAtlasGitHubCommandValues): TAtlasCommandCheck;
var
  mCommand: TAtlasGitHubCommand;
  mPart: TAtlasGitHubCommandPart;
  mTyping, mAtPart: Boolean;
begin
  Result := TAtlasCommandCheck.None(AText, ACaret);
  mCommand := TAtlasGitHubCommand.Read(AText);
  Suggest(mCommand, AValues, Result.Answer);
  mTyping := (Length(Result.Answer.Suggestions) > 0) and (mCommand.PartIndexAt(ACaret) >= 0);
  if mCommand.Problem <> TAtlasGitHubCommandProblem.None then
  begin
    RefuseSyntax(mCommand, mTyping and (ACaret > mCommand.ProblemPlace.Start) and
      (ACaret <= mCommand.ProblemPlace.Finish), Result);
    Exit;
  end;
  for mPart in mCommand.Parts do
  begin
    mAtPart := mTyping and (ACaret > mPart.Place.Start) and (ACaret <= mPart.Place.Finish);
    if not IsUnknown(mPart, AValues) or (not mAtPart and CanRemoveUnlisted(mPart)) then
    begin
      Result.Effects := Result.Effects + [EffectOf(mPart)];
      Continue;
    end;
    Result.Effects := nil;
    if mAtPart then
    begin
      RefuseIncomplete(Result);
    end
    else
    begin
      RefuseValue(mPart, AValues[mPart.Kind], Result);
    end;
    Exit;
  end;
  Result.Valid := True;
end;

class function TAtlasGitHubCommandCheck.Check(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
var
  mValues: TAtlasGitHubCommandValues;
begin
  ACheck := TAtlasCommandCheck.None(ACommand, ACaret);
  AError := TAtlasCiFetchError.NotConfigured;
  Result := (ACall.Transport <> nil) and AllKeysValid(AKeys);
  if Result then
  begin
    AError := ReadValues(ACall, Needs(TAtlasGitHubCommand.Read(ACommand), ACaret), mValues).Error;
    Result := AError = TAtlasCiFetchError.None;
  end;
  if Result then
  begin
    ACheck := Evaluate(ACommand, ACaret, mValues);
  end;
end;

end.
