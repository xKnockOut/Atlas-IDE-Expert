/// <summary>Erwähnungen des angemeldeten Benutzers in allen Issues von YouTrack: Adresse und Antwort.</summary>
/// <remarks>
/// Erwähnungen aus YouTrack (#2461):
/// - GET &lt;url&gt;/api/activities mit categories (neue und bearbeitete Kommentare, Beschreibungen, neue Issues),
///   issueQuery „mentions: &lt;Anmeldename&gt;“ und start: eine Anfrage je Abstand, gleich wie viele Issues es gibt.
/// - Der Anmeldename statt „me“: Einen deutschen Server lässt „me“ die Abfrage ablehnen (400), „mentions“ versteht
///   er.
/// - issueQuery grenzt nur die Issues ein. Ob die Aktivität selbst mich erwähnt, entscheidet
///   Atlas.IDE.Tracker.Issues.UserMentions am Text; bei bearbeiteten Texten nur, wenn die Erwähnung neu ist.
/// - „added“ und „removed“ sind bei Kommentaren eine Liste, bei bearbeiteten Texten der ganze Text.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackMentions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Adresse, Antwort und Zusammenführen der Erwähnungen.</summary>
  TAtlasYouTrackMentions = class
  public const
    /// <summary>Höchstens so viele Aktivitäten je Abfrage, die neuesten.</summary>
    cMaxActivities = 200;
  public
    /// <summary>Adresse der Aktivitäten seit APoll.Since in Issues, die den Benutzer erwähnen; '' ohne Server, ohne
    /// Anmeldename oder ohne Erwähnungen im Umfang.</summary>
    class function Url(const ATarget: TAtlasTrackerTarget; const APoll: TAtlasTrackerPoll): string; static;
    /// <summary>Erwähnungen nach APoll.Since aus der Antwort AJson; False, wenn sie keine Liste ist.</summary>
    class function Parse(const AJson: string; const APoll: TAtlasTrackerPoll;
      out AChanges: TArray<TAtlasTrackerChange>): Boolean; static;
    /// <summary>AChanges und dahinter die Erwähnungen AMentions, die darin noch fehlen.</summary>
    class function Merge(const AChanges, AMentions: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.UserMentions,
  Atlas.IDE.Tracker.Issues.YouTrackApi;

const
  cComments = 'CommentsCategory';
  cCommentText = 'CommentTextCategory';
  cDescription = 'DescriptionCategory';
  cCreated = 'IssueCreatedCategory';
  cFields = 'timestamp,author(login,fullName),category(id),added(text,created),removed(id),' +
    'target(idReadable,summary,description,created,issue(idReadable,summary))';

/// <summary>Objekt AName in AObject; nil ohne.</summary>
function ObjectOf(AObject: TJSONObject; const AName: string): TJSONObject;
begin
  Result := nil;
  if (AObject <> nil) and (AObject.Values[AName] is TJSONObject) then
  begin
    Result := TJSONObject(AObject.Values[AName]);
  end;
end;

/// <summary>Text AText an der Änderung AChange: gekürzt, als Erwähnung.</summary>
procedure SetMention(var AChange: TAtlasTrackerChange; const AText: string);
begin
  AChange.Mention := True;
  AChange.Text := TAtlasYouTrackJson.Shorten(AText, TAtlasTrackerChange.cMaxText);
end;

/// <summary>Text des neuen Kommentars der Aktivität AObject und wann er entstand; '' ohne.</summary>
function NewCommentText(AObject: TJSONObject; out ACreated: TDateTime): string;
var
  mAdded: TJSONValue;
  mComment: TJSONObject;
begin
  Result := '';
  ACreated := 0;
  mAdded := AObject.Values['added'];
  if (mAdded is TJSONArray) and (TJSONArray(mAdded).Count > 0) and (TJSONArray(mAdded).Items[0] is TJSONObject) then
  begin
    mComment := TJSONObject(TJSONArray(mAdded).Items[0]);
    Result := TJsonRead.Text(mComment, 'text');
    ACreated := TAtlasYouTrackJson.TimeOf(mComment, 'created');
  end;
end;

/// <summary>Erwähnt die Aktivität AObject der Art ACategory den Benutzer ALogin? Dann Art, Text und Sprungziel in
/// AChange.</summary>
function ReadMention(AObject, ATarget: TJSONObject; const ACategory, ALogin: string;
  var AChange: TAtlasTrackerChange): Boolean;
var
  mText: string;
  mAnchor: TDateTime;
begin
  mAnchor := 0;
  AChange.Kind := TAtlasTrackerChangeKind.Comment;
  if SameText(ACategory, cComments) then
  begin
    mText := NewCommentText(AObject, mAnchor);
    Result := TAtlasUserMentions.Has(mText, ALogin);
  end
  else if SameText(ACategory, cCommentText) then
  begin
    mText := TJsonRead.Text(AObject, 'added');
    mAnchor := TAtlasYouTrackJson.TimeOf(ATarget, 'created');
    Result := TAtlasUserMentions.Added(TJsonRead.Text(AObject, 'removed'), mText, ALogin);
  end
  else
  begin
    AChange.Kind := TAtlasTrackerChangeKind.Description;
    if SameText(ACategory, cCreated) then
    begin
      mText := TJsonRead.Text(ATarget, 'description');
    end
    else
    begin
      mText := TJsonRead.Text(AObject, 'added');
    end;
    Result := TAtlasUserMentions.Added(TJsonRead.Text(AObject, 'removed'), mText, ALogin);
  end;
  AChange.Anchor := mAnchor;
  if Result and (AChange.Kind = TAtlasTrackerChangeKind.Comment) and (mAnchor = 0) then
  begin
    AChange.Anchor := AChange.Time;
  end;
  SetMention(AChange, mText);
end;

/// <summary>Die Aktivität AObject als Erwähnung; False, wenn sie keine ist.</summary>
function MentionOf(AObject: TJSONObject; const APoll: TAtlasTrackerPoll; out AChange: TAtlasTrackerChange): Boolean;
var
  mTarget, mIssue: TJSONObject;
begin
  mTarget := ObjectOf(AObject, 'target');
  // Kommentare hängen am Issue, sonst ist das Ziel das Issue selbst.
  mIssue := ObjectOf(mTarget, 'issue');
  if mIssue = nil then
  begin
    mIssue := mTarget;
  end;
  AChange := TAtlasTrackerChange.Create(Trim(TJsonRead.Text(mIssue, 'idReadable')), TAtlasTrackerChangeKind.Other, '',
    TAtlasYouTrackJson.TimeOf(AObject, 'timestamp'));
  AChange.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(mIssue, 'summary'), TAtlasTrackerIssue.cMaxTitle);
  TAtlasYouTrackJson.ReadAuthor(AObject, AChange.Author, AChange.AuthorName);
  Result := (AChange.Time > APoll.Since) and TAtlasYouTrackJson.ValidKey(AChange.Key) and
    ReadMention(AObject, mTarget, TJsonRead.Text(ObjectOf(AObject, 'category'), 'id'), APoll.MentionLogin, AChange);
