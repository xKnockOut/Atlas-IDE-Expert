/// <summary>Person eines Trackers im JSON der Zwischenspeicher: Anmeldename, Anzeigename, Bildadresse.</summary>
/// <remarks>
/// Gemeinsam für Details (Atlas.IDE.Tracker.Issues.Internals.IssueCache), Liste
/// (Atlas.IDE.Tracker.Issues.Internals.MyIssues) und Verlauf der Meldungen
/// (Atlas.IDE.Tracker.Issues.Internals.NotifyHistory), z. B.:
///   "assigneeUser": {"login": "anna", "name": "Anna Berger", "avatar": "https://…?s=48"}
/// Die Karten des Boards (Atlas.IDE.Tracker.Issues.Internals.Board) und die Werte der Feldleiste
/// (Atlas.IDE.Tracker.Issues.Internals.FieldCache) nennen die Person selbst und nehmen nur WriteAvatar und ReadAvatar.
/// Die Bildadresse (#2455) steht ungekürzt da; ihr Abfrageteil nennt nur Größe und Fassung des Bildes. Die Anbieter
/// haben sie geprüft; beim Lesen gilt trotzdem nur https, weil die Datei verändert sein kann.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.UserJson;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Schreibt und liest TAtlasTrackerUser als JSON-Objekt.</summary>
  TAtlasTrackerUserJson = class
  public
    /// <summary>AUser als Objekt AName an AObject hängen; ohne Anmeldenamen nichts.</summary>
    class procedure Write(AObject: TJSONObject; const AName: string; const AUser: TAtlasTrackerUser); static;
    /// <summary>Person aus dem Objekt AName von AObject; fehlt es, leer. Eine Bildadresse ohne https entfällt.
    /// </summary>
    class function Read(AObject: TJSONObject; const AName: string): TAtlasTrackerUser; static;
    /// <summary>Bildadresse AAvatar als Feld "avatar" an AObject hängen; eine leere fehlt.</summary>
    class procedure WriteAvatar(AObject: TJSONObject; const AAvatar: string); static;
    /// <summary>Bildadresse aus dem Feld "avatar" von AObject; '' ohne bzw. ohne https.</summary>
    class function ReadAvatar(AObject: TJSONObject): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json;

const
  /// <summary>So beginnt jede angenommene Bildadresse.</summary>
  cHttps = 'https://';
  /// <summary>Feld mit dem Anmeldenamen.</summary>
  cLogin = 'login';
  /// <summary>Feld mit dem Anzeigenamen.</summary>
  cName = 'name';
  /// <summary>Feld mit der Bildadresse.</summary>
  cAvatar = 'avatar';

class procedure TAtlasTrackerUserJson.Write(AObject: TJSONObject; const AName: string;
  const AUser: TAtlasTrackerUser);
var
  mUser: TJSONObject;
begin
  if AUser.Login <> '' then
  begin
    mUser := TJSONObject.Create;
    AObject.AddPair(AName, mUser);
    mUser.AddPair(cLogin, AUser.Login);
    TJsonBuild.AddText(mUser, cName, AUser.Name);
    WriteAvatar(mUser, AUser.Avatar);
  end;
end;

class function TAtlasTrackerUserJson.Read(AObject: TJSONObject; const AName: string): TAtlasTrackerUser;
var
  mUser: TJSONObject;
begin
  mUser := TJsonRead.Obj(AObject, AName);
  Result := TAtlasTrackerUser.Create(TJsonRead.Text(mUser, cLogin), TJsonRead.Text(mUser, cName));
  Result.Avatar := ReadAvatar(mUser);
end;

class procedure TAtlasTrackerUserJson.WriteAvatar(AObject: TJSONObject; const AAvatar: string);
begin
  TJsonBuild.AddText(AObject, cAvatar, AAvatar);
end;

class function TAtlasTrackerUserJson.ReadAvatar(AObject: TJSONObject): string;
begin
  Result := TJsonRead.Text(AObject, cAvatar);
  if not Result.StartsWith(cHttps, True) then
  begin
    Result := '';
  end;
end;

end.
