/// <summary>Labels bei GitHub lesen, setzen und danach suchen (#3803).</summary>
/// <remarks>
/// Label und Tag sind für die Oberfläche dasselbe. Kennung ist der volle Name,
/// denn GitHub spricht Labels über ihn an. Gesetzt und entfernt wird immer nur ein
/// Label (POST …/labels, DELETE …/labels/&lt;Name&gt;); die übrigen, auch
/// gleichzeitig geänderte, bleiben.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubTags;

interface

uses
  System.JSON,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Labels eines GitHub-Repositorys.</summary>
  TAtlasGitHubTags = class
  public
    /// <summary>Adresse der Labels, Seite APage ab 1; '' ohne Server oder Repository.</summary>
    class function ListUrl(const ATarget: TAtlasTrackerTarget; APage: Integer): string; static;
    /// <summary>Labels aus dem Feld „labels“ von AIssue, höchstens TAtlasIssueTag.cMaxTags.</summary>
    class function OfIssue(AIssue: TJSONObject): TArray<TAtlasIssueTag>; static;
    /// <summary>Siehe IAtlasTrackerTags.Tags.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Siehe IAtlasTrackerTags.SetTag.</summary>
    class function SetTag(const ACall: TAtlasTrackerCall; const AKey: string; const ATag: TAtlasIssueTag;
      ASet: Boolean): TAtlasTrackerWriteResult; static;
    /// <summary>Suchtext „label:"Name"“.</summary>
    class function Query(const ATag: TAtlasIssueTag): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

/// <summary>Label aus AItem; leer ohne Namen.</summary>
function TagOf(AItem: TJSONObject): TAtlasIssueTag;
var
  mName: string;
begin
  mName := TJsonRead.TrimmedText(AItem, 'name');
  Result := TAtlasIssueTag.Create(mName, TAtlasGitHubJson.Shorten(mName, TAtlasTrackerTextLimits.cName),
    TJsonRead.Text(AItem, 'color'), '');
  Result.Note := TAtlasGitHubJson.Shorten(TJsonRead.TrimmedText(AItem, 'description'), TAtlasTrackerTextLimits.cTitle);
end;

/// <summary>AName als ein Teil des Pfads: Anders als PercentEncode auch „/“ („area/ui“) als %2F.</summary>
function SegmentOf(const AName: string): string;
begin
  Result := TTextUris.PercentEncode(AName).Replace('/', '%2F');
end;

{ TAtlasGitHubTags }

class function TAtlasGitHubTags.ListUrl(const ATarget: TAtlasTrackerTarget; APage: Integer): string;
begin
  Result := TAtlasGitHubApi.Base(ATarget);
  if Result <> '' then
  begin
    if ATarget.Project = '' then
    begin
      Exit('');
    end;
    Result := Result + '/repos/' + ATarget.Project + '/labels?per_page=' + IntToStr(TAtlasTagJson.cPageSize) +
      '&page=' + IntToStr(APage);
  end;
end;

class function TAtlasGitHubTags.OfIssue(AIssue: TJSONObject): TArray<TAtlasIssueTag>;
var
  mItems: TArray<TJSONObject>;
  mNodes: TJSONObject;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AIssue, 'labels');
  // GraphQL: „labels“ ist ein Objekt mit „nodes“.
  mNodes := TJsonRead.Obj(AIssue, 'labels');
  if mNodes <> nil then
  begin
    mItems := TJsonRead.Objects(mNodes, 'nodes');
  end;
  Result := TAtlasTagJson.Read(mItems, TagOf, TAtlasIssueTag.cMaxTags);
  for mIndex := 0 to High(Result) do
  begin
    // Die Beschreibung gehört nur in die Auswahl, nicht in jeden Zwischenspeicher.
    Result[mIndex].Note := '';
  end;
end;

class function TAtlasGitHubTags.Load(const ACall: TAtlasTrackerCall; out ATags: TArray<TAtlasIssueTag>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mCall: TAtlasTrackerCall;
begin
  ATags := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  mWatch := TStopwatch.StartNew;
  mCall := ACall;
  Result := (ListUrl(ACall.Target, 1) <> '') and (ACall.Transport <> nil) and TAtlasTagJson.LoadPages(
    function(ASkip: Integer; out AText: string; out APageError: TAtlasCiFetchError): Boolean
    begin
      Result := TAtlasGitHubApi.GetText(mCall.Transport, ListUrl(mCall.Target, ASkip div TAtlasTagJson.cPageSize + 1),
        TAtlasGitHubApi.Remaining(mWatch, mCall.TimeoutMs), AText, APageError);
    end, TagOf, ATags, AError);
end;

class function TAtlasGitHubTags.SetTag(const ACall: TAtlasTrackerCall; const AKey: string;
  const ATag: TAtlasIssueTag; ASet: Boolean): TAtlasTrackerWriteResult;
var
  mUrl: string;
  mSend: IAtlasCiSend;
  mResponse: TAtlasCiResponse;
  mSent: Boolean;
begin
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if (mUrl = '') or (ATag.Id = '') or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mUrl := mUrl + '/labels';
  if ASet then
  begin
    mSent := mSend.Send('POST', mUrl, TJsonBuild.TextAndFree(TJSONObject.Create.AddPair('labels',
      TJSONArray.Create.Add(ATag.Id))), ACall.TimeoutMs, mResponse);
  end
  else
  begin
    mSent := mSend.Send('DELETE', mUrl + '/' + SegmentOf(ATag.Id), '', ACall.TimeoutMs, mResponse);
  end;
  Result := TAtlasGitHubApi.WriteResult(mSent, mResponse);
end;

class function TAtlasGitHubTags.Query(const ATag: TAtlasIssueTag): string;
begin
  Result := 'label:"' + ATag.Id.Replace('"', '') + '"';
end;

end.
