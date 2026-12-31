/// <summary>Wendet einen Befehl auf ein GitHub-Issue an (#3804).</summary>
/// <remarks>
/// milestone: braucht die Nummer aus der Liste der offenen Meilensteine, @me den
/// Login aus /user; beides liest Atlas zuerst. Dann liest GET …/issues/&lt;n&gt;
/// den Stand, und ein PATCH schreibt nur, was sich ändert; ändert sich nichts,
/// bleibt es beim Lesen. Der PATCH ersetzt die ganze Liste der Labels bzw.
/// Zuständigen: Zwischen Lesen und Schreiben liegt deshalb keine Anfrage, sonst
/// ginge eher verloren, was jemand anders gerade ergänzt.
/// Fehlt das Recht dazu, übergeht GitHub Labels, Zuständige und Meilenstein
/// still und antwortet trotzdem mit 200. Deshalb vergleicht Atlas die Antwort
/// mit dem Gewollten. Ob es ein Label gibt, prüft vorher
/// Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck: Hier legte GitHub es neu an.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandRun;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Befehl an einem GitHub-Issue.</summary>
  TAtlasGitHubCommandRun = class
  public
    /// <summary>Siehe IAtlasTrackerBulkCommands.RunCommand.</summary>
    class function Run(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReads,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi;

type
  /// <summary>Was ein Befehl an einem Issue ändern kann.</summary>
  TIssueValues = record
    /// <summary>Namen der Labels.</summary>
    Labels: TArray<string>;
    /// <summary>Anmeldenamen der Zuständigen.</summary>
    Assignees: TArray<string>;
    /// <summary>Meilenstein; Nummer 0 = keiner.</summary>
    Milestone: TAtlasGitHubMilestone;
  end;

/// <summary>Liest AValues aus AJson; False, wenn das nicht das Issue ANumber ist: Ein fremdes Objekt sähe sonst wie ein
/// Issue ohne Labels aus.</summary>
function ReadValues(const AJson: string; ANumber: Integer; out AValues: TIssueValues): Boolean;
var
  mRoot, mMilestone: TJSONObject;
begin
  AValues.Milestone := TAtlasGitHubMilestone.Create(0, '');
  Result := TAtlasGitHubParse.ParseAssignment(AJson, AValues.Labels, AValues.Assignees);
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    Result := Result and (TJsonRead.Int(mRoot, 'number') = ANumber);
    mMilestone := TJsonRead.Obj(mRoot, 'milestone');
    if mMilestone <> nil then
    begin
      AValues.Milestone := TAtlasGitHubMilestone.Create(TJsonRead.Int(mMilestone, 'number'),
        TJsonRead.Text(mMilestone, 'title'));
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Stelle von AName in ANames, ohne Groß/Klein; -1 ohne.</summary>
function IndexOfName(const ANames: TArray<string>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(ANames) downto 0 do
  begin
    if AnsiSameText(ANames[mIndex], AName) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>ANames mit AName bzw. (ARemove) ohne; unverändert, wenn es schon so ist.</summary>
function ChangedNames(const ANames: TArray<string>; const AName: string; ARemove: Boolean): TArray<string>;
var
  mIndex: Integer;
begin
  Result := Copy(ANames);
  mIndex := IndexOfName(ANames, AName);
  if ARemove and (mIndex >= 0) then
  begin
    Delete(Result, mIndex, 1);
  end
  else if not ARemove and (mIndex < 0) then
  begin
    Result := Result + [AName];
  end;
end;

/// <summary>Trägt den Teil APart in AValues ein; AMilestone ist der, den der Befehl setzt.</summary>
procedure ApplyPart(const APart: TAtlasGitHubCommandPart; const AMilestone: TAtlasGitHubMilestone;
  var AValues: TIssueValues);
begin
  case APart.Kind of
    TAtlasGitHubCommandKind.LabelName:
      AValues.Labels := ChangedNames(AValues.Labels, APart.Value, APart.Remove);
    TAtlasGitHubCommandKind.Assignee:
      AValues.Assignees := ChangedNames(AValues.Assignees, APart.Value, APart.Remove);
  else
    if not APart.Remove then
    begin
      AValues.Milestone := AMilestone;
    end
    else if (APart.Value = '') or AnsiSameText(APart.Value, AValues.Milestone.Title) then
    begin
      AValues.Milestone := TAtlasGitHubMilestone.Create(0, '');
    end;
  end;
end;

/// <summary>ABefore, nachdem alle Teile AParts eingetragen sind: zuerst, was wegfällt, damit „-milestone:“ einen im
/// selben Befehl gesetzten Meilenstein AMilestone nicht wieder entfernt.</summary>
function Applied(const ABefore: TIssueValues; const AParts: TArray<TAtlasGitHubCommandPart>;
  const AMilestone: TAtlasGitHubMilestone): TIssueValues;
var
  mPart: TAtlasGitHubCommandPart;
  mRemove: Boolean;
begin
  Result := ABefore;
  for mRemove := True downto False do
  begin
    for mPart in AParts do
    begin
      if mPart.Remove = mRemove then
      begin
        ApplyPart(mPart, AMilestone, Result);
      end;
    end;
  end;
end;

/// <summary>Rumpf des PATCH mit den Feldern, in denen AWanted von ABefore abweicht; '' ohne Abweichung.</summary>
function PatchBody(const ABefore, AWanted: TIssueValues): string;
var
  mObject: TJSONObject;
begin
  Result := '';
  mObject := TJSONObject.Create;
  try
    if string.Join(#10, ABefore.Labels) <> string.Join(#10, AWanted.Labels) then
    begin
      mObject.AddPair('labels', TJsonBuild.Strings(AWanted.Labels));
    end;
    if string.Join(#10, ABefore.Assignees) <> string.Join(#10, AWanted.Assignees) then
    begin
      mObject.AddPair('assignees', TJsonBuild.Strings(AWanted.Assignees));
    end;
    if (ABefore.Milestone.Number <> AWanted.Milestone.Number) and (AWanted.Milestone.Number = 0) then
    begin
      mObject.AddPair('milestone', TJSONNull.Create);
    end
    else if ABefore.Milestone.Number <> AWanted.Milestone.Number then
    begin
      mObject.AddPair('milestone', TJSONNumber.Create(AWanted.Milestone.Number));
    end;
    if mObject.Count > 0 then
    begin
      Result := mObject.ToJSON;
    end;
  finally
    mObject.Free;
  end;
end;

/// <summary>Zeigt AAfter alles, was die Teile AParts verlangen? AWanted nennt den Meilenstein. Was inzwischen
/// jemand anders geändert hat, zählt nicht.</summary>
function IsApplied(const AParts: TArray<TAtlasGitHubCommandPart>; const AWanted, AAfter: TIssueValues): Boolean;
var
  mPart: TAtlasGitHubCommandPart;
begin
  Result := True;
  for mPart in AParts do
  begin
    case mPart.Kind of
      TAtlasGitHubCommandKind.LabelName:
        Result := Result and ((IndexOfName(AAfter.Labels, mPart.Value) < 0) = mPart.Remove);
      TAtlasGitHubCommandKind.Assignee:
        Result := Result and ((IndexOfName(AAfter.Assignees, mPart.Value) < 0) = mPart.Remove);
    else
      Result := Result and (AAfter.Milestone.Number = AWanted.Milestone.Number);
    end;
  end;
end;

/// <summary>Abgelehnt mit der Meldung AMessage.</summary>
function Refused(const AMessage: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, AMessage);
end;

/// <summary>Ersetzt @me in AParts durch den eigenen Login. Invalid, wenn er einem anderen Teil widerspricht: Das fällt
/// erst hier auf.</summary>
function ReplaceMe(const ACall: TAtlasTrackerCall; var AParts: TArray<TAtlasGitHubCommandPart>):
  TAtlasTrackerWriteResult;
var
  mPart: TAtlasGitHubCommandPart;
  mMe: string;
  mIndex: Integer;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  mMe := '';
  for mIndex := 0 to High(AParts) do
  begin
    if (AParts[mIndex].Kind <> TAtlasGitHubCommandKind.Assignee) or
      not SameText(AParts[mIndex].Value, TAtlasGitHubCommandCheck.cMe) or not Result.Succeeded then
    begin
      Continue;
    end;
    if mMe = '' then
    begin
      Result := TAtlasGitHubReads.Me(ACall, mMe);
    end;
    AParts[mIndex].Value := mMe;
    for mPart in AParts do
    begin
      if mPart.Contradicts(AParts[mIndex]) then
      begin
        Result := Refused(TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.Contradiction, [mPart.Value]));
      end;
    end;
  end;
end;

/// <summary>Liest den offenen Meilenstein, den AParts setzt, nach AMilestone; setzen sie keinen, wird nichts
/// gelesen. Invalid, wenn es ihn nicht gibt.</summary>
function ReadMilestone(const ACall: TAtlasTrackerCall; const AParts: TArray<TAtlasGitHubCommandPart>;
  out AMilestone: TAtlasGitHubMilestone): TAtlasTrackerWriteResult;
var
  mMilestones: TArray<TAtlasGitHubMilestone>;
  mMilestone: TAtlasGitHubMilestone;
  mPart: TAtlasGitHubCommandPart;
  mTitle: string;
begin
  AMilestone := TAtlasGitHubMilestone.Create(0, '');
  mTitle := '';
  for mPart in AParts do
  begin
    if (mPart.Kind = TAtlasGitHubCommandKind.Milestone) and not mPart.Remove then
    begin
      mTitle := mPart.Value;
    end;
  end;
  Result := TAtlasTrackerWriteResult.Ok;
  if mTitle = '' then
  begin
    Exit;
  end;
  Result := TAtlasGitHubReads.Milestones(ACall, mMilestones);
  for mMilestone in mMilestones do
  begin
    if AnsiSameText(mMilestone.Title, mTitle) then
    begin
      AMilestone := mMilestone;
    end;
  end;
  if Result.Succeeded and (AMilestone.Number = 0) then
  begin
    Result := Refused(TAtlasBulkMessages.Fmt(TAtlasBulkMessageId.UnknownMilestone, [mTitle]));
  end;
end;

/// <summary>Liest den Stand des Issues AKey nach AValues.</summary>
function ReadIssue(const ACall: TAtlasTrackerCall; const AKey: string; out AValues: TIssueValues):
  TAtlasTrackerWriteResult;
var
  mText: string;
  mStatus: Integer;
begin
  Result := TAtlasGitHubReads.Text(ACall, TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey), mText, mStatus);
  if Result.Succeeded and not ReadValues(mText, TAtlasGitHubApi.NumberOfKey(AKey), AValues) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, '');
  end;
end;

/// <summary>Vergleicht die Antwort AResponse auf das Schreiben mit AWanted und trägt in AItem ein, was GitHub nicht
/// oder nur zum Teil übernommen hat.</summary>
procedure CheckAnswer(const AResponse: TAtlasCiResponse; const AParts: TArray<TAtlasGitHubCommandPart>;
  const ABefore, AWanted: TIssueValues; var AItem: TAtlasBulkItem);
var
  mAfter: TIssueValues;
begin
  if not ReadValues(AResponse.Text, TAtlasGitHubApi.NumberOfKey(AItem.Key), mAfter) then
  begin
    AItem.Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, AResponse.Status, '');
    AItem.Outcome := TAtlasBulkOutcome.Unclear;
  end
  else if not IsApplied(AParts, AWanted, mAfter) and (PatchBody(ABefore, mAfter) = '') then
  begin
    AItem.Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, AResponse.Status,
      TAtlasBulkMessages.Text(TAtlasBulkMessageId.NotApplied));
    AItem.Outcome := TAtlasBulkOutcome.Rejected;
  end
  else if not IsApplied(AParts, AWanted, mAfter) then
  begin
    AItem.Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, AResponse.Status,
      TAtlasBulkMessages.Text(TAtlasBulkMessageId.PartlyApplied));
    AItem.Outcome := TAtlasBulkOutcome.Unclear;
  end;
