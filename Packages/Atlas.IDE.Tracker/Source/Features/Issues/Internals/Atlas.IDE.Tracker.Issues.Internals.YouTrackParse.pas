/// <summary>Antworten der YouTrack-REST-API lesen (#765, #1264, #1266, #1267, #1271, #1278, #1279), ohne Netz und
/// daher testbar.</summary>
/// <remarks>
/// Issues, Einzelheiten der Vorschau, Werte der Klapplisten, Zeiterfassung, Linktypen, Benutzer und Aktivitäten.
/// Personen mit Bild liest YouTrackPeople (#2455), Stimmen und Reaktionen YouTrackReactions (#2457), die Entwicklung
/// eines Issues YouTrackDevelopment. Den Ablauf der Abfragen hat der Anbieter (Providers.YouTrack). AServer ist
/// überall TAtlasTrackerTarget.Server; ohne ihn fehlen nur Bilder.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackParse;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  TAtlasYouTrackParse = class
  public
    /// <summary>Ein Eintrag von /api/issues mit den Feldern aus TAtlasYouTrackApi.cFields; False ohne
    /// Kennung.</summary>
    class function IssueOf(AItem: TJSONObject; const AServer: string; out AIssue: TAtlasTrackerIssue): Boolean;
      static;
    /// <summary>Antwort von /api/issues; False bei ungültigem JSON.</summary>
    class function ParseIssues(const AJson, AServer: string; AMax: Integer;
      out AIssues: TArray<TAtlasTrackerIssue>): Boolean; static;
    /// <summary>Antwort von /api/issues/&lt;Kennung&gt; ohne Angaben zum eigenen Benutzer; False bei ungültigem JSON
    /// bzw. ohne Kennung.</summary>
    class function ParseDetails(const AJson: string; const ATarget: TAtlasTrackerTarget; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails): Boolean; overload; static;
    /// <summary>Wie ohne AMe, dazu eigenes Issue und eigene Reaktionen des Benutzers AMe (Anmeldename; '' unbekannt).
    /// </summary>
    class function ParseDetails(const AJson, AMe: string; const ATarget: TAtlasTrackerTarget; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails): Boolean; overload; static;
    /// <summary>Werte aus /api/admin/projects (AProject = Kürzel; '' = alle Projekte) bzw. ohne Projekt aus
    /// /api/admin/customFieldSettings/customFields; False bei ungültigem JSON.</summary>
    class function ParseFieldValues(const AJson, AProject: string; AKind: TAtlasTrackerValueKind; const AField: string;
      out AValues: TArray<string>): Boolean; static;
    /// <summary>Felder des Projekts AProject aus /api/admin/projects (#2123): AField '' = Namen aller Felder,
    /// sonst die nicht archivierten Werte von AField. False bei ungültigem JSON.</summary>
    class function ParseProjectFields(const AJson, AProject, AField: string; out AValues: TArray<string>): Boolean;
      static;
    /// <summary>Anmeldenamen aus /api/users; False bei ungültigem JSON.</summary>
    class function ParseUsers(const AJson: string; out AValues: TArray<string>): Boolean; static;
    /// <summary>Antwort von /api/users mit login und fullName, ohne gesperrte (#1278); False bei ungültigem JSON.
    /// </summary>
    class function ParseUserList(const AJson, AServer: string; out AUsers: TArray<TAtlasTrackerUser>): Boolean;
      static;
    /// <summary>{"enabled": …, "workItemTypes": [{"name": …}]} bzw. eine Liste [{"name": …}] (AList).</summary>
    class function ParseTimeSettings(const AJson: string; AList: Boolean;
      out ASettings: TAtlasTrackerTimeSettings): Boolean; static;
    /// <summary>"description" ungekürzt ('' bei null); False bei ungültigem JSON bzw. ohne "idReadable".</summary>
    class function ParseDescription(const AJson: string; out AText: string): Boolean; static;
    /// <summary>Linktyp aus /api/issueLinkTypes, mit dem ein Link am Issue im Pfad die Art AKind ergibt: AId
    /// samt Richtung ("80-1s", "81-2t"). Typen mit bekanntem Namen gehen vor. False ohne passenden Typ.</summary>
    class function ParseLinkType(const AJson: string; AKind: TAtlasTrackerLinkKind; out AId: string): Boolean;
      static;
    /// <summary>Beschriftungen, mit denen eine Abfrage Links der Art AKind findet: übersetzt, dann englisch, ohne
    /// Doppelte; leer ohne passenden Typ.</summary>
    class function ParseLinkPhrases(const AJson: string; AKind: TAtlasTrackerLinkKind): TArray<string>; static;
    /// <summary>Projekt-ID aus /api/issues/&lt;Kennung&gt;?fields=project(id); False ohne.</summary>
    class function ParseProjectId(const AJson: string; out AId: string): Boolean; static;
    /// <summary>Kennung des angelegten Issues aus der Antwort von POST /api/issues; '' ohne.</summary>
    class function ParseCreatedKey(const AJson: string): string; static;
    /// <summary>Antwort der geänderten Issues: Kennung, Titel und Zeit, nur nach ASince. False bei ungültigem JSON.
    /// </summary>
    class function ParseChangedIssues(const AJson: string; ASince: TDateTime;
      out AIssues: TArray<TAtlasTrackerChange>): Boolean; static;
    /// <summary>Antwort von /activities als Änderungen an AIssue (Kennung und Titel): Kommentare (erwähnen sie
    /// APoll.Me?), Zuständig (an APoll.Me?) und Zustand nach APoll.Since; andere Felder entfallen. False bei
    /// ungültigem JSON.</summary>
    class function ParseActivities(const AJson, AServer: string; const AIssue: TAtlasTrackerChange;
      const APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.StrUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Internals.Links,
  Atlas.IDE.Tracker.Issues.Internals.StarJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility,
  Atlas.IDE.Tracker.Issues.Internals.UserMentions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackReactions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackTags,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackTextFields,
  Atlas.Text.Json;

/// <summary>Setzt ASlot auf AText, wenn er noch leer ist (der erste Wert gilt).</summary>
procedure SetFirst(var ASlot: string; const AText: string);
begin
  if ASlot = '' then
  begin
    ASlot := AText;
  end;
end;

/// <summary>Ruft AProc für jedes Objekt in customFields mit Namen und nicht leerem Wert auf.</summary>
procedure ForEachField(AFields: TJSONValue; const AProc: TProc<string, string>);
var
  mField: TJSONValue;
  mText: string;
begin
  if not (AFields is TJSONArray) then
  begin
    Exit;
  end;
  for mField in TJSONArray(AFields) do
  begin
    if mField is TJSONObject then
    begin
      mText := TAtlasYouTrackJson.ValueText(TJSONObject(mField).Values['value']);
      if mText <> '' then
      begin
        AProc(Trim(TJsonRead.Text(TJSONObject(mField), 'name')), mText);
      end;
    end;
  end;
end;

/// <summary>Anmeldenamen aus dem ersten gefüllten Zuständig-Feld in AFields; '' ohne.</summary>
function AssigneeLoginOf(AFields: TJSONValue): string;
var
  mField: TJSONValue;
begin
  Result := '';
  if not (AFields is TJSONArray) then
  begin
    Exit;
  end;
  for mField in TJSONArray(AFields) do
  begin
    if (mField is TJSONObject) and
      TAtlasYouTrackPeople.IsAssigneeField(TJsonRead.TrimmedText(TJSONObject(mField), 'name')) then
    begin
      SetFirst(Result, TAtlasYouTrackJson.LoginText(TJSONObject(mField).Values['value']));
    end;
  end;
end;

/// <summary>Ein Feld der Liste: Zustand, Priorität, Sprint, Zuständig (dieselben Namen wie in der Vorschau, #1264).
/// </summary>
procedure TakeIssueField(var AIssue: TAtlasTrackerIssue; const AName, AText: string);
begin
  if TAtlasYouTrackJson.IsOneOf(AName, ['State', 'Status', 'Zustand']) then
  begin
    SetFirst(AIssue.State, AText);
  end
  else if TAtlasYouTrackJson.IsOneOf(AName, ['Priority', 'Priorität']) then
  begin
    SetFirst(AIssue.Priority, AText);
  end
  else if TAtlasYouTrackJson.IsOneOf(AName, ['Sprint', 'Sprints', 'Board']) then
  begin
    SetFirst(AIssue.Sprint, AText);
  end
  else if TAtlasYouTrackPeople.IsAssigneeField(AName) then
  begin
    SetFirst(AIssue.Assignee, AText);
  end;
end;

/// <summary>Anmeldename des Verfassers aus reporter(login); '' ohne.</summary>
function ReporterOf(AIssue: TJSONObject): string;
begin
  Result := '';
  if AIssue.Values['reporter'] is TJSONObject then
  begin
    Result := TAtlasYouTrackJson.Shorten(TJsonRead.Text(TJSONObject(AIssue.Values['reporter']), 'login'),
      TAtlasTrackerTextLimits.cName);
  end;
end;

/// <summary>Stern des Benutzers aus „watchers(hasStar)“ (#2435); fehlt die Angabe, ist er unbekannt.</summary>
function StarOf(AIssue: TJSONObject): TAtlasTrackerStar;
begin
  Result := TAtlasTrackerStar.Unknown;
  if AIssue.Values['watchers'] is TJSONObject then
  begin
    Result := TAtlasStarJson.Read(TJSONObject(AIssue.Values['watchers']), 'hasStar');
  end;
end;

{ TAtlasYouTrackParse }

/// <summary>Ein Eintrag von /api/issues mit den Feldern aus TAtlasYouTrackApi.cFields; False ohne Kennung.</summary>
class function TAtlasYouTrackParse.IssueOf(AItem: TJSONObject; const AServer: string;
  out AIssue: TAtlasTrackerIssue): Boolean;
var
  mIssue: TAtlasTrackerIssue;
begin
  mIssue := TAtlasTrackerIssue.Empty;
  mIssue.Key := Trim(TJsonRead.Text(AItem, 'idReadable'));
  mIssue.Number := Max(0, TJsonRead.Int(AItem, 'numberInProject'));
  mIssue.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(AItem, 'summary'), TAtlasTrackerIssue.cMaxTitle);
  mIssue.Updated := TAtlasYouTrackJson.TimeOf(AItem, 'updated');
  mIssue.Tags := TAtlasYouTrackTags.OfIssue(AItem);
  mIssue.Created := TAtlasYouTrackJson.TimeOf(AItem, 'created');
  // Offene Issues liefern resolved = null.
  mIssue.Resolved := TAtlasYouTrackJson.TimeOf(AItem, 'resolved') > 0;
  mIssue.Votes := TAtlasYouTrackReactions.VotesOf(AItem, '').Count;
  mIssue.Author := ReporterOf(AItem);
  mIssue.Star := StarOf(AItem);
  ForEachField(AItem.Values['customFields'],
    procedure(AName, AText: string)
    begin
      TakeIssueField(mIssue, AName, AText);
    end);
  mIssue.AssigneeLogin := AssigneeLoginOf(AItem.Values['customFields']);
  mIssue.AssigneeUser := TAtlasYouTrackPeople.AssigneeOf(AItem, AServer);
  AIssue := mIssue;
  Result := AIssue.Key <> '';
  if not Result then
  begin
    AIssue := TAtlasTrackerIssue.Empty;
  end;
