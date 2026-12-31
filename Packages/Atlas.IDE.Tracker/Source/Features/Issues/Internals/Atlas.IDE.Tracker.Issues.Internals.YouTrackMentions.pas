/// <summary>Erwähnungen des angemeldeten Benutzers in allen Issues von YouTrack: Adresse und Antwort.</summary>
/// <remarks>
/// Erwähnungen aus YouTrack (#2461):
/// - GET &lt;url&gt;/api/activities mit categories (neue und bearbeitete Kommentare, Beschreibungen, neue Issues),
///   issueQuery „mentions: &lt;Anmeldename&gt;“ und start: gleich wie viele Issues es gibt, meist eine Anfrage je
///   Abstand.
/// - Älteste zuerst, seitenweise bis zu einer Obergrenze: Reicht sie nicht, macht die nächste Abfrage dort weiter, wo
///   diese aufhörte. start ist der eigene Stand der Erwähnungen (TAtlasTrackerPoll.MentionSince).
/// - Der Anmeldename statt „me“: Einen deutschen Server lässt „me“ die Abfrage ablehnen (400), „mentions“ versteht
///   er.
/// - issueQuery grenzt nur die Issues ein. Ob die Aktivität selbst mich erwähnt, entscheidet
///   Atlas.IDE.Tracker.Issues.Internals.UserMentions am Text; bei bearbeiteten Texten nur, wenn die Erwähnung neu ist.
/// - „added“ und „removed“ sind bei Kommentaren eine Liste, bei bearbeiteten Texten der ganze Text.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Was die Abfrage der Erwähnungen Seite für Seite gelesen hat, älteste zuerst.</summary>
  TAtlasYouTrackMentionPages = record
    /// <summary>Gefundene Erwähnungen.</summary>
    Changes: TArray<TAtlasTrackerChange>;
    /// <summary>Gelesene Aktivitäten, auch ohne Erwähnung.</summary>
    Count: Integer;
    /// <summary>Zeit der jüngsten gelesenen Aktivität (UTC); 0 ohne.</summary>
    Latest: TDateTime;
    /// <summary>War die letzte Seite voll? Dann gibt es wohl weitere.</summary>
    More: Boolean;
    /// <summary>Antwort AJson der nächsten Seite vom Server AServer (TAtlasTrackerTarget.Server) anfügen; False, wenn
    /// sie keine Liste ist.</summary>
    function Add(const AJson, AServer: string; const APoll: TAtlasTrackerPoll): Boolean;
    /// <summary>Stand der Erwähnungen in APoll so weit heben, wie gelesen wurde. ACut: vor dem Ende aufgehört.
    /// </summary>
    procedure Finish(var APoll: TAtlasTrackerPoll; ACut: Boolean);
  end;

  /// <summary>Adresse, Antwort und Zusammenführen der Erwähnungen.</summary>
  TAtlasYouTrackMentions = class
  public const
    /// <summary>Aktivitäten je Seite.</summary>
    cPageSize = 200;
    /// <summary>Höchstens so viele Aktivitäten je Abfrage; der Rest kommt mit der nächsten.</summary>
    cMaxActivities = 1000;
  public
    /// <summary>Adresse der Aktivitäten seit APoll.MentionSince in Issues, die den Benutzer erwähnen, älteste zuerst,
    /// ohne die ersten ASkip; '' ohne Server, ohne Anmeldename oder ohne Erwähnungen im Umfang.</summary>
    class function Url(const ATarget: TAtlasTrackerTarget; const APoll: TAtlasTrackerPoll; ASkip: Integer): string;
      static;
    /// <summary>AChanges und dahinter die Erwähnungen AMentions, die darin noch fehlen.</summary>
    class function Merge(const AChanges, AMentions: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.Math,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.UserMentions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople;

const
  cComments = 'CommentsCategory';
  cCommentText = 'CommentTextCategory';
  cDescription = 'DescriptionCategory';
  cCreated = 'IssueCreatedCategory';
  cFields = 'timestamp,author(' + TAtlasYouTrackApi.cUserFields + '),category(id),added(text,created),removed(id),' +
    'target(idReadable,summary,description,created,issue(idReadable,summary))';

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

/// <summary>Die Aktivität AObject vom Server AServer als Erwähnung; False, wenn sie keine ist.</summary>
function MentionOf(AObject: TJSONObject; const AServer: string; const APoll: TAtlasTrackerPoll;
  out AChange: TAtlasTrackerChange): Boolean;
var
  mTarget, mIssue: TJSONObject;
  mAuthor: TAtlasTrackerUser;
begin
  mTarget := TJsonRead.Obj(AObject, 'target');
  // Kommentare hängen am Issue, sonst ist das Ziel das Issue selbst.
  mIssue := TJsonRead.Obj(mTarget, 'issue');
  if mIssue = nil then
  begin
    mIssue := mTarget;
  end;
  mAuthor := TAtlasYouTrackPeople.UserOf(TJsonRead.Obj(AObject, 'author'), AServer);
  AChange := TAtlasTrackerChange.Create(Trim(TJsonRead.Text(mIssue, 'idReadable')), TAtlasTrackerChangeKind.Other,
    mAuthor.Login, TAtlasYouTrackJson.TimeOf(AObject, 'timestamp'));
  AChange.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(mIssue, 'summary'), TAtlasTrackerIssue.cMaxTitle);
  AChange.AuthorName := mAuthor.Name;
  AChange.AuthorAvatar := mAuthor.Avatar;
  Result := (AChange.Time > APoll.MentionSince) and TAtlasYouTrackJson.ValidKey(AChange.Key) and
    ReadMention(AObject, mTarget, TJsonRead.Text(TJsonRead.Obj(AObject, 'category'), 'id'), APoll.MentionLogin,
      AChange);