end;

/// <summary>Schreibt den Unterschied zwischen ABefore und AWanted an das Issue AKey und prüft die Antwort.</summary>
function SendChange(const ACall: TAtlasTrackerCall; const AKey: string; const AParts: TArray<TAtlasGitHubCommandPart>;
  const ABefore, AWanted: TIssueValues): TAtlasBulkItem;
var
  mSend: IAtlasCiSend;
  mResponse: TAtlasCiResponse;
  mBody: string;
  mSent: Boolean;
begin
  Result := TAtlasBulkItem.Unsent(AKey, TAtlasTrackerWriteResult.Ok);
  mBody := PatchBody(ABefore, AWanted);
  if mBody = '' then
  begin
    Exit;
  end;
  if not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasBulkItem.Unsent(AKey, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '')));
  end;
  if ACall.TimeoutMs <= 0 then
  begin
    // Ohne Zeit für die Antwort nicht mehr schreiben: Sonst wäre offen, ob die Änderung ankam.
    Exit(TAtlasBulkItem.Unsent(AKey, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '')));
  end;
  mSent := mSend.Send('PATCH', TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey), mBody, ACall.TimeoutMs, mResponse);
  Result := TAtlasBulkItem.Sent(AKey, TAtlasGitHubApi.WriteResult(mSent, mResponse));
  if Result.Outcome = TAtlasBulkOutcome.Changed then
  begin
    CheckAnswer(mResponse, AParts, ABefore, AWanted, Result);
  end;
