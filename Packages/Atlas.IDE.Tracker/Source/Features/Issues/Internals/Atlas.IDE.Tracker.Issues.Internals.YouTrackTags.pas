/// <summary>Tags bei YouTrack lesen, setzen und danach suchen (#3803).</summary>
/// <remarks>
/// Auswahl: GET /api/tags liefert die Tags, die der Benutzer sieht, eigene und
/// geteilte, seitenweise; welche ihm gehören, zeigt sein Anmeldename.
/// Setzen: POST /api/issues/&lt;Kennung&gt;/tags mit der Kennung des Tags;
/// Entfernen: DELETE …/tags/&lt;Kennung&gt;. Beides geht nur mit einem Tag, das der
/// Benutzer verwenden darf; eine Ablehnung kommt mit dem Text von YouTrack
/// zurück. Neue Tags legt Atlas nicht an.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackTags;

interface

uses
  System.JSON,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Tags eines YouTrack-Servers.</summary>
  TAtlasYouTrackTags = class
  public
    /// <summary>Adresse der Auswahl ab dem Eintrag ASkip; '' ohne Server.</summary>
    class function ListUrl(const ATarget: TAtlasTrackerTarget; ASkip: Integer): string; static;
    /// <summary>Tags aus dem Feld „tags“ von AIssue, höchstens TAtlasIssueTag.cMaxTags.</summary>
    class function OfIssue(AIssue: TJSONObject): TArray<TAtlasIssueTag>; static;
    /// <summary>Siehe IAtlasTrackerTags.Tags.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Siehe IAtlasTrackerTags.SetTag.</summary>
    class function SetTag(const ACall: TAtlasTrackerCall; const AKey: string; const ATag: TAtlasIssueTag;
      ASet: Boolean): TAtlasTrackerWriteResult; static;
    /// <summary>Suchtext „tag: {Name}“.</summary>
    class function Query(const ATag: TAtlasIssueTag): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

const
  /// <summary>Felder je Tag der Auswahl.</summary>
  cListFields = 'id,name,color(background,foreground),owner(login)';
  /// <summary>Suchtext; in {…} gilt der Name als ein Wert.</summary>
  cTagQuery = 'tag: {%s}';

/// <summary>Tag aus AItem; leer ohne Kennung oder Namen.</summary>
function TagOf(AItem: TJSONObject): TAtlasIssueTag;
var
  mColor, mOwner: TJSONObject;
  mBack, mFore: string;
begin
  mBack := '';
  mFore := '';
  mColor := TJsonRead.AsObject(AItem.Values['color']);
  if mColor <> nil then
  begin
    mBack := TJsonRead.Text(mColor, 'background');
    mFore := TJsonRead.Text(mColor, 'foreground');
  end;
  Result := TAtlasIssueTag.Create(TJsonRead.TrimmedText(AItem, 'id'),
    // Ungekürzt: Der Name steht auch im Suchtext, gekürzt wird beim Zeichnen.
    TTextLines.ShortLine(TJsonRead.TrimmedText(AItem, 'name'), MaxInt), mBack, mFore);
  mOwner := TJsonRead.AsObject(AItem.Values['owner']);
  if mOwner <> nil then
  begin
    Result.Note := TJsonRead.TrimmedText(mOwner, 'login');
  end;
end;

/// <summary>Markiert die Tags von AMe; ohne Anmeldenamen keines.</summary>
procedure MarkMine(const ATags: TArray<TAtlasIssueTag>; const AMe: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATags) do
  begin
    ATags[mIndex].Mine := (AMe <> '') and SameText(ATags[mIndex].Note, AMe);
  end;
end;

{ TAtlasYouTrackTags }

class function TAtlasYouTrackTags.ListUrl(const ATarget: TAtlasTrackerTarget; ASkip: Integer): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/tags?fields=' + TTextUris.PercentEncode(cListFields) + '&$top=' +
      IntToStr(TAtlasTagJson.cPageSize) + '&$skip=' + IntToStr(ASkip);
  end;
end;

class function TAtlasYouTrackTags.OfIssue(AIssue: TJSONObject): TArray<TAtlasIssueTag>;
begin
  Result := TAtlasTagJson.Read(TJsonRead.Objects(AIssue, 'tags'), TagOf, TAtlasIssueTag.cMaxTags);
end;

class function TAtlasYouTrackTags.Load(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mCall: TAtlasTrackerCall;
begin
  ATags := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  mWatch := TStopwatch.StartNew;
  mCall := ACall;
  Result := (ListUrl(ACall.Target, 0) <> '') and (ACall.Transport <> nil) and TAtlasTagJson.LoadPages(
    function(ASkip: Integer; out AText: string; out APageError: TAtlasCiFetchError): Boolean
    begin
      Result := TAtlasYouTrackApi.GetText(mCall.Transport, ListUrl(mCall.Target, ASkip),
        TAtlasYouTrackApi.Rest(mWatch, mCall.TimeoutMs), AText, APageError);
    end, TagOf, ATags, AError);
  if Result then
  begin
    MarkMine(ATags, TAtlasYouTrackApi.OwnLogin(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport,
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs))));
  end;
end;

class function TAtlasYouTrackTags.SetTag(const ACall: TAtlasTrackerCall; const AKey: string;
  const ATag: TAtlasIssueTag; ASet: Boolean): TAtlasTrackerWriteResult;
var
  mUrl, mAnswer: string;
begin
  mUrl := TAtlasYouTrackApi.IssueUrl(ACall.Target, AKey, 'id');
  if (mUrl = '') or (ATag.Id = '') then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mUrl := Copy(mUrl, 1, Pos('?', mUrl) - 1) + '/tags';
  if ASet then
  begin
    Result := TAtlasYouTrackApi.SendText(ACall, 'POST', mUrl + '?fields=id',
      TJsonBuild.TextAndFree(TJSONObject.Create.AddPair('id', ATag.Id)), mAnswer);
  end
  else
  begin
    Result := TAtlasYouTrackApi.SendText(ACall, 'DELETE', mUrl + '/' + TTextUris.PercentEncode(ATag.Id), '', mAnswer);
  end;
end;

class function TAtlasYouTrackTags.Query(const ATag: TAtlasIssueTag): string;
begin
  // Klammern im Namen kennt die Suche nicht.
  Result := Format(cTagQuery, [ATag.Name.Replace('{', '').Replace('}', '')]);
end;

end.
