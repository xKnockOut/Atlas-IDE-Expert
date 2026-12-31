/// <summary>Sichtbarkeit von Kommentaren in den Antworten und Anfragen von YouTrack (#2436).</summary>
/// <remarks>
/// - Lesen: comments(visibility($type,permittedGroups(id,name),permittedUsers(login,fullName))). „LimitedVisibility“
///   heißt beschränkt; ohne Angabe oder „UnlimitedVisibility“ sieht jeder den Kommentar, der das Issue sieht.
/// - Schreiben: nur über …/comments. In einem Befehl (/api/commands) sind die Gruppen laut Doku schreibgeschützt.
/// - Gruppen: /api/groups liefert, was der Benutzer sehen darf; die Gruppe aller Benutzer entfällt („für alle“).
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackVisibility;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>JSON der Sichtbarkeit.</summary>
  TAtlasYouTrackVisibilityJson = class
  public const
    /// <summary>Felder der Sichtbarkeit je Kommentar.</summary>
    cFields = 'visibility($type,permittedGroups(id,name),permittedUsers(login,fullName))';
    /// <summary>$type eines beschränkten Kommentars.</summary>
    cLimited = 'LimitedVisibility';
  public
    /// <summary>Sichtbarkeit des Kommentars AComment; für alle, wenn nichts dabei steht.</summary>
    class function Read(AComment: TJSONObject): TAtlasCommentVisibility; static;
    /// <summary>Anfrage für einen Kommentar AText, der für AAudience sichtbar ist (AAudience.Ready).</summary>
    class function CommentJson(const AText: string; const AAudience: TAtlasCommentAudience): string; static;
    /// <summary>Gruppen aus einer Liste [{"id": …, "name": …}] bzw. aus {"team": {…}}, ohne die Gruppe aller
    /// Benutzer; False bei ungültigem JSON.</summary>
    class function ParseGroups(const AJson: string; out AGroups: TArray<TAtlasCommentGroup>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

/// <summary>Gruppe aus {"id": …, "name": …}, Name gekürzt.</summary>
function GroupOf(AObject: TJSONObject): TAtlasCommentGroup;
begin
  Result := TAtlasCommentGroup.Create(TJsonRead.Text(AObject, 'id'),
    TAtlasYouTrackJson.Shorten(TJsonRead.Text(AObject, 'name'), TAtlasTrackerTextLimits.cTitle));
end;

{ TAtlasYouTrackVisibilityJson }

class function TAtlasYouTrackVisibilityJson.Read(AComment: TJSONObject): TAtlasCommentVisibility;
var
  mVisibility, mItem: TJSONObject;
  mName: string;
begin
  Result := Default(TAtlasCommentVisibility);
  mVisibility := TJsonRead.Obj(AComment, 'visibility');
  if (mVisibility = nil) or not SameText(TJsonRead.Text(mVisibility, '$type'), cLimited) then
  begin
    Exit;
  end;
  Result.Limited := True;
  for mItem in TJsonRead.Objects(mVisibility, 'permittedGroups') do
  begin
    Result.Groups := Result.Groups + [GroupOf(mItem)];
  end;
  for mItem in TJsonRead.Objects(mVisibility, 'permittedUsers') do
  begin
    mName := TAtlasYouTrackJson.Shorten(TAtlasYouTrackJson.ValueText(mItem), TAtlasTrackerTextLimits.cPerson);
    if mName <> '' then
    begin
      Result.Users := Result.Users + [mName];
    end;
  end;
end;

class function TAtlasYouTrackVisibilityJson.CommentJson(const AText: string;
  const AAudience: TAtlasCommentAudience): string;
var
  mRoot, mVisibility, mGroup: TJSONObject;
  mGroups: TJSONArray;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('text', AText);
    if AAudience.Limited then
    begin
      mGroup := TJSONObject.Create;
      mGroup.AddPair('id', AAudience.Group.Id);
      mGroups := TJSONArray.Create;
      mGroups.AddElement(mGroup);
      mVisibility := TJSONObject.Create;
      mVisibility.AddPair('$type', cLimited);
      mVisibility.AddPair('permittedGroups', mGroups);
      mRoot.AddPair('visibility', mVisibility);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasYouTrackVisibilityJson.ParseGroups(const AJson: string;
  out AGroups: TArray<TAtlasCommentGroup>): Boolean;
var
  mRoot, mItem: TJSONValue;
  mItems: TArray<TJSONObject>;
  mObject: TJSONObject;
  mGroup: TAtlasCommentGroup;
begin
  AGroups := nil;
  mItems := nil;
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mRoot is TJSONArray) or (mRoot is TJSONObject);
    if mRoot is TJSONObject then
    begin
      mItems := [TJsonRead.Obj(TJSONObject(mRoot), 'team')];
    end
    else if Result then
    begin
      for mItem in TJSONArray(mRoot) do
      begin
        mItems := mItems + [TJsonRead.AsObject(mItem)];
      end;
    end;
    for mObject in mItems do
    begin
      if (mObject = nil) or TJsonRead.Flag(mObject, 'allUsersGroup') then
      begin
        Continue;
      end;
      mGroup := GroupOf(mObject);
      if (mGroup.Id <> '') and (mGroup.Name <> '') then
      begin
        AGroups := AGroups + [mGroup];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