end;

class function TAtlasYouTrackParse.ParseIssues(const AJson, AServer: string; AMax: Integer;
  out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
var
  mValue, mItem: TJSONValue;
  mIssue: TAtlasTrackerIssue;
begin
  AIssues := nil;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mItem in TJSONArray(mValue) do
    begin
      if Length(AIssues) >= AMax then
      begin
        Break;
      end;
      if (mItem is TJSONObject) and IssueOf(TJSONObject(mItem), AServer, mIssue) then
      begin
        AIssues := AIssues + [mIssue];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Art eines Links (#1279) aus dem Linktyp: englische und lokalisierte Namen und Beschriftungen.</summary>
function TypeKind(AType: TJSONObject; const ADirection: string): TAtlasTrackerLinkKind;
var
  mAggregation: Boolean;
begin
  mAggregation := TJsonRead.Flag(AType, 'aggregation');
  Result := TAtlasTrackerLinks.YouTrackKind(TJsonRead.Text(AType, 'name'), TJsonRead.Text(AType, 'sourceToTarget'),
    TJsonRead.Text(AType, 'targetToSource'), ADirection, mAggregation);
  if Result = TAtlasTrackerLinkKind.Other then
  begin
    Result := TAtlasTrackerLinks.YouTrackKind(TJsonRead.Text(AType, 'localizedName'),
      TJsonRead.Text(AType, 'localizedSourceToTarget'), TJsonRead.Text(AType, 'localizedTargetToSource'), ADirection, mAggregation);
  end;
end;

/// <summary>Zustand eines verknüpften Issues aus customFields (State, Status, Zustand); '' ohne.</summary>
function StateOf(AIssue: TJSONObject): string;
var
  mFields, mField: TJSONValue;
begin
  Result := '';
  mFields := AIssue.Values['customFields'];
  if not (mFields is TJSONArray) then
  begin
    Exit;
  end;
  for mField in TJSONArray(mFields) do
  begin
    if (mField is TJSONObject) and TAtlasYouTrackJson.IsOneOf(TJsonRead.Text(TJSONObject(mField), 'name'),
      ['State', 'Status', 'Zustand']) then
    begin
      Result := TAtlasYouTrackJson.ValueText(TJSONObject(mField).Values['value']);
      if Result <> '' then
      begin
        Exit;
      end;
    end;
  end;
end;

const
  /// <summary>Felder, die in der Vorschau als Sprint bzw. Meilenstein gelten.</summary>
  cMilestoneFields: array[0..5] of string = ('Sprint', 'Sprints', 'Board', 'Fix versions', 'Fix version',
    'Meilenstein');

/// <summary>Ein Feld der Vorschau: Zustand, Priorität, Typ, Zuständig, Sprint bzw. Meilenstein.</summary>
procedure TakeDetailField(var ADetails: TAtlasTrackerDetails; const AName, AText: string);
begin
  if TAtlasYouTrackJson.IsOneOf(AName, ['State', 'Status', 'Zustand']) then
  begin
    SetFirst(ADetails.State, AText);
  end
  else if TAtlasYouTrackJson.IsOneOf(AName, ['Priority', 'Priorität']) then
  begin
    SetFirst(ADetails.Priority, AText);
  end
  else if TAtlasYouTrackJson.IsOneOf(AName, ['Type', 'Typ']) then
  begin
    SetFirst(ADetails.Kind, AText);
  end
  else if TAtlasYouTrackPeople.IsAssigneeField(AName) then
  begin
    SetFirst(ADetails.Assignee, AText);
  end
  else if TAtlasYouTrackJson.IsOneOf(AName, cMilestoneFields) then
  begin
    SetFirst(ADetails.Sprint, AText);
  end;
end;

/// <summary>Namen der Schlagwörter ("tags").</summary>
function TagsOf(ATags: TJSONValue): TArray<string>;
var
  mTag: TJSONValue;
  mText: string;
begin
  Result := nil;
  if not (ATags is TJSONArray) then
  begin
    Exit;
  end;
  for mTag in TJSONArray(ATags) do
  begin
    if mTag is TJSONObject then
    begin
      mText := TAtlasYouTrackJson.Shorten(TJsonRead.Text(TJSONObject(mTag), 'name'), TAtlasTrackerTextLimits.cName);
      if mText <> '' then
      begin
        Result := Result + [mText];
      end;
    end;
  end;
end;

/// <summary>Größe in Byte; -1 ohne.</summary>
function AttachmentSizeOf(AObject: TJSONObject): Int64;
var
  mSize: TJSONValue;
begin
  Result := -1;
  mSize := AObject.Values['size'];
  if not (mSize is TJSONNumber) or not TryStrToInt64(TJSONNumber(mSize).Value, Result) or (Result < 0) then
  begin
    Result := -1;
  end;
end;

/// <summary>Ein Anhang; False ohne Namen oder Adresse. Die signierte Adresse ist relativ zum Server
/// ("/youtrack/api/files/…?sign=…").</summary>
function AttachmentOf(AObject: TJSONObject; const AServer: string; out AAttachment: TAtlasTrackerAttachment): Boolean;
var
  mUrl: string;
begin
  AAttachment := Default(TAtlasTrackerAttachment);
  AAttachment.Name := TAtlasYouTrackJson.Shorten(TJsonRead.Text(AObject, 'name'), TAtlasTrackerTextLimits.cTitle);
  AAttachment.MimeType := TJsonRead.Text(AObject, 'mimeType');
  AAttachment.Size := AttachmentSizeOf(AObject);
  mUrl := TJsonRead.Text(AObject, 'url');
  if StartsStr('/', mUrl) and (AServer <> '') then
  begin
    mUrl := AServer + mUrl;
  end;
  AAttachment.Url := mUrl;
  AAttachment.External := not SameText(TAtlasTrackerTarget.Create('', mUrl, '', '').Server, AServer);
  Result := (AAttachment.Name <> '') and (mUrl <> '');
end;

/// <summary>Anhänge ohne entfernte, höchstens cMaxAttachments.</summary>
function AttachmentsOf(AItems: TJSONValue; const AServer: string): TArray<TAtlasTrackerAttachment>;
var
  mItem: TJSONValue;
  mAttachment: TAtlasTrackerAttachment;
begin
  Result := nil;
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if Length(Result) >= TAtlasTrackerDetails.cMaxAttachments then
    begin
      Break;
    end;
    if (mItem is TJSONObject) and not TJsonRead.Flag(TJSONObject(mItem), 'removed') and
      AttachmentOf(TJSONObject(mItem), AServer, mAttachment) then
    begin
      Result := Result + [mAttachment];
    end;
  end;
end;

/// <summary>Beschriftung eines Linktyps in der Richtung, in der Sprache der Oberfläche, sonst die englische, sonst
/// sein Name.</summary>
function RelationOf(AType: TJSONObject; const ADirection: string): string;
begin
  if ADirection = 'INWARD' then
  begin
    Result := TAtlasYouTrackJson.FirstText(AType, 'localizedTargetToSource', 'targetToSource');
  end
  else
  begin
    Result := TAtlasYouTrackJson.FirstText(AType, 'localizedSourceToTarget', 'sourceToTarget');
  end;
  if Result = '' then
  begin
    Result := TAtlasYouTrackJson.FirstText(AType, 'localizedName', 'name');
  end;
end;

/// <summary>Ein verknüpftes Issue einer Linkgruppe. Zustand (#1279): resolved ist null, solange das Issue offen
/// ist; fehlt das Feld, bleibt er unbekannt. Gleicher Tracker: öffnet im Fenster.</summary>
function LinkOf(AIssue: TJSONObject; const ARelation: string; AKind: TAtlasTrackerLinkKind): TAtlasTrackerLink;
begin
  Result := Default(TAtlasTrackerLink);
  Result.Key := Trim(TJsonRead.Text(AIssue, 'idReadable'));
  Result.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(AIssue, 'summary'), TAtlasTrackerTextLimits.cTitle);
  Result.Relation := TAtlasYouTrackJson.Shorten(ARelation, TAtlasTrackerTextLimits.cName);
  Result.Kind := AKind;
  Result.StateKnown := AIssue.Values['resolved'] <> nil;
  Result.Resolved := AIssue.Values['resolved'] is TJSONNumber;
  Result.State := StateOf(AIssue);
  Result.Local := TAtlasYouTrackJson.ValidKey(Result.Key);
end;

/// <summary>Die Issues einer Linkgruppe ({"direction", "linkType", "issues"}) an ALinks, bis cMaxLinks.</summary>
procedure AddLinkGroup(AGroup: TJSONObject; var ALinks: TArray<TAtlasTrackerLink>);
var
  mIssue: TJSONValue;
  mDirection, mRelation: string;
  mKind: TAtlasTrackerLinkKind;
  mLink: TAtlasTrackerLink;
begin
  if not (AGroup.Values['issues'] is TJSONArray) then
  begin
    Exit;
  end;
  mDirection := UpperCase(TJsonRead.Text(AGroup, 'direction'));
  mRelation := '';
  mKind := TAtlasTrackerLinkKind.Other;
  if AGroup.Values['linkType'] is TJSONObject then
  begin
    mRelation := RelationOf(TJSONObject(AGroup.Values['linkType']), mDirection);
    mKind := TypeKind(TJSONObject(AGroup.Values['linkType']), mDirection);
  end;
  for mIssue in TJSONArray(AGroup.Values['issues']) do
  begin
    if (mIssue is TJSONObject) and (Length(ALinks) < TAtlasTrackerDetails.cMaxLinks) then
    begin
      mLink := LinkOf(TJSONObject(mIssue), mRelation, mKind);
      if mLink.Key <> '' then
      begin
        ALinks := ALinks + [mLink];
      end;
    end;
  end;
end;

function LinksOf(AGroups: TJSONValue): TArray<TAtlasTrackerLink>;
var
  mGroup: TJSONValue;
begin
  Result := nil;
  if not (AGroups is TJSONArray) then
  begin
    Exit;
  end;
  for mGroup in TJSONArray(AGroups) do
  begin
    if mGroup is TJSONObject then
    begin
      AddLinkGroup(TJSONObject(mGroup), Result);
    end;
  end;
end;

/// <summary>Kommentar bei AServer mit Urheber und Reaktionen; eigene die von AMe.</summary>
function CommentOf(AObject: TJSONObject; const AServer, AMe: string): TAtlasTrackerComment;
begin
  Result := Default(TAtlasTrackerComment);
  Result.Id := TJsonRead.TrimmedText(AObject, 'id');
  Result.Text := TAtlasYouTrackJson.Limited(TJsonRead.Text(AObject, 'text'));
  Result.Created := TAtlasYouTrackJson.TimeOf(AObject, 'created');
  Result.Visibility := TAtlasYouTrackVisibilityJson.Read(AObject);
  if AObject.Values['author'] is TJSONObject then
  begin
    Result.Author := TAtlasYouTrackJson.Shorten(TAtlasYouTrackJson.ValueText(AObject.Values['author']),
      TAtlasTrackerTextLimits.cPerson);
  end;
  Result.User := TAtlasYouTrackPeople.UserOf(TJsonRead.Obj(AObject, 'author'), AServer);
  Result.Reactions := TAtlasYouTrackReactions.ReactionsOf(AObject, AMe);
end;

/// <summary>Kommentare ohne gelöschte, nur die neuesten cMaxComments; AServer und AMe wie CommentOf.</summary>
function CommentsOf(AItems: TJSONValue; const AServer, AMe: string): TArray<TAtlasTrackerComment>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if (mItem is TJSONObject) and not TJsonRead.Flag(TJSONObject(mItem), 'deleted') then
    begin
      Result := Result + [CommentOf(TJSONObject(mItem), AServer, AMe)];
    end;
  end;
  if Length(Result) > TAtlasTrackerDetails.cMaxComments then
  begin
    Result := Copy(Result, Length(Result) - TAtlasTrackerDetails.cMaxComments, TAtlasTrackerDetails.cMaxComments);
  end;
end;

/// <summary>Einzelheiten aus dem Objekt eines Issues mit Kennung bei AServer für den Benutzer AMe.</summary>
function DetailsOf(ARoot: TJSONObject; const AServer, AMe: string; AComments: Boolean): TAtlasTrackerDetails;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := Trim(TJsonRead.Text(ARoot, 'idReadable'));
  mDetails.Number := Max(0, TJsonRead.Int(ARoot, 'numberInProject'));
  mDetails.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(ARoot, 'summary'), TAtlasTrackerTextLimits.cDetailsTitle);
  mDetails.Description := TAtlasYouTrackJson.Limited(TJsonRead.Text(ARoot, 'description'));
  mDetails.Created := TAtlasYouTrackJson.TimeOf(ARoot, 'created');
  mDetails.Updated := TAtlasYouTrackJson.TimeOf(ARoot, 'updated');
  mDetails.Author := ReporterOf(ARoot);
  mDetails.Star := StarOf(ARoot);
  ForEachField(ARoot.Values['customFields'],
    procedure(AName, AText: string)
    begin
      TakeDetailField(mDetails, AName, AText);
    end);
  mDetails.AssigneeUser := TAtlasYouTrackPeople.AssigneeOf(ARoot, AServer);
  mDetails.Votes := TAtlasYouTrackReactions.VotesOf(ARoot, AMe);
  mDetails.Labels := TagsOf(ARoot.Values['tags']);
  mDetails.Tags := TAtlasYouTrackTags.OfIssue(ARoot);
  mDetails.TextFields := TAtlasYouTrackTextFields.OfIssue(ARoot, TAtlasTrackerDetails.cMaxText);
  mDetails.Attachments := AttachmentsOf(ARoot.Values['attachments'], AServer);
  mDetails.Links := LinksOf(ARoot.Values['links']);
  mDetails.CommentsLoaded := AComments;
  if AComments then
  begin
    mDetails.Comments := CommentsOf(ARoot.Values['comments'], AServer, AMe);
  end;
  Result := mDetails;
