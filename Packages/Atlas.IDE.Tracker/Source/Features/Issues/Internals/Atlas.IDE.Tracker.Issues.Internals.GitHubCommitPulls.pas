/// <summary>Pull Requests zu einem Commit bei GitHub abfragen, ohne VCL.</summary>
/// <remarks>
/// Pull Requests zu einem Commit (#2588): GET
/// …/repos/&lt;owner/repo&gt;/commits/&lt;sha&gt;/pulls. GitHub nennt den Pull
/// Request, der den Commit in den Standard-Branch gebracht hat, sonst die
/// offenen mit diesem Commit. Gibt es welche, folgt eine zweite Anfrage über
/// GraphQL: Issues, die diese Pull Requests schließen, auch die von Hand unter
/// „Development“ verknüpften; die stehen in keinem Text. Nichts wird
/// wiederholt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls;

type
  /// <summary>Abfrage der Pull Requests zu einem Commit.</summary>
  TAtlasGitHubCommitPulls = class
  public const
    /// <summary>So viele Pull Requests fragt Atlas nach verknüpften Issues.</summary>
    cMaxLinkedPulls = 5;
    /// <summary>So viele verknüpfte Issues je Pull Request.</summary>
    cMaxLinkedIssues = 10;
  public
    /// <summary>Adresse der Abfrage; '' ohne Server, Projekt oder gültigen Hash (auch bei lauter Nullen: noch nicht
    /// übernommen).</summary>
    class function Url(const ATarget: TAtlasTrackerTarget; const ACommit: string): string; static;
    /// <summary>Pull Requests zu ACommit; False mit AError bei einem Fehler (Invalid: GitHub kennt den Commit nicht).
    /// </summary>
    class function Fetch(const ACall: TAtlasTrackerCall; const ACommit: string; out APulls: TArray<TAtlasCommitPull>;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubGraphQl,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls;

const
  /// <summary>Länge eines ganzen Hashes (SHA-1); SHA-256 ist länger.</summary>
  cFullHash = 40;
  /// <summary>Abfrage der verknüpften Issues; %s = je Pull Request ein cLinkedPart.</summary>
  cLinkedQuery = 'query($owner:String!,$name:String!){repository(owner:$owner,name:$name){%s}}';
  /// <summary>Ein Pull Request der Abfrage: %0:d Stelle in der Liste, %1:d Nummer, %2:d Anzahl.</summary>
  cLinkedPart = 'p%0:d:pullRequest(number:%1:d){closingIssuesReferences(first:%2:d){nodes{number ' +
    'repository{nameWithOwner}}}}';
  /// <summary>Name der Antwort zu einem Pull Request, wie in cLinkedPart.</summary>
  cLinkedName = 'p%d';

/// <summary>Inhalt der Abfrage zu den ersten cMaxLinkedPulls von APulls.</summary>
function LinkedQuery(const APulls: TArray<TAtlasCommitPull>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(APulls) do
  begin
    if mIndex >= TAtlasGitHubCommitPulls.cMaxLinkedPulls then
    begin
      Break;
    end;
    Result := Result + Format(cLinkedPart, [mIndex, APulls[mIndex].Number, TAtlasGitHubCommitPulls.cMaxLinkedIssues],
      TFormatSettings.Invariant);
  end;
  Result := Format(cLinkedQuery, [Result], TFormatSettings.Invariant);
end;

/// <summary>Issues "owner/repo#42" unter closingIssuesReferences von APull; leer bei nil.</summary>
function LinkedOf(APull: TJSONObject): TArray<string>;
var
  mNodes: TJSONArray;
  mNode: TJSONValue;
  mRepository: string;
  mNumber: Integer;
begin
  Result := nil;
  mNodes := TAtlasGitHubGraphQl.NodesOf(APull, 'closingIssuesReferences');
  if mNodes = nil then
  begin
    Exit;
  end;
  for mNode in mNodes do
  begin
    mRepository := TJsonRead.Text(TAtlasGitHubGraphQl.ObjectAt(mNode, ['repository']), 'nameWithOwner');
    mNumber := TJsonRead.Int(TAtlasGitHubGraphQl.ObjectAt(mNode, []), 'number');
    if (mRepository <> '') and (mNumber > 0) then
    begin
      Result := Result + [mRepository + '#' + IntToStr(mNumber)];
    end;
  end;
end;

/// <summary>Verknüpfte Issues von APulls als unbekannt kennzeichnen.</summary>
procedure MarkLinkedUnknown(var APulls: TArray<TAtlasCommitPull>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(APulls) do
  begin
    APulls[mIndex].LinkedUnknown := True;
  end;
end;

/// <summary>Verknüpfte Issues zu APulls eintragen. False nur ohne Netz: Dann gilt die ganze Abfrage als gescheitert.
/// Bei jedem anderen Fehler (Zeitgrenze, Serverfehler, Kontingent, Token, Server ohne GraphQL) bleiben sie leer und
/// unbekannt: Der Hover zeigt die Issues aus den Texten, und Atlas fragt am nächsten Tag wieder.</summary>
function AddLinked(const ACall: TAtlasTrackerCall; var APulls: TArray<TAtlasCommitPull>): Boolean;
var
  mSend: IAtlasCiSend;
  mOwner, mName: string;
  mReply: TAtlasGitHubGraphQlReply;
  mValue: TJSONValue;
  mRepository: TJSONObject;
  mIndex: Integer;
begin
  if (Length(APulls) = 0) or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(True);
  end;
  TAtlasGitHubGraphQl.SplitProject(ACall.Target.Project, mOwner, mName);
  if not TAtlasGitHubGraphQl.Query(mSend, TAtlasGitHubGraphQl.Url(ACall.Target),
    TAtlasGitHubGraphQl.Body(LinkedQuery(APulls), ['owner', mOwner, 'name', mName]), ACall.TimeoutMs, mReply) then
  begin
    MarkLinkedUnknown(APulls);
    Exit(mReply.Error <> TAtlasCiFetchError.Network);
  end;
  Result := True;
  mValue := TJSONObject.ParseJSONValue(mReply.Text);
  try
    mRepository := TAtlasGitHubGraphQl.ObjectAt(mValue, ['data', 'repository']);
    for mIndex := 0 to High(APulls) do
    begin
      APulls[mIndex].Linked := LinkedOf(TAtlasGitHubGraphQl.ObjectAt(mRepository, [Format(cLinkedName, [mIndex])]));
    end;
  finally
    mValue.Free;
  end;
end;

{ TAtlasGitHubCommitPulls }

class function TAtlasGitHubCommitPulls.Url(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := TAtlasGitHubPulls.RepositoryUrl(ATarget);
  // Kürzeres kann eine Revision aus Subversion sein; lauter Nullen: blame zu einer noch nicht übernommenen Zeile.
  if (Result = '') or (Length(ACommit) < cFullHash) or not TAtlasGitHubApi.SafeSha(ACommit) or
    (Trim(ACommit.Replace('0', ' ')) = '') then
  begin
    Exit('');
  end;
  Result := Result + '/commits/' + LowerCase(ACommit) + '/pulls';
end;

class function TAtlasGitHubCommitPulls.Fetch(const ACall: TAtlasTrackerCall; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mPulls: TArray<TAtlasGitHubPull>;
  mIndex: Integer;
begin
  APulls := nil;
  mUrl := Url(ACall.Target, ACommit);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  if not TAtlasGitHubApi.GetText(ACall.Transport, mUrl, ACall.TimeoutMs, mText, AError) then
  begin
    Exit(False);
  end;
  // Ganz: Ein „Closes #N“ am Ende einer langen Beschreibung zählt auch.
  Result := TAtlasGitHubParse.ParsePulls(mText, MaxInt, mPulls);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  APulls := nil;
  SetLength(APulls, Length(mPulls));
  for mIndex := 0 to High(mPulls) do
  begin
    APulls[mIndex].Number := mPulls[mIndex].Number;
    APulls[mIndex].Title := mPulls[mIndex].Title;
    APulls[mIndex].Body := mPulls[mIndex].Body;
    APulls[mIndex].State := TAtlasGitHubParse.PullState(mPulls[mIndex]);
  end;
  Result := AddLinked(ACall, APulls);
  if not Result then
  begin
    APulls := nil;
    AError := TAtlasCiFetchError.Network;
  end;
end;

end.