end;

{ TAtlasYouTrackMentions }

class function TAtlasYouTrackMentions.Url(const ATarget: TAtlasTrackerTarget; const APoll: TAtlasTrackerPoll): string;
begin
  Result := '';
  if (ATarget.Server <> '') and (APoll.MentionLogin <> '') then
  begin
    Result := ATarget.Url + '/api/activities?categories=' + string.Join(',', [cComments, cCommentText, cDescription,
      cCreated]) + '&issueQuery=' + TTextUris.PercentEncode('mentions: ' +
      TAtlasYouTrackApi.UserValue(APoll.MentionLogin, '')) + '&start=' +
      IntToStr(TAtlasYouTrackJson.MsOf(APoll.Since) + 1) + '&reverse=true&$top=' + IntToStr(cMaxActivities) +
      '&fields=' + TTextUris.PercentEncode(cFields);
  end;
end;

class function TAtlasYouTrackMentions.Parse(const AJson: string; const APoll: TAtlasTrackerPoll;
  out AChanges: TArray<TAtlasTrackerChange>): Boolean;
var
  mValue, mItem: TJSONValue;
  mChange: TAtlasTrackerChange;
begin
  AChanges := nil;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mValue) do
    begin
      if (mItem is TJSONObject) and MentionOf(TJSONObject(mItem), APoll, mChange) then
      begin
        AChanges := AChanges + [mChange];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasYouTrackMentions.Merge(const AChanges, AMentions: TArray<TAtlasTrackerChange>):
  TArray<TAtlasTrackerChange>;
var
  mMention, mKnown: TAtlasTrackerChange;
  mFound: Boolean;
begin
  Result := Copy(AChanges);
  for mMention in AMentions do
  begin
    mFound := False;
    for mKnown in AChanges do
    begin
      mFound := mFound or (mKnown.Mention and (mKnown.Kind = mMention.Kind) and SameText(mKnown.Key, mMention.Key)
        and SameDateTime(mKnown.Anchor, mMention.Anchor));
    end;
    if not mFound then
    begin
      Result := Result + [mMention];
    end;
  end;
end;

end.