end;

class function TAtlasYouTrackParse.ParseDetails(const AJson: string; const ATarget: TAtlasTrackerTarget;
  AComments: Boolean; out ADetails: TAtlasTrackerDetails): Boolean;
begin
  Result := ParseDetails(AJson, '', ATarget, AComments, ADetails);
end;

class function TAtlasYouTrackParse.ParseDetails(const AJson, AMe: string; const ATarget: TAtlasTrackerTarget;
  AComments: Boolean; out ADetails: TAtlasTrackerDetails): Boolean;
var
  mValue: TJSONValue;
begin
  ADetails := TAtlasTrackerDetails.Empty;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mValue is TJSONObject) and (Trim(TJsonRead.Text(TJSONObject(mValue), 'idReadable')) <> '');
    if Result then
    begin
      ADetails := DetailsOf(TJSONObject(mValue), ATarget.Server, AMe, AComments);
    end;
  finally
    mValue.Free;
  end;
end;

function FieldTypeOf(AField: TJSONObject): string;
var
  mType: TJSONValue;
begin
  Result := '';
  mType := AField.Values['fieldType'];
  if mType is TJSONObject then
  begin
    Result := LowerCase(TJsonRead.Text(TJSONObject(mType), 'id'));
  end;
end;

function KindMatches(const AType: string; AKind: TAtlasTrackerValueKind): Boolean;
begin
  case AKind of
    TAtlasTrackerValueKind.StateFields, TAtlasTrackerValueKind.States:
      Result := AType.StartsWith('state');
    TAtlasTrackerValueKind.UserFields:
      Result := AType.StartsWith('user');
    TAtlasTrackerValueKind.VersionFields:
      Result := AType.StartsWith('version');
  else
    Result := False;
  end;