end;

{ TAtlasGitHubCommandRun }

class function TAtlasGitHubCommandRun.Run(const ACall: TAtlasTrackerCall; const AKey,
  ACommand: string): TAtlasBulkItem;
var
  mWatch: TStopwatch;
  mCommand: TAtlasGitHubCommand;
  mMilestone: TAtlasGitHubMilestone;
  mBefore: TIssueValues;
  mRead: TAtlasTrackerWriteResult;
begin
  mWatch := TStopwatch.StartNew;
  mCommand := TAtlasGitHubCommand.Read(ACommand);
  if (TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey) = '') or (ACall.Transport = nil) then
  begin
    mRead := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  end
  else if mCommand.Problem <> TAtlasGitHubCommandProblem.None then
  begin
    mRead := Refused(TAtlasBulkMessages.Text(TAtlasBulkMessageId.Incomplete));
  end
  else
  begin
    mRead := ReplaceMe(ACall, mCommand.Parts);
  end;
  if mRead.Succeeded then
  begin
    mRead := ReadMilestone(TAtlasGitHubReads.InTime(ACall, mWatch), mCommand.Parts, mMilestone);
  end;
  if mRead.Succeeded then
  begin
    mRead := ReadIssue(TAtlasGitHubReads.InTime(ACall, mWatch), AKey, mBefore);
  end;
  Result := TAtlasBulkItem.Unsent(AKey, mRead);
  if mRead.Succeeded then
  begin
    Result := SendChange(TAtlasGitHubReads.InTime(ACall, mWatch), AKey, mCommand.Parts, mBefore,
      Applied(mBefore, mCommand.Parts, mMilestone));
  end;
end;

end.
