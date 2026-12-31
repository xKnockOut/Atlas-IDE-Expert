/// <summary>Personen aus Antworten der YouTrack-API lesen: Name, Bild und Zuständiger.</summary>
/// <remarks>
/// Personen (#2455) mit login, fullName und avatarUrl (TAtlasYouTrackApi.cUserFields), gemeinsam für Liste und
/// Vorschau (YouTrackParse), Verlauf (YouTrackHistory), Board (YouTrackBoards), Feldleiste (YouTrackFieldsParse) und
/// Erwähnungen (YouTrackMentions). YouTrack nennt das Bild meist als Adresse ohne Rechner ("/hub/api/rest/avatar/…");
/// TAtlasAvatars.Checked ergänzt den eingetragenen Server und verwirft fremde Rechner.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Liest Personen; ohne Zustand.</summary>
  TAtlasYouTrackPeople = class
  public
    /// <summary>Person AObject bei AServer (TAtlasTrackerTarget.Server), Bildadresse geprüft; ohne Objekt leer.
    /// </summary>
    class function UserOf(AObject: TJSONObject; const AServer: string): TAtlasTrackerUser; static;
    /// <summary>Heißt so ein Feld für die Zuständigen?</summary>
    class function IsAssigneeField(const AName: string): Boolean; static;
    /// <summary>Erste Person des ersten gefüllten Zuständig-Felds in customFields von AIssue; leer ohne.</summary>
    class function AssigneeOf(AIssue: TJSONObject; const AServer: string): TAtlasTrackerUser; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Avatars,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

{ TAtlasYouTrackPeople }

class function TAtlasYouTrackPeople.UserOf(AObject: TJSONObject; const AServer: string): TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create(TJsonRead.Text(AObject, 'login'),
    TAtlasYouTrackJson.Shorten(TJsonRead.Text(AObject, 'fullName'), TAtlasTrackerTextLimits.cPerson));
  Result.Avatar := TAtlasAvatars.Checked(TJsonRead.TrimmedText(AObject, 'avatarUrl'), AServer);
end;

class function TAtlasYouTrackPeople.IsAssigneeField(const AName: string): Boolean;
begin
  Result := TAtlasYouTrackJson.IsOneOf(AName, ['Assignee', 'Zuständig', 'Bearbeiter', 'Verantwortlich']); // german-ok: Feldnamen
end;

class function TAtlasYouTrackPeople.AssigneeOf(AIssue: TJSONObject; const AServer: string): TAtlasTrackerUser;
var
  mField: TJSONObject;
  mFound: Boolean;
begin
  Result := TAtlasTrackerUser.Create('', '');
  mFound := False;
  for mField in TJsonRead.Objects(AIssue, 'customFields') do
  begin
    // Dasselbe Feld, das auch den Anzeigenamen gibt: das erste mit einem Wert.
    if not mFound and IsAssigneeField(TJsonRead.TrimmedText(mField, 'name')) and
      (TAtlasYouTrackJson.ValueText(TJsonRead.Value(mField, 'value')) <> '') then
    begin
      Result := UserOf(TAtlasYouTrackJson.FirstObject(TJsonRead.Value(mField, 'value')), AServer);
      mFound := True;
    end;
  end;
end;

end.