end;

procedure AddValue(var AValues: TArray<string>; const AText: string);
var
  mItem: string;
begin
  if (Trim(AText) = '') or (Length(AValues) >= TAtlasYouTrackApi.cMaxValues) then
  begin
    Exit;
  end;
  for mItem in AValues do
  begin
    if SameText(mItem, Trim(AText)) then
    begin
      Exit;
    end;
  end;
  AValues := AValues + [Trim(AText)];
end;

/// <summary>Nicht archivierte Werte eines Bundles ({"values": [...]}).</summary>
procedure AddBundleValues(ABundle: TJSONValue; var AValues: TArray<string>);
var
  mItem: TJSONValue;
begin
  if not (ABundle is TJSONObject) or not (TJSONObject(ABundle).Values['values'] is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(TJSONObject(ABundle).Values['values']) do
  begin
    if (mItem is TJSONObject) and not TJsonRead.Flag(TJSONObject(mItem), 'archived') then
    begin
      AddValue(AValues, TJsonRead.Text(TJSONObject(mItem), 'name'));
    end;
  end;
end;

/// <summary>Ein Eintrag von customFields eines Projekts: {"field": {...}, "bundle": {"values": [...]}}.</summary>
procedure AddProjectField(AEntry: TJSONObject; AKind: TAtlasTrackerValueKind; const AField: string;
  var AValues: TArray<string>);
var
  mField: TJSONValue;
  mName: string;
begin
  mField := AEntry.Values['field'];
  if not (mField is TJSONObject) or not KindMatches(FieldTypeOf(TJSONObject(mField)), AKind) then
  begin
    Exit;
  end;
  mName := TJsonRead.Text(TJSONObject(mField), 'name');
  if AKind <> TAtlasTrackerValueKind.States then
  begin
    AddValue(AValues, mName);
  end
  else if (AField = '') or SameText(mName, AField) then
  begin
    AddBundleValues(AEntry.Values['bundle'], AValues);
  end;
end;

/// <summary>Ein Eintrag der Antwort. Liste der Projekte: nur das eigene; Liste der Felder (ohne Projekt): Einträge
/// sind die Felder selbst.</summary>
procedure AddFieldEntry(AEntry: TJSONObject; const AProject: string; AKind: TAtlasTrackerValueKind;
  const AField: string; var AValues: TArray<string>);
var
  mEntry: TJSONValue;
begin
  if not (AEntry.Values['customFields'] is TJSONArray) then
  begin
    if (AKind <> TAtlasTrackerValueKind.States) and KindMatches(FieldTypeOf(AEntry), AKind) then
    begin
      AddValue(AValues, TJsonRead.Text(AEntry, 'name'));
    end;
    Exit;
  end;
  if (AProject <> '') and not SameText(TJsonRead.Text(AEntry, 'shortName'), AProject) then
  begin
    Exit;
  end;
  for mEntry in TJSONArray(AEntry.Values['customFields']) do
  begin
    if mEntry is TJSONObject then
    begin
      AddProjectField(TJSONObject(mEntry), AKind, AField, AValues);
    end;
  end;
end;

class function TAtlasYouTrackParse.ParseFieldValues(const AJson, AProject: string; AKind: TAtlasTrackerValueKind;
  const AField: string; out AValues: TArray<string>): Boolean;
var
  mValue, mEntry: TJSONValue;
begin
  AValues := nil;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mEntry in TJSONArray(mValue) do
    begin
      if mEntry is TJSONObject then
      begin
        AddFieldEntry(TJSONObject(mEntry), AProject, AKind, AField, AValues);
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Namen bzw. Werte der Felder eines Projekteintrags ({"shortName", "customFields": [...]}).</summary>
procedure AddProjectFields(AProject: TJSONObject; const AField: string; var AValues: TArray<string>);
var
  mEntry, mField: TJSONValue;
  mName: string;
begin
  if not (AProject.Values['customFields'] is TJSONArray) then
  begin
    Exit;
  end;
  for mEntry in TJSONArray(AProject.Values['customFields']) do
  begin
    if not (mEntry is TJSONObject) then
    begin
      Continue;
    end;
    mField := TJSONObject(mEntry).Values['field'];
    if not (mField is TJSONObject) then
    begin
      Continue;
    end;
    mName := TJsonRead.Text(TJSONObject(mField), 'name');
    if AField = '' then
    begin
      AddValue(AValues, mName);
    end
    else if SameText(mName, AField) then
    begin
      AddBundleValues(TJSONObject(mEntry).Values['bundle'], AValues);
    end;
  end;
end;

class function TAtlasYouTrackParse.ParseProjectFields(const AJson, AProject, AField: string;
  out AValues: TArray<string>): Boolean;
var
  mValue, mEntry: TJSONValue;
begin
  AValues := nil;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mEntry in TJSONArray(mValue) do
    begin
      if (mEntry is TJSONObject) and SameText(TJsonRead.Text(TJSONObject(mEntry), 'shortName'), AProject) then
      begin
        AddProjectFields(TJSONObject(mEntry), Trim(AField), AValues);
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasYouTrackParse.ParseUsers(const AJson: string; out AValues: TArray<string>): Boolean;
var
  mValue, mItem: TJSONValue;
begin
  AValues := nil;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mItem in TJSONArray(mValue) do
    begin
      if (mItem is TJSONObject) and not TJsonRead.Flag(TJSONObject(mItem), 'banned') then
      begin
        AddValue(AValues, TJsonRead.Text(TJSONObject(mItem), 'login'));
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasYouTrackParse.ParseUserList(const AJson, AServer: string;
  out AUsers: TArray<TAtlasTrackerUser>): Boolean;
var
  mValue, mItem: TJSONValue;
  mUser: TAtlasTrackerUser;
begin
  AUsers := nil;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mItem in TJSONArray(mValue) do
    begin
      if not (mItem is TJSONObject) or TJsonRead.Flag(TJSONObject(mItem), 'banned') then
      begin
        Continue;
      end;
      mUser := TAtlasYouTrackPeople.UserOf(TJSONObject(mItem), AServer);
      if mUser.Login <> '' then
      begin
        AUsers := AUsers + [mUser];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasYouTrackParse.ParseTimeSettings(const AJson: string; AList: Boolean;
  out ASettings: TAtlasTrackerTimeSettings): Boolean;
var
  mValue, mTypes, mItem: TJSONValue;
begin
  ASettings.Enabled := True;
  ASettings.WorkTypes := nil;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if AList then
    begin
      if not (mValue is TJSONArray) then
      begin
        Exit;
      end;
      mTypes := mValue;
    end
    else
    begin
      if not (mValue is TJSONObject) then
      begin
        Exit;
      end;
      ASettings.Enabled := TJsonRead.Flag(TJSONObject(mValue), 'enabled');
      mTypes := TJSONObject(mValue).Values['workItemTypes'];
    end;
    if (mTypes <> nil) and not (mTypes is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    if mTypes <> nil then
    begin
      for mItem in TJSONArray(mTypes) do
      begin
        if mItem is TJSONObject then
        begin
          AddValue(ASettings.WorkTypes, TJsonRead.Text(TJSONObject(mItem), 'name'));
        end;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasYouTrackParse.ParseDescription(const AJson: string; out AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  AText := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mValue is TJSONObject) and (TJsonRead.Text(TJSONObject(mValue), 'idReadable') <> '');
    if Result then
    begin
      AText := TJsonRead.Text(TJSONObject(mValue), 'description');
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Kennung samt Richtung ("80-1s", "81-2t"), mit der ein Linktyp die Art AKind ergibt; AKnownOnly nur
/// für Typen mit bekanntem Namen (Depend, Subtask). False ohne.</summary>
function LinkTypeId(AType: TJSONObject; AKind: TAtlasTrackerLinkKind; AKnownOnly: Boolean; out AId: string): Boolean;
const
  cKnownLinkTypes: array[0..3] of string = ('Depend', 'Subtask', 'Abhängigkeit', 'Unteraufgabe');
  cDirections: array[0..1] of string = ('OUTWARD', 'INWARD');
  cSuffixes: array[0..1] of string = ('s', 't');
var
  mSide: Integer;
begin
  AId := '';
  Result := False;
  if (TJsonRead.Text(AType, 'id') = '') or
    (AKnownOnly and not TAtlasYouTrackJson.IsOneOf(TJsonRead.Text(AType, 'name'), cKnownLinkTypes)) then
  begin
    Exit;
  end;
  for mSide := 0 to 1 do
  begin
    if TypeKind(AType, cDirections[mSide]) = AKind then
    begin
      AId := TJsonRead.Text(AType, 'id') + cSuffixes[mSide];
      Exit(True);
    end;
  end;
end;

/// <summary>Erster Typ der Liste, der passt (siehe LinkTypeId).</summary>
function FirstLinkTypeId(ATypes: TJSONArray; AKind: TAtlasTrackerLinkKind; AKnownOnly: Boolean;
  out AId: string): Boolean;
var
  mItem: TJSONValue;
begin
  AId := '';
  Result := False;
  for mItem in ATypes do
  begin
    if (mItem is TJSONObject) and LinkTypeId(TJSONObject(mItem), AKind, AKnownOnly, AId) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasYouTrackParse.ParseLinkType(const AJson: string; AKind: TAtlasTrackerLinkKind;
  out AId: string): Boolean;
var
  mValue: TJSONValue;
begin
  AId := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    // Erst die Typen mit bekanntem Namen (Depend, Subtask), dann alle, deren Beschriftungen passen.
    Result := (mValue is TJSONArray) and (FirstLinkTypeId(TJSONArray(mValue), AKind, True, AId) or
      FirstLinkTypeId(TJSONArray(mValue), AKind, False, AId));
  finally
    mValue.Free;
  end;
end;

/// <summary>Beschriftungen der Seite ASuffix („s“ oder „t“) von AType: übersetzt, dann englisch, ohne Doppelte.
/// </summary>
function SidePhrases(AType: TJSONObject; const ASuffix: string): TArray<string>;
var
  mName, mText: string;
  mNames: TArray<string>;
begin
  Result := nil;
  mNames := TArray<string>.Create('localizedTargetToSource', 'targetToSource');
  if ASuffix = 's' then
  begin
    mNames := TArray<string>.Create('localizedSourceToTarget', 'sourceToTarget');
  end;
  for mName in mNames do
  begin
    mText := Trim(TJsonRead.Text(AType, mName));
    if (mText <> '') and not MatchText(mText, Result) then
    begin
      Result := Result + TArray<string>.Create(mText);
    end;
  end;
end;

class function TAtlasYouTrackParse.ParseLinkPhrases(const AJson: string;
  AKind: TAtlasTrackerLinkKind): TArray<string>;
var
  mId: string;
  mTypes: TJSONArray;
  mItem: TJSONValue;
begin
  Result := nil;
  if not ParseLinkType(AJson, AKind, mId) then
  begin
    Exit;
  end;
  mTypes := TJsonRead.ParseArray(AJson);
  try
    for mItem in mTypes do
    begin
      if (mItem is TJSONObject) and (TJsonRead.Text(TJSONObject(mItem), 'id') = Copy(mId, 1, Length(mId) - 1)) then
      begin
        Result := SidePhrases(TJSONObject(mItem), Copy(mId, Length(mId), 1));
        Exit;
      end;
    end;
  finally
    mTypes.Free;
  end;
end;

class function TAtlasYouTrackParse.ParseProjectId(const AJson: string; out AId: string): Boolean;
var
  mValue: TJSONValue;
begin
  AId := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if (mValue is TJSONObject) and (TJSONObject(mValue).Values['project'] is TJSONObject) then
    begin
      AId := TJsonRead.Text(TJSONObject(TJSONObject(mValue).Values['project']), 'id');
    end;
  finally
    mValue.Free;
  end;
  Result := AId <> '';
end;

class function TAtlasYouTrackParse.ParseCreatedKey(const AJson: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if mValue is TJSONObject then
    begin
      Result := Trim(TJsonRead.Text(TJSONObject(mValue), 'idReadable'));
    end;
  finally
    mValue.Free;
  end;
  if not TAtlasYouTrackJson.ValidKey(Result) then
  begin
    Result := '';
  end;
end;

class function TAtlasYouTrackParse.ParseChangedIssues(const AJson: string; ASince: TDateTime;
  out AIssues: TArray<TAtlasTrackerChange>): Boolean;
var
  mValue, mItem: TJSONValue;
  mIssue: TAtlasTrackerChange;
begin
  AIssues := nil;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mItem in TJSONArray(mValue) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mIssue := TAtlasTrackerChange.Create(Trim(TJsonRead.Text(TJSONObject(mItem), 'idReadable')),
        TAtlasTrackerChangeKind.Other, '', TAtlasYouTrackJson.TimeOf(TJSONObject(mItem), 'updated'));
      mIssue.Title := TAtlasYouTrackJson.Shorten(TJsonRead.Text(TJSONObject(mItem), 'summary'),
        TAtlasTrackerIssue.cMaxTitle);
      if TAtlasYouTrackJson.ValidKey(mIssue.Key) and (mIssue.Time > ASince) then
      begin
        AIssues := AIssues + [mIssue];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Art einer Aktivität: Kommentar, Zuständig oder Zustand; False für andere Felder.</summary>
function ActivityKind(AObject: TJSONObject; out AKind: TAtlasTrackerChangeKind): Boolean;
var
  mCategory, mField: string;
begin
  mCategory := '';
  if AObject.Values['category'] is TJSONObject then
  begin
    mCategory := TJsonRead.Text(TJSONObject(AObject.Values['category']), 'id');
  end;
  mField := '';
  if AObject.Values['field'] is TJSONObject then
  begin
    mField := Trim(TJsonRead.Text(TJSONObject(AObject.Values['field']), 'name'));
  end;
  AKind := TAtlasTrackerChangeKind.Other;
  if SameText(mCategory, 'CommentsCategory') then
  begin
    AKind := TAtlasTrackerChangeKind.Comment;
  end
  else if TAtlasYouTrackPeople.IsAssigneeField(mField) then
  begin
    AKind := TAtlasTrackerChangeKind.Assigned;
  end
  else if TAtlasYouTrackJson.IsOneOf(mField, ['State', 'Status', 'Zustand']) then
  begin
    AKind := TAtlasTrackerChangeKind.State;
  end;
  Result := AKind <> TAtlasTrackerChangeKind.Other;
end;

/// <summary>True, wenn unter den hinzugefügten Benutzern AMe ist.</summary>
function AddsMe(AAdded: TJSONArray; const AMe: string): Boolean;
var
  mEntry: TJSONValue;
begin
  Result := False;
  if AMe = '' then
  begin
    Exit;
  end;
  for mEntry in AAdded do
  begin
    if (mEntry is TJSONObject) and SameText(TJsonRead.Text(TJSONObject(mEntry), 'login'), AMe) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Text des ersten hinzugefügten Kommentars (#2127) und wann er entstand (UTC); '' und 0 ohne.</summary>
function CommentText(AAdded: TJSONArray; out ACreated: TDateTime): string;
begin
  Result := '';
  ACreated := 0;
  if (AAdded.Count > 0) and (AAdded.Items[0] is TJSONObject) then
  begin
    Result := TJsonRead.Text(TJSONObject(AAdded.Items[0]), 'text');
    ACreated := TAtlasYouTrackJson.TimeOf(TJSONObject(AAdded.Items[0]), 'created');
  end;
end;

/// <summary>Wert einer gemeldeten Aktivität an AChange; beim Zustand auch der Wert davor (#2127).</summary>
procedure FillActivity(AObject: TJSONObject; AAdded: TJSONArray; const APoll: TAtlasTrackerPoll;
  var AChange: TAtlasTrackerChange);
var
  mText: string;
begin
  if AChange.Kind = TAtlasTrackerChangeKind.Comment then
  begin
    mText := CommentText(AAdded, AChange.Anchor);
    AChange.Text := TAtlasYouTrackJson.Shorten(mText, TAtlasTrackerChange.cMaxText);
    if AChange.Anchor = 0 then
    begin
      AChange.Anchor := AChange.Time;
    end;
    // Der ganze Text entscheidet, nicht der gekürzte.
    AChange.Mention := TAtlasUserMentions.Has(mText, APoll.MentionLogin);
  end
  else
  begin
    AChange.Value := TAtlasYouTrackJson.ValueText(AAdded);
  end;
  if (AChange.Kind = TAtlasTrackerChangeKind.State) and (AObject.Values['removed'] is TJSONArray) then
  begin
    AChange.Previous := TAtlasYouTrackJson.ValueText(AObject.Values['removed']);
  end;
  AChange.ToMe := (AChange.Kind = TAtlasTrackerChangeKind.Assigned) and AddsMe(AAdded, APoll.Me);
end;

/// <summary>Eine gemeldete Aktivität an AIssue; False ohne Hinzugefügtes (entfernte Kommentare und geleerte Felder
/// melden nichts) und für andere Felder.</summary>
function ActivityOf(AObject: TJSONObject; const AServer: string; const AIssue: TAtlasTrackerChange;
  const APoll: TAtlasTrackerPoll; out AChange: TAtlasTrackerChange): Boolean;
var
  mAdded: TJSONValue;
  mKind: TAtlasTrackerChangeKind;
  mAuthor: TAtlasTrackerUser;
begin
  mAdded := AObject.Values['added'];
  Result := (mAdded is TJSONArray) and (TJSONArray(mAdded).Count > 0) and ActivityKind(AObject, mKind);
  if Result then
  begin
    mAuthor := TAtlasYouTrackPeople.UserOf(TJsonRead.Obj(AObject, 'author'), AServer);
    AChange := TAtlasTrackerChange.Create(AIssue.Key, mKind, mAuthor.Login,
      TAtlasYouTrackJson.TimeOf(AObject, 'timestamp'));
    AChange.Title := AIssue.Title;
    AChange.AuthorName := mAuthor.Name;
    AChange.AuthorAvatar := mAuthor.Avatar;
    FillActivity(AObject, TJSONArray(mAdded), APoll, AChange);
  end;
end;

class function TAtlasYouTrackParse.ParseActivities(const AJson, AServer: string; const AIssue: TAtlasTrackerChange;
  const APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>): Boolean;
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
      if (mItem is TJSONObject) and ActivityOf(TJSONObject(mItem), AServer, AIssue, APoll, mChange) and
        (mChange.Time > APoll.Since) then
      begin
        AChanges := AChanges + [mChange];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

end.
