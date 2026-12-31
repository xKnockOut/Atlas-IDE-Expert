/// <summary>Rechte des angemeldeten Benutzers in YouTrack aus dem Hub.</summary>
/// <remarks>
/// Abruf für #2437: GET &lt;Hub&gt;/api/rest/permissions/cache?fields=
/// permission(key),global,projects(id,key) nennt alle Rechte des Benutzers, je
/// Recht überall („global“) oder die Projekte. YouTrack selbst hat dafür keinen
/// Endpunkt (/api/permissions listet nur, welche Rechte es gibt).
/// - Hub: beim mitgelieferten Dienst &lt;url&gt;/hub; liegt YouTrack unter einem Pfad
///   (/youtrack), danach /hub am selben Server. Ein Hub auf einem anderen Server
///   bekommt das Token nicht, dort bleiben die Rechte unbekannt.
/// - Projekte: Das Kürzel im Hub ("key") ist das des Projekts in YouTrack
///   ("shortName"); Projekte in YouTrack nennen ihre Kennung im Hub nicht.
/// - Verlässlich ist die Antwort nur für Projekte, in denen sie auch das
///   Leserecht nennt: Der Benutzer sieht deren Issues ja. Gilt das Leserecht
///   überall, sagt GET &lt;Hub&gt;/api/rest/projects, welche es gibt.
/// - Eigene Issues: Wer Issues anlegen darf, darf an den eigenen die
///   öffentlichen Felder ändern und Verknüpfungen anlegen, auch ohne „Issue
///   bearbeiten“ bzw. „Issues verknüpfen“.
/// Lehnt der Hub das Token ab oder antwortet er nicht, gilt alles als erlaubt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackRights;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Liest die Rechte aus dem Hub.</summary>
  TAtlasYouTrackRights = class
  public
    /// <summary>Adressen, unter denen der Hub zu ATarget liegen kann, in der Reihenfolge der Versuche; leer ohne
    /// Server.</summary>
    class function HubUrls(const ATarget: TAtlasTrackerTarget): TArray<string>; static;
    /// <summary>Siehe IAtlasTrackerRightsReader.ReadRights.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

  /// <summary>Lesen der Rechte als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackRightsPart = class(TAggregatedObject, IAtlasTrackerRightsReader)
  public
    /// <inheritdoc/>
    function RightsId(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function ReadRights(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
      out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

const
  /// <summary>Rechte des Benutzers mit ihren Projekten.</summary>
  cCachePath = '/api/rest/permissions/cache?fields=';
  /// <summary>Felder je Recht.</summary>
  cCacheFields = 'permission(key),global,projects(id,key)';
  /// <summary>Kürzel der Projekte im Hub; der Hub liefert ohne $top nur die ersten 100.</summary>
  cProjectsPath = '/api/rest/projects?fields=key&$top=5000';
  /// <summary>Anfang der Schlüssel von YouTrack; andere Dienste (Hub selbst) haben eigene.</summary>
  cPrefix = 'JetBrains.YouTrack.';
  /// <summary>Leserecht auf Issues.</summary>
  cReadIssue = 'READ_ISSUE';
  /// <summary>Schlüssel je Recht, mehrere mit „|“: Jeder davon genügt; '' = der Hub sagt dazu nichts.</summary>
  cKeys: array[TAtlasTrackerRight] of string = ('CREATE_ISSUE', 'UPDATE_ISSUE|PRIVATE_UPDATE_ISSUE',
    'PRIVATE_UPDATE_ISSUE', 'CREATE_COMMENT', 'LINK_ISSUE', 'CREATE_WORK_ITEM|UPDATE_WORK_ITEM',
    'CREATE_ATTACHMENT_ISSUE|CREATE_ATTACHMENT', 'UPDATE_PROJECT', '');

/// <summary>Nimmt den Eintrag AEntry der Antwort in AGrant auf.</summary>
procedure AddGrant(AEntry: TJSONObject; var AGrant: TAtlasTrackerGrant);
var
  mProject: TJSONObject;
  mKey: string;
begin
  AGrant.Everywhere := AGrant.Everywhere or TJsonRead.Flag(AEntry, 'global');
  for mProject in TJsonRead.Objects(AEntry, 'projects') do
  begin
    mKey := TJsonRead.TrimmedText(mProject, 'key');
    if mKey = '' then
    begin
      AGrant.Unclear := True;
    end
    else if not AGrant.Covers(mKey) then
    begin
      AGrant.Projects := AGrant.Projects + [mKey];
    end;
  end;
end;

/// <summary>Liest die Antwort AText in ARights; AReadable sagt, wo Issues lesbar sind. False ohne JSON-Array.
/// </summary>
function ParseCache(const AText: string; var ARights: TAtlasTrackerRights; out AReadable: TAtlasTrackerGrant): Boolean;
var
  mRoot: TJSONArray;
  mValue: TJSONValue;
  mEntry: TJSONObject;
  mKey: string;
  mRight: TAtlasTrackerRight;
begin
  AReadable := Default(TAtlasTrackerGrant);
  mRoot := TJsonRead.ParseArray(AText);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    for mValue in mRoot do
    begin
      mEntry := TJsonRead.AsObject(mValue);
      mKey := TJsonRead.TrimmedText(TJsonRead.Obj(mEntry, 'permission'), 'key');
      if not mKey.StartsWith(cPrefix, True) then
      begin
        Continue;
      end;
      // Die Antwort nennt nur vorhandene Rechte; was sie nicht nennt, fehlt. Das Recht am Tag steht nicht im Hub.
      ARights.Reported := [Low(TAtlasTrackerRight)..High(TAtlasTrackerRight)] - [TAtlasTrackerRight.SetTag];
      mKey := mKey.Substring(Length(cPrefix)).ToUpper;
      if mKey = cReadIssue then
      begin
        AddGrant(mEntry, AReadable);
      end;
      for mRight := Low(TAtlasTrackerRight) to High(TAtlasTrackerRight) do
      begin
        if ('|' + cKeys[mRight] + '|').Contains('|' + mKey + '|') then
        begin
          AddGrant(mEntry, ARights.Grants[mRight]);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Kürzel aus der Projektliste des Hubs; leer, wenn sie nicht lesbar ist.</summary>
function ParseProjects(const AText: string): TArray<string>;
var
  mRoot, mProject: TJSONObject;
  mKey: string;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObjectOrEmpty(AText);
  try
    for mProject in TJsonRead.Objects(mRoot, 'projects') do
    begin
      mKey := TJsonRead.TrimmedText(mProject, 'key');
      if mKey <> '' then
      begin
        Result := Result + [mKey];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Hängt die Projekte aus AMore an AProjects, jedes nur einmal (ohne Groß-/Kleinschreibung).</summary>
procedure AddProjects(var AProjects: TArray<string>; const AMore: TArray<string>);
var
  mProject: string;
begin
  for mProject in AMore do
  begin
    if not MatchText(mProject, AProjects) then
    begin
      AProjects := AProjects + [mProject];
    end;
  end;
end;

/// <summary>Projekte, für die die Antwort verlässlich ist: die lesbaren, bei überall lesbaren Issues die der
/// Projektliste und ersatzweise alle genannten.</summary>
function KnownProjects(const ACall: TAtlasTrackerCall; const AHub: string; ATimeoutMs: Integer;
  const ARights: TAtlasTrackerRights; const AReadable: TAtlasTrackerGrant): TArray<string>;
var
  mText: string;
  mIgnored: TAtlasCiFetchError;
  mGrant: TAtlasTrackerGrant;
begin
  Result := nil;
  AddProjects(Result, AReadable.Projects);
  if not AReadable.Everywhere then
  begin
    Exit;
  end;
  if (ATimeoutMs > 0) and TAtlasYouTrackApi.GetText(ACall.Transport, AHub + cProjectsPath, ATimeoutMs, mText,
    mIgnored) then
  begin
    AddProjects(Result, ParseProjects(mText));
  end;
  for mGrant in ARights.Grants do
  begin
    AddProjects(Result, mGrant.Projects);
  end;
end;

/// <summary>Sucht den Hub zu ACall in der Zeit seit AWatch und liest seine Antwort in ARights; AHub ist seine
/// Adresse. False mit AError, wenn keiner antwortet.</summary>
function LoadCache(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; out AHub: string;
  var ARights: TAtlasTrackerRights; out AReadable: TAtlasTrackerGrant; out AError: TAtlasCiFetchError): Boolean;
var
  mHub, mText: string;
begin
  AError := TAtlasCiFetchError.NotConfigured;
  for mHub in TAtlasYouTrackRights.HubUrls(ACall.Target) do
  begin
    AHub := mHub;
    if TAtlasYouTrackApi.GetText(ACall.Transport, mHub + cCachePath + TTextUris.PercentEncode(cCacheFields),
      TAtlasYouTrackApi.Rest(AWatch, ACall.TimeoutMs), mText, AError) then
    begin
      if ParseCache(mText, ARights, AReadable) then
      begin
        AError := TAtlasCiFetchError.None;
        Exit(True);
      end;
      AError := TAtlasCiFetchError.Invalid;
    end;
    // Nur ohne Hub an dieser Adresse weitersuchen: 404 oder die Oberfläche von YouTrack statt JSON.
    if not (AError in [TAtlasCiFetchError.NotFound, TAtlasCiFetchError.Invalid]) then
    begin
      Exit(False);
    end;
  end;
  Result := False;
end;

{ TAtlasYouTrackRights }

class function TAtlasYouTrackRights.HubUrls(const ATarget: TAtlasTrackerTarget): TArray<string>;
const
  cHub = '/hub';
begin
  Result := nil;
  if ATarget.Server = '' then
  begin
    Exit;
  end;
  Result := TArray<string>.Create(ATarget.Url + cHub);
  if not SameText(ATarget.Url, ATarget.Server) then
  begin
    Result := Result + [ATarget.Server + cHub];
  end;
end;

class function TAtlasYouTrackRights.Load(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mHub: string;
  mReadable: TAtlasTrackerGrant;
begin
  ARights := TAtlasTrackerRights.Unknown;
  AError := TAtlasCiFetchError.NotConfigured;
  mWatch := TStopwatch.StartNew;
  Result := (ACall.Transport <> nil) and LoadCache(ACall, mWatch, mHub, ARights, mReadable, AError);
  if Result then
  begin
    ARights.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.LinkIssue];
    ARights.Projects := KnownProjects(ACall, mHub, TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs), ARights,
      mReadable);
  end;
end;

{ TAtlasYouTrackRightsPart }

function TAtlasYouTrackRightsPart.RightsId(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := LowerCase(ATarget.Provider + '|' + ATarget.Url);
  end;
end;

function TAtlasYouTrackRightsPart.ReadRights(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackRights.Load(ACall, ARights, AError);
end;

end.
