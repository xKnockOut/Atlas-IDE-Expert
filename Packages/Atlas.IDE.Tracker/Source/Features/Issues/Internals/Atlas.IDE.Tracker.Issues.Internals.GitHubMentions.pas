/// <summary>Benachrichtigungen von GitHub mit dem Grund „mention“: Was davon ist zu melden?</summary>
/// <remarks>
/// Erwähnungen aus GitHub (#2461), ohne Netz:
/// - GitHub nennt je Issue einen Grund, und „mention“ bleibt nach der ersten Erwähnung für immer stehen. Der Grund
///   allein sagt also weder, dass die neueste Änderung mich erwähnt, noch, ob mir das Issue zugewiesen ist.
/// - Deshalb liest der Anbieter dazu das Issue: Gehört es zum Umfang (zugewiesen, von mir erstellt), gelten alle
///   Änderungen, sonst nur die, deren Text mich erwähnt.
/// - Bleibt offen, ob etwas zu melden ist (Issue oder Kommentare nicht lesbar, Anmeldename unbekannt), meldet sich das
///   Issue ohne Einzelheit: Der Stand rückt trotzdem vor, eine verschwiegene Erwähnung käme nie mehr.
/// - Ein neues Issue kann mich in der Beschreibung erwähnen. Eine nachträglich eingefügte Erwähnung ist nicht zu
///   erkennen, weil GitHub den alten Text nicht nennt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubMentions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse;

type
  /// <summary>Auswahl der Änderungen einer Benachrichtigung wegen Erwähnung.</summary>
  TAtlasGitHubMentions = class
  public
    /// <summary>Ist das Issue nötig, um über AThread zu entscheiden?</summary>
    class function NeedsIssue(const AThread: TAtlasGitHubThread): Boolean; static;
    /// <summary>Die zu meldenden Änderungen aus AChanges und der Beschreibung im Issue AIssueJson ('' = nicht
    /// lesbar, dann zählen nur Erwähnungen). ACommentsRead: Enthält AChanges die neuen Kommentare? Ohne Fund eine
    /// allgemeine Änderung, wenn das Issue zum Umfang gehört oder eine Erwähnung verborgen sein kann.</summary>
    class function Select(const AIssueJson: string; const AThread: TAtlasGitHubThread; const APoll: TAtlasTrackerPoll;
      const AChanges: TArray<TAtlasTrackerChange>; ACommentsRead: Boolean): TArray<TAtlasTrackerChange>; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson,
  Atlas.IDE.Tracker.Issues.Internals.UserMentions;

const
  cReason = 'mention';

/// <summary>Ist AMe unter den Zuständigen des Issues AIssue?</summary>
function IsAssignee(AIssue: TJSONObject; const AMe: string): Boolean;
var
  mList, mItem: TJSONValue;
begin
  Result := False;
  mList := TJsonRead.Value(AIssue, 'assignees');
  if mList is TJSONArray then
  begin
    for mItem in TJSONArray(mList) do
    begin
      Result := Result or SameText(TAtlasGitHubJson.LoginOf(mItem), AMe);
    end;
  end;
end;

/// <summary>Gehört das Issue AIssue (nil = unbekannt) auch ohne Erwähnung zum Umfang?</summary>
function InScope(AIssue: TJSONObject; const APoll: TAtlasTrackerPoll): Boolean;
begin
  Result := TAtlasTrackerNotifyPart.Starred in APoll.Scope;
  if not Result and (AIssue <> nil) and (APoll.Me <> '') then
  begin
    Result := ((TAtlasTrackerNotifyPart.Created in APoll.Scope) and
      SameText(TAtlasGitHubJson.LoginOf(TJsonRead.Value(AIssue, 'user')), APoll.Me)) or
      ((TAtlasTrackerNotifyPart.Assigned in APoll.Scope) and IsAssignee(AIssue, APoll.Me));
  end;
end;

/// <summary>Erwähnung in der Beschreibung des Issues AIssue, wenn es nach APoll.Since entstand.</summary>
function BodyMention(AIssue: TJSONObject; const AThread: TAtlasGitHubThread; const APoll: TAtlasTrackerPoll;
  out AChange: TAtlasTrackerChange): Boolean;
var
  mBody: string;
  mUser: TAtlasTrackerUser;
begin
  mBody := TJsonRead.Text(AIssue, 'body');
  mUser := TAtlasGitHubParse.UserOf(TJsonRead.Value(AIssue, 'user'), AThread.Server);
  AChange := TAtlasGitHubParse.ChangeOf(AThread, TAtlasTrackerChangeKind.Description, mUser.Login,
    TJsonRead.IsoTime(AIssue, 'created_at', True));
  AChange.AuthorAvatar := mUser.Avatar;
  AChange.Text := TAtlasGitHubJson.Shorten(mBody, TAtlasTrackerChange.cMaxText);
  AChange.Mention := True;
  Result := (AChange.Time > APoll.Since) and TAtlasUserMentions.Has(mBody, APoll.MentionLogin);
end;

{ TAtlasGitHubMentions }

class function TAtlasGitHubMentions.NeedsIssue(const AThread: TAtlasGitHubThread): Boolean;
begin
  Result := SameText(AThread.Reason, cReason);
end;

class function TAtlasGitHubMentions.Select(const AIssueJson: string; const AThread: TAtlasGitHubThread;
  const APoll: TAtlasTrackerPoll; const AChanges: TArray<TAtlasTrackerChange>;
  ACommentsRead: Boolean): TArray<TAtlasTrackerChange>;
var
  mValue: TJSONValue;
  mIssue: TJSONObject;
  mAll, mUnsure: Boolean;
  mChange: TAtlasTrackerChange;
begin
  Result := nil;
  mValue := TJSONObject.ParseJSONValue(AIssueJson);
  try
    mIssue := nil;
    if mValue is TJSONObject then
    begin
      mIssue := TJSONObject(mValue);
    end;
    if (mIssue <> nil) and BodyMention(mIssue, AThread, APoll, mChange) then
    begin
      Result := [mChange];
    end;
    mAll := InScope(mIssue, APoll);
    for mChange in AChanges do
    begin
      if mAll or mChange.Mention then
      begin
        Result := Result + [mChange];
      end;
    end;
    mUnsure := (mIssue = nil) or APoll.LacksLogin or
      (not ACommentsRead and (TAtlasTrackerNotifyPart.Mentioned in APoll.Scope));
    if (mAll or mUnsure) and (Length(Result) = 0) then
    begin
      Result := [TAtlasGitHubParse.ChangeOf(AThread, TAtlasTrackerChangeKind.Other, '', AThread.Updated)];
    end;
  finally
    mValue.Free;
  end;
end;

end.