end;

{ TAtlasYouTrackMentionPages }

function TAtlasYouTrackMentionPages.Add(const AJson, AServer: string; const APoll: TAtlasTrackerPoll): Boolean;
var
  mValue, mItem: TJSONValue;
  mChange: TAtlasTrackerChange;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    Inc(Count, TJSONArray(mValue).Count);
    More := TJSONArray(mValue).Count >= TAtlasYouTrackMentions.cPageSize;
    for mItem in TJSONArray(mValue) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      Latest := Max(Latest, TAtlasYouTrackJson.TimeOf(TJSONObject(mItem), 'timestamp'));
      if MentionOf(TJSONObject(mItem), AServer, APoll, mChange) then
      begin
        Changes := Changes + [mChange];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

procedure TAtlasYouTrackMentionPages.Finish(var APoll: TAtlasTrackerPoll; ACut: Boolean);
var
  mLast: Int64;
  mChange: TAtlasTrackerChange;
  mKept: TArray<TAtlasTrackerChange>;
begin
  APoll.MentionLatest := Max(APoll.MentionSince, Latest);
  if not ACut then
  begin
    Exit;
  end;
  APoll.MentionCut := Count;
  // Zur letzten Millisekunde kann noch etwas folgen: Sie kommt mit der nächsten Abfrage ganz, außer der Stand käme
  // so nicht voran.
  mLast := TAtlasYouTrackJson.MsOf(Latest);
  if mLast - 1 <= TAtlasYouTrackJson.MsOf(APoll.MentionSince) then
  begin
    Exit;
  end;
  APoll.MentionLatest := IncMilliSecond(Latest, -1);
  mKept := nil;
  for mChange in Changes do
  begin
    if TAtlasYouTrackJson.MsOf(mChange.Time) < mLast then
    begin
      mKept := mKept + [mChange];
    end;
  end;
  Changes := mKept;
end;

{ TAtlasYouTrackMentions }

class function TAtlasYouTrackMentions.Url(const ATarget: TAtlasTrackerTarget; const APoll: TAtlasTrackerPoll;
  ASkip: Integer): string;
begin
  Result := '';
  if (ATarget.Server <> '') and (APoll.MentionLogin <> '') then
  begin
    Result := ATarget.Url + '/api/activities?categories=' + string.Join(',', [cComments, cCommentText, cDescription,
      cCreated]) + '&issueQuery=' + TTextUris.PercentEncode('mentions: ' +
      TAtlasYouTrackApi.UserValue(APoll.MentionLogin, '')) + '&start=' +
      IntToStr(TAtlasYouTrackJson.MsOf(APoll.MentionSince) + 1) + '&reverse=false&$skip=' + IntToStr(ASkip) +
      '&$top=' + IntToStr(cPageSize) + '&fields=' + TTextUris.PercentEncode(cFields);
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
      mFound := mFound or mKnown.SameMention(mMention);
    end;
    if not mFound then
    begin
      Result := Result + [mMention];
    end;
  end;
end;

end.
