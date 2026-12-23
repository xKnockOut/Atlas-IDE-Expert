/// <summary>Gespeicherte Suchen von YouTrack lesen (#2439).</summary>
/// <remarks>
/// GET &lt;url&gt;/api/savedQueries?fields=id,name,query,owner(login)&amp;$top=100
/// liefert alle Suchen, die der angemeldete Benutzer sieht, eigene und mit ihm
/// geteilte. Ob eine Suche ihm gehört, sagt YouTrack nicht; deshalb fragt Load
/// vorher GET &lt;url&gt;/api/users/me?fields=login. Fehlt der Besitzer in der
/// Antwort (gelöschter Benutzer), gilt die Suche als geteilt.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackSavedQueries;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

type
  /// <summary>Liest die gespeicherten Suchen eines YouTrack-Servers.</summary>
  TAtlasYouTrackSavedQueries = class
  public const
    /// <summary>Höchstens so viele Suchen je Verbindung.</summary>
    cMaxQueries = 100;
  public
    /// <summary>Adresse der Suchen; '' ohne Server.</summary>
    class function ListUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Adresse des angemeldeten Benutzers; '' ohne Server.</summary>
    class function MeUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Liest die Antwort AText; AMe ist der Anmeldename. Einträge ohne Kennung oder Suchtext entfallen, die
    /// eigenen stehen vorn, je nach Name geordnet. False, wenn AText keine Liste ist.</summary>
    class function Parse(const AText, AMe: string; out AQueries: TArray<TAtlasSavedQuery>): Boolean; static;
    /// <summary>Siehe IAtlasTrackerSavedQueries.SavedQueries.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out AQueries: TArray<TAtlasSavedQuery>;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

const
  /// <summary>Felder je Suche.</summary>
  cFields = 'id,name,query,owner(login)';

/// <summary>Eigene zuerst, dann nach Name, bei gleichem Namen nach Kennung (Sort ist nicht stabil).</summary>
function CompareQueries(const ALeft, ARight: TAtlasSavedQuery): Integer;
begin
  Result := Ord(ARight.Mine) - Ord(ALeft.Mine);
  if Result = 0 then
  begin
    Result := AnsiCompareText(ALeft.Name, ARight.Name);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Id, ARight.Id);
  end;
end;

/// <summary>Anmeldename aus der Antwort auf MeUrl; '' ohne.</summary>
function LoginOf(const AText: string): string;
var
  mUser: TJSONObject;
begin
  mUser := TJsonRead.ParseObjectOrEmpty(AText);
  try
    Result := TJsonRead.TrimmedText(mUser, 'login');
  finally
    mUser.Free;
  end;
end;

{ TAtlasYouTrackSavedQueries }

class function TAtlasYouTrackSavedQueries.ListUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/savedQueries?fields=' + TTextUris.PercentEncode(cFields) + '&$top=' +
      IntToStr(cMaxQueries);
  end;
end;

class function TAtlasYouTrackSavedQueries.MeUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/users/me?fields=login';
  end;
end;

class function TAtlasYouTrackSavedQueries.Parse(const AText, AMe: string;
  out AQueries: TArray<TAtlasSavedQuery>): Boolean;
var
  mItems: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mQuery: TAtlasSavedQuery;
  mOwner: string;
begin
  AQueries := nil;
  mItems := TJsonRead.ParseArray(AText);
  try
    Result := mItems <> nil;
    if not Result then
    begin
      Exit;
    end;
    for mValue in mItems do
    begin
      mItem := TJsonRead.AsObject(mValue);
      if mItem = nil then
      begin
        Continue;
      end;
      mOwner := TJsonRead.TrimmedText(TJsonRead.Obj(mItem, 'owner'), 'login');
      mQuery := TAtlasSavedQuery.Create(TJsonRead.TrimmedText(mItem, 'id'),
        TAtlasYouTrackJson.Shorten(TJsonRead.Text(mItem, 'name'), TAtlasTrackerTextLimits.cName),
        TJsonRead.Text(mItem, 'query'), mOwner, (AMe <> '') and SameText(mOwner, AMe));
      if TAtlasYouTrackJson.ValidId(mQuery.Id) and (mQuery.Name <> '') and (mQuery.Query <> '') then
      begin
        AQueries := AQueries + [mQuery];
      end;
    end;
  finally
    mItems.Free;
  end;
  TArray.Sort<TAtlasSavedQuery>(AQueries, TComparer<TAtlasSavedQuery>.Construct(CompareQueries));
end;

class function TAtlasYouTrackSavedQueries.Load(const ACall: TAtlasTrackerCall;
  out AQueries: TArray<TAtlasSavedQuery>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mMe, mText: string;
  mIgnored: TAtlasCiFetchError;
begin
  AQueries := nil;
  if (ACall.Transport = nil) or (ACall.Target.Server = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mWatch := TStopwatch.StartNew;
  Result := TAtlasYouTrackApi.GetText(ACall.Transport, ListUrl(ACall.Target), ACall.TimeoutMs, mText, AError);
  if not Result then
  begin
    Exit;
  end;
  mMe := '';
  if TAtlasYouTrackApi.GetText(ACall.Transport, MeUrl(ACall.Target),
    TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs), mMe, mIgnored) then
  begin
    mMe := LoginOf(mMe);
  end;
  Result := Parse(mText, mMe, AQueries);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

end.
